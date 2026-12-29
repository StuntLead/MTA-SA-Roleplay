--[[
* ***********************************************************************************************************************
* Copyright (c) 2015 OwlGaming Community - All Rights Reserved
* All rights reserved. This program and the accompanying materials are private property belongs to OwlGaming Community
* Unauthorized copying of this file, via any medium is strictly prohibited
* Proprietary and confidential
* ***********************************************************************************************************************
]]

mysql = exports.mysql

function getRealDoorType(doortype)
	if doortype == 1 or doortype == 2 then
		return doortype
	end
	return nil
end

function refreshCarShop()
	executeCommandHandler("refreshcarshops", client, "true")
end
addEvent("vehlib:refreshcarshops", true)
addEventHandler("vehlib:refreshcarshops", getRootElement(), refreshCarShop)

-- The number of a car dealer in g_shops.lua, by the name that its NPC has.
local function getShopNumber(ped)
	local name = getElementData(ped, "carshop")
	for number, shop in ipairs(exports["carshop-system"]:getCarShops()) do
		if shop.name == name then
			return number
		end
	end
end

function canOpenLibrary(player)
	local integration = exports.integration
	return integration:isPlayerVCTMember(player) or integration:isPlayerSupporter(player) or integration:isPlayerTrialAdmin(player)
		or integration:isPlayerScripter(player) or integration:isPlayerVehicleConsultant(player)
end

function getModdedVehicles()
	local modloader = getResourceFromName("modloader")
	return modloader and getResourceState(modloader) == "running" and exports.modloader:getModdedVehicles() or {}
end

-- Shows all vehicles, or with the NPC of a car dealer what is in stock there. savedID: the vehicle that was just changed.
function sendLibraryToClient(receiver, ped, savedID)
	if client and client ~= receiver then return end

	local query, shop = "SELECT `id`, `spawnto`, `vehmtamodel`, `vehbrand`, `vehmodel`, `vehyear`, `vehprice`, `vehtax`, `createdby`, `createdate`, `updatedby`, `updatedate`, `notes`, `enabled`, `stock`, `spawn_rate`, `doortype`"
	if isElement(ped) then
		shop = getShopNumber(ped)
		if not shop then return end
		query = query .. " FROM `vehicles_shop` WHERE `enabled` = 1 AND `stock` > 0 AND `spawnto` = ?"
	elseif canOpenLibrary(receiver) then
		-- made: how many vehicles of it are on the server
		query = query .. ", `made` FROM `vehicles_shop` LEFT JOIN (SELECT `vehicle_shop_id`, COUNT(*) AS `made` FROM `vehicles` WHERE `deleted` = 0 "
			.. "GROUP BY `vehicle_shop_id`) `owned` ON `owned`.`vehicle_shop_id` = `vehicles_shop`.`id`"
	else
		return
	end

	dbQuery(function(handle)
		local rows = dbPoll(handle, 0)
		if isElement(receiver) then
			triggerLatentClientEvent(receiver, "vehlib:showLibrary", 500000, false, receiver, rows, shop and ped, getModdedVehicles(), savedID)
		end
	end, mysql:getConn("mta"), query .. " ORDER BY `updatedate` DESC", shop)
end
addEvent("vehlib:sendLibraryToClient", true)
addEventHandler("vehlib:sendLibraryToClient", root, function(receiver, ped)
	sendLibraryToClient(receiver, ped)
end)

-- Tells the form of the player whether it was saved, and other resources that a vehicle has changed.
local function finishSaving(player, id)
	id = tonumber(id) or false
	triggerClientEvent(player, "vehlib:saved", resourceRoot, id ~= false)
	if id then
		triggerEvent("vehlib:changed", resourceRoot, id)
		sendLibraryToClient(player, nil, id)
	end
end
addEvent("vehlib:changed", false)

function openVehlib(thePlayer)
	sendLibraryToClient(thePlayer)
end
addCommandHandler("vehlib",openVehlib )
addCommandHandler("vehiclelibrary",openVehlib)

