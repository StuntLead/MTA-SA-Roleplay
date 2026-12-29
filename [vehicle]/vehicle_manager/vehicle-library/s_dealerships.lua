--[[
	The dealerships in the vehicle library: gives a vehicle to a car dealer or takes it away, with its price, stock and chance.
]]

local MAX_PRICE, MAX_STOCK, MAX_RATE = 2000000000, 1000000, 100

local function isWhole(value, lowest, highest)
	return type(value) == "number" and value >= lowest and value <= highest and value == math.floor(value)
end

-- values: what the vehicle has now, or false if nothing was changed. text says what happened.
local function answer(player, id, values, text)
	if isElement(player) then
		triggerClientEvent(player, "vehlib:dealership:done", resourceRoot, id, values, text)
	end
end

-- values: { shop, price, stock, rate, isEnabled }, shop 0 for no dealer
addEvent("vehlib:dealership:set", true)
addEventHandler("vehlib:dealership:set", resourceRoot, function(id, values)
	local player, integration, dealers = client, exports.integration, exports["carshop-system"]
	if not integration:isPlayerVehicleConsultant(player) and not integration:isPlayerLeadAdmin(player) then
		return
	end
	local shops = dealers:getCarShops()
	if type(values) ~= "table" or not isWhole(id, 1, 1e9) or not isWhole(values.shop, 0, #shops) or not isWhole(values.price, values.shop > 0 and 1 or 0, MAX_PRICE)
		or not isWhole(values.stock, 0, MAX_STOCK) or not isWhole(values.rate, 0, MAX_RATE) or type(values.isEnabled) ~= "boolean" then
		return answer(player, id, false, "This can't be saved. Check the numbers.")
	end

	local connection, account = mysql:getConn("mta"), getElementData(player, "account:id")
	dbQuery(function(selection)
		local row = (dbPoll(selection, 0) or {})[1]
		if not row then
			return answer(player, id, false, "This vehicle isn't in the library any more.")
		end
		local name = ("%s %s"):format(row.vehbrand or "", row.vehmodel or "")
		local old = { shop = tonumber(row.spawnto) or 0, price = tonumber(row.vehprice) or 0, stock = tonumber(row.stock) or 0 }
		if values.shop > 0 and values.shop ~= old.shop and not dealers:canShopSell(values.shop, tonumber(row.vehmtamodel)) then
			return answer(player, id, false, shops[values.shop].nicename .. " can't sell this kind of vehicle.")
		end
		dbQuery(function(update)
			if not dbPoll(update, 0) then
				return answer(player, id, false, "The database didn't save it.")
			end
			local text = name .. " isn't sold any more."
			if values.shop > 0 then
				text = ("%s: %s, $%s, %d in stock."):format(shops[values.shop].nicename, name, exports.global:formatMoney(values.price), values.stock)
			end
			answer(player, id, values, text)
			triggerEvent("vehlib:changed", resourceRoot, id, old, values.shop)
			if isElement(player) then
				exports.logs:dbLog(player, 6, { player }, (" Changed vehicle #%d in the dealerships. %s Before: dealer %d, $%.0f, %d in stock."):format(id, text, old.shop, old.price, old.stock))
			end
		end, connection, "UPDATE `vehicles_shop` SET `spawnto` = ?, `vehprice` = ?, `stock` = ?, `spawn_rate` = ?, `enabled` = ?, `updatedby` = ?, `updatedate` = NOW() WHERE `id` = ?",
			values.shop, values.price, values.stock, values.rate, values.isEnabled and 1 or 0, account, id)
	end, connection, "SELECT `vehmtamodel`, `vehbrand`, `vehmodel`, `spawnto`, `vehprice`, `stock` FROM `vehicles_shop` WHERE `id` = ?", id)
end)
