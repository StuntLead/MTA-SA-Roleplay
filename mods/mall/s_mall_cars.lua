--[[
	Premium Cars: which cars it sells, buying them, and /mallcars for the leaders of the mall.

	The cars are entries of the vehicle library that are sold at shop 7. Their name, price and stock are there too, so
	/vehlib always shows the same. `mall_cars` only has what the mall needs on top of that.
]]

local SHARE, COMMISSION = 0.2, 0.05 -- of the price: for the mall, and for the staff out of that share
local OFFER_TIME = 5 * 60000
local TRANSFER = 2 -- kind of bank transaction
local METHODS = { cash = true, bank = true, gc = true }
local TYPES = { Automobile = true, Bike = true, Quad = true, ["Monster Truck"] = true }
-- Vehicles of the police, the fire department and the ambulance
local NOT_FOR_SALE = {
	[407] = true, [416] = true, [427] = true, [432] = true, [433] = true, [470] = true, [490] = true, [523] = true, [528] = true, [544] = true,
	[596] = true, [597] = true, [598] = true, [599] = true, [601] = true,
}
local THANKS = { "Congratulations! Your car is waiting downstairs.", "An excellent choice. Drive safely!", "It's all yours. Take the lift down to the garage." }

local say, log, formatMoney = Mall.say, Mall.log, Mall.formatMoney
local cars = {} -- by ID in the vehicle library
local offers = {} -- by customer: { seller, car, ends }, what the staff has shown them
local seller -- the NPC

---- The cars

-- Every place that the leaders haven't filled gets a car that has none, the most expensive first.
local function publish()
	local list, isTaken = {}, {}
	for _, car in pairs(cars) do
		table.insert(list, car)
		isTaken[car.place] = true
	end
	table.sort(list, function(a, b)
		if a.price == b.price then
			return a.id < b.id
		end
		return a.price > b.price
	end)
	local shown, place = {}, 1
	for index, car in ipairs(list) do
		while isTaken[place] do
			place = place + 1
		end
		local carPlace = car.place
		if carPlace == 0 and Mall.SHOWROOM.places[place] then
			carPlace, place = place, place + 1
		end
		shown[index] = {
			id = car.id, model = car.model, name = car.name, price = car.price, tax = car.tax, year = car.year, stock = car.stock, hasParts = car.hasParts, place = carPlace,
		}
	end
	Mall.setData(resourceRoot, "mall:cars", shown)
end

local function load(handler)
	dbQuery(function(result)
		local rows = dbPoll(result, 0)
		if not rows then
			return outputDebugString("[Verona Mall] The cars couldn't be loaded from the database.", 1)
		end
		cars = {}
		local isTaken = {}
		for _, row in ipairs(rows) do
			local id, place = tonumber(row.id), tonumber(row.place) or 0
			if isTaken[place] then
				place = 0
			end
			isTaken[place] = place > 0 or nil
			cars[id] = {
				id = id, model = tonumber(row.vehmtamodel), name = ("%s %s"):format(row.vehbrand or "", row.vehmodel or ""), year = tonumber(row.vehyear) or 0,
				price = tonumber(row.vehprice) or 0, tax = tonumber(row.vehtax) or 0, stock = math.max(0, tonumber(row.stock) or 0), place = place,
				hasParts = tonumber(row.no_parts) ~= 1, sold = tonumber(row.sold) or 0, turnover = tonumber(row.turnover) or 0,
			}
		end
		publish()
		if handler then
			handler()
		end
	end, Mall.getConnection(), "SELECT s.`id`, s.`vehmtamodel`, s.`vehbrand`, s.`vehmodel`, s.`vehyear`, s.`vehprice`, s.`vehtax`, s.`stock`, m.`place`, m.`no_parts`, m.`sold`, m.`turnover` "
		.. "FROM `vehicles_shop` s LEFT JOIN `mall_cars` m ON m.`id` = s.`id` WHERE s.`spawnto` = ? AND s.`enabled` = 1", Mall.CAR_SHOP)
end

