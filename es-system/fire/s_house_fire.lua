--[[
	Buildings that burn. The staff starts a fire with /housefire while looking at a building, firefighters start practice
	fires in the yard of the station. The game of whoever started it finds the walls the fire can climb, see
	c_house_fire.lua. From then on the server decides: every burning spot heats up and sets the spots around it on fire,
	water cools them down and keeps them wet for a minute.
]]

local INTERVAL = 2000
local SIZES = { small = true, medium = true, large = true }
local MAX_SPOTS = 60
local MAX_FIRES = 6
local BURN_TIME, TRAINING_TIME = 40 * 60, 12 * 60 -- seconds, then it goes out by itself
local GROW, SHRINK = 0.05, 0.05 -- heat, from 0 to 1, each time
local SPREAD_DISTANCE = 3.4
local SPREAD_HEAT, SPREAD_CHANCE = 0.45, 0.014
local NEW_HEAT = 0.15
local WATER_HEAT = 0.1 -- each half second
local WET_TIME = 60
local WATER_PAUSE = 400 -- milliseconds, players report twice a second

local BURN_DAMAGE, SUIT_DAMAGE, SMOKE_DAMAGE = 10, 1.5, 2.5
local SMOKE_DISTANCE_INSIDE, SMOKE_DISTANCE_OUTSIDE = 9, 4.5
local TRAINING_HEALTH = 25 -- nobody dies in a practice fire

local fires = {} -- [id] = the fire
local nextId = 1
local scans = {} -- [player] = the size they asked for
local lastWater = {} -- [player] = when they reported the last time

local function getTime()
	return getTickCount() / 1000
end

local function getLevel(heat)
	return heat <= 0 and 0 or heat < 0.35 and 1 or heat < 0.75 and 2 or 3
end

local function countBurning(fire)
	local count = 0
	for _, spot in ipairs(fire.spots) do
		if spot.heat > 0 then
			count = count + 1
		end
	end
	return count
end

-- What a game needs to show the fire.
local function describe(fire)
	local spots = {}
	for index, spot in ipairs(fire.spots) do
		spots[index] = { spot.x, spot.y, spot.z, spot.nx, spot.ny, spot.nz, spot.level }
	end
	return { spots = spots, interior = fire.interior, dimension = fire.dimension, mark = fire.mark, isTraining = fire.isTraining }
end

function getFires()
	local list = {}
	for id, fire in pairs(fires) do
		table.insert(list, { id = id, place = fire.place, isTraining = fire.isTraining, burning = countBurning(fire) })
	end
	table.sort(list, function(a, b) return a.id < b.id end)
	return list
end

-- STARTING AND ENDING

-- Where the firefighters have to go. Inside of a property that is its entrance.
local function findMark(interior, dimension, spot)
	if dimension == 0 and interior == 0 then
		return { spot.x, spot.y, spot.z }
	end
	local id, entrance = exports.interior_system:findProperty(nil, dimension)
	if id and id ~= 0 and entrance and entrance.dim == 0 then
		return { entrance.x, entrance.y, entrance.z, property = id }
	end
end

local function createHouseFire(spots, interior, dimension, place, isTraining, startCount)
	local fire = {
		spots = {}, interior = interior, dimension = dimension, place = place, isTraining = isTraining, startedAt = getTime(),
	}
	for index, spot in ipairs(spots) do
		fire.spots[index] = { x = spot[1], y = spot[2], z = spot[3], nx = spot[4], ny = spot[5], nz = spot[6], heat = 0, level = 0, wetUntil = 0, near = {} }
	end
	for index, spot in ipairs(fire.spots) do
		for otherIndex, other in ipairs(fire.spots) do
			if index ~= otherIndex and getDistanceBetweenPoints3D(spot.x, spot.y, spot.z, other.x, other.y, other.z) <= SPREAD_DISTANCE then
				table.insert(spot.near, other)
			end
		end
		if index <= startCount then
			spot.heat = 0.3
			spot.level = getLevel(spot.heat)
		end
	end
	fire.mark = findMark(interior, dimension, fire.spots[1])

	local id = nextId
	nextId = nextId + 1
	fires[id] = fire
	triggerClientEvent("fire:start", resourceRoot, id, describe(fire))
	return id, fire