-- "Make Vehicle" in the library. /makeveh checks the rank, takes the money and tells in the chat what happened.
addEvent("vehlib:makeVehicle", true)
addEventHandler("vehlib:makeVehicle", resourceRoot, function(id, color1, color2, owner, price, isTinted)
	for _, number in ipairs({ id or false, color1 or false, color2 or false, price or false }) do
		if type(number) ~= "number" or number < 0 or number ~= math.floor(number) or number > 1e12 then
			return
		end
	end

	local isFaction = type(owner) == "number"
	local isMade = false
	if isFaction or isElement(owner) then
		isMade = exports.vehicle:createPermanentVehicle(client, "makeveh", id, color1, color2, owner, isFaction and 1 or 0, price, isTinted and 1 or 0)
	else
		outputChatBox("[MAKEVEH] This player has left the server.", client, 255, 100, 100)
	end
	triggerClientEvent(client, "vehlib:makeVehicle:done", resourceRoot, isMade == true)
end)

function createVehicleRecord(data)
	if not exports.integration:isPlayerVehicleConsultant(client) and not exports.integration:isPlayerLeadAdmin(client) then
		return
	end

	if not data then
		outputDebugString("VEHICLE MANAGER / VEHICLE LIB / createVehicleRecord / NO DATA RECIEVED FROM CLIENT")
		return false
	end

	local enabled = "0"
	if data.enabled then
		enabled = "1"
	end

	data.doortype = getRealDoorType(data.doortype) or 'NULL'
	data.rate = tonumber(data.rate) or 'NULL'
	data.stock = tonumber(data.stock) or 'NULL'

	if not data.update then
		local mQuery1 = mysql:query_insert_free("INSERT INTO vehicles_shop SET vehmtamodel='"..toSQL(data["mtaModel"]).."', vehbrand='"..toSQL(data["brand"]).."', vehmodel='"..toSQL(data["model"]).."', vehyear='"..toSQL(data["year"]).."', vehprice='"..toSQL(data["price"]).."', vehtax='"..toSQL(data["tax"]).."', createdby='"..toSQL(getElementData(client, "account:id")).."', notes='"..toSQL(data["note"]).."', enabled='"..toSQL(enabled).."', `spawnto`='"..toSQL(data["spawnto"]).."', `doortype` = " .. data.doortype ..", `stock`= "..data.stock..", `spawn_rate`= "..data.rate)
		if not mQuery1 then
			outputDebugString("VEHICLE MANAGER / VEHICLE LIB / createVehicleRecord / DATABASE ERROR")
			outputChatBox("[VEHICLE MANAGER] Failed to create the new vehicle in the library.", client, 255,0,0)
			finishSaving(client, false)
			return false
		end
		finishSaving(client, mQuery1)
		outputChatBox("[VEHICLE MANAGER] New vehicle #"..mQuery1.." created in library.", client, 0,255,0)
		exports.logs:dbLog(client, 6, { client }, " Created new vehicle #"..mQuery1.." in library.")
		--exports.global:sendMessageToAdmins("[VEHICLE-MANAGER]: "..getElementData(client, "account:username").." has created new vehicle #"..mQuery1.." in library.")
		return true
	else
		if data.copy then
			local mQuery1 = mysql:query_insert_free("INSERT INTO vehicles_shop SET vehmtamodel='"..toSQL(data["mtaModel"]).."', vehbrand='"..toSQL(data["brand"]).."', vehmodel='"..toSQL(data["model"]).."', vehyear='"..toSQL(data["year"]).."', vehprice='"..toSQL(data["price"]).."', vehtax='"..toSQL(data["tax"]).."', createdby='"..toSQL(getElementData(client, "account:id")).."', notes='"..toSQL(data["note"]).."', enabled='"..toSQL(enabled).."', `spawnto`='"..toSQL(data["spawnto"]).."', `doortype` = " .. data.doortype.. ", `stock`="..data.stock..", `spawn_rate`="..data.rate)
			if not mQuery1 then
				outputDebugString("VEHICLE MANAGER / VEHICLE LIB / createVehicleRecord / DATABASE ERROR")
				outputChatBox("[VEHICLE MANAGER] Failed to create the new vehicle in the library.", client, 255,0,0)
				finishSaving(client, false)
				return false
			end
			finishSaving(client, mQuery1)
			outputChatBox("[VEHICLE MANAGER] New vehicle #"..mQuery1.." created in library.", client, 0,255,0)
			exports.logs:dbLog(client, 6, { client }, " Created new vehicle #"..mQuery1.." in library.")
			--exports.global:sendMessageToAdmins("[VEHICLE-MANAGER]: "..getElementData(client, "account:username").." has created new vehicle #"..mQuery1.." in library.")
			return true
		else
			local mQuery1 = mysql:query_free("UPDATE vehicles_shop SET vehmtamodel='"..toSQL(data["mtaModel"]).."', vehbrand='"..toSQL(data["brand"]).."', vehmodel='"..toSQL(data["model"]).."', vehyear='"..toSQL(data["year"]).."', vehprice='"..toSQL(data["price"]).."', vehtax='"..toSQL(data["tax"]).."', updatedby='"..toSQL(getElementData(client, "account:id")).."', notes='"..toSQL(data["note"]).."', updatedate=NOW(), enabled='"..toSQL(enabled).."', `spawnto`='"..toSQL(data["spawnto"]).."',`doortype` = " .. data.doortype .. ", `stock`="..data.stock..", `spawn_rate`="..data.rate.." WHERE id='"..toSQL(data["id"]).."' ")
			if not mQuery1 then
				outputDebugString("VEHICLE MANAGER / VEHICLE LIB / UPDATEVEHICLE / DATABASE ERROR")
				outputChatBox("[VEHICLE MANAGER] Update vehicle #"..data.id.." from vehicle library failed.", client, 255,0,0)
				finishSaving(client, false)
				return false
			end
			finishSaving(client, tonumber(data.id))
			outputChatBox("[VEHICLE MANAGER] You have updated vehicle #"..data.id.." from vehicle library.", client, 0,255,0)
			exports.logs:dbLog(client, 6, { client }, " Updated vehicle #"..data.id.." from library.")
			--exports.global:sendMessageToAdmins("[VEHICLE-MANAGER]: "..getElementData(client, "account:username").." has updated vehicle #"..data.id.." in library.")
			return true
		end
	end
