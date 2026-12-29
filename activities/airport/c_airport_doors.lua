--[[
	The glass doors, the gate for cars and the big doors of the hangars. The server decides which of them are open.
]]

AirportDoors = {}

local DOOR_TIME, GATE_TIME, HANGAR_TIME = 700, 3200, 5200
local OFFSET = 0.2 -- the leaves run on the inside of the wall
local HANGAR_ANGLE = 88
local SOUND_DISTANCE = 22

local movers = {} -- { name, time, progress = 0 to 1, move = function(progress), sound, distance, u, v, z }

local function ease(value)
	return value * value * (3 - 2 * value)
end

local function buildDoor(door)
	local models = { AirportLand.models.va_leaf, AirportLand.models.va_leafglass }
	local isAlongU = door.axis == "u"
	local line = door.line + door.inside * OFFSET
	local parts = {}
	local count = math.floor((door.to - door.from) / VipAirport.LEAF + 0.5)
	for index = 1, count do
		local direction = index == 1 and -1 or 1 -- a single leaf slides away from its handle, two leaves slide apart
		local along = door.from + VipAirport.LEAF * (index - 0.5)
		for _, model in pairs(models) do
			local object = AirportLand.place(model, isAlongU and along or line, isAlongU and line or along, door.z, (isAlongU and 0 or 90) + (index == 2 and 180 or 0))
			table.insert(parts, { object, along, direction * (VipAirport.LEAF - 0.12) })
		end
	end
	local middle = (door.from + door.to) / 2
	table.insert(movers, {
		name = door.name, time = DOOR_TIME, progress = 0, sound = "door", distance = SOUND_DISTANCE, u = isAlongU and middle or door.line, v = isAlongU and door.line or middle,
		z = door.z + 1, move = function(progress)
			for _, part in ipairs(parts) do
				local along = part[2] + part[3] * ease(progress)
				local x, y = VipAirport.toWorld(isAlongU and along or line, isAlongU and line or along)
				setElementPosition(part[1], x, y, door.z, false)
			end
		end,
	})
end

local function buildGate()
	local gate, model = VipAirport.GATE, AirportLand.models.va_gate
	local object = model and AirportLand.place(model, gate.u, gate.v, VipAirport.GROUND)
	if object then
		table.insert(movers, {
			name = "gate", time = GATE_TIME, progress = 0, sound = "gate", distance = 45, u = gate.u, v = gate.v, z = VipAirport.GROUND + 1, move = function(progress)
				local x, y = VipAirport.toWorld(gate.u + gate.slide * ease(progress), gate.v)
				setElementPosition(object, x, y, VipAirport.GROUND, false)
			end,
		})
	end
end

local function buildHangar(number, hangar)
	local model = AirportLand.models.va_hdoor
	local object = model and AirportLand.place(model, hangar.door[1], hangar.door[2], hangar.door[3])
	if object then
		table.insert(movers, {
			name = "hangar" .. number, time = HANGAR_TIME, progress = 0, sound = "gate", distance = 60, u = hangar.u, v = hangar.v + 11, z = VipAirport.GROUND + 3,
			move = function(progress)
				setElementRotation(object, HANGAR_ANGLE * ease(progress), 0, VipAirport.ANGLE)
			end,
		})
	end
end

function AirportDoors.build()
	for _, door in ipairs(VipAirport.DOORS) do
		buildDoor(door)
	end
	buildGate()
	for number, hangar in ipairs(VipAirport.HANGARS) do
		buildHangar(number, hangar)
	end
end

addEventHandler("onClientPreRender", root, function(elapsed)
	if not VipAirport.isNearby() then
		return
	end
	local open = VipAirport.getOpen()
	for _, mover in ipairs(movers) do
		local target = open[mover.name] and 1 or 0
		if mover.target ~= target then
			if mover.target then
				VipAirport.playSound(mover.sound, mover.u, mover.v, mover.z, mover.distance)
			end
			mover.target = target
		end
		if mover.progress ~= target then
			local step = elapsed / mover.time
			mover.progress = target > mover.progress and math.min(mover.progress + step, 1) or math.max(mover.progress - step, 0)
			mover.move(mover.progress)
		end
	end
end)
