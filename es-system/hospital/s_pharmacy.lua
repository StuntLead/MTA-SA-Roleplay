--[[
	The pharmacy of the hospital, and what medicine does. Weak medicine is for everybody, the strong one needs a
	prescription of a medic, that counts for one package.
]]

local COUNTER = { x = 1157.8, y = -1365.6, z = 1011, distance = 3.5 }
local MORPHINE_SECONDS = 120

local takenAt = {} -- [player] = { [medicine] = when they took it last }
local painFreeUntil = {} -- [player] = when the morphine stops

local function isAtCounter(player)
	return LSES.isWithin(player, COUNTER.x, COUNTER.y, COUNTER.z, COUNTER.distance, Hospital.INTERIOR, Hospital.DIMENSION)
		and getElementData(player, "loggedin") == 1 and not isPedDead(player)
end

local function openPharmacy(player)
	getPrescriptions(player, function(prescriptions)
		if not prescriptions then
			outputChatBox("The pharmacy is closed at the moment.", player, 255, 0, 0)
			return
		end
		local has = {}
		for name in pairs(prescriptions) do
			has[name] = true
		end
		triggerClientEvent(player, "hospital:pharmacy:open", resourceRoot, has)
	end)
end

addEvent("hospital:pharmacy:talk", true)
addEventHandler("hospital:pharmacy:talk", resourceRoot, function()
	if isAtCounter(client) then
		openPharmacy(client)
	end
end)

local function sell(player, medicine)
	if not exports.global:hasMoney(player, medicine.price) then
		outputChatBox("You need $" .. exports.global:formatMoney(medicine.price) .. " for that.", player, 255, 0, 0)
		return false
	end
	local isGiven, problem = exports.global:giveItem(player, Medicine.ITEM, Medicine.getValue(medicine, medicine.amount))
	if not isGiven then
		outputChatBox(tostring(problem or "Your inventory is full."), player, 255, 0, 0)
		return false
	end
	exports.global:takeMoney(player, medicine.price)
	exports.global:giveMoney(exports.factions:getFactionFromID(LSES.FIRE_FACTION), medicine.price)
	outputChatBox("You bought " .. medicine.name:lower() .. " for $" .. exports.global:formatMoney(medicine.price) .. ". Use it in your inventory.", player, 0, 255, 0)
	exports.logs:dbLog(player, 25, player, "PHARMACY bought " .. medicine.name .. " for $" .. medicine.price)
	return true
end

addEvent("hospital:pharmacy:buy", true)
addEventHandler("hospital:pharmacy:buy", resourceRoot, function(name)
	local medicine = Medicine.find(name)
	if not medicine or not isAtCounter(client) then
		return
	end
	if not medicine.needsPrescription then
		sell(client, medicine)
		return
	end

	local player = client
	getPrescriptions(player, function(prescriptions)
		local id = prescriptions and prescriptions[medicine.name]
		if not id then
			outputChatBox("You need a prescription for that. The medics of the hospital can write one.", player, 255, 0, 0)
			return
		end
		usePrescription(id, function(isUsed)
			if isUsed and (not isElement(player) or not sell(player, medicine)) then
				giveBackPrescription(id)
			end
			if isElement(player) then
				openPharmacy(player)
			end
		end)
	end)
end)

-- TAKING MEDICINE

local function healSlowly(player, medicine)
	local steps = medicine.health
	setTimer(function()
		if isElement(player) and not isPedDead(player) and getElementHealth(player) < medicine.max then
			setElementHealth(player, math.min(medicine.max, getElementHealth(player) + 1))
		end
	end, medicine.seconds * 1000 / steps, steps)
end

local function startMorphine(player)
	painFreeUntil[player] = getTickCount() + MORPHINE_SECONDS * 1000
	for _, control in ipairs({ "sprint", "jump", "forwards", "backwards", "left", "right", "enter_exit", "enter_passenger" }) do
		toggleControl(player, control, true)
	end
	triggerClientEvent(player, "hospital:morphine", resourceRoot, MORPHINE_SECONDS)
	setTimer(function()
		if isElement(player) and painFreeUntil[player] and getTickCount() >= painFreeUntil[player] - 500 then
			painFreeUntil[player] = nil
			triggerEvent("onPlayerStopAnimation", player) -- broken legs hurt again, see s_injuries.lua
			outputChatBox("The morphine stops working.", player, 255, 194, 14)
		end
	end, MORPHINE_SECONDS * 1000, 1)
end

--Exported
-- The item system asks this for every prescription bottle. Returns false when it is one for roleplay only.
function takeMedicine(player, slot, value)
	local medicine, amount = Medicine.read(value)
	if not medicine then
		return false
	end
	local taken = takenAt[player] or {}
	takenAt[player] = taken
	local wait = taken[medicine.name] and medicine.pause - (getTickCount() - taken[medicine.name]) / 1000 or 0
	if wait > 0 then
		outputChatBox("Wait " .. math.ceil(wait) .. " seconds before you take more of that.", player, 255, 0, 0)
		return true
	end
	taken[medicine.name] = getTickCount()

	if amount > 1 then
		exports["item-system"]:updateItemValue(player, slot, Medicine.getValue(medicine, amount - 1))
	else
		exports["item-system"]:takeItemFromSlot(player, slot)
	end
	triggerEvent("sendAme", player, medicine.wound and "puts some cream on their skin." or "takes some medicine.")
	if not getBedOf(player) then
		exports.global:applyAnimation(player, "VENDING", "VEND_Drink_P", 2500, false, true, true)
	end

	local health = getElementHealth(player)
	if medicine.seconds then
		healSlowly(player, medicine)
	elseif health < medicine.max then
		setElementHealth(player, math.min(medicine.max, health + medicine.health))
	end
	if medicine.wound then
		healWound(player, medicine.wound)
	end
	if medicine.isStrong then
		startMorphine(player)
	end
	outputChatBox("You took " .. medicine.name:lower() .. (amount > 1 and " (" .. amount - 1 .. " left)" or ". The package is empty") .. ".", player, 0, 255, 0)
	return true
end

addEventHandler("onPlayerQuit", root, function()
	takenAt[source], painFreeUntil[source] = nil, nil
end)

addEventHandler("onPlayerWasted", root, function()
	painFreeUntil[source] = nil
end)