addEventHandler("onResourceStart", resourceRoot, function()
	local name, skin, x, y, z, rotation = unpack(Mall.SHOWROOM.seller)
	seller = createPed(skin, x, y, z, rotation)
	setElementFrozen(seller, true)
	setElementData(seller, "name", name)
	setElementData(seller, "talk", 0)
	setElementData(seller, "mall:seller", Mall.CAR_STORE)
	if Mall.getConnection() then
		dbExec(Mall.getConnection(), "CREATE TABLE IF NOT EXISTS `mall_cars` (`id` INT NOT NULL PRIMARY KEY, `place` TINYINT NOT NULL DEFAULT 0, `no_parts` TINYINT(1) NOT NULL DEFAULT 0, "
			.. "`old_shop` INT NOT NULL DEFAULT 0, `old_price` BIGINT NOT NULL DEFAULT 0, `old_stock` INT NOT NULL DEFAULT 0, `sold` INT NOT NULL DEFAULT 0, `turnover` BIGINT NOT NULL DEFAULT 0)")
		load()
	end
end)

-- Remembers where a car was sold before, for when it leaves the mall again
local function rememberDealer(id, shop, price, stock)
	dbExec(Mall.getConnection(), "INSERT INTO `mall_cars` SET `id` = ?, `old_shop` = ?, `old_price` = ?, `old_stock` = ? ON DUPLICATE KEY UPDATE `place` = 0, `old_shop` = ?, `old_price` = ?, `old_stock` = ?",
		id, shop, price, stock, shop, price, stock)
end

-- Somebody has changed a vehicle in /vehlib. With the dealerships there also: { shop, price, stock } from before, and the new shop.
addEvent("vehlib:changed", false)
addEventHandler("vehlib:changed", root, function(id, old, shop)
	if old and shop == Mall.CAR_SHOP and old.shop ~= shop then
		rememberDealer(id, old.shop, old.price, old.stock)
	end
	load()
end)

function Mall.sayAsSeller(text)
	exports["chat-system"]:localIC(seller, text, 1)
end

---- Events

local function getCharacter(player)
	return getElementData(player, "loggedin") == 1 and tonumber(getElementData(player, "dbid")) or 0
end

function Mall.addCarEvent(name, handler)
	addEvent(name, true)
	addEventHandler(name, resourceRoot, function(...)
		if client and getCharacter(client) > 0 then
			handler(client, ...)
		end
	end)
end

local function isInShowroom(player)
	local x, y, z = getElementPosition(player)
	return getElementDimension(player) == 0 and getElementInterior(player) == 0 and Mall.getStoreAt(x, y, z, 2) == Mall.CAR_STORE
end

-- Returns the car, or nothing and why a customer can't have it now
function Mall.getCarFor(player, id)
	local status = getElementData(Mall.getElement(Mall.CAR_STORE), "status")
	if not isInShowroom(player) then
		return nil, "You aren't in the showroom."
	elseif status and status.locked then
		return nil, "Premium Cars is closed."
	elseif not cars[id] then
		return nil, "This car isn't for sale any more."
	end
	return cars[id]
end

---- The design

-- Only the game knows which parts fit, so they are tried on a car that nobody can see.
local function doPartsFit(model, parts)
	local vehicle = createVehicle(model, 0, 0, -50)
	if not vehicle then
		return false
	end
	setElementDimension(vehicle, 65535)
	local isFine = true
	for slot, part in pairs(parts) do
		addVehicleUpgrade(vehicle, part)
		isFine = isFine and getVehicleUpgradeOnSlot(vehicle, slot) == part
	end
	destroyElement(vehicle)
	return isFine
end

-- What a client sends can be anything. Returns the design with only what is allowed, or nothing and what is wrong.
function Mall.readDesign(car, sent)
	if type(sent) ~= "table" or type(sent.parts) ~= "table" or type(sent.tuning) ~= "table" then
		return
	elseif not Mall.CAR_COLORS[sent.color1] or not Mall.CAR_COLORS[sent.color2] or not Mall.LIGHT_COLORS[sent.lights] then
		return
	end
	local design = { color1 = sent.color1, color2 = sent.color2, lights = sent.lights, hasTint = sent.hasTint == true, plate = false, parts = {}, tuning = {} }
	for slot, part in pairs(sent.parts) do
		if type(slot) ~= "number" or type(part) ~= "number" or not Mall.getPartPrice(slot) or slot ~= Mall.WHEEL_SLOT and not car.hasParts then
			return nil, "These parts aren't for sale for this car."
		end
		design.parts[slot] = part
	end
	if next(design.parts) and not doPartsFit(car.model, design.parts) then
		return nil, "One of the parts doesn't fit on this car."
	end
	if exports.vehicle_manager:canVehicleBeTuned(car.model) then
		for _, category in ipairs(Mall.getTuning()) do
			local level = sent.tuning[category.key]
			if category.parts[level] then
				design.tuning[category.key] = level
			end
		end
	end
	if sent.plate then
		if not Mall.isPlate(sent.plate) then
			return nil, "A number plate has 2 to 8 letters and digits."
		end
		design.plate = sent.plate
	end
	return design
