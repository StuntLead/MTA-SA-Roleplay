local badges = getBadges()
local masks = getMasks()

-- Player Commands to use Items
function breathTest(thePlayer, commandName, targetPlayer)
	if hasItem(thePlayer, 53) then
		if not (targetPlayer) then
			outputChatBox("SYNTAX: /" .. commandName .. " [Player Partial Nick / ID]", thePlayer, 255, 194, 14)
		else
			local targetPlayer, targetPlayerName = exports.global:findPlayerByPartialNick(thePlayer, targetPlayer)

			if targetPlayer then
				local logged = getElementData(targetPlayer, "loggedin")
				local username = getPlayerName(thePlayer)

				if (logged==0) then
					outputChatBox("Player is not logged in.", thePlayer, 255, 0, 0)
				else
					local x, y, z = getElementPosition(targetPlayer)
					if getDistanceBetweenPoints3D(x, y, z, getElementPosition(thePlayer)) > 4 or getElementDimension(thePlayer) ~= getElementDimension(targetPlayer) then
						outputChatBox("You are too far away.", thePlayer, 255, 0, 0)
					else
						local alcohollevel = getElementData(targetPlayer, "alcohollevel")

						if not (alcohollevel) then alcohollevel = 0 end

						outputChatBox(targetPlayerName .. "'s Alcohol Levels: " .. alcohollevel .. ".", thePlayer, 255, 194, 15)
					end
				end
			end
		end
	end
end
addCommandHandler("breathtest", breathTest, false, false)

--[[
	/issuebadge [player]: gives a member the badge of the faction. The text is made here:
	[LSPD] Chief of Police | #3274 | dev
	Who already has a badge in their own name gets the new one instead, with the same number. That's for promotions.
]]
local SERIAL_TRIES = 30

-- the badge item of a faction, the badge, and the short name of the faction
local function getFactionBadge(factionID)
	for itemID, badge in pairs(badges) do
		if badge[3][factionID] then
			return itemID, badge, badge.tag or exports.factions:getFactionName(factionID) or badge[1]
		end
	end
	return nil
end

-- The faction somebody is on duty for. Without a duty: the one where they may give badges to this player.
local function getIssuingFaction(player, target)
	local factions = exports.factions
	local onDuty = tonumber(factions:getCurrentFactionDuty(player))
	if onDuty and onDuty > 0 and getFactionBadge(onDuty) and factions:hasMemberPermissionTo(player, onDuty, "set_member_duty") then
		return onDuty
	end
	for factionID in pairs(getElementData(player, "faction") or {}) do
		factionID = tonumber(factionID)
		if factionID and getFactionBadge(factionID) and factions:hasMemberPermissionTo(player, factionID, "set_member_duty")
			and factions:isPlayerInFaction(target, factionID) then
			return factionID
		end
	end
	return nil
end

local function isSerialFree(serial)
	for _, name in ipairs({ "items", "worlditems" }) do
		local row = exports.mysql:query_fetch_assoc("SELECT COUNT(*) AS `count` FROM `" .. name .. "` WHERE `itemValue` LIKE '%| #" .. serial .. " |%'")
		if row and (tonumber(row.count) or 0) > 0 then
			return false
		end
	end
	return true
end

local function createSerial()
	local serial
	for _ = 1, SERIAL_TRIES do
		serial = ("%04d"):format(math.random(0, 9999))
		if isSerialFree(serial) then
			break
		end
	end
	return serial
end

