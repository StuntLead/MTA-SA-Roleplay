--[[
	The jet showroom: buying an aircraft. It becomes a normal vehicle of the buyer, like those from the car dealers, and
	stands on the stand for new aircraft, or in the hangar that the buyer has rented.
]]

local TIMEOUT = 10000
local STAND_REACH = 17
local THANKS = { "Congratulations! May you always have blue skies.", "An excellent choice. It is ready for you outside.", "It's all yours. Fly safely!" }

local isBusy = false

local function query(text, ...)
	local rows, code, reason = dbPoll(dbQuery(exports.mysql:getConn("mta"), text, ...), TIMEOUT)
	if not rows then
		outputDebugString(("[VIP Airport] The database said: %s (%s)"):format(tostring(reason), tostring(code)), 1)
	end
	return rows
end

-- The lowest vehicle ID that nobody has. getSmallestID returns the SQL that finds it.
local function getFreeVehicleID()
	local rows = query("SELECT " .. exports.mysql:getSmallestID("vehicles") .. " AS `id`")
	return rows and (rows[1] and tonumber(rows[1].id) or 1)
end

-- The entry of the vehicle library for this model, if there is one: it has the name, the tax and the handling
local function getLibraryID(model)
	local rows = query("SELECT `id` FROM `vehicles_shop` WHERE `vehmtamodel` = ? AND `enabled` = 1 ORDER BY `id` LIMIT 1", model)
	return rows and rows[1] and tonumber(rows[1].id) or 0
end

local function getRegistration()
	return ("N%d%s%s"):format(math.random(100, 999), string.char(math.random(65, 90)), string.char(math.random(65, 90)))
end

-- Returns u, v and the name of the place, or nothing if everything is taken
local function findPlace(player)
	local number = VipAirport.getRentedHangar(player)
	if number and VipAirport.isHangarEmpty(number) then
		return VipAirport.HANGARS[number].u, VipAirport.HANGARS[number].v, "in your hangar " .. number
	end
	local stand = VipAirport.DELIVERY
	for _, vehicle in ipairs(VipAirport.getVehiclesAt(stand.u, stand.v, STAND_REACH)) do
		local u, v = VipAirport.getPlace(vehicle)
		if math.abs(u - stand.u) < VipAirport.STAND_SIZE and math.abs(v - stand.v) < VipAirport.STAND_SIZE then
			return nil
		end
	end
	return stand.u, stand.v, "on the stand for new aircraft, on the left behind the terminal"
end

local function createAircraft(player, aircraft, color1, color2, u, v)
	local id = getFreeVehicleID()
	local x, y = VipAirport.toWorld(u, v)
	local z, rotation = VipAirport.GROUND + aircraft.height + 0.15, VipAirport.ANGLE
	local first, second = toJSON(VipAirport.COLORS[color1]), toJSON(VipAirport.COLORS[color2])
	local variant1, variant2 = exports.vehicle:getRandomVariant(aircraft.model)
	local isDone = id and query("INSERT INTO `vehicles` SET `id` = ?, `model` = ?, `x` = ?, `y` = ?, `z` = ?, `rotx` = 0, `roty` = 0, `rotz` = ?, `currx` = ?, `curry` = ?, `currz` = ?, "
		.. "`currrx` = 0, `currry` = 0, `currrz` = ?, `interior` = 0, `currinterior` = 0, `dimension` = 0, `currdimension` = 0, `color1` = ?, `color2` = ?, `color3` = ?, `color4` = ?, "
		.. "`faction` = -1, `owner` = ?, `plate` = ?, `locked` = 1, `handbrake` = 1, `fuel` = ?, `variant1` = ?, `variant2` = ?, "
		.. "`description1` = '', `description2` = '', `description3` = '', `description4` = '', `description5` = '', `creationDate` = NOW(), `createdBy` = -1, `vehicle_shop_id` = ?",
		id, aircraft.model, x, y, z, rotation, x, y, z, rotation, first, second, first, second, VipAirport.getCharacter(player), getRegistration(),
		exports.vehicle_fuel:getMaxFuel(aircraft.model) or 100, variant1, variant2, getLibraryID(aircraft.model))
	if not isDone then
		return
	end
	exports["item-system"]:deleteAll(3, id)
	exports.global:giveItem(player, 3, id)
	exports.vehicle:reloadVehicle(id)
	exports.vehicle_manager:addVehicleLogs(id, "bought at the " .. VipAirport.NAME, player)
	return id
end

-- price: what the customer has seen. Returns true and where it stands, or false and why not
local function sell(player, number, color1, color2, method, price)
	local aircraft = type(number) == "number" and number <= #VipAirport.AIRCRAFT and VipAirport.AIRCRAFT[number]
	local u, v, z = VipAirport.getPlace(player)
	if not aircraft or not VipAirport.COLORS[color1] or not VipAirport.COLORS[color2] or not VipAirport.isInBox(VipAirport.SHOWROOM, u, v) or z > VipAirport.GROUND + 9 then
		return false
	elseif VipAirport.getPriceFor(aircraft, VipAirport.isMember(player)) ~= price then
		return false, "The price has just changed. Look at it again."
	elseif not exports.global:canPlayerBuyVehicle(player) then
		return false, "You can't own more vehicles. /stats shows how many you may have."
	elseif not exports.global:hasSpaceForItem(player, 3, 1) then
		return false, "Your pockets are full, there is no space for the key."
	end
	local placeU, placeV, name = findPlace(player)
	if not placeU then
		return false, "Another aircraft still stands on the stand for new aircraft. Please wait until it's free."
	end
	local isPaid, reason = VipAirport.pay(player, price, method, aircraft.name)
	if not isPaid then
		return false, reason
	end
	local id = createAircraft(player, aircraft, color1, color2, placeU, placeV)
	if not id then
		VipAirport.payBack(player, price, method)
		return false, "Something went wrong with the papers. You have your money back."
	end
	VipAirport.log(player, ("BOUGHT %s (VEHICLE %d) FOR $%d BY %s"):format(aircraft.name, id, price, method))
	return true, name, aircraft
end

VipAirport.on("buy", function(player, ...)
	if isBusy then
		return
	end
	isBusy = true
	local isFine, isSold, text, aircraft = pcall(sell, player, ...)
	isBusy = false
	if not isFine then
		outputDebugString("[VIP Airport] " .. tostring(isSold), 1)
		isSold, text = false, "Something went wrong. Please tell an admin."
	end
	if isSold then
		VipAirport.addVisitor(player)
		VipAirport.say("seller", THANKS[math.random(#THANKS)])
		VipAirport.tell(player, "The " .. aircraft.name .. " is yours, and you have the key. It stands " .. text .. ".")
		VipAirport.tell(player, "K unlocks it, J starts the engine and G is the handbrake. Use /park where it should always stand.")
		if not VipAirport.isMember(player) then
			VipAirport.tell(player, "The security lets you in for one hour, even without a membership.")
		end
		if #exports.mdc:getPlayerPilotLicenses(player) == 0 then
			VipAirport.tell(player, "You have no pilot license yet. If you fly yourself, the tower has to report it to the LSPD.", true)
		end
	elseif text then
		VipAirport.tell(player, text, true)
	end
	triggerClientEvent(player, "airport:bought", resourceRoot, isSold)
end)
