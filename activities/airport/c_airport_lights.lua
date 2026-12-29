--[[
	The lamps of the runway, the taxiways and the approach, the red and white PAPI lamps that show the way down, the
	floodlights, the wind sock and the music in the lounge.
]]

AirportLights = {}

local GLOW = "airport/pictures/glow.png"
local MAX_DISTANCE = 1700
local SIZE, SIZE_PER_METRE, FLOOD_SIZE = 0.3, 0.0042, 1.6
local COLORS = { white = { 255, 244, 214 }, amber = { 255, 178, 60 }, blue = { 70, 120, 255 }, flood = { 255, 248, 230 }, approach = { 255, 250, 235 } }
local GREEN, RED, PAPI_WHITE = { 60, 255, 120 }, { 255, 45, 40 }, { 255, 255, 255 }
local PAPI_ANGLES = { 7.5, 6.2, 5, 3.8 } -- the lamp is white above this angle. Two white and two red are the right way down
local DAY = { approach = 0.5, papi = 0.8 } -- how bright they are by day
local FLASH = 900 -- of the approach lamps, from far away to the runway
local ROOM_LIGHTS = { { -33, -103, 29.5, 15 }, { -31, -87.5, 29.5, 20 }, { -75, -90, 33, 26 }, { -12, -100, 29.5, 14 }, { -50, -100, 29.5, 13 }, { 7, -100, 55, 9 } }
local FLOOD_RADIUS = 48
local SOCK = { 88, -14.5, VipAirport.GROUND + 6.2 }
local MUSIC = { "lounge", -31, -87.5, VipAirport.FLOOR + 4, 30, 0.22 }

local glow
local lamps, lights = {}, {}
local sock, music, piano
local isBuilt = false

local function readLamps()
	for index, lamp in ipairs(VipAirport.LAMPS) do
		local u, v, z, kind = unpack(lamp)
		local x, y = VipAirport.toWorld(u, v)
		local entry = { x = x, y = y, z = z, u = u, v = v, kind = kind }
		local side, number = kind:match("^papi_(%a+)_(%d)$")
		if side then
			entry.kind, entry.side, entry.angle = "papi", side, PAPI_ANGLES[tonumber(number)]
		elseif kind:sub(1, 8) == "approach" then
			entry.kind, entry.offset = "approach", math.abs(u) - 300
		end
		lamps[index] = entry
	end
end

local function getColor(lamp, cameraU, cameraZ, tick)
	local kind = lamp.kind
	local isClosed = VipAirport.isRunwayClosed()
	if kind == "papi" then
		if (lamp.side == "west") ~= (cameraU < lamp.u) then
			return nil -- only for who comes from this side
		end
		local angle = math.deg(math.atan2(cameraZ - lamp.z, math.abs(cameraU - lamp.u)))
		return angle > lamp.angle and PAPI_WHITE or RED, 1.5
	elseif kind == "west" or kind == "east" then
		return (kind == "west") == (cameraU < lamp.u) and not isClosed and GREEN or RED, 1.1
	elseif kind == "approach" then
		local isFlash = (tick / FLASH + lamp.offset / 100) % 1 < 0.14
		return isClosed and RED or COLORS.approach, isFlash and 2.4 or 1.1
	elseif kind == "flood" then
		return COLORS.flood, FLOOD_SIZE / SIZE
	end
	return isClosed and kind ~= "blue" and RED or COLORS[kind], kind == "blue" and 0.8 or 1
end

local function drawLamps(night)
	local cameraX, cameraY, cameraZ = getCameraMatrix()
	local cameraU, cameraV = VipAirport.toLocal(cameraX, cameraY)
	if getDistanceBetweenPoints2D(cameraU, cameraV, 0, 0) > MAX_DISTANCE then
		return
	end
	local up = getElementMatrix(getCamera())[3]
	local tick = getTickCount()
	for _, lamp in ipairs(lamps) do
		local brightness = math.max(night, DAY[lamp.kind] or 0)
		if brightness > 0.02 then
			local color, factor = getColor(lamp, cameraU, cameraZ, tick)
			if color then
				local distance = getDistanceBetweenPoints3D(cameraX, cameraY, cameraZ, lamp.x, lamp.y, lamp.z)
				local size = (SIZE + distance * SIZE_PER_METRE) * factor
				dxDrawMaterialLine3D(lamp.x + up[1] * size, lamp.y + up[2] * size, lamp.z + up[3] * size, lamp.x - up[1] * size, lamp.y - up[2] * size, lamp.z - up[3] * size,
					glow, size * 2, tocolor(color[1], color[2], color[3], 255 * brightness))
			end
		end
	end
end

local function setLights(isWanted)
	if isWanted and not lights[1] then
		for _, lamp in ipairs(ROOM_LIGHTS) do
			local x, y = VipAirport.toWorld(lamp[1], lamp[2])
			table.insert(lights, createLight(0, x, y, lamp[3], lamp[4], 255, 236, 205))
		end
		for _, lamp in ipairs(lamps) do
			if lamp.kind == "flood" then
				table.insert(lights, createLight(0, lamp.x, lamp.y, lamp.z - 3, FLOOD_RADIUS, 235, 235, 225))
			end
		end
	elseif not isWanted and lights[1] then
		for _, light in ipairs(lights) do
			destroyElement(light)
		end
		lights = {}
	end
end

local function setSound(sound, isWanted, folder, name, u, v, z, distance, volume)
	if isWanted and not isElement(sound) then
		local x, y = VipAirport.toWorld(u, v)
		sound = playSound3D(folder .. name .. ".wav", x, y, z, true)
		if sound then
			setSoundMaxDistance(sound, distance)
			setSoundMinDistance(sound, distance / 5)
			setSoundVolume(sound, volume)
		end
		return sound
	elseif not isWanted and isElement(sound) then
		destroyElement(sound)
		return nil
	end
	return sound
end

local function update()
	local isPlaying = VipAirport.isNearby() and getElementData(resourceRoot, "airport:piano") or false
	piano = setSound(piano, isPlaying, "airport/sounds/", "piano", VipAirport.PIANO_PLACE[1], VipAirport.PIANO_PLACE[2], VipAirport.PIANO_PLACE[3], 35, 0.8)
	music = setSound(music, VipAirport.isNearby() and not isPlaying, "mansion/sounds/", unpack(MUSIC))
	setLights(isBuilt and VipAirport.isNearby() and VipAirport.getNight() > 0.3)
end

local function turnSock()
	if sock then
		local tick = getTickCount()
		local direction, speed = VipAirport.getWind(VipAirport.now())
		local swing = math.sin(tick / 900) * 7 + math.sin(tick / 370) * 3
		setElementRotation(sock, -32 + speed * 2.6 + math.sin(tick / 610) * 3, 0, (swing - direction - 180) % 360)
	end
end

function AirportLights.start()
	glow = dxCreateTexture(GLOW)
	readLamps()
	local model = AirportLand.models.va_sock
	sock = model and AirportLand.place(model, SOCK[1], SOCK[2], SOCK[3]) or nil
	isBuilt = true
	update()
	setTimer(update, 5000, 0)
	addEventHandler("onClientPreRender", root, function()
		if glow and VipAirport.isInWorld(localPlayer) then
			drawLamps(VipAirport.getNight())
		end
		if VipAirport.isNearby() then
			turnSock()
		end
	end)
end

VipAirport.onChange(function(key)
	if isBuilt and (key == "near" or key == "airport:piano") then
		update()
	end
end)