end

---- Buying

local function query(text, ...)
	local rows, code, reason = dbPoll(dbQuery(Mall.getConnection(), text, ...), 10000)
	if not rows then
		outputDebugString(("[Premium Cars] The database said: %s (%s)"):format(tostring(reason), tostring(code)), 1)
	end
	return rows
end

-- The lowest vehicle ID that nobody has. getSmallestID returns the SQL that finds it.
local function getFreeVehicleID()
	local rows = query("SELECT " .. exports.mysql:getSmallestID("vehicles") .. " AS `id`")
	return rows and (rows[1] and tonumber(rows[1].id) or 1)
end

local function isPlateTaken(plate)
	local rows = query("SELECT `id` FROM `vehicles` WHERE `plate` = ? LIMIT 1", plate)
	return not rows or #rows > 0
end

local function getRandomPlate()
	return ("%s%s%d %d"):format(string.char(math.random(65, 90)), string.char(math.random(65, 90)), math.random(0, 9), math.random(1000, 9999))
end

local function giveCreditsBack(player, cost, title)
	if exports.donators:giveAccountGC(getElementData(player, "account:id"), cost, title .. " (back)") then
		setElementData(player, "credits", (tonumber(getElementData(player, "credits")) or 0) + cost)
	end
end

-- Takes the GCs and the money. Returns true, or false and why not. Then nothing was taken.
local function pay(player, price, credits, method, title)
	local cost = credits + (method == "gc" and Mall.getPriceInGC(price) or 0)
	if method == "cash" and not exports.global:hasMoney(player, price) then
		return false, "You don't have " .. formatMoney(price) .. " in cash."
	elseif method == "bank" and not exports.bank:canPayPurchase(player, "car", price) then
		return false, "You don't have " .. formatMoney(price) .. " in the bank."
	end
	if cost > 0 then
		local isPaid, reason = Mall.takeCredits(player, cost, title)
		if not isPaid then
			return false, reason
		end
	end
	if method ~= "gc" then
		local isPaid, reason
		if method == "bank" then -- a loan pays a part of it, see bank/server/s_loans.lua
			isPaid, reason = exports.bank:payPurchase(player, "car", price), "You don't have " .. formatMoney(price) .. " in the bank."
		else
			isPaid, reason = Mall.takePayment(player, price, method, title)
		end
		if not isPaid then
			if cost > 0 then
				giveCreditsBack(player, cost, title)
			end
			return false, reason
		end
	end
	return true, cost
end

local function payBack(player, price, cost, method, title)
	if cost > 0 then
		giveCreditsBack(player, cost, title)
	end
	if method == "bank" then
		exports.bank:cancelPurchase(player)
	elseif method == "cash" then
		exports.global:giveMoney(player, price)
	end
end

