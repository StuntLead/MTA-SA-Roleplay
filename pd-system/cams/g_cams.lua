--[[
	Body cams, dash cams and drones, for the server and the clients.

	A recording is not a video. It has the places of the cars and people around the camera, five times per second, and
	the client that watches it plays them again with its own cars and people.

	A recording has "actors" (cars and people) and "frames". On the server a frame is a list:
		{ time, interior, dimension, actor, state, actor, state, ... }
	The first actor is the one with the camera. A state is the same table for as long as nothing changed:
		a car:               { x, y, z, rx, ry, rz, flags }
		a drone:             the same, only as the camera. rx is its pitch, ry and the flags are always 0
		someone on foot:     { x, y, z, rz, flags, weapon }
		someone in a car:    { vehicle = actor, seat = number }
	Positions are whole centimetres and rotations are tenths of a degree.
]]

Cams = {
	ITEM = 276, -- the dash cam, works in the inventory of a vehicle
	LSPD = 1, -- the faction, its cars have a dash cam built in

	RECORD_STEP = 200, -- milliseconds between two frames
	RECORD_FRAMES = 900, -- three minutes
	LONGEST_STEP = 1000, -- a replay jumps over anything longer, when the camera was not recording

	DASH_VIEW = 75, -- field of view
	BODY_VIEW = 80,
	BODY_FORWARD = 0.3, -- metres in front of the chest
	NAMES = { body = "Body cam", dash = "Dash cam", drone = "Drone" }, -- the kinds of recordings

	CAR_SIREN = 1, CAR_LIGHTS = 2,
	PERSON_DUCKED = 1, PERSON_AIMING = 2, PERSON_DEAD = 4,
}

-- The dash cam is behind the windshield, in the middle: metres in front of and above the front seats.
-- With these it looks over the hood in all cars of the game, except for these.
local DASH_FORWARD, DASH_UP = 0.9, 0.72
local DASH_PLACES = {
	[530] = { 1.1, 0.72 }, -- Forklift
	[601] = { 2.4, 1 }, -- SWAT van
	-- under the nose of the helicopters, as in helicam/g_helicam.lua
	[417] = { 0.93, -1.55 },
	[447] = { 0.85, -0.68 },
	[469] = { 0.85, -0.68 },
	[487] = { 1.48, -0.71 },
	[488] = { 1.57, -0.71 },
	[497] = { 1.48, -0.69 },
	[548] = { 0.93, -1.39 },
	[563] = { 1.26, -0.81 },
}

function Cams.isDrone(camera)
	return isElement(camera) and getElementType(camera) == "drone"
end

-- Where the dash cam is, seen from the vehicle. The seat is the place of its front seat.
function Cams.getDashPlace(model, seatY, seatZ)
	local place = DASH_PLACES[model]
	return (seatY or 0.3) + (place and place[1] or DASH_FORWARD), (seatZ or 0) + (place and place[2] or DASH_UP)
end

local function getChange(value, before)
	return value - (before or 0)
end

local function encodeState(id, state, before, vehicleID)
	if vehicleID then
		return id .. ",v," .. vehicleID .. "," .. state.seat
	end
	if before and before.vehicle then
		before = nil
	end
	before = before or {}
	local parts = { id }
	local isCar = #state == 7
	local places = isCar and 6 or 4
	for i = 1, places do
		parts[i + 1] = getChange(state[i], before[i])
	end
	if state[places + 1] ~= before[places + 1] or state[places + 2] ~= before[places + 2] then
		parts[places + 2] = state[places + 1]
		parts[places + 3] = state[places + 2] -- nothing for a car
	end
	return table.concat(parts, ",")
end

-- Makes a text of frames, with only what changed since the frame before. Returns the list of its actors and the text.
function Cams.encode(frames)
	local actors, ids = {}, {}
	local states = {}
	local lastTime, lastPlace
	local texts = {}

	for index, frame in ipairs(frames) do
		local isHere = {}
		for i = 4, #frame, 2 do
			local actor = frame[i]
			if not ids[actor] then
				actors[#actors + 1] = actor
				ids[actor] = #actors
			end
			isHere[ids[actor]] = true
		end

		local place = frame[2] .. "," .. frame[3] .. "," .. (ids[frame[4]] or 0)
		local parts = { tostring(frame[1] - (lastTime or frame[1])) }
		if place ~= lastPlace then
			parts[1] = parts[1] .. "," .. place
		end
		lastTime, lastPlace = frame[1], place

		for i = 4, #frame, 2 do
			local id, state = ids[frame[i]], frame[i + 1]
			local vehicleID = state.vehicle and ids[state.vehicle]
			if state.vehicle and not isHere[vehicleID] then
				isHere[id] = nil -- in a car that is not in the recording
			elseif states[id] ~= state then
				parts[#parts + 1] = encodeState(id, state, states[id], vehicleID)
				states[id] = state
			end
		end
		for id in pairs(states) do
			if not isHere[id] then
				parts[#parts + 1] = "-" .. id
				states[id] = nil
			end
		end
		texts[index] = table.concat(parts, "/")
	end
	return actors, table.concat(texts, ";")
end

--[[
	The frames of a text, for the replay: { time, play, interior, dimension, camera, states = { [actor's number] = state } }
	"time" is real time and "play" is the time in the replay, both in milliseconds from the start. A state is in metres
	and degrees: { x, y, z, rx, ry, rz, flags }, { x, y, z, rz, flags, weapon } or { vehicle = actor's number, seat = number }.
]]
function Cams.decode(text, actors)
	local frames, raw, states = {}, {}, {}
	local time, play = 0, 0
	local interior, dimension, camera = 0, 0, 1

	for frameText in text:gmatch("[^;]+") do
		local isFirst = true
		for part in frameText:gmatch("[^/]+") do
			local values = {}
			for value in part:gmatch("[^,]+") do
				values[#values + 1] = tonumber(value) or value
			end

			if isFirst then
				isFirst = false
				time = time + values[1]
				play = play + math.min(values[1], Cams.LONGEST_STEP)
				if values[2] then
					interior, dimension, camera = values[2], values[3], values[4]
				end
			elseif values[1] < 0 then
				raw[-values[1]], states[-values[1]] = nil, nil
			elseif values[2] == "v" then
				raw[values[1]] = nil
				states[values[1]] = { vehicle = values[3], seat = values[4] }
			else
				local id = values[1]
				local isCar = actors[id] and actors[id].k ~= "p"
				local places = isCar and 6 or 4
				local before, now, state = raw[id] or {}, {}, {}
				for i = 1, places do
					now[i] = (before[i] or 0) + values[i + 1]
					state[i] = now[i] / (i <= 3 and 100 or 10)
				end
				now[places + 1] = values[places + 2] or before[places + 1]
				now[places + 2] = values[places + 3] or before[places + 2]
				state[places + 1], state[places + 2] = now[places + 1], now[places + 2]
				raw[id], states[id] = now, state
			end
		end

		local here = {}
		for id, state in pairs(states) do
			here[id] = state
		end
		frames[#frames + 1] = { time = time, play = play, interior = interior, dimension = dimension, camera = camera, states = here }
	end
	return frames
end

function Cams.formatSeconds(seconds)
	seconds = math.floor(seconds + 0.5)
	return ("%d:%02d"):format(math.floor(seconds / 60), seconds % 60)
end

function Cams.formatDate(timestamp)
	local time = getRealTime(timestamp)
	return ("%02d/%02d/%04d %02d:%02d"):format(time.monthday, time.month + 1, time.year + 1900, time.hour, time.minute)
end
