--[[
	Seats, the piano, the bar and the free food, the lift of the tower and the microphone of the press room.
	Element data of a player: "airport:spot", the number in VipAirport.SEATS where they sit.
]]

local REACH = 3
local CHECK_INTERVAL = 1000
local MAX_DRIFT = 1.5 -- somebody has moved them, for example an admin
local SERVE_INTERVAL, DRINK_TIME, SNACK_TIME = 45000, 6000, 4000
local DRINK_THIRST, SNACK_HUNGER = 12, 14
local LIFT_TIME = 900
local MAX_SPEECH = 200

local users = {} -- [player] = { number, spot, x, y, z } with the place where they stood before
local lastServed = {}
local isRidingLift = {}

local DRINKS = { "a glass of champagne", "a cold lemonade", "a fresh orange juice", "an espresso", "a glass of water with lemon" }
local SNACKS = { "a small sandwich", "a shrimp skewer", "a piece of cheesecake", "some fruit", "a warm croissant" }

local function isTaken(number)
	for player, use in pairs(users) do
		if use.number == number and isElement(player) then
			return true
		end
	end
	return false
end

local function leave(player, isMoved)
	local use = users[player]
	if not use then
		return
	end
	users[player] = nil
	removeElementData(player, "airport:spot")
	setElementFrozen(player, false)
	if not isPedDead(player) then
		setPedAnimation(player)
		if not isMoved then
			setElementPosition(player, use.x, use.y, use.z)
		end
	end
end

---- Drinks and food: free for members

local function serve(player, isDrink)
	local tick = getTickCount()
	if lastServed[player] and tick - lastServed[player] < SERVE_INTERVAL then
		return false, "Finish what you have first."
	elseif not VipAirport.isMember(player) then
		local isPaid, reason = VipAirport.payEither(player, VipAirport.DRINK_PRICE, isDrink and "Drink" or "Food")
		if not isPaid then
			return false, reason
		end
	end
	lastServed[player] = tick
	local list = isDrink and DRINKS or SNACKS
	exports.realism:addNeeds(player, isDrink and 0 or SNACK_HUNGER, isDrink and DRINK_THIRST or 0)
	exports.global:sendLocalMeAction(player, (isDrink and "gets " or "takes ") .. list[math.random(#list)] .. ".")
	return true
end

VipAirport.on("drink", function(player)
	if users[player] or not VipAirport.isNear(player, VipAirport.BAR, 4) then
		return
	end
	local isServed, reason = serve(player, true)
	if isServed then
		setPedAnimation(player, "BAR", "dnk_stndM_loop", DRINK_TIME, true, false, true, false)
	else
		VipAirport.tell(player, reason, true)
	end
end)

VipAirport.on("snack", function(player)
	local u, v, z = VipAirport.getPlace(player)
	if users[player] or math.abs(u - VipAirport.BUFFET[1]) > 6 or math.abs(v - VipAirport.BUFFET[2]) > 2.5 or math.abs(z - VipAirport.BUFFET[3]) > 1.5 then
		return
	end
	local isServed, reason = serve(player, false)
	if isServed then
		setPedAnimation(player, "FOOD", "EAT_Burger", SNACK_TIME, false, false, true, false)
	else
		VipAirport.tell(player, reason, true)
	end
end)

---- Seats

VipAirport.on("spot", function(player, number)
	if users[player] then
		return leave(player)
	end
	local spot = type(number) == "number" and VipAirport.SEATS[number]
	if not spot or isTaken(number) or isElementFrozen(player) or not VipAirport.isNear(player, { spot.u, spot.v, spot.z }, REACH) then
		return
	end
	local x, y, z = getElementPosition(player)
	local seatX, seatY = VipAirport.toWorld(spot.u, spot.v)
	users[player] = { number = number, spot = spot, x = x, y = y, z = z }
	setElementData(player, "airport:spot", number)
	setElementFrozen(player, true)
	setElementPosition(player, seatX, seatY, spot.z, false)
	setElementRotation(player, 0, 0, (spot.rotation + VipAirport.ANGLE) % 360, "default", true)
	setPedAnimation(player, "INT_OFFICE", number == VipAirport.PIANO and "OFF_Sit_Type_Loop" or "OFF_Sit_Idle_Loop", -1, true, false, false, true)
	if number >= VipAirport.FIRST_STOOL and number <= VipAirport.LAST_STOOL and VipAirport.isMember(player) then
		serve(player, true)
	end
end)

setTimer(function()
	local isPlaying = false
	for player, use in pairs(users) do
		if not VipAirport.isActive(player) or not VipAirport.isNear(player, { use.spot.u, use.spot.v, use.spot.z }, MAX_DRIFT) then
			if isElement(player) then
				leave(player, true)
			else
				users[player] = nil
			end
		elseif use.number == VipAirport.PIANO then
			isPlaying = true
		end
	end
	if (getElementData(resourceRoot, "airport:piano") or false) ~= isPlaying then
		setElementData(resourceRoot, "airport:piano", isPlaying)
	end
end, CHECK_INTERVAL, 0)

---- The lift between the ground and the cab of the tower

VipAirport.on("lift", function(player)
	local lift = VipAirport.LIFT
	local isUp = VipAirport.isNear(player, lift.top, 3)
	if isRidingLift[player] or users[player] or not isUp and not VipAirport.isNear(player, lift.bottom, 3) then
		return
	end
	isRidingLift[player] = true
	fadeCamera(player, false, 0.5)
	VipAirport.play("door", lift.bottom[1], lift.bottom[2], lift.bottom[3], 20)
	setTimer(function()
		if not isElement(player) then
			return
		end
		isRidingLift[player] = nil
		if VipAirport.isActive(player) and not getPedOccupiedVehicle(player) then
			local target = isUp and lift.bottom or lift.top
			local x, y = VipAirport.toWorld(target[1], target[2])
			setElementPosition(player, x, y, target[3])
			setElementRotation(player, 0, 0, VipAirport.ANGLE, "default", true)
			setCameraTarget(player, player)
		end
		fadeCamera(player, true, 0.7)
	end, LIFT_TIME, 1)
end)

---- The microphone: everybody in the building hears it

addCommandHandler("podium", function(player, _, ...)
	local text = table.concat({ ... }, " "):gsub("#%x%x%x%x%x%x", "")
	if not VipAirport.isActive(player) or not VipAirport.isNear(player, VipAirport.PODIUM, 2.5) then
		return
	elseif text == "" then
		return outputChatBox("SYNTAX: /podium [what you want to say into the microphone]", player, 255, 194, 14)
	end
	text = text:sub(1, MAX_SPEECH)
	local name = VipAirport.getName(player)
	for _, listener in ipairs(getElementsByType("player")) do
		if VipAirport.isInWorld(listener) and getElementData(listener, "loggedin") == 1 then
			local u, v, z = VipAirport.getPlace(listener)
			if VipAirport.isInBox(VipAirport.TERMINAL, u, v) and z < VipAirport.GROUND + 6 then
				outputChatBox("[Microphone] " .. name .. ": " .. text, listener, 224, 184, 104)
			end
		end
	end
	exports.logs:dbLog(player, 7, player, "(PODIUM) " .. text)
end, false, false)

---- Who leaves

addEventHandler("onPlayerQuit", root, function()
	users[source], lastServed[source], isRidingLift[source] = nil, nil, nil
end)

addEventHandler("onResourceStop", resourceRoot, function()
	for player in pairs(users) do
		leave(player)
	end
end)
