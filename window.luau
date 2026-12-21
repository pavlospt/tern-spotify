--!strict
-- Spotify widget for Tern: the track Spotify is playing, with previous,
-- play/pause, next and a volume slider on its card. Talks to the Spotify
-- desktop app through osascript (macOS only) and polls while it runs.

local OSASCRIPT = "/usr/bin/osascript"
local POLL_OPEN_MS = 2000
local POLL_CLOSED_MS = 5000
local TIMEOUT_MS = 5000
local MAX_LABEL = 48

-- One tab-separated line: state, track, artist, album, duration ms, position ms,
-- volume 0-100. A bare "closed" or "stopped" otherwise. Never launches Spotify.
local QUERY = [[
if application "Spotify" is not running then return "closed"
tell application "Spotify"
	set s to player state as text
	if s is "stopped" then return "stopped"
	set t to current track
	set d to duration of t
	set p to player position
	set v to sound volume
	set sep to tab
	return s & sep & (name of t) & sep & (artist of t) & sep & (album of t) & sep & (d as integer) & sep & ((p * 1000) as integer) & sep & (v as integer)
end tell
]]

type Status = "playing" | "paused" | "stopped" | "closed" | "error"

type State = {
	status: Status,
	title: string,
	artist: string,
	album: string,
	duration: number,
	position: number,
	volume: number,
	error: string?,
}

local state: State = {
	status = "closed",
	title = "",
	artist = "",
	album = "",
	duration = 0,
	position = 0,
	volume = 0,
	error = nil,
}

local function fail(message: string)
	state.status = "error"
	state.error = message
end

local function firstLine(text: string): string
	return string.match(text, "^[^\n]*") or ""
end

local function split(line: string): { string }
	local out = {}
	local start = 1
	while true do
		local i = string.find(line, "\t", start, true)
		if not i then
			table.insert(out, string.sub(line, start))
			return out
		end
		table.insert(out, string.sub(line, start, i - 1))
		start = i + 1
	end
end

local function apply(stdout: string)
	local f = split((string.gsub(stdout, "\n$", "")))
	if #f == 1 then
		state.status = f[1] :: Status
		state.error = nil
	elseif #f >= 7 then
		state.status = f[1] :: Status
		state.title, state.artist, state.album = f[2], f[3], f[4]
		state.duration = tonumber(f[5]) or 0
		state.position = tonumber(f[6]) or 0
		state.volume = tonumber(f[7]) or 0
		state.error = nil
	else
		fail("unexpected output from Spotify")
	end
end

-- Runs AppleScript; `done` gets the result.
local function osascript(script: string, done: (ProcessResult) -> ())
	tern.process.run({ OSASCRIPT, "-e", script }, { timeout_ms = TIMEOUT_MS }, done)
end

-- Reads Spotify's state, then calls `done`.
local function sample(done: () -> ())
	osascript(QUERY, function(result)
		if result.timed_out then
			fail("Spotify did not answer")
		elseif result.status ~= 0 then
			fail(firstLine(result.stderr))
		else
			apply(result.stdout)
		end
		done()
	end)
end

-- Sends one Spotify command, then re-reads state so the widget follows at once.
-- Does nothing when Spotify is not running, rather than launching it.
local function command(verb: string)
	local script = `if application "Spotify" is running then tell application "Spotify" to {verb}`
	osascript(script, function(result)
		if result.status ~= 0 then
			fail(firstLine(result.stderr))
			tern.chrome.refresh()
			return
		end
		sample(tern.chrome.refresh)
	end)
end

local function poll()
	sample(function()
		tern.chrome.refresh()
		tern.timer(if state.status == "closed" then POLL_CLOSED_MS else POLL_OPEN_MS, poll)
	end)
end

local function clock(ms: number): string
	local s = math.floor(ms / 1000)
	return string.format("%d:%02d", s // 60, s % 60)
end

local function clip(text: string, max: number): string
	local cut = utf8.offset(text, max + 1)
	if cut then
		return string.sub(text, 1, cut - 1) .. "…"
	end
	return text
end

local function orDash(text: string): string
	return if text == "" then "—" else text
end

tern.chrome.widget("player", {
	name = "Spotify",
	description = "The track Spotify is playing, with playback controls and volume",
	icon = "spotify",
	styles = { "text", "bar" },
	render = function()
		if state.status == "closed" then
			return nil
		end
		if state.status == "error" then
			return { text = "Spotify error", tone = "error", title = state.error }
		end
		local playing = state.status == "playing"
		local progress = if state.duration > 0 then state.position / state.duration else 0
		local label = if state.title == "" then "Stopped" else `{state.title} – {state.artist}`
		return {
			text = clip(label, MAX_LABEL),
			value = progress,
			card = {
				{ id = "now", heading = true, text = if playing then "Playing" else "Paused" },
				{ id = "track", text = orDash(state.title), tone = "accent" },
				{ id = "artist", label = "Artist", text = orDash(state.artist) },
				{ id = "album", label = "Album", text = orDash(state.album) },
				{
					id = "position",
					label = "Position",
					text = `{clock(state.position)} / {clock(state.duration)}`,
					meter = progress,
				},
				{
					id = "controls",
					label = "Playback",
					text = if playing then "Playing" else "Paused",
					actions = {
						{ id = "prev", label = "Previous" },
						{ id = "toggle", label = if playing then "Pause" else "Play" },
						{ id = "next", label = "Next" },
					},
				},
				{
					id = "volume",
					label = "Volume",
					slider = { value = state.volume / 100, min = 0, max = 1, step = 0.01, format = "percent" },
				},
			},
		}
	end,
})

local VERBS: { [string]: string } = {
	prev = "previous track",
	toggle = "playpause",
	next = "next track",
}

-- Icon buttons for the widget bar, one widget each (a widget has one click
-- target). Each runs the action `plugin.spotify.<id>`, also in the palette.
local BUTTONS = {
	{ id = "toggle", name = "Spotify: Play/Pause", title = "Play/Pause", icon = "play" },
	{ id = "next", name = "Spotify: Next", title = "Next track", icon = "frame-next" },
}

for _, button in BUTTONS do
	local verb = VERBS[button.id]
	tern.command({
		id = button.id,
		title = `Spotify: {button.title}`,
		icon = button.icon,
		run = function(_cx)
			command(verb)
		end,
	})
	tern.chrome.widget(button.id, {
		name = button.name,
		description = `{button.title} button for the widget bar`,
		icon = button.icon,
		render = function()
			if state.status == "closed" or state.status == "error" then
				return nil
			end
			local icon = button.icon
			if button.id == "toggle" and state.status == "playing" then
				icon = "pause"
			end
			return { text = "", icon = icon, title = button.title, command = `plugin.spotify.{button.id}` }
		end,
	})
end

tern.on("widget_action", function(ev, _cx)
	if ev.widget ~= "player" then
		return false
	end
	local verb = VERBS[ev.act]
	if ev.row == "controls" and verb then
		command(verb)
		return true
	elseif ev.row == "volume" and ev.act == "change" then
		local level = math.floor(tonumber(ev.value) * 100 + 0.5)
		state.volume = level
		tern.chrome.refresh()
		command(`set sound volume to {level}`)
		return true
	end
	return false
end)

poll()
