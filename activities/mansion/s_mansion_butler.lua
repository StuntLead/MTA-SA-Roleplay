--[[
	Winston, the butler: he welcomes who comes in, says who is at the gate and who is here, and prepares the house for a
	party, for the night and for the morning. He stands in the hall.
]]

local INTERVAL = 1000
local GREET_DISTANCE = 6.5
local GREET_INTERVAL = 15 * 60000
local ANNOUNCE_INTERVAL = 60000 -- for guests who ask him to tell that they are here

local greeted = {} -- [player] = tick
local announced = {}

local person = Mansion.BUTLER
local butler = createPed(person.skin, person.x, person.y, person.z, person.rotation)
setElementFrozen(butler, true)
setElementData(butler, "name", person.name)
setElementData(butler, "talk", 0)
setElementData(butler, "park:person", true) -- nobody can hurt him

local function say(text)
	exports["chat-system"]:localIC(butler, text, 1)
end

local function getName(player)
	return exports.global:getPlayerName(player) or "Somebody"
end

-- Somebody has rung the bell
function Mansion.announce(name, where, isSomebodyThere)
	if isSomebodyThere then
		say(name .. " is " .. where .. ".")
	end
end

local function getGreeting()
	local hour = getTime()
	return hour >= 5 and hour < 12 and "Good morning" or hour >= 12 and hour < 18 and "Good afternoon" or "Good evening"
end

setTimer(function()
	if Mansion.getState().isArmed then
		return
	end
	local now = getTickCount()
	for _, player in ipairs(getElementsByType("player")) do
		if (not greeted[player] or now - greeted[player] > GREET_INTERVAL) and getElementData(player, "loggedin") == 1
			and Mansion.isNear(player, person.x, person.y, person.z, GREET_DISTANCE) and Mansion.isInHouse(getElementPosition(player)) then
			greeted[player] = now
			if Mansion.hasAccess(player) then
				say(getGreeting() .. ", " .. getName(player) .. ". Welcome home.")
			else
				say(getGreeting() .. ", " .. getName(player) .. ". Welcome. Shall I tell them that you are here?")
			end
		end
	end
end, INTERVAL, 0)

local function join(names)
	if #names < 2 then
		return names[1]
	end
	return table.concat(names, ", ", 1, #names - 1) .. " and " .. names[#names]
end

local ORDERS = {
	who = function(player)
		local inside, outside = {}, {}
		for _, other in ipairs(getElementsByType("player")) do
			if other ~= player and getElementData(other, "loggedin") == 1 and Mansion.isThere(other) then
				table.insert(Mansion.isInHouse(getElementPosition(other)) and inside or outside, getName(other))
			end
		end
		if #inside + #outside == 0 then
			say("Nobody else is here.")
			return
		end
		say((#inside > 0 and join(inside) .. (#inside > 1 and " are" or " is") .. " in the house. " or "")
			.. (#outside > 0 and join(outside) .. (#outside > 1 and " are" or " is") .. " in the garden." or ""))
	end,
	party = function()
		local isParty = not Mansion.getState().party
		Mansion.change({ party = isParty, lights = true })
		say(isParty and "Certainly. Lights and music, please!" or "Very well, the party is over.")
	end,
	night = function()
		Mansion.change({ party = false, music = false, lights = false, curtains = true, fountain = false, gateOpen = false, doorsOpen = false, film = 0, isArmed = true })
		say("The doors are shut, the curtains are closed and the alarm is on. Sleep well.")
	end,
	morning = function()
		Mansion.stopAlarm()
		Mansion.change({ lights = true, curtains = false, fountain = true, isArmed = false })
		say("The curtains are open and the alarm is off. Have a nice day.")
	end,
}

addEvent("mansion:butler", true)
addEventHandler("mansion:butler", resourceRoot, function(order)
	if not Mansion.isNear(client, person.x, person.y, person.z, 5) or isPedDead(client) then
		return
	end
	if order == "announce" then
		local now = getTickCount()
		if announced[client] and now - announced[client] < ANNOUNCE_INTERVAL then
			say("I have told them already. Please wait a moment.")
			return
		end
		announced[client] = now
		local count = 0
		for _, resident in ipairs(Mansion.getResidents()) do
			if resident ~= client then
				count = count + 1
				Mansion.tell(resident, "Winston: " .. getName(client) .. " is waiting for you in the hall.")
			end
		end
		say(count > 0 and "I have told them that you are here. Please wait a moment." or "I'm sorry, nobody is at home.")
	elseif type(order) == "string" and ORDERS[order] and Mansion.canControl(client) then
		ORDERS[order](client)
	end
end)

addEventHandler("onPlayerQuit", root, function()
	greeted[source], announced[source] = nil, nil
end)
