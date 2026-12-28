--[[
	The gates and the alarm.

	The gates belong to gate-manager, where scripters can edit them with /gates. The prison knows its own ones by their
	note, which starts with "Prison: ". During the alarm all of them close and stay closed: the lockdown.
]]

local GATES = "Prison: "
local CELL_GATES = "Prison: Cell "
local LOCK_MESSAGE = "The prison is in lockdown. Turn the alarm off first with /prisonalarm."

local isLocked = false

function isRunning(name)
	local resource = getResourceFromName(name)
	return resource and getResourceState(resource) == "running"
end

function isAlarmOn()
	return isLocked
end

-- Who may use the gates and the alarm from here.
function canControlPrison(player)
	return getElementData(player, "loggedin") == 1 and isAtPrison(player) and (exports.factions:isPlayerInFaction(player, LSPD_FACTION)
		or exports.factions:isPlayerInFaction(player, 81) and isLawOnDuty(player)
		or exports.integration:isPlayerTrialAdmin(player)) and true or false
end

local function checkControl(player)
	if canControlPrison(player) then
		return true
	elseif getElementData(player, "loggedin") == 1 and exports.factions:isPlayerInFaction(player, LSPD_FACTION) then
		outputChatBox("You must be in the prison or in front of it.", player, 255, 0, 0)
	end
	return false
end

local function sendGates(player, isOpening)
	local states = isRunning("gate-manager") and exports["gate-manager"]:getGateStates(GATES) or {}
	local list = {}
	for note, isOpen in pairs(states) do
		table.insert(list, { note:sub(#GATES + 1), isOpen })
	end
	triggerClientEvent(player, "prison:gates", resourceRoot, list, isLocked, isOpening)
end

local function setAlarm(player, isOn)
	if isOn == isLocked then
		return
	end
	isLocked = isOn
	setElementData(resourceRoot, "prison:alarm", isOn) -- the clients play the siren and the red lights
	if isRunning("gate-manager") then
		exports["gate-manager"]:setGatesLocked(GATES, isOn and LOCK_MESSAGE or false)
	end
	local name = getPlayerName(player):gsub("_", " ")
	sendPrisonMsg(isOn and "PRISON ALARM: " .. name .. " put the Federal Prison in lockdown. All gates are closed."
		or "The lockdown of the Federal Prison is over (" .. name .. ").")
	for _, listener in ipairs(getElementsByType("player")) do
		if getElementData(listener, "loggedin") == 1 and isAtPrison(listener) then
			outputChatBox("PRISON INTERCOM o< " .. (isOn and "Lockdown! All prisoners go to their cells now."
				or "The lockdown is over."), listener, 218, 165, 32)
		end
	end
	exports.logs:dbLog(player, 35, player, "Prison alarm " .. (isOn and "on" or "off"))
end

addCommandHandler("prisonalarm", function(player)
	if checkControl(player) then
		setAlarm(player, not isLocked)
	end
end)

addCommandHandler("prisongates", function(player)
	if checkControl(player) then
		sendGates(player, true)
	end
end)

addEvent("prison:showGates", true)
addEventHandler("prison:showGates", resourceRoot, function()
	if client and checkControl(client) then
		sendGates(client, true)
	end
end)

addEvent("prison:setAlarm", true)
addEventHandler("prison:setAlarm", resourceRoot, function(isOn)
	if client and checkControl(client) then
		setAlarm(client, isOn == true)
		sendGates(client)
	end
end)

-- What: the name of one gate, "cells" or "all". Opening everything at once isn't possible.
addEvent("prison:setGates", true)
addEventHandler("prison:setGates", resourceRoot, function(what, isOpen)
	local player = client
	if not player or not checkControl(player) or type(what) ~= "string" or not isRunning("gate-manager") then
		return
	end
	isOpen = isOpen == true
	if isOpen and isLocked then
		outputChatBox(LOCK_MESSAGE, player, 255, 0, 0)
		return
	end

	local prefix = GATES .. what
	if what == "cells" then
		prefix = CELL_GATES
	elseif what == "all" and not isOpen then
		prefix = GATES
	elseif what == "all" or exports["gate-manager"]:getGateStates(GATES)[prefix] == nil then
		return
	end
	local count = exports["gate-manager"]:setGatesOpen(prefix, isOpen)
	if count == 1 then
		triggerClientEvent(player, "prison:gatesSound", resourceRoot, false)
	elseif count > 1 then
		for _, listener in ipairs(getElementsByType("player")) do
			if getElementInterior(listener) == PRISON.interior and getElementDimension(listener) == PRISON.dimension then
				triggerClientEvent(listener, "prison:gatesSound", resourceRoot, true)
			end
		end
	end
	sendGates(player)
end)

addEventHandler("onResourceStop", resourceRoot, function()
	if isLocked and isRunning("gate-manager") then
		exports["gate-manager"]:setGatesLocked(GATES, false)
	end
end)
