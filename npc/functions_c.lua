--[[
 * ***********************************************************************************************************************
 * Copyright (c) 2015 OwlGaming Community - All Rights Reserved
 * All rights reserved. This program and the accompanying materials are private property belongs to OwlGaming Community
 * Unauthorized copying of this file, via any medium is strictly prohibited
 * Proprietary and confidential
 * ***********************************************************************************************************************
 ]]

-- shop: the NPC. The player may stand in the door of a store of the Verona Mall, so its place counts.
function isBizOwner(player, shop)
	local interior = getShopProperty(isElement(shop) and shop or player)
	local isOwner = false
	local interiorName = false
	local interiorBizNote = nil
	local interiorSupplies = 0
	local govOwned = true
	local int_element = nil
	if interior then
		interiorName = getElementData(interior, "name") or ""
		interiorBizNote = getElementData(interior, "business:note") or ""
		local status = getElementData(interior, "status")
		interiorSupplies = status.supplies
		local int_faction = status.faction or 0
		govOwned = status.type == 2
		int_element = interior
		if status.owner == getElementData(player, "dbid") then
			if status.type ~= 2 then
				isOwner = true
			end
		elseif int_faction > 0 and exports.factions:isPlayerInFaction(player, int_faction) and exports.factions:hasMemberPermissionTo(player, int_faction, "manage_interiors") then
			isOwner = true
		end
	end

	return isOwner, interiorName, interiorBizNote, interiorSupplies, govOwned, int_element
end

-- Saves the note of a business. The stores of the Verona Mall keep theirs in the resource of the mall.
function saveBizNote(property, note)
	if property and getElementType(property) == "mallstore" then
		triggerServerEvent("mall:note", getResourceRootElement(getResourceFromName("mods")), getElementData(property, "dbid"), note)
	else
		triggerServerEvent("businessSystem:setBizNote", localPlayer, localPlayer, "setbiznote", note)
	end
end

function receiveServerSettings(settings)
	warningDebtAmount = settings.warningDebtAmount
	limitDebtAmount = settings.limitDebtAmount
	wageRate = settings.wageRate
end
addEvent('npc:receiveServerSettings', true)
addEventHandler('npc:receiveServerSettings', resourceRoot, receiveServerSettings)

function onClientStart()
	triggerServerEvent('npc:requestSettings', localPlayer)
end
addEventHandler('onClientResourceStart', resourceRoot, onClientStart)