end

local function tellFirefighters(line, isUrgent)
	local station = getResourceFromName("LSFD")
	if station and getResourceState(station) == "running" then
		exports.LSFD:tellFirefighters({ line }, isUrgent)
	end
end

local function endHouseFire(id)
	local fire = fires[id]
	if fire then
		fires[id] = nil
		triggerClientEvent("fire:out", resourceRoot, id)
		if not fire.isTraining then
			tellFirefighters("[RADIO] The fire at " .. fire.place .. " is out. Good work!")
		end
	end
end

local function isAdmin(player)
	return exports.integration:isPlayerTrialAdmin(player)
end

addCommandHandler("housefire", function(player, command, size)
	if not isElement(player) or getElementType(player) ~= "player" or not isAdmin(player) then
		return
	end
	size = (size or "medium"):lower()
	if not SIZES[size] then
		outputChatBox("SYNTAX: /" .. command .. " [small, medium or large]", player, 255, 194, 14)
		outputChatBox("Look at the wall of a building first. The fire starts there and climbs the building.", player, 255, 194, 14)
		return
	end
	local count = 0
	for _ in pairs(fires) do
		count = count + 1
	end
	if count >= MAX_FIRES then
		outputChatBox("There are " .. count .. " fires already. End one with /stophousefire.", player, 255, 0, 0)
		return
	end
	scans[player] = size
	triggerClientEvent(player, "fire:scan", resourceRoot, size)
end)

local function isNumber(value)
	return type(value) == "number" and value == value and math.abs(value) < 100000
end

addEvent("fire:scanned", true)
addEventHandler("fire:scanned", resourceRoot, function(spots)
	local player = client
	local size = scans[player]
	scans[player] = nil
	if not size or not isAdmin(player) then
		return
	end
	if type(spots) ~= "table" or #spots < 3 or #spots > MAX_SPOTS then
		outputChatBox("There is nothing here that can burn. Look at the wall of a building.", player, 255, 0, 0)
		return
	end
	for _, spot in ipairs(spots) do
		for index = 1, 6 do
			if type(spot) ~= "table" or not isNumber(spot[index]) then
				return
			end
		end
	end

	local place = exports.global:getElementZoneName(player)
	local id = createHouseFire(spots, getElementInterior(player), getElementDimension(player), place, false, size == "small" and 1 or 2)
	outputChatBox("Fire " .. id .. " started at " .. place .. ". /stophousefire " .. id .. " ends it.", player, 0, 255, 0)
	exports.logs:dbLog(player, 4, player, "HOUSEFIRE " .. size .. " at " .. place)

	local station = getResourceFromName("LSFD")
	if station and getResourceState(station) == "running" then
		tellFirefighters("[RADIO] This is dispatch. A building is on fire at " .. place .. "." .. (fires[id].mark and " We marked it on your map." or ""), true)
		exports.LSFD:soundAlarm("A building is on fire at " .. place .. ".", "house", place)
	end
end)

addCommandHandler("stophousefire", function(player, command, id)
	if not isElement(player) or getElementType(player) ~= "player" or not isAdmin(player) then
		return
	end
	if id == "all" then
		for _, fire in ipairs(getFires()) do
			endHouseFire(fire.id)
		end
		outputChatBox("All fires are out.", player, 0, 255, 0)
	elseif fires[tonumber(id)] then
		endHouseFire(tonumber(id))
		outputChatBox("Fire " .. id .. " is out.", player, 0, 255, 0)
	else
		outputChatBox("SYNTAX: /" .. command .. " [number of the fire, or all]", player, 255, 194, 14)
		local list = getFires()
		for _, fire in ipairs(list) do
			outputChatBox(("Fire %d: %s, %d spots burn%s"):format(fire.id, fire.place, fire.burning, fire.isTraining and " (practice)" or ""), player, 255, 255, 255)
		end
		if #list == 0 then
			outputChatBox("Nothing burns at the moment.", player, 255, 255, 255)
		end
	end
end)

