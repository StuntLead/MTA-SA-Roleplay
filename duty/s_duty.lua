-- These make the inventory bigger, so they have to come first.
local BAGS = { [48] = true, [126] = true, [163] = true, [164] = true }

-- The items a character got with /duty: [character ID] = { [number of the item] = true }. Off duty exactly these are taken
-- back, even if their value changed (a radio on another channel, a used first aid kit).
local givenItems = {}

local function getItemNumbers(player)
	local numbers = {}
	for _, item in ipairs(exports["item-system"]:getItems(player) or {}) do
		numbers[tonumber(item[3]) or 0] = true
	end
	return numbers
end

local function sortRequest(items)
	local sorted = {}
	for _, isBag in ipairs({ true, false }) do
		for _, item in ipairs(items) do
			if (BAGS[tonumber(item[2])] or false) == isBag then
				table.insert(sorted, item)
			end
		end
	end
	return sorted
end

addEvent("duty:request", true)
function dutyRequest(grantID, itemTable, skinID, factionID)
	local thePlayer = client

	-- Fetch the factionPackage
	local foundPackage = getGrant(thePlayer, grantID, factionID)

	if foundPackage and canPlayerUseDutyPackage(thePlayer, foundPackage[1], factionID) then
		-- We've got an auth for the package

		-- Now we check the contents
		local packageItems = {}
		for itemIndexID, itemTableContent in ipairs(itemTable) do
			local found = false

			for aItemIndexID, aItemTableContent in pairs(foundPackage[5]) do
				if aItemTableContent[1] == itemTableContent[1] then
					packageItems[itemIndexID] = aItemTableContent -- the values of the server, not those of the client
					found = true
					break
				end
			end

			if not found then
				outputChatBox("Error.", thePlayer)
				return false
			end
		end

		local before, missing = getItemNumbers(thePlayer), {}
		for itemIndexID, itemTableContent in ipairs(sortRequest(packageItems)) do
			if itemTableContent[2] > 0 then -- its a real item
				if not exports.global:giveItem(thePlayer, itemTableContent[2], itemTableContent[3]) then
					table.insert(missing, exports["item-system"]:getItemName(itemTableContent[2]))
				end
			else -- Its a weapon :O!
				if itemTableContent[2] == -100 then
					setPedArmor(thePlayer, itemTableContent[3])
				else
					local gtaWeaponID = tonumber(itemTableContent[2]) - tonumber(itemTableContent[2]) - tonumber(itemTableContent[2])
					local weaponSerial = exports.global:createWeaponSerial(2, getElementData(thePlayer, "dbid"))
					if not exports.global:giveItem(thePlayer, 115, gtaWeaponID ..":".. weaponSerial ..":" .. getWeaponNameFromID ( gtaWeaponID ) .. " (D):"..(tonumber(itemTableContent[3])+1)  ) then
						table.insert(missing, getWeaponNameFromID(gtaWeaponID))
					end
				end
			end
		end

		local given = {}
		for number in pairs(getItemNumbers(thePlayer)) do
			if not before[number] then
				given[number] = true
			end
		end
		givenItems[getElementData(thePlayer, "dbid")] = given
		if #missing > 0 then
			outputChatBox("You can't carry everything, this is missing: " .. table.concat(missing, ", ") .. ".", thePlayer, 255, 194, 14)
		end

		savedSkin = 0
		savedClothing = 0
		if skinID and type(skinID) == 'string' then
			local skinData = split(skinID, ':')
			savedSkin = tonumber(skinData[1])
			setElementModel(thePlayer, savedSkin)
			if #skinData > 1 then
				savedClothing = tonumber(skinData[2])
				setElementData(thePlayer, 'clothing:id', savedClothing)
			else
				setElementData(thePlayer, 'clothing:id', nil)
			end
		end

		triggerClientEvent(thePlayer, "onPlayerDuty", thePlayer, true)
		triggerEvent("onPlayerDuty", thePlayer, true)
		exports.anticheat:changeProtectedElementDataEx(thePlayer, "duty", grantID, true)
		exports.mysql:query_free( "UPDATE characters SET skin = '" .. exports.mysql:escape_string(savedSkin) .. "', clothingid = '" .. exports.mysql:escape_string(savedClothing) .. "', duty = '" .. exports.mysql:escape_string(getElementData( thePlayer, "duty" ) or 0 ) .. "' WHERE id = '" .. exports.mysql:escape_string(getElementData( thePlayer, "dbid" )).."'" )


	end
	return false
