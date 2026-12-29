--[[
	The golf carts, the balls for the driving range and the practice green.
]]

local CHECK_INTERVAL = 5000
local FIRST_ID = 700000 -- the carts aren't in the database, so they have negative numbers
local BRIDGE_END = 1008 -- x: the carts stay on the island and the bridge
local WARN_TIME = 15000
local BAY_REACH = 4

local carts = {} -- [player] = { vehicle =, untilTick =, outSince = }
local balls = {} -- [player] = how many are left for the driving range
local lastCart = 0
local tell = Golf.tell

local function money(amount)
	return "$" .. exports.global:formatMoney(amount)
end

---- Golf carts

local function removeCart(player, text)
	local cart = carts[player]
	if not cart then
		return
	end
	carts[player] = nil
	if isElement(cart.vehicle) then
		for _, occupant in pairs(getVehicleOccupants(cart.vehicle)) do
			removePedFromVehicle(occupant)
			exports.anticheat:changeProtectedElementDataEx(occupant, "realinvehicle", 0, false)
		end
		destroyElement(cart.vehicle)
	end
	if text then
		tell(player, text, true)
	end
end

-- The minutes that are left, or false
function Golf.getCartMinutes(player)
	local cart = carts[player]
	return cart and math.max(1, math.ceil((cart.untilTick - getTickCount()) / 60000)) or false
end

local function findPlace()
	local places = Golf.CART_PLACES
	for index = 0, places.count - 1 do
		local x, isFree = places.x + index * places.step, true
		for _, vehicle in ipairs(getElementsByType("vehicle")) do
			local otherX, otherY, otherZ = getElementPosition(vehicle)
			if getDistanceBetweenPoints3D(x, places.y, places.z, otherX, otherY, otherZ) < 2.4 then
				isFree = false
				break
			end
		end
		if isFree then
			return x, places.y, places.z
		end
	end
end

local function createCart(x, y, z)
	local vehicle = createVehicle(Golf.CART_MODEL, x, y, z, 0, 0, Golf.CART_PLACES.rotation, "GOLF")
	if not vehicle then
		return false
	end
	lastCart = lastCart + 1
	local id = -(FIRST_ID + lastCart)
	exports.pool:allocateElement(vehicle, id)
	setVehicleOverrideLights(vehicle, 1)
	setVehicleEngineState(vehicle, true)
	setVehicleFuelTankExplodable(vehicle, false)
	setVehicleDamageProof(vehicle, true)
	setVehicleColor(vehicle, 246, 244, 238, 31, 166, 160)
	local anticheat = exports.anticheat
	anticheat:changeProtectedElementDataEx(vehicle, "dbid", id)
	anticheat:setEld(vehicle, "fuel", exports.vehicle_fuel:getMaxFuel(vehicle))
	anticheat:setEld(vehicle, "Impounded", 0, "all")
	anticheat:changeProtectedElementDataEx(vehicle, "engine", 1, false)
	anticheat:changeProtectedElementDataEx(vehicle, "enginebroke", 0, false)
	anticheat:changeProtectedElementDataEx(vehicle, "faction", -1)
	anticheat:changeProtectedElementDataEx(vehicle, "owner", -1, false)
	anticheat:changeProtectedElementDataEx(vehicle, "job", 0, false)
	anticheat:changeProtectedElementDataEx(vehicle, "handbrake", 0, true)
	anticheat:changeProtectedElementDataEx(vehicle, "brand", "Nagasaki", true)
	anticheat:changeProtectedElementDataEx(vehicle, "maximemodel", "Golf Caddy", true)
	anticheat:changeProtectedElementDataEx(vehicle, "year", "2024", true)
	return vehicle
end

addEvent("golf:cart", true)
addEventHandler("golf:cart", resourceRoot, function()
	if not Golf.canPlay(client) or not Golf.isAtDesk(client) then
		return
	elseif carts[client] then
		removeCart(client)
		tell(client, "Your golf cart is back.")
		return
	end
	local x, y, z = findPlace()
	if not x then
		tell(client, "All places for the carts are taken. Wait a moment.", true)
	elseif not exports.global:takeMoney(client, Golf.CART_PRICE) then
		tell(client, "A golf cart costs " .. money(Golf.CART_PRICE) .. " in cash.", true)
	else
		local vehicle = createCart(x, y, z)
		if not vehicle then
			exports.global:giveMoney(client, Golf.CART_PRICE)
			tell(client, "There is no cart at the moment. You have your money back.", true)
			return
		end
		Golf.earn(Golf.CART_PRICE)
		carts[client] = { vehicle = vehicle, untilTick = getTickCount() + Golf.CART_MINUTES * 60000, outSince = false }
		tell(client, "Your golf cart stands in front of the club house. You have it for " .. Golf.CART_MINUTES .. " minutes.")
	end
end)