-- PRACTICE FIRES

local trainingFire

function startTraining(player, number)
	local training = TRAININGS[tonumber(number)]
	if not training then
		return
	end
	if fires[trainingFire] then
		outputChatBox("A practice fire burns already. Put it out first, or end it.", player, 255, 0, 0)
		return
	end
	trainingFire = createHouseFire(training, 0, 0, "the training yard", true, 1)
	if training.separate then -- the second wreck burns too
		fires[trainingFire].spots[training.separate + 1].heat = 0.3
	end
	exports.global:sendLocalText(player, " * A practice fire starts: " .. training.name .. ". *", 255, 51, 102, 40, {}, true)
end

function endTraining()
	if trainingFire then
		endHouseFire(trainingFire)
		trainingFire = nil
	end
end

-- BURNING

local function hurt(player, fire, damage, isBurn)
	local health = getElementHealth(player)
	if fire.isTraining then
		setElementHealth(player, math.max(math.min(TRAINING_HEALTH, health), health - damage / 3))
	elseif health <= damage then
		killPed(player)
	else
		setElementHealth(player, health - damage)
		if isBurn then
			addWound(player, "burn", 3)
		end
	end
end

local function hurtPlayers(fire)
	local smokeDistance = fire.interior == 0 and SMOKE_DISTANCE_OUTSIDE or SMOKE_DISTANCE_INSIDE
	for _, player in ipairs(getElementsByType("player")) do
		if getElementInterior(player) == fire.interior and getElementDimension(player) == fire.dimension and not isPedDead(player)
			and getElementData(player, "loggedin") == 1 and not (isAdmin(player) and getElementData(player, "duty_admin") == 1) then
			local x, y, z = getElementPosition(player)
			local burn, smoke = 0, 0
			for _, spot in ipairs(fire.spots) do
				if spot.heat > 0 then
					local distance = getDistanceBetweenPoints3D(x, y, z, spot.x, spot.y, spot.z)
					if distance <= smokeDistance then
						smoke = smoke + 1
						if distance <= 1.6 + spot.heat * 0.7 then
							burn = math.max(burn, spot.heat)
						end
					end
				end
			end
			if burn > 0 then
				hurt(player, fire, burn * (hasFireSuit(player) and SUIT_DAMAGE or BURN_DAMAGE), not hasFireSuit(player))
			end
			if smoke > 0 and not getElementData(player, "gasmask") and not isPedDead(player) then
				hurt(player, fire, SMOKE_DAMAGE)
				triggerClientEvent(player, "fire:smoke", resourceRoot, math.min(1, smoke / 6))
			end
		end
	end
end

local function burn(id, fire, now)
	local isDying = now - fire.startedAt > (fire.isTraining and TRAINING_TIME or BURN_TIME)
	local caught = {}
	for _, spot in ipairs(fire.spots) do
		if spot.heat > 0 then
			if isDying then
				spot.heat = spot.heat - SHRINK
			elseif now >= spot.wetUntil then
				spot.heat = math.min(1, spot.heat + GROW)
				if spot.heat >= SPREAD_HEAT then
					for _, other in ipairs(spot.near) do
						if other.heat <= 0 and now >= other.wetUntil and math.random() < SPREAD_CHANCE then
							table.insert(caught, other)
						end
					end
				end
			end
		end
	end
	for _, spot in ipairs(caught) do
		spot.heat = NEW_HEAT
	end
end

