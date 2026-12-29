--[[
	The glass doors, the gate and the bookshelf slide open and shut. The server decides which of them are open. /gate opens them.
]]

MansionDoors = {}

local DOOR_TIME, GATE_TIME, SHELF_TIME = 700, 3200, 1900
local OFFSET = 0.13 -- the leaves run on the inside of the wall
local SOUND_DISTANCE = 22

local movers = {} -- { name =, time =, progress = 0 to 1, parts = { { object, x, y, z, function(progress) that returns the way x, y } }, sound = }

local function ease(value)
	return value * value * (3 - 2 * value)
end

local function buildDoor(door)
	local model = MansionLand.models[door.model]
	if not model then
		return
	end
	local isAlongX = door.axis == "x"
	local line = door.line + door.inside * OFFSET
	local parts = {}
	local count = math.floor((door.to - door.from) / door.leaf + 0.5)
	for index = 1, count do
		local direction = index == 1 and -1 or 1 -- a single leaf slides away from its handle, two leaves slide apart
		local along = door.from + door.leaf * (index - 0.5)
		local x, y = along, line
		if not isAlongX then
			x, y = line, along
		end
		local object = MansionLand.place(model, x, y, door.z, (isAlongX and 0 or 90) + (index == 2 and 180 or 0))
		local way = direction * (door.leaf - 0.12)
		table.insert(parts, { object, x, y, door.z, function(progress)
			local distance = way * ease(progress)
			return isAlongX and distance or 0, isAlongX and 0 or distance
		end })
	end
	local middle = (door.from + door.to) / 2
	table.insert(movers, {
		name = door.name, time = DOOR_TIME, progress = 0, parts = parts, sound = "door", distance = SOUND_DISTANCE,
		x = isAlongX and middle or door.line, y = isAlongX and door.line or middle, z = door.z + 1,
	})
end

local function buildGate()
	local gate, model = Mansion.GATE, MansionLand.models.ma_gate
	if model then
		local angle = math.rad(gate.rotation)
		table.insert(movers, {
			name = "gate", time = GATE_TIME, progress = 0, sound = "gate", distance = 45, x = gate.x, y = gate.y, z = gate.z + 1,
			parts = { { MansionLand.place(model, gate.x, gate.y, gate.z, gate.rotation), gate.x, gate.y, gate.z, function(progress)
				local distance = -gate.slide * ease(progress)
				return math.cos(angle) * distance, math.sin(angle) * distance
			end } },
		})
	end
end

local function buildShelf()
	local shelf, model = Mansion.SHELF, MansionLand.models.ma_bookcase
	if model then
		-- first back into the panic room, then to the side
		table.insert(movers, {
			name = "shelf", time = SHELF_TIME, progress = 0, x = shelf.x, y = shelf.y, z = shelf.z + 1,
			parts = { { MansionLand.place(model, shelf.x, shelf.y, shelf.z, shelf.rotation), shelf.x, shelf.y, shelf.z, function(progress)
				return shelf.back * ease(math.min(progress / 0.35, 1)), shelf.side * ease(math.max((progress - 0.35) / 0.65, 0))
			end } },
		})
	end
end

function MansionDoors.build()
	for _, door in ipairs(Mansion.DOORS) do
		buildDoor(door)
	end
	buildGate()
	buildShelf()
end

local function place(mover)
	for _, part in ipairs(mover.parts) do
		local object, x, y, z, getWay = unpack(part)
		local wayX, wayY = getWay(mover.progress)
		setElementPosition(object, x + wayX, y + wayY, z, false)
	end
end

addEventHandler("onClientPreRender", root, function(elapsed)
	if not Mansion.isNear() then
		return
	end
	local open = Mansion.getOpen()
	for _, mover in ipairs(movers) do
		local target = open[mover.name] and 1 or 0
		if mover.target ~= target then
			if mover.sound and mover.target then
				Mansion.playSound(mover.sound, mover.x, mover.y, mover.z, mover.distance, 0.6)
			end
			mover.target = target
		end
		if mover.progress ~= target then
			local step = elapsed / mover.time
			mover.progress = target > mover.progress and math.min(mover.progress + step, 1) or math.max(mover.progress - step, 0)
			place(mover)
		end
	end
end)

addCommandHandler("gate", function()
	local x, y, z = getElementPosition(localPlayer)
	if Mansion.isInWorld(localPlayer) and Mansion.getOpening(x, y, z, getPedOccupiedVehicle(localPlayer)) then
		Mansion.send("gate")
	end
end)