end
addEvent("vehlib:createVehicle", true)
addEventHandler("vehlib:createVehicle", getRootElement(), createVehicleRecord)

function deleteVehicleFromLibraby(id)
	if not id then
		outputDebugString("VEHICLE MANAGER / VEHICLE LIB / DELETEVEHICLE / NO DATA RECIEVED FROM CLIENT")
		return false
	end

	local mQuery1 = mysql:query_free("DELETE FROM vehicles_shop WHERE id='"..toSQL(id).."' ")
	if not mQuery1 then
		outputDebugString("VEHICLE MANAGER / VEHICLE LIB / DELETEVEHICLE / DATABASE ERROR")
		outputChatBox("[VEHICLE MANAGER] Deleted vehicle #"..id.." from vehicle library failed.", client, 255,0,0)
		return false
	end
	outputChatBox("[VEHICLE MANAGER] You have deleted vehicle #"..id.." from vehicle library.", client, 0,255,0)
	triggerEvent("vehlib:changed", resourceRoot, tonumber(id))
	sendLibraryToClient(client)
	return true
end
addEvent("vehlib:deleteVehicle", true)
addEventHandler("vehlib:deleteVehicle", getRootElement(), deleteVehicleFromLibraby)
	--[[local handlings = {
		[1]={"mass", mass},
		[2]={"turnMass", turnMass},
		[3]={"dragCoeff", dragCoeff},
		[4]={"centerOfMass", centerOfMass, true},
		[5]={"percentSubmerged", percentSubmerged},
		[6]={"tractionMultiplier", tractionMultiplier},
		[7]={"tractionLoss", tractionLoss},
		[8]={"tractionBias", tractionBias},
		[9]={"numberOfGears", numberOfGears},
		[10]={"maxVelocity", maxVelocity},
		[11]={"engineAcceleration", engineAcceleration},
		[12]={"engineInertia", engineInertia},
		[13]={"driveType", driveType, false, true},
		[14]={"engineType", engineType, false, true},
		[14]={"engineType", engineType, false, true},
		[15]={"brakeDeceleration", brakeDeceleration},
		[16]={"brakeBias", brakeBias},
		[17]={"ABS", ABS},
		[18]={"steeringLock", steeringLock},
		[19]={"suspensionForceLevel", suspensionForceLevel},
		[20]={"suspensionDamping", suspensionDamping},
		[21]={"suspensionHighSpeedDamping", suspensionHighSpeedDamping},
		[22]={"suspensionUpperLimit", suspensionUpperLimit},
		[23]={"suspensionLowerLimit", suspensionLowerLimit},
		[24]={"suspensionFrontRearBias", suspensionFrontRearBias},
		[25]={"suspensionAntiDiveMultiplier", suspensionAntiDiveMultiplier},
		[26]={"seatOffsetDistance", seatOffsetDistance},
		[27]={"collisionDamageMultiplier", collisionDamageMultiplier},
		[28]={"monetary", monetary},
		[29]={"modelFlags", modelFlags},
		[30]={"handlingFlags", handlingFlags},
		[31]={"headLight", headLight, false, true},
		[32]={"tailLight", tailLight, false, true},
		[33]={"animGroup", animGroup}
	}]]

