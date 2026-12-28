--[[
	The guard at the entrance of the parking lot (guard1, from s_police_garage.lua). After /setupstation the guard stands
	beside the new guard post and can be talked to: visitors hear where to go, officers how full the impound is.
	gatekeepers-system calls it.
]]

local GUARD = Station.GUARD
local TALK_DISTANCE = 6
local IMPOUND_FACTION = Station.FACTION

local OFFICER_LINES = {
	"Evening, officer. The gate is yours.",
	"All quiet out here, officer.",
	"Watch the speed bumps, officer. We don't have any, but watch out.",
}
local VISITOR_LINES = {
	"Hold it. The parking lot is for police cars only. The main entrance is around the corner, up the stairs.",
	"This is as far as you go. If you want to talk to somebody, use the main entrance at the stairs.",
}

function placeGuard()
	if not isElement(guard1) then
		return
	end
	setElementPosition(guard1, GUARD.x, GUARD.y, GUARD.z)
	setElementRotation(guard1, 0, 0, GUARD.rotation, "default", true)
	setElementData(guard1, "name", GUARD.name)
	setElementData(guard1, "talk", 1)
end

local function say(player, text)
	exports.global:sendLocalText(player, " [English] " .. GUARD.name .. " says: " .. text, 255, 255, 255, 10)
end

local function getOwnImpounded(player)
	local character = getElementData(player, "dbid")
	for _, vehicle in ipairs(getElementsByType("vehicle")) do
		if character and getElementData(vehicle, "owner") == character and (tonumber(getElementData(vehicle, "Impounded")) or 0) ~= 0
			and tonumber(getElementData(vehicle, "impounder")) == IMPOUND_FACTION then
			return vehicle
		end
	end
end

local function getImpoundSentence()
	local lanes = exports["tow-system"]:getImpoundLanes(IMPOUND_FACTION) or {}
	local free = 0
	for _, lane in ipairs(lanes) do
		if tonumber(lane.veh) == 0 then
			free = free + 1
		end
	end
	if #lanes == 0 then
		return ""
	elseif free == 0 then
		return " The impound is full, so somebody has to pick up a car first."
	end
	return " " .. free .. " of " .. #lanes .. " places in the impound are free."
end

addEvent("station:guard:talk", true)
addEventHandler("station:guard:talk", root, function()
	if not client or not Station.isBuilt() or source ~= guard1 or getElementData(client, "loggedin") ~= 1
		or not Station.isOutside(client) or Station.getDistance(client, GUARD) > TALK_DISTANCE then
		return
	end
	if exports.factions:isPlayerInFaction(client, Station.FACTION) then
		say(client, OFFICER_LINES[math.random(#OFFICER_LINES)] .. getImpoundSentence())
		return
	end
	local vehicle = getOwnImpounded(client)
	if vehicle then
		say(client, "Your " .. exports.global:getVehicleName(vehicle) .. " is in our yard. Sergeant K. Johnson gives it back, at the window of the impound office across the driveway.")
	else
		say(client, VISITOR_LINES[math.random(#VISITOR_LINES)])
	end
end)