-- Puts the car into the database. Returns its ID, or nothing.
local function createCar(player, car, design, place)
	local id = getFreeVehicleID()
	local x, y, z = Mall.getGaragePosition(Mall.GARAGE.places[place][1], Mall.GARAGE.places[place][2], 0.8)
	local rotation, interior, dimension = Mall.GARAGE.placeRotation, Mall.GARAGE.interior, Mall.getGarageDimension(player)
	local color1, color2 = toJSON(Mall.CAR_COLORS[design.color1]), toJSON(Mall.CAR_COLORS[design.color2])
	local variant1, variant2 = exports.vehicle:getRandomVariant(car.model)
	local parts = {}
	for slot = 0, 16 do
		parts[slot + 1] = design.parts[slot] or 0
	end
	local isDone = id and query("INSERT INTO `vehicles` SET `id` = ?, `model` = ?, `x` = ?, `y` = ?, `z` = ?, `rotx` = 0, `roty` = 0, `rotz` = ?, `currx` = ?, `curry` = ?, `currz` = ?, "
		.. "`currrx` = 0, `currry` = 0, `currrz` = ?, `interior` = ?, `currinterior` = ?, `dimension` = ?, `currdimension` = ?, `color1` = ?, `color2` = ?, `color3` = ?, `color4` = ?, "
		.. "`faction` = -1, `owner` = ?, `plate` = ?, `locked` = 1, `handbrake` = 1, `upgrades` = ?, `headlights` = ?, `tintedwindows` = ?, `variant1` = ?, `variant2` = ?, "
		.. "`description1` = '', `description2` = '', `description3` = '', `description4` = '', `description5` = '', `creationDate` = NOW(), `createdBy` = -1, `vehicle_shop_id` = ?",
		id, car.model, x, y, z, rotation, x, y, z, rotation, interior, interior, dimension, dimension, color1, color2, color1, color2,
		getCharacter(player), design.plate or getRandomPlate(), toJSON(parts), toJSON(Mall.LIGHT_COLORS[design.lights]), design.hasTint and 1 or 0, variant1, variant2, car.id)
	if not isDone then
		return
	end
	exports.vehicle_manager:setVehicleTuning(id, design.tuning) -- before it's loaded, so the parts are on it from the start
	exports["item-system"]:deleteAll(3, id)
	exports.global:giveItem(player, 3, id)
	Mall.reserveGaragePlace(player, place)
	exports.vehicle:reloadVehicle(id)
	exports.vehicle_manager:addVehicleLogs(id, "bought at Premium Cars", player)
	return id
end

-- price, credits: what the customer has seen. Returns true, or false and why not.
local function sell(player, id, sent, method, price, credits)
	local car, problem = Mall.getCarFor(player, id)
	if not car then
		return false, problem
	elseif not METHODS[method] then
		return false
	elseif car.stock < 1 then
		return false, "This car is sold out."
	elseif not exports.global:canPlayerBuyVehicle(player) then
		return false, "You can't own more vehicles. /stats shows how many you may have."
	end
	local place = Mall.findGaragePlace(player)
	if not place then
		return false, "Your places in the VIP garage are taken. Park one of your new cars somewhere else first, with /park."
	end
	local design
	design, problem = Mall.readDesign(car, sent)
	if not design then
		return false, problem or "This design isn't possible."
	elseif design.plate and not exports.vehicle:hasVehiclePlates(car.model) then
		return false, "This vehicle has no number plate."
	elseif design.plate and isPlateTaken(design.plate) then
		return false, "The number plate " .. design.plate .. " is taken."
	end
	local realPrice, realCredits = Mall.getDesignPrice(car, design)
	if realPrice ~= price or realCredits ~= credits then
		return false, "The price has just changed. Look at it again."
	end
	local isPaid, cost = pay(player, price, credits, method, car.name)
	if not isPaid then
		return false, cost
	end
	local vehicleID = createCar(player, car, design, place)
	if not vehicleID then
		payBack(player, price, cost, method, car.name)
		return false, "Something went wrong with the papers. You have your money back."
	end

	car.stock, car.sold, car.turnover = car.stock - 1, car.sold + 1, car.turnover + price
	dbExec(Mall.getConnection(), "UPDATE `vehicles_shop` SET `stock` = `stock` - 1 WHERE `id` = ? AND `stock` > 0", id)
	dbExec(Mall.getConnection(), "INSERT INTO `mall_cars` SET `id` = ?, `sold` = 1, `turnover` = ? ON DUPLICATE KEY UPDATE `sold` = `sold` + 1, `turnover` = `turnover` + ?", id, price, price)
	publish()

	local offer = offers[player]
	offers[player] = nil
	local isOffer = offer and offer.car == id and getTickCount() < offer.ends and isElement(offer.seller) and Mall.isStaffOnDuty(offer.seller)
	Mall.payMall(price, car.name, isOffer and offer.seller or nil, SHARE, COMMISSION)
	if method == "bank" then
		exports.bank:addBankTransactionLog(getElementData(player, "dbid"), nil, price, TRANSFER, "Premium Cars", car.name)
		exports.bank:finishPurchase(player, vehicleID, car.name)
	end
	log(player, ("BOUGHT CAR %d (%s) FOR %d BY %s AND %d GC"):format(vehicleID, car.name, price, method, cost))
	return true, car.name