-- Tells every game which spots look different now. Returns whether something still burns.
local function sendChanges(id, fire)
	local changes, isBurning = {}, false
	for index, spot in ipairs(fire.spots) do
		local level = getLevel(spot.heat)
		if level ~= spot.level then
			spot.level = level
			table.insert(changes, index)
			table.insert(changes, level)
		end
		isBurning = isBurning or level > 0
	end
	if #changes > 0 then
		triggerClientEvent("fire:levels", resourceRoot, id, changes)
	end
	return isBurning
end

setTimer(function()
	local now = getTime()
	local out = {}
	for id, fire in pairs(fires) do
		burn(id, fire, now)
		if sendChanges(id, fire) then
			hurtPlayers(fire)
		else
			table.insert(out, id)
		end
	end
	for _, id in ipairs(out) do
		endHouseFire(id)
	end
end, INTERVAL, 0)

-- WATER

-- What a player puts out fires with at the moment.
local function getWaterSource(player)
	if isUsingHose(player) then
		return WATER.hose, player
	end
	local truck = getPedOccupiedVehicle(player)
	if truck then
		return getElementModel(truck) == 407 and getVehicleController(truck) == player and WATER.truck or nil, truck
	end
	return getPedWeapon(player) == FireGear.EXTINGUISHER and WATER.extinguisher or nil, player
end

-- spots: { [id of a fire] = { numbers of its spots } } as a list, because the keys of a table don't survive the way here.
addEvent("fire:water", true)
addEventHandler("fire:water", resourceRoot, function(hits, vehicles)
	local now = getTickCount()
	if type(hits) ~= "table" or (lastWater[client] and now - lastWater[client] < WATER_PAUSE) then
		return
	end
	local source, element = getWaterSource(client)
	if not source then
		return
	end
	lastWater[client] = now

	local x, y, z = getElementPosition(element)
	local interior, dimension = getElementInterior(element), getElementDimension(element)
	for _, hit in ipairs(hits) do
		local fire = type(hit) == "table" and fires[hit[1]]
		if fire and fire.interior == interior and fire.dimension == dimension and type(hit[2]) == "table" then
			local isHit = {}
			for _, index in ipairs(hit[2]) do
				local spot = fire.spots[index]
				if spot and not isHit[spot] and getDistanceBetweenPoints3D(x, y, z, spot.x, spot.y, spot.z) <= source.range then
					isHit[spot] = true
					spot.heat = math.max(0, spot.heat - WATER_HEAT * source.strength)
					spot.wetUntil = getTime() + WET_TIME
				end
			end
			triggerClientEvent(client, "fire:progress", resourceRoot, countBurning(fire), #fire.spots)
		end
	end

	-- The driver of a truck reports burning vehicles to the LSFD resource itself.
	if type(vehicles) == "table" and #vehicles > 0 and element == client then
		local station = getResourceFromName("LSFD")
		if station and getResourceState(station) == "running" then
			exports.LSFD:sprayVehicles(client, vehicles, source.strength, source.range)
		end
	end
end)

addEvent("fire:request", true)
addEventHandler("fire:request", resourceRoot, function()
	for id, fire in pairs(fires) do
		triggerClientEvent(client, "fire:start", resourceRoot, id, describe(fire))
	end
end)

addEventHandler("onPlayerQuit", root, function()
	scans[source], lastWater[source] = nil, nil
end)

-- DOORS: an axe opens the property that burns, or one beside a fire outside.

function isPropertyInFire(id, entrance)
	for _, fire in pairs(fires) do
		if not fire.isTraining then
			if fire.dimension ~= 0 and fire.dimension == id then
				return true
			end
			if fire.dimension == entrance.dim and fire.interior == entrance.int then
				for _, spot in ipairs(fire.spots) do
					if getDistanceBetweenPoints3D(entrance.x, entrance.y, entrance.z, spot.x, spot.y, spot.z) <= 30 then
						return true
					end
				end
			end
		end
	end
	return false
end