setTimer(function()
	local now = getTickCount()
	for player, cart in pairs(carts) do
		if not isElement(player) or not isElement(cart.vehicle) then
			removeCart(player)
		elseif now > cart.untilTick then
			removeCart(player, "The time of your golf cart is over.")
		else
			local x, y = getElementPosition(cart.vehicle)
			if x < BRIDGE_END and Golf.isOnIsland(x, y, 60) then
				cart.outSince = false
			elseif not cart.outSince then
				cart.outSince = now
				tell(player, "The golf carts stay on the island. Drive back, or the club takes it.", true)
			elseif now - cart.outSince > WARN_TIME then
				removeCart(player, "The club has taken its golf cart back.")
			end
		end
	end
end, CHECK_INTERVAL, 0)

---- The driving range and the practice green

local function sendBalls(player)
	triggerClientEvent(player, "golf:balls", resourceRoot, balls[player] or 0)
end

addEvent("golf:bucket", true)
addEventHandler("golf:bucket", resourceRoot, function()
	local machine = Golf.MACHINE
	local x, y, z = getElementPosition(client)
	if not Golf.canPlay(client) or getDistanceBetweenPoints3D(x, y, z, machine.x, machine.y, machine.z) > 4 then
		return
	elseif not exports.global:takeMoney(client, Golf.BUCKET_PRICE) then
		tell(client, Golf.BUCKET_BALLS .. " balls cost " .. money(Golf.BUCKET_PRICE) .. " in cash.", true)
		return
	end
	Golf.earn(Golf.BUCKET_PRICE)
	balls[client] = (balls[client] or 0) + Golf.BUCKET_BALLS
	sendBalls(client)
	exports.global:sendLocalMeAction(client, "takes a bucket of golf balls.")
end)

-- place: { bay = number } on the driving range or { x =, y =, cup = number } on the practice green
addEvent("golf:practice", true)
addEventHandler("golf:practice", resourceRoot, function(sent, place)
	local shot = Golf.readShot(sent)
	if not shot or type(place) ~= "table" or not Golf.canPlay(client) then
		return
	end
	local x, y = getElementPosition(client)
	local calm = { angle = 0, speed = 0 }
	local bay = Golf.BAYS[tonumber(place.bay) or 0]
	if bay then
		if Golf.getDistance(x, y, bay[1], bay[2]) > BAY_REACH or (balls[client] or 0) < 1 then
			return
		end
		balls[client] = balls[client] - 1
		sendBalls(client)
		Golf.showToAll("golf:shot", client, { x = bay[1], y = bay[2], z = bay[3], surface = "tee", shot = shot, wind = calm })
	elseif Golf.isNumber(place.x, 800, 950) and Golf.isNumber(place.y, -2400, -2200) and Golf.PRACTICE_CUPS[tonumber(place.cup) or 0]
		and Golf.getDistance(x, y, place.x, place.y) <= BAY_REACH and Golf.CLUBS[shot.club].isPutter then
		Golf.showToAll("golf:shot", client, { x = place.x, y = place.y, surface = "green", shot = shot, wind = calm, practiceCup = tonumber(place.cup) })
	end
end)

---- How the players stand

local POSES = { stance = true, putt = true }

-- pose: "stance", "putt" or false to stand up again. The swing comes with the shot
addEvent("golf:pose", true)
addEventHandler("golf:pose", resourceRoot, function(pose, club)
	if pose and not (POSES[pose] and Golf.canPlay(client) and Golf.CLUBS[tonumber(club) or 0]) then
		return
	end
	local x, y = getElementPosition(client)
	if not pose or Golf.isOnIsland(x, y, 5) then
		Golf.showToAll("golf:pose", client, pose or false, tonumber(club))
	end
end)

addEventHandler("onPlayerQuit", root, function()
	removeCart(source)
	balls[source] = nil
end)

addEventHandler("onResourceStop", resourceRoot, function()
	for player in pairs(carts) do
		removeCart(player)
	end
end)
