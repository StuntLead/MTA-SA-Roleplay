--[[
	The tuning shop: sells parts for GameCoins to the owner of a vehicle, or to a leader of the faction that owns it.
	The client only asks for things, everything is checked here.
]]

local SHOP = VehicleTuning.SHOP

local function isInShop(vehicle)
	local x, y, z = getElementPosition(vehicle)
	return getElementInterior(vehicle) == SHOP.interior and getElementDimension(vehicle) == SHOP.dimension
		and getDistanceBetweenPoints3D(x, y, z, SHOP.x, SHOP.y, SHOP.z) <= SHOP.radius + 3
end

-- Why this player can't upgrade this vehicle, or nothing if it is fine.
local function getProblem(player, vehicle)
	local id = tonumber(getElementData(vehicle, "dbid")) or 0
	if id <= 0 or not VehicleTuning.isTunable(vehicle) then
		return "This vehicle can't be upgraded."
	elseif VehicleTuning.isEdited(vehicle) then
		return "Close the handling editor first."
	end

	local faction = tonumber(getElementData(vehicle, "faction")) or -1
	if faction > 0 then
		if not exports.factions:isPlayerFactionLeader(player, faction) then
			return "Only a leader of the faction can upgrade this vehicle."
		end
	elseif getElementData(vehicle, "owner") ~= getElementData(player, "dbid") then
		return "Only the owner can upgrade this vehicle."
	end
end

local function getCustomer()
	local vehicle = getPedOccupiedVehicle(client)
	if vehicle and getVehicleController(vehicle) == client and isInShop(vehicle) and getElementData(client, "loggedin") == 1 then
		return client, vehicle
	end
end

local function showShop(player, vehicle, message)
	triggerClientEvent(player, "tuning:show", resourceRoot, {
		installed = VehicleTuning.getInstalled(vehicle),
		stockLimit = VehicleTuning.getStockLimit(vehicle),
		credits = tonumber(getElementData(player, "credits")) or 0,
	}, message)
end

-- The same box as for money, with the new balance.
local function showPayment(player, cost)
	local credits = exports.global:formatMoney(tonumber(getElementData(player, "credits")) or 0)
	exports.hud:sendTopRightNotification(player, { { "Personal finance update" }, { "" }, { ("   - GCs: %s (-%d)"):format(credits, cost) } })
end

addEvent("tuning:open", true)
addEventHandler("tuning:open", resourceRoot, function()
	local player, vehicle = getCustomer()
	if player then
		local problem = getProblem(player, vehicle)
		if problem then
			exports.hud:sendBottomNotification(player, "Vehicle Tuning", problem)
		else
			showShop(player, vehicle)
		end
	end
end)

addEvent("tuning:buy", true)
addEventHandler("tuning:buy", resourceRoot, function(key, level)
	local player, vehicle = getCustomer()
	local category = VehicleTuning.getCategory(key)
	local part = category and category.parts[level]
	if not player or not part or getProblem(player, vehicle) then
		return
	end

	if level <= (VehicleTuning.getInstalled(vehicle)[key] or 0) then
		showShop(player, vehicle, "This vehicle already has that part or a better one.")
		return
	elseif part.speed and part.speed <= VehicleTuning.getStockLimit(vehicle) then
		showShop(player, vehicle, "The engine of this vehicle is already as fast as that.")
		return
	end

	if not exports.donators:takeGC(player, part.cost) then
		local credits = tonumber(getElementData(player, "credits")) or 0
		showShop(player, vehicle, credits < part.cost and ("You need %d GCs for that, but you have %d."):format(part.cost, credits)
			or "The payment didn't work, so nothing was changed.")
		return
	end

	local id = getElementData(vehicle, "dbid")
	VehicleTuning.install(vehicle, { [key] = level })
	exports.donators:addPurchaseHistory(player, ("Vehicle tuning: %s %s (VIN %d)"):format(part.name, category.name, id), -part.cost)
	addVehicleLogs(id, ("Tuning: %s %s for %d GCs"):format(part.name, category.name, part.cost), player)
	exports.global:sendLocalMeAction(player, ("gets a new part installed: %s %s."):format(part.name, category.name))
	showPayment(player, part.cost)
	showShop(player, vehicle, ("%s installed. You paid %d GCs."):format(part.name, part.cost))
end)
