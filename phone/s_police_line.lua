--[[
	Phones and the command truck of the LSPD (pd-system/truck): its red phone, finding a phone, and its jammer.

	The red phone works like a public phone, with a number for one call. The jammer sets the element data "jammed" on
	players, which only the server knows. Then their phones are dead, except in a call with the red phone.
]]

local NAME = "LSPD Negotiator"
local RING_TIME = 25000
local onRedPhone = {} -- [player] = the number of the red phone for this call

local function set(player, key, value)
	exports.anticheat:changeProtectedElementDataEx(player, key, value, false)
end

function isJammed(player)
	if not getElementData(player, "jammed") then
		return false
	end
	local other = tonumber(getElementData(player, "calling"))
	for _, number in pairs(onRedPhone) do
		if number == other then
			return false -- the negotiator can always reach them
		end
	end
	return true
end

function isOnRedPhone(player)
	if onRedPhone[player] and getElementData(player, "callingwith") ~= onRedPhone[player] then
		onRedPhone[player] = nil -- the call has ended
	end
	return onRedPhone[player] ~= nil
end

-- "unknown", "off" (also when nobody in the city has it on them), or "on" and who has it
function findPhone(number)
	local power = getPhoneSettings(number, true)
	if not power then
		return "unknown"
	end
	local isFound, owner = searchForPhone(number)
	if tonumber(power) ~= 1 or not isFound or not isElement(owner) then
		return "off"
	end
	return "on", owner
end

-- Returns nothing when it rings, or what is wrong
function startRedCall(player, number)
	if isOnRedPhone(player) or not canPlayerCall(player) then
		return "You already use a phone."
	end
	local power, ringtone, _, _, _, _, _, _, volume = getPhoneSettings(number, true)
	local status, target = findPhone(number)
	if status == "unknown" then
		return "There is no phone with this number."
	elseif status ~= "on" or tonumber(power) ~= 1 then
		return "You get a dead tone. The phone is turned off."
	elseif target == player then
		return "That is your own phone."
	elseif (tonumber(getElementData(target, "phonestate")) or 0) > 0 or getElementData(target, "calling") or getElementData(target, "reconx") then
		return "The line is busy."
	end
	local _, realNumber = resolveVirtualPhoneNumber(number)
	realNumber = tonumber(realNumber) or number
	local own = math.random(51111510, 58111510)
	onRedPhone[player] = own

	if getElementData(target, "cellphoneGUIStateSynced") then
		triggerEvent("phone:applyPhone", target, "phone_out")
		triggerClientEvent(target, "phone:slidePhoneOut", target, true)
	end
	set(player, "call.col", true) -- as with a public phone: no phone window for the officer
	set(player, "payphone.number", own)
	set(player, "calling", realNumber)
	set(player, "callingwith", own)
	set(player, "called", false)
	set(player, "phonestate", 2)
	set(player, "call.loudspeaker", true)
	set(target, "calling", own)
	set(target, "callingwith", realNumber)
	set(target, "called", true)
	set(target, "phonestate", 3)

	-- It always rings, also when the phone is on silent.
	for _, nearby in ipairs(exports.global:getNearbyElements(target, "player", 10)) do
		triggerClientEvent(nearby, "startRinging", target, 1, math.max(2, tonumber(ringtone) or 2), math.max(5, tonumber(volume) or 5))
	end
	triggerClientEvent(target, "phone:startRingingOwner", target, realNumber, canPlayerAnswerCall(target), NAME, NAME, number)
	triggerEvent("sendAme", target, "'s cellphone starts to ring.")
	setTimer(function()
		if isElement(player) and onRedPhone[player] == own and isOnRedPhone(player) and getElementData(player, "phonestate") == 2 then
			outputChatBox("Nobody answers.", player, 155, 155, 255)
			endRedCall(player)
		end
	end, RING_TIME, 1)
end

function endRedCall(player)
	if isOnRedPhone(player) then
		onRedPhone[player] = nil
		triggerEvent("phone:cancelPhoneCall", player)
	end
end

addEventHandler("onPlayerQuit", root, function()
	onRedPhone[source] = nil
end)
