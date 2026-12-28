--[[
	The defibrillator: medics can bring somebody back on the spot, before they press Respawn. It doesn't always work the
	first time, and it is too late after a few minutes.
]]

local MEDICAL_BAG = 164
local AMBULANCE = 416
local AMBULANCE_DISTANCE = 25
local TIME_LIMIT = 5 * 60
local CHARGE_SECONDS = 4
local FIRST_CHANCE, MORE_CHANCE = 0.55, 0.15 -- every further try works more often
local HEALTH = 25

local diedAt = {} -- [player] = when
local tries = {} -- [player] = how often it was tried
local isCharging = {} -- [patient] = true

addEventHandler("onPlayerWasted", root, function()
	diedAt[source], tries[source] = getTickCount(), 0
end)

local function forget(player)
	diedAt[player], tries[player], isCharging[player] = nil, nil, nil
end

addEventHandler("onPlayerSpawn", root, function()
	forget(source)
end)

addEventHandler("onPlayerQuit", root, function()
	forget(source)
end)

local function hasDefibrillator(medic)
	if exports.global:hasItem(medic, MEDICAL_BAG) or Hospital.isInside(medic) then
		return true
	end
	local x, y, z = getElementPosition(medic)
	for _, vehicle in ipairs(getElementsWithinRange(x, y, z, AMBULANCE_DISTANCE, "vehicle", getElementInterior(medic), getElementDimension(medic))) do
		if getElementModel(vehicle) == AMBULANCE then
			return true
		end
	end
	return false
end

local function revive(medic, patient)
	local x, y, z = getElementPosition(patient)
	local _, _, rotation = getElementRotation(patient)
	local interior, dimension, skin = getElementInterior(patient), getElementDimension(patient), getElementModel(patient)
	triggerClientEvent(patient, "es-system:closeRespawnButton", patient)
	keepWounds(patient)
	setPedHeadless(patient, false)
	spawnPlayer(patient, x, y, z + 0.3, rotation, skin, interior, dimension)
	setCameraInterior(patient, interior)
	setCameraTarget(patient, patient)
	fadeCamera(patient, true)
	setElementHealth(patient, HEALTH)
	triggerEvent("updateLocalGuns", patient)
	setTimer(function()
		if isElement(patient) and not isPedDead(patient) then
			exports.global:applyAnimation(patient, "CRACK", "crckidle2", -1, true, false, false)
		end
	end, 300, 1)

	local name = getPlayerName(medic):gsub("_", " ")
	outputChatBox(name .. " brought you back to life. You still have to go to the hospital.", patient, 0, 255, 0)
	outputChatBox("The heart beats again! Bring the patient to the hospital.", medic, 0, 255, 0)
	addRecord(patient, "defibrillator", "Brought back to life on the spot", medic)
	exports.logs:dbLog(medic, 35, patient, "REVIVED WITH A DEFIBRILLATOR")
end

function defibrillate(medic, patient)
	if not isPedDead(patient) or isCharging[patient] then
		return
	end
	if getElementData(patient, "adminjailed") then
		return
	end
	if not hasDefibrillator(medic) then
		outputChatBox("You need a medical bag, or an ambulance close by, for the defibrillator.", medic, 255, 0, 0)
		return
	end
	if not diedAt[patient] or getTickCount() - diedAt[patient] > TIME_LIMIT * 1000 or isPedHeadless(patient) then
		outputChatBox("There is nothing you can do for this person any more.", medic, 255, 0, 0)
		return
	end

	isCharging[patient] = true
	triggerEvent("sendAme", medic, "puts the pads of a defibrillator on the chest and charges it.")
	exports.global:applyAnimation(medic, "MEDIC", "CPR", CHARGE_SECONDS * 1000, false, false, true)
	local x, y, z = getElementPosition(patient)
	for _, player in ipairs(getElementsWithinRange(x, y, z, 40, "player", getElementInterior(patient), getElementDimension(patient))) do
		triggerClientEvent(player, "hospital:defibrillator", resourceRoot, patient, CHARGE_SECONDS)
	end
	setTimer(function()
		isCharging[patient] = nil
		if not isElement(patient) or not isElement(medic) or not isPedDead(patient) or isPedDead(medic) then
			return
		end
		local px, py, pz = getElementPosition(patient)
		if not LSES.isWithin(medic, px, py, pz, 4, getElementInterior(patient), getElementDimension(patient)) then
			return
		end
		local chance = FIRST_CHANCE + MORE_CHANCE * (tries[patient] or 0)
		if math.random() < chance then
			revive(medic, patient)
		else
			tries[patient] = (tries[patient] or 0) + 1
			outputChatBox("The heart doesn't beat yet. Try it again!", medic, 255, 194, 14)
			outputChatBox("A medic is trying to save you.", patient, 255, 194, 14)
		end
	end, CHARGE_SECONDS * 1000 + 300, 1)
end
