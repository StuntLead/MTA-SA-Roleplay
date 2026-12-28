--[[
	The microphone in front of the station. While an officer uses it, everybody on the plaza hears what they say or shout.
	chat-system tells what is said, like for the body cams.
]]

local MICROPHONE = Station.MICROPHONE
local CHECK_INTERVAL = 1000
local COLOR = { 145, 185, 255 }

local speaker, checkTimer

local function getListeners(range)
	local players = {}
	for _, player in ipairs(getElementsByType("player")) do
		if Station.isOutside(player) and getElementData(player, "loggedin") == 1 and Station.getDistance(player, MICROPHONE) <= range then
			table.insert(players, player)
		end
	end
	return players
end

local function setSpeaker(player)
	if isTimer(checkTimer) then
		killTimer(checkTimer)
	end
	speaker, checkTimer = player, nil
	setElementData(resourceRoot, "station:speaker", player or false)
	triggerClientEvent(getListeners(MICROPHONE.range), "station:microphone:sound", resourceRoot)
end

local function turnOff(message)
	local player = speaker
	setSpeaker(nil)
	if isElement(player) and message then
		outputChatBox(message, player, unpack(COLOR))
	end
end

local function canSpeak(player, distance)
	return isElement(player) and getElementData(player, "loggedin") == 1 and not isPedDead(player) and not getPedOccupiedVehicle(player)
		and Station.isOutside(player) and Station.getDistance(player, MICROPHONE) <= distance
		and exports.factions:isPlayerInFaction(player, Station.FACTION)
end

local function check()
	if not canSpeak(speaker, MICROPHONE.leash) then
		turnOff("You left the microphone. It's off.")
	end
end

addEvent("station:microphone:use", true)
addEventHandler("station:microphone:use", resourceRoot, function()
	if not Station.isBuilt() then
		return
	elseif client == speaker then
		turnOff("The microphone is off.")
	elseif speaker then
		outputChatBox("Somebody else is speaking.", client, 255, 100, 100)
	elseif canSpeak(client, MICROPHONE.reach + 0.5) then
		setSpeaker(client)
		checkTimer = setTimer(check, CHECK_INTERVAL, 0)
		outputChatBox("The microphone is on. The whole plaza hears what you say. Press E again to turn it off.", client, unpack(COLOR))
		exports.global:sendLocalMeAction(client, "turns on the microphone.")
	end
end)

addEventHandler("onPlayerQuit", root, function()
	if source == speaker then
		setSpeaker(nil)
	end
end)

addEvent("chat:said", false)
addEventHandler("chat:said", root, function(name, message, language, languageName, range)
	if not speaker or source ~= speaker then
		return
	end
	local x, y, z = getElementPosition(speaker)
	for _, player in ipairs(getListeners(MICROPHONE.range)) do
		-- who stands close to the speaker hears the voice itself
		if player ~= speaker and getDistanceBetweenPoints3D(x, y, z, getElementPosition(player)) >= range then
			local text = exports["language-system"]:applyLanguage(speaker, player, message, language) or message
			outputChatBox(" [" .. tostring(languageName) .. "] " .. tostring(name) .. " (microphone): " .. text, player, unpack(COLOR))
		end
	end
end)