local function setCustomVehProperties( theVehicle, toBeSet )
	VehicleTuning.release( theVehicle )
	if toBeSet and toBeSet.brand then
		-- element data.
		exports.anticheat:setEld( theVehicle, "brand", toBeSet.brand, 'all' )
		exports.anticheat:setEld( theVehicle, "maximemodel", toBeSet.model, 'all' )
		exports.anticheat:setEld( theVehicle, "year", toBeSet.year, 'all' )
		if toBeSet.price then
			exports.anticheat:setEld( theVehicle, "carshop:cost", toBeSet.price, 'all' )
			exports.anticheat:setEld( theVehicle, "carshop:taxcost", toBeSet.tax, 'all' )
		end
		exports.anticheat:setEld( theVehicle, "vDoorType", toBeSet.doortype, 'all' )

		-- handlings.
		if toBeSet.handling and type(toBeSet.handling) == "string" then
			local h = fromJSON(toBeSet.handling)
			if h then
				for i = 1, #handlings do
					if i ~= 29 then -- I don't know why this isn't working in 1.4. Temporarily disable this stat / Maxime
						setVehicleHandling(theVehicle, handlings[i][1], h[i] or h[tostring(i)])
					end
				end
			end
		end
	end
	VehicleTuning.apply( theVehicle )
end

function loadCustomVehProperties( theVehicle )
	if theVehicle and isElement( theVehicle ) then
		VehicleTuning.apply( theVehicle )
		dbQuery( function( qh, theVehicle )
			local res, rows, err = dbPoll( qh,0 )
			if res and rows > 0 then
				local toBeSet = res[1]
				toBeSet.doortype = getRealDoorType(tonumber(toBeSet.doortype))
				setCustomVehProperties( theVehicle, toBeSet )
				if not getElementData( theVehicle, 'unique' ) then
					exports.anticheat:setEld( theVehicle, "unique", true, 'all' )
				end
			else
				local sid = getElementData( theVehicle, "vehicle_shop_id" )
				if sid and sid > 0 then
					dbQuery( function( qh, sid, theVehicle )
						local res, rows, err = dbPoll( qh,0 )
						if res and rows > 0 then
							local toBeSet = res[1]
							toBeSet.brand = toBeSet.vehbrand
							toBeSet.model = toBeSet.vehmodel
							toBeSet.year = toBeSet.vehyear
							if not isCivilianVehicle( theVehicle ) then -- the price would change what repairs cost the workers
								toBeSet.price = toBeSet.vehprice
								toBeSet.tax = toBeSet.vehtax
							end
							toBeSet.doortype = getRealDoorType(tonumber(toBeSet.doortype))
							setCustomVehProperties( theVehicle, toBeSet )
							if getElementData( theVehicle, 'unique' ) then
								removeElementData( theVehicle, 'unique' )
							end
						end
					end, { sid, theVehicle }, exports.mysql:getConn('mta'), "SELECT * FROM vehicles_shop WHERE enabled=1 AND id=? ", sid )
				end
			end
		end, { theVehicle }, exports.mysql:getConn('mta'), "SELECT * FROM vehicles_custom WHERE id=? ", getElementData( theVehicle, 'dbid') )
		return true
	end
end

function toSQL(stuff)
	return mysql:escape_string(stuff)
end

function SmallestID( ) -- finds the smallest ID in the SQL instead of auto increment
	local result = mysql:query_fetch_assoc("SELECT MIN(e1.id+1) AS nextID FROM vehicles_shop AS e1 LEFT JOIN vehicles_shop AS e2 ON e1.id +1 = e2.id WHERE e2.id IS NULL")
	if result then
		local id = tonumber(result["nextID"]) or 1
		return id
	end
	return false
