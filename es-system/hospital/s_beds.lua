--[[
	Hospital beds: who lies where, waking up in one after dying, and slowly getting better in a patient room.
]]

local WAKE_UP_HEALTH = 35
local FULL_HEALTH = 100
local INTERVAL = 2300 -- one point of health each time, so from 35 to 100 in two and a half minutes
local LIE_DISTANCE = 2.6
local WAKE_UP_ROOMS = { "room1", "room2", "room3", "room4", "room5", "room6", "icu" }

local patientIn = {} -- [number of the bed] = player
local bedOf = {} -- [player] = number of the bed
local recovering = {} -- [player] = true, they get better while they are in a patient room

function getPatient(bed)
	return patientIn[bed]
end

function getBedOf(player)
	return bedOf[player]
end

-- Everybody sees on the heart monitors who lies where.
local function showBed(bed)
	local patients = getElementData(resourceRoot, "hospital:patients") or {}
	patients[tostring(bed)] = patientIn[bed]
	setElementData(resourceRoot, "hospital:patients", patients)
end

local function freeBed(player)
	local bed = bedOf[player]
	if bed then
		bedOf[player] = nil
		patientIn[bed] = nil
		showBed(bed)
	end
	return bed
end

function layInBed(player, bed)
	local place = Hospital.BEDS[bed]
	if not place or patientIn[bed] or isPedDead(player) then
		return false
	end
	freeBed(player)
	if isElementAttached(player) then
		detachElements(player)
	end
	patientIn[bed], bedOf[player] = player, bed
	setElementPosition(player, place.x, place.y, place.z)
	setElementRotation(player, 0, 0, place.rotation)
	setElementFrozen(player, true)
	exports.global:applyAnimation(player, "CRACK", "crckidle2", -1, true, false, false)
	showBed(bed)
	return true
end

-- The player stands up at the foot of the bed.
function leaveBed(player)
	local bed = freeBed(player)
	if not bed then
		return false
	end
	stopTreatment(player)
	setElementFrozen(player, getElementData(player, "recovery") == true)
	if not isPedDead(player) then
		local place = Hospital.BEDS[bed]
		setElementPosition(player, place.x + place.footX * 1.6, place.y + place.footY * 1.6, place.z - 0.5)
		exports.global:removeAnimation(player)
	end
	return true
end

function findFreeBed(rooms)
	for _, room in ipairs(rooms) do
		for bed, place in ipairs(Hospital.BEDS) do
			if place.room == room and not patientIn[bed] then
				return bed
			end
		end
	end
end

addEvent("hospital:lieDown", true)
addEventHandler("hospital:lieDown", resourceRoot, function(bed)
	local place = Hospital.BEDS[tonumber(bed)]
	if not place or getElementData(client, "loggedin") ~= 1 or isPedDead(client) or bedOf[client]
		or not LSES.isWithin(client, place.x, place.y, place.z - 0.5, LIE_DISTANCE, Hospital.INTERIOR, Hospital.DIMENSION) then
		return
	end
	if patientIn[bed] then
		outputChatBox("Somebody lies in this bed.", client, 255, 0, 0)
		return
	end
	layInBed(client, bed)
	triggerEvent("sendAme", client, "lies down on the bed.")
	outputChatBox("Press SPACE to get up.", client, 255, 194, 14)
end)

-- SPACE ends every animation of the server, so it is also how somebody gets up.
addEvent("hospital:getUp", true)
addEventHandler("hospital:getUp", resourceRoot, function()
	if isTreatedByDoctor(client) then
		outputChatBox("Please lie still until the doctor is done.", client, 255, 194, 14)
	elseif bedOf[client] then
		leaveBed(client)
	end
end)

addEventHandler("onPlayerQuit", root, function()
	freeBed(source)
	recovering[source] = nil
end)