end
addEventHandler("duty:request", getRootElement(), dutyRequest)

addEvent("duty:offduty", true)
function dutyOffduty()

	local thePlayer = client or source
	local grantID = getElementData(thePlayer, "duty") or 0
	if tonumber(grantID) > 0 then
		local savedSkin, savedClothing = nil, nil

		setPedArmor(thePlayer, 0)
		local correction = 0
		local items = exports['item-system']:getItems( thePlayer ) -- [] [1] = itemID [2] = itemValue
		for itemSlot, itemCheck in ipairs(items) do
			if (itemCheck[1] == 115) then -- Weapon
				local itemCheckExplode = exports.global:explode(":", itemCheck[2])
				local serialNumberCheck = exports.global:retrieveWeaponDetails(itemCheckExplode[2])
				if (tonumber(serialNumberCheck[2]) == 2) then -- /duty spawned
					exports['item-system']:takeItemFromSlot(thePlayer, itemSlot - correction, false)
					correction = correction + 1
				end
			elseif (itemCheck[1] == 116) then
				local checkString = string.sub(itemCheck[2], -4)
				if checkString == " (D)" then -- duty given weapon
					exports['item-system']:takeItemFromSlot(thePlayer, itemSlot - correction, false)
					correction = correction + 1
				end
			elseif itemCheck[1] == 16 then
				-- use the first skin as skin to wear
				if not savedSkin then
					local skinData = split(tostring(itemCheck[2]), ':')
					savedSkin = tonumber(skinData[1])
					savedClothing = tonumber(skinData[2])
				end
			end
		end

		-- take back exactly what /duty gave
		local given = givenItems[getElementData(thePlayer, "dbid")]
		givenItems[getElementData(thePlayer, "dbid")] = nil
		if given then
			local left, taken = exports['item-system']:getItems(thePlayer) or {}, {}
			for itemSlot = #left, 1, -1 do
				if given[tonumber(left[itemSlot][3])] and exports['item-system']:takeItemFromSlot(thePlayer, itemSlot, false) then
					table.insert(taken, left[itemSlot])
				end
			end
			for _, item in ipairs(taken) do -- a badge or a gas mask they still wear comes off
				exports['item-system']:doItemGiveawayChecks(thePlayer, item[1], item[2])
			end
		end

		-- remove duty items. After a restart nobody knows which ones they were, so these need the right value
		local foundPackage = not given and getGrant(thePlayer, grantID, exports.factions:getCurrentFactionDuty(thePlayer))
		if foundPackage then
			for itemIndexID, itemTableContent in pairs(foundPackage[5]) do
				if itemTableContent[2] > 0 then -- its a real item
					if exports.global:takeItem(thePlayer, itemTableContent[2], itemTableContent[3]) then
						exports['item-system']:doItemGiveawayChecks(thePlayer, itemTableContent[2], itemTableContent[3]) -- they may still wear it
					end
				end
			end
		end

		-- reset the skin to the first found in the inventory
		if savedSkin then
			setElementModel(thePlayer, savedSkin)
			setElementData(thePlayer, 'clothing:id', savedClothing)

			exports.mysql:query_free( "UPDATE characters SET skin = '" .. exports.mysql:escape_string(savedSkin) .. "', clothingid = '" .. exports.mysql:escape_string(savedClothing or 0) .. "', duty = '0' WHERE id = '" .. exports.mysql:escape_string(getElementData( thePlayer, "dbid" )).."'" )
		else
			-- no actual clothes in inventory
			exports['item-system']:doItemGiveawayChecks(thePlayer, 16)

			exports.mysql:query_free( "UPDATE characters SET duty = '0' WHERE id = '" .. exports.mysql:escape_string(getElementData( thePlayer, "dbid" )).."'" )
		end

		exports.anticheat:changeProtectedElementDataEx(thePlayer, "duty", 0, true)

		triggerClientEvent(thePlayer, "onPlayerDuty", thePlayer, false)
		triggerEvent("onPlayerDuty", thePlayer, false)
	end
end
addEventHandler("duty:offduty", getRootElement(), dutyOffduty)