end

Mall.addCarEvent("mall:car:buy", function(player, id, design, method, price, credits)
	local isSold, message = sell(player, id, design, method, price, credits)
	if isSold then
		Mall.sayAsSeller(THANKS[math.random(#THANKS)])
		say(player, true, "The " .. message .. " is yours! It waits in your place of the VIP garage, and you have the key.")
		say(player, true, "K opens it, J starts the engine and G is the handbrake. Drive to the door to get out on the street, then /park it where it should stand.")
		Mall.enterGarage(player)
	end
	triggerClientEvent(player, "mall:car:result", resourceRoot, isSold, message)
end)

-- The staff shows a car to a customer, with the design as it is now. If they buy it soon, the staff gets the commission.
Mall.addCarEvent("mall:car:offer", function(player, id, sent, name)
	local car, problem = Mall.getCarFor(player, id)
	local design
	if car then
		design, problem = Mall.readDesign(car, sent)
	end
	if not design then
		return say(player, false, problem or "This design isn't possible.")
	elseif not Mall.isStaffOnDuty(player) then
		return say(player, false, "Only the staff of the mall can do this, on duty.")
	end
	local customer = Mall.findCustomer(player, name)
	if customer then
		offers[customer] = { seller = player, car = id, ends = getTickCount() + OFFER_TIME }
		triggerClientEvent(customer, "mall:car:offered", resourceRoot, exports.global:getPlayerName(player), id, design)
		say(player, true, "You showed the " .. car.name .. " to " .. exports.global:getPlayerName(customer) .. ". If they buy it in the next 5 minutes, you get your commission.")
	end
end)

addEventHandler("onPlayerQuit", root, function()
	offers[source] = nil
end)

---- /mallcars, for the leaders

local function sendManagement(player)
	local list = {}
	for _, car in pairs(cars) do
		table.insert(list, car)
	end
	table.sort(list, function(a, b) return a.name:lower() < b.name:lower() end)
	triggerClientEvent(player, "mall:car:management", resourceRoot, list)
end

local function addManagerEvent(name, handler)
	Mall.addCarEvent(name, function(player, ...)
		if not Mall.isManager(player) then
			return say(player, false, "Only the leaders of the mall can do this.")
		end
		handler(player, ...)
	end)
end

local function isNumber(value, lowest, highest)
	return type(value) == "number" and value == math.floor(value) and value >= lowest and value <= highest
end

local function checkPriceAndStock(player, price, stock)
	if not isNumber(price, Mall.MIN_CAR_PRICE, Mall.MAX_CAR_PRICE) then
		return say(player, false, ("The price must be a number from %s to %s."):format(formatMoney(Mall.MIN_CAR_PRICE), formatMoney(Mall.MAX_CAR_PRICE)))
	elseif not isNumber(stock, 0, Mall.MAX_CAR_STOCK) then
		return say(player, false, "The stock must be a number from 0 to " .. Mall.MAX_CAR_STOCK .. ".")
	end
	return true
end

addManagerEvent("mall:car:manage", sendManagement)

-- The vehicles of the library that could be sold here
addManagerEvent("mall:car:library", function(player)
	local modloader = getResourceFromName("modloader")
	local modded = modloader and getResourceState(modloader) == "running" and exports.modloader:getModdedVehicles() or {}
	dbQuery(function(result)
		local list = {}
		for _, row in ipairs(dbPoll(result, 0) or {}) do
			local model = tonumber(row.vehmtamodel) or 0
			if not NOT_FOR_SALE[model] and TYPES[getVehicleType(model) or ""] then
				table.insert(list, {
					id = tonumber(row.id), name = ("%s %s"):format(row.vehbrand or "", row.vehmodel or ""), price = tonumber(row.vehprice) or 0,
					shop = tonumber(row.spawnto) or 0, isModded = modded[model] == true, gameName = getVehicleNameFromModel(model),
				})
			end
		end
		if isElement(player) then
			triggerClientEvent(player, "mall:car:library", resourceRoot, list)
		end
	end, Mall.getConnection(), "SELECT `id`, `vehmtamodel`, `vehbrand`, `vehmodel`, `vehprice`, `spawnto` FROM `vehicles_shop` WHERE `enabled` = 1 AND `spawnto` <> ?", Mall.CAR_SHOP)
end)

addManagerEvent("mall:car:add", function(player, id, price, stock)
	if type(id) ~= "number" or not checkPriceAndStock(player, price, stock) then
		return
	end
	local rows = query("SELECT `vehmtamodel`, `vehprice`, `spawnto`, `stock` FROM `vehicles_shop` WHERE `id` = ? AND `enabled` = 1", id)
	local row = rows and rows[1]
	local model = row and tonumber(row.vehmtamodel) or 0
	if not row or cars[id] or NOT_FOR_SALE[model] or not TYPES[getVehicleType(model) or ""] then
		return say(player, false, "This vehicle can't be sold here.")
	end
	rememberDealer(id, tonumber(row.spawnto) or 0, tonumber(row.vehprice) or 0, tonumber(row.stock) or 0)
	dbExec(Mall.getConnection(), "UPDATE `vehicles_shop` SET `spawnto` = ?, `vehprice` = ?, `stock` = ? WHERE `id` = ?", Mall.CAR_SHOP, price, stock, id)
	log(player, ("ADDED CAR %d FOR %d, STOCK %d"):format(id, price, stock))
	load(function()
		sendManagement(player)
		say(player, true, (cars[id] and cars[id].name or "The car") .. " is now sold at Premium Cars.")
	end)
end)

addManagerEvent("mall:car:change", function(player, id, price, stock, place, hasParts)
	local car = cars[id]
	if not car or not checkPriceAndStock(player, price, stock) or not isNumber(place, 0, #Mall.SHOWROOM.places) then
		return
	end
	for _, other in pairs(cars) do
		if place > 0 and other ~= car and other.place == place then
			other.place = 0
			dbExec(Mall.getConnection(), "UPDATE `mall_cars` SET `place` = 0 WHERE `id` = ?", other.id)
		end
	end
	car.price, car.stock, car.place, car.hasParts = price, stock, place, hasParts == true
	local noParts = car.hasParts and 0 or 1
	dbExec(Mall.getConnection(), "UPDATE `vehicles_shop` SET `vehprice` = ?, `stock` = ? WHERE `id` = ?", price, stock, id)
	dbExec(Mall.getConnection(), "INSERT INTO `mall_cars` SET `id` = ?, `place` = ?, `no_parts` = ? ON DUPLICATE KEY UPDATE `place` = ?, `no_parts` = ?", id, place, noParts, place, noParts)
	publish()
	sendManagement(player)
	say(player, true, ("Saved: %s, %s, %d in stock."):format(car.name, formatMoney(price), stock))
	log(player, ("CHANGED CAR %d: %d, STOCK %d, PLACE %d, PARTS %s"):format(id, price, stock, place, tostring(car.hasParts)))
end)

-- It goes back to the dealer that sold it before.
addManagerEvent("mall:car:remove", function(player, id)
	local car = cars[id]
	if not car then
		return
	end
	local rows = query("SELECT `old_shop`, `old_price`, `old_stock` FROM `mall_cars` WHERE `id` = ?", id)
	local old = rows and rows[1]
	local shop, oldPrice = old and tonumber(old.old_shop) or 0, old and tonumber(old.old_price) or 0
	dbExec(Mall.getConnection(), "UPDATE `vehicles_shop` SET `spawnto` = ?, `vehprice` = ?, `stock` = ? WHERE `id` = ?",
		shop == Mall.CAR_SHOP and 0 or shop, oldPrice > 0 and oldPrice or car.price, old and tonumber(old.old_stock) or 0, id)
	dbExec(Mall.getConnection(), "UPDATE `mall_cars` SET `place` = 0 WHERE `id` = ?", id)
	log(player, "REMOVED CAR " .. id)
	load(function()
		sendManagement(player)
		say(player, true, "Premium Cars doesn't sell the " .. car.name .. " any more.")
	end)
end)