end

function giveTempVctAccess(thePlayer, commandName, targetPlayer)
	if exports.integration:isPlayerLeadAdmin(thePlayer) or exports.integration:isPlayerVehicleConsultant(thePlayer) then
		if not targetPlayer then
			outputChatBox("SYNTAX: /" .. commandName .. " [Player Partial Nick / ID] - Give player temporary VCT Admin.", thePlayer, 255, 194, 14)
			outputChatBox("Execute the cmd again to revoke the abilities. Abilities will be automatically gone after player relogs.", thePlayer, 200, 150, 0)
		else
			local targetPlayer, targetPlayerName = exports.global:findPlayerByPartialNick(thePlayer, targetPlayer)
			if not targetPlayer then
				outputChatBox("Player not found.",thePlayer, 255,0,0)
				return false
			end
			local logged = getElementData(targetPlayer, "loggedin")
            if (logged==0) then
				outputChatBox("Player is not logged in.", thePlayer, 255, 0, 0)
				return false
			end

			if not exports.integration:isPlayerVCTMember(targetPlayer) and not exports.integration:isPlayerLeadAdmin(thePlayer) then
				outputChatBox("You can grant temporary VCT admin to a VCT member only.", thePlayer, 255, 0 , 0)
				return false
			end

			local dbid = getElementData(targetPlayer, "dbid")
			local hasVctAdmin = getElementData(targetPlayer, "hasVctAdmin")
			local thePlayerIdentity = exports.global:getPlayerFullIdentity(thePlayer)
			local targetPlayerIdentity = exports.global:getPlayerFullIdentity(targetPlayer)

			if not hasVctAdmin then
				if not (exports.integration:isPlayerLeadAdmin(thePlayer) or exports.integration:isPlayerVehicleConsultant(thePlayer)) then
					outputChatBox("You can only revoke temporary VCT admin from someone, only Lead Admin and VCT Leader can grant someone this access.", thePlayer, 255, 0 , 0)
					return false
				end
				if setElementData(targetPlayer, "hasVctAdmin", true) then
					outputChatBox("You have given "..targetPlayerIdentity.." temporary VCT admin.", thePlayer, 0, 255, 0)
					outputChatBox(thePlayerIdentity.." has given you temporary VCT admin.", targetPlayer, 0, 255, 0)
					outputChatBox("TIP: VCT Admin grants you full access to perform all tasks in VCT.", targetPlayer, 255, 255, 0)
					exports.global:sendMessageToAdmins("[VCT] "..thePlayerIdentity.." has given " ..targetPlayerIdentity.. " temporary VCT admin.")
					exports.logs:dbLog(thePlayer, 4, targetPlayer, commandName)
				end
			else
				if setElementData(targetPlayer, "hasVctAdmin", false) then
					outputChatBox("You have revoked from "..targetPlayerIdentity.." temporary VCT admin.", thePlayer, 255, 0, 0)
					outputChatBox(thePlayerIdentity.." has revoked from you temporary VCT admin.", targetPlayer, 255, 0, 0)
					exports.global:sendMessageToAdmins("[VCT] "..thePlayerIdentity.." has revoked from " .. targetPlayerIdentity .. " temporary VCT admin.")
				end
			end
		end
	end
end
addCommandHandler ( "givevctadmin", giveTempVctAccess )


function setMyEngineType(thePlayer, commandName, value)
	local vehicle = getPedOccupiedVehicle(thePlayer)
	if not vehicle then
		outputChatBox("You are not in a vehicle", thePlayer, 255, 0, 0)
		return
	end
	local result = setVehicleHandling(vehicle, "engineType", tostring(value))
	outputChatBox("Result = "..tostring(result), thePlayer)
end
addCommandHandler ( "setenginetype", setMyEngineType )

function getMyEngineType(thePlayer, commandName)
	local vehicle = getPedOccupiedVehicle(thePlayer)
	if not vehicle then
		outputChatBox("You are not in a vehicle", thePlayer, 255, 0, 0)
		return
	end
	local handling = getVehicleHandling(vehicle)
	outputChatBox(tostring(handling.engineType), thePlayer)
end
addCommandHandler ( "getenginetype", getMyEngineType )