-- Takes the badge of this faction that is in their own name. Returns its number.
local function takeOwnBadge(player, itemID, tag, lastName)
	local items, serial = getItems(player) or {}, nil
	for slot = #items, 1, -1 do
		local item = items[slot]
		if tonumber(item[1]) == itemID then
			local text = tostring(item[2])
			local number, owner = text:match("| #(%d%d%d%d) | (.+)$")
			if number and owner == lastName and text:sub(1, #tag + 2) == "[" .. tag .. "]" and takeItemFromSlot(player, slot) then
				serial = number
			end
		end
	end
	return serial
end

function givePlayerBadge(player, commandName, target)
	if getElementData(player, "loggedin") ~= 1 then
		return
	elseif not target then
		return outputChatBox("SYNTAX: /" .. commandName .. " [Player Partial Nick / ID]", player, 255, 194, 14)
	end
	local member, name = exports.global:findPlayerByPartialNick(player, target)
	if not member then
		return
	elseif getElementData(member, "loggedin") ~= 1 then
		return outputChatBox("Player is not logged in.", player, 255, 0, 0)
	end

	local factionID = getIssuingFaction(player, member)
	if not factionID then
		return outputChatBox("You can't give this player a badge. You need a faction that has badges, and the right to manage the duty of its members.", player, 255, 0, 0)
	end
	local isMember, rankID = exports.factions:isPlayerInFaction(member, factionID)
	name = name:gsub("_", " ")
	if not isMember then
		return outputChatBox(name .. " isn't a member of your faction.", player, 255, 0, 0)
	end
	local x, y, z = getElementPosition(player)
	if getDistanceBetweenPoints3D(x, y, z, getElementPosition(member)) > 4 or getElementDimension(player) ~= getElementDimension(member)
		or getElementInterior(player) ~= getElementInterior(member) then
		return outputChatBox("You are too far away to issue this player a badge.", player, 255, 0, 0)
	end
	local rank = exports.factions:getFactionRankData(rankID, "name")
	if not rank then
		return outputChatBox(name .. " has no rank in your faction.", player, 255, 0, 0)
	end

	local itemID, badge, tag = getFactionBadge(factionID)
	local lastName = name:match("(%S+)%s*$") or name
	local serial = takeOwnBadge(member, itemID, tag, lastName)
	if serial and getElementData(member, badge[1]) then -- the old one was on
		exports.anticheat:changeProtectedElementDataEx(member, badge[1], false, true)
		exports.global:updateNametagColor(member)
	end
	local text = ("[%s] %s | #%s | %s"):format(tag, rank, serial or createSerial(), lastName)
	if not exports.global:giveItem(member, itemID, text) then
		return outputChatBox(name .. " has no space for a badge.", player, 255, 0, 0)
	end
	exports.global:sendLocalMeAction(player, "issues " .. name .. " " .. badge[2] .. ", reading " .. text .. ".")
end
addCommandHandler("issuebadge", givePlayerBadge, false, false)

function writeNote(thePlayer, commandName, ...)
	local tick = getTickCount()
	if not (...) then
		outputChatBox("SYNTAX: /" .. commandName .. " [Text]", thePlayer, 255, 194, 14)
	elseif not hasSpaceForItem( thePlayer, 72, table.concat({...}, " ") ) then
		outputChatBox("You can't carry more notes around.", thePlayer, 255, 0, 0)
	elseif getElementData(thePlayer, 'note-timeout') and math.abs(getElementData(thePlayer, 'note-timeout') - tick) < 5000 then
		outputChatBox("You can only write a note every 5 seconds.", thePlayer, 255, 0, 0)
	else
		giveItem( thePlayer, 72, table.concat({...}, " ") )
		exports.global:sendLocalMeAction(thePlayer, "writes a note on a piece of paper.")
		setElementData(thePlayer, 'note-timeout', tick, false)
	end
end
addCommandHandler("writenote", writeNote, false, false)

function changeLock(thePlayer)
	if exports.integration:isPlayerTrialAdmin(thePlayer) then
		local theVehicle = getPedOccupiedVehicle(thePlayer)
		if theVehicle then
			local dbid = getElementData( theVehicle, "dbid" )
			if dbid > 0 then
				exports.vehicle_manager:addVehicleLogs(dbid, 'changelock', thePlayer)

				deleteAll( 3, dbid )
				giveItem( thePlayer, 3, dbid )
				outputChatBox( "Locks for this vehicle have been changed.", thePlayer, 0, 255,0  )
			else
				outputChatBox( "This is only a temporary vehicle.", thePlayer, 255, 0, 0 )
			end
		else
			local dbid, entrance, exit, interiortype = exports.interior_system:findPropertyHere( thePlayer )
			if dbid > 0 then
				if interiortype == 2 then
					outputChatBox( "This is a government property.", thePlayer, 255, 0, 0 )
				else
					local itemid = interiortype == 1 and 5 or 4
					exports['interior-manager']:addInteriorLogs(dbid, 'changelock', thePlayer)

					deleteAll( 4, dbid )
					deleteAll( 5, dbid )
					giveItem( thePlayer, itemid, dbid )
					outputChatBox( "Locks for this house have been changed.", thePlayer, 0, 255,0  )
				end
			else
				outputChatBox( "You need to be in an interior or a vehicle to change locks.", thePlayer, 255, 0, 0 )
			end
		end
	end
end
addCommandHandler("changelock", changeLock, false, false)

--TEXTURE SYSTEM:
function saveTextureURL(slot, url)
	--outputDebugString("source="..tostring(source).." slot="..tostring(slot).." url="..tostring(url))
	updateItemValue(source, slot, url)
	outputChatBox("Texture URL set.", source, 0, 255, 0)
end
addEvent("item-system:saveTextureURL", true)
addEventHandler("item-system:saveTextureURL", getRootElement(), saveTextureURL)

function saveTextureReplacement(slot, url, texture)
	--outputDebugString("source="..tostring(source).." slot="..tostring(slot).." url="..tostring(url).." texture="..tostring(texture))
	if(texture) then
		updateItemValue(source, slot, tostring(url)..";"..tostring(texture))
	else
		updateItemValue(source, slot, tostring(url))
	end
	outputChatBox("Replacement texture saved.", source, 0, 255, 0)
end
addEvent("item-system:saveTextureReplacement", true)
addEventHandler("item-system:saveTextureReplacement", getRootElement(), saveTextureReplacement)

detailedDebug = false
addCommandHandler("detaileditemdebug",
	function(player)
		if exports.global:isPlayerScripter(player) then
			detailedDebug = not detailedDebug
			outputChatBox("detaileditemdebug [server-side] set to "..tostring(detailedDebug), player)
		end
	end)