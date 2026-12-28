--[[
* ***********************************************************************************************************************
* Copyright (c) 2015 OwlGaming Community - All Rights Reserved
* All rights reserved. This program and the accompanying materials are private property belongs to OwlGaming Community
* Unauthorized copying of this file, via any medium is strictly prohibited
* Proprietary and confidential
* ***********************************************************************************************************************
]]

function isActiveBusiness(int)
	local status = int and getElementData(int, 'status')
	local int_type = status and status.type or nil
	return int_type == 1 and (status.faction>0 or status.owner>0) , status
end

local MALL_AREA = { 1058, -1563, 14, 1187, -1419, 27 } -- all stores of the Verona Mall are in this box

function isInMallArea(x, y, z)
	return x > MALL_AREA[1] and y > MALL_AREA[2] and z > MALL_AREA[3] and x < MALL_AREA[4] and y < MALL_AREA[5] and z < MALL_AREA[6]
end

-- Returns the property a shop, or a player, is in: an interior, or a store of the Verona Mall. Those are outside, so they
-- are recognised by their place. A store of the mall nobody owns is only returned with isFreeStoreFine.
function getShopProperty(element, isFreeStoreFine)
	local dimension = getElementDimension(element)
	if dimension == 0 then
		local mall = isInMallArea(getElementPosition(element)) and getResourceFromName("mods")
		return mall and getResourceState(mall) == "running" and exports.mods:getMallStore(element, isFreeStoreFine) or nil
	elseif triggerClientEvent then -- the server
		return exports.pool:getElement("interior", dimension) or nil
	end
	for _, interior in ipairs(getElementsByType("interior")) do
		if getElementData(interior, "dbid") == dimension then
			return interior
		end
	end
end

-- The value of the keys (items 4 and 5) that fit the property a shop is in
function getShopKey(shop)
	local property = getShopProperty(shop)
	return property and getElementData(property, "key") or getElementDimension(shop)
end