addEventHandler("onPlayerWasted", root, function()
	if freeBed(source) then
		setElementFrozen(source, false)
	end
	recovering[source] = nil
end)

-- Another character, or somebody of the staff brings them somewhere else.
addEventHandler("onElementDimensionChange", root, function(_, dimension)
	if bedOf[source] and dimension ~= Hospital.DIMENSION then
		freeBed(source)
		setElementFrozen(source, false)
	end
end)

addEventHandler("onResourceStop", resourceRoot, function()
	for player in pairs(bedOf) do
		setElementFrozen(player, false)
		exports.global:removeAnimation(player)
	end
end)

-- GETTING BETTER

function startRecovery(player)
	recovering[player] = true
	setElementData(player, "hospital:recovering", true)
end

local function stopRecovery(player)
	recovering[player] = nil
	setElementData(player, "hospital:recovering", false)
end

-- Exported: is this position in a patient room? For somebody who isn't in the game yet.
function isPatientPlace(x, y, z, interior, dimension)
	return interior == Hospital.INTERIOR and dimension == Hospital.DIMENSION and Hospital.isPatientRoom(Hospital.getRoomAt(x, y, z))
end

-- Who left the game in a patient room gets better again after coming back.
addEventHandler("accounts:characters:spawn", root, function()
	local player = source
	setTimer(function()
		if isElement(player) and getElementType(player) == "player" and not isPedDead(player)
			and getElementHealth(player) < FULL_HEALTH and Hospital.isPatientRoom(Hospital.getRoom(player)) then
			startRecovery(player)
		end
	end, 3000, 1)
end)

setTimer(function()
	for player in pairs(recovering) do
		local health = getElementHealth(player)
		if health >= FULL_HEALTH then
			stopRecovery(player)
			outputChatBox("You feel healthy again. You can leave the hospital.", player, 0, 255, 0)
		elseif Hospital.isPatientRoom(Hospital.getRoom(player)) then
			setElementHealth(player, math.min(FULL_HEALTH, health + 1))
		end
	end
end, INTERVAL, 0)

-- WAKING UP AFTER DEATH

-- Returns false when the hospital isn't built. Then the player wakes up in front of it, like before.
function wakeUpInHospital(player, skin)
	if not LSES.isBuilt() then
		return false
	end
	local bed = findFreeBed(WAKE_UP_ROOMS)
	local place = Hospital.BEDS[bed or 8]
	local x, y, z = place.x, place.y, place.z
	if not bed then -- the hospital is full, so they stand beside a bed
		x, y, z = x + place.footX * 1.6, y + place.footY * 1.6, z - 0.5
	end
	local injuries = describeWounds(player)
	addRecord(player, "death", "Came in without a heartbeat" .. (#injuries > 0 and ": " .. table.concat(injuries, "; ") or ""), "All Saints")
	spawnPlayer(player, x, y, z, place.rotation, skin, Hospital.INTERIOR, Hospital.DIMENSION)
	setCameraInterior(player, Hospital.INTERIOR)
	setElementFrozen(player, true)
	setElementHealth(player, WAKE_UP_HEALTH)
	startRecovery(player)

	setTimer(function()
		if not isElement(player) or isPedDead(player) or not Hospital.isInside(player) then
			return
		end
		if not bed or not layInBed(player, patientIn[bed] and findFreeBed(WAKE_UP_ROOMS) or bed) then
			setElementFrozen(player, false)
		end
		setElementHealth(player, math.max(WAKE_UP_HEALTH, math.min(getElementHealth(player), FULL_HEALTH)))
		local _, room = Hospital.getRoom(player)
		outputChatBox("You wake up in the hospital" .. (room and " (" .. room:lower() .. ")" or "") .. ". The doctors saved your life.", player, 255, 194, 14)
		outputChatBox("Stay in the room for two or three minutes until you are healthy again. SPACE gets you out of the bed.", player, 255, 194, 14)
	end, 1200, 1)
	return true
end
