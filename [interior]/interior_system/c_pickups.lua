--[[
* ***********************************************************************************************************************
* Copyright (c) 2015 OwlGaming Community - All Rights Reserved
* All rights reserved. This program and the accompanying materials are private property belongs to OwlGaming Community
* Unauthorized copying of this file, via any medium is strictly prohibited
* Proprietary and confidential
* ***********************************************************************************************************************
]]

local hitPickup = nil
function enterInterior()
    if not hitPickup then return end

    local localDimension = getElementDimension( localPlayer )

    -- Detect Vehicle
    local vehicleElement = false
    local theVehicle = getPedOccupiedVehicle( localPlayer )
    if theVehicle and getVehicleOccupant ( theVehicle, 0 ) == localPlayer then
        vehicleElement = theVehicle
    end

    local foundInterior = getElementParent(hitPickup)
    local interiorID = getElementData(foundInterior, "dbid")
    if interiorID then
        local canEnter, errorCode, errorMsg = canEnterInterior(foundInterior)
        if canEnter or isInteriorForSale( foundInterior ) then
            if getElementType(foundInterior) == "interior" then
                if not vehicleElement then
                    triggerServerEvent("interior:enter", foundInterior)
                end
            else
                triggerServerEvent("elevator:enter", foundInterior, getElementData(hitPickup, "type") == "entrance")
            end
        else
            outputChatBox(errorMsg, 255, 0, 0)
        end
    end
end

local areKeysBound = false
function bindKeys()
    if areKeysBound then return end
    areKeysBound = true
    bindKey("enter", "down", enterInterior)
    bindKey( "f", "down", enterInterior)
    toggleControl("enter_exit", false)
end

function unbindKeys()
    areKeysBound = false
    unbindKey("enter", "down", enterInterior)
    unbindKey("f", "down", enterInterior)
    toggleControl("enter_exit", true)
end

local isLastSourceInterior = nil
local touchedPickup = nil -- the pickup that the player stands in
local vehiclePickup = nil -- the elevator that the player's vehicle touches

local function usePickup(pickup)
    if pickup and pickup ~= hitPickup then
        bindKeys()
        playSoundFrontEnd(2)
    end
    hitPickup = pickup
    isLastSourceInterior = pickup and getElementType(getElementParent(pickup)) == "interior" or nil
end

function hitInteriorPickup(theElement, matchingdimension)
    local pickup = getElementParent(source)
    if getElementType(pickup) == "interior" or getElementType(pickup) == "elevator" then
        local isVehicle = false
        local theVehicle = getPedOccupiedVehicle(localPlayer)
        if theVehicle and theVehicle == theElement and getVehicleOccupant ( theVehicle, 0 ) == localPlayer then
            isVehicle = true
        end

        if matchingdimension and (theElement == localPlayer or isVehicle)  then
            touchedPickup = source
            if not vehiclePickup then
                usePickup(source)
            end
        end
        cancelEvent()
    end
end
addEventHandler("onClientPickupHit",  root, hitInteriorPickup)

function leaveInteriorPickup(theElement, matchingdimension)
    local isVehicle = false
    local theVehicle = getPedOccupiedVehicle(localPlayer)
    if theVehicle and theVehicle == theElement and getVehicleOccupant(theVehicle, 0) == localPlayer then
        isVehicle = true
    end

    if touchedPickup == source and (theElement == localPlayer or isVehicle) then
        touchedPickup = nil
    end
    if hitPickup == source and hitPickup ~= vehiclePickup and (theElement == localPlayer or isVehicle) then
        hitPickup = nil
    end
end
addEventHandler("onClientPickupLeave",  root, leaveInteriorPickup)

function hideInteriorPickup()
	hitPickup = nil
	touchedPickup = nil
	vehiclePickup = nil
end
addEventHandler("account:changingchar", localPlayer, hideInteriorPickup)

-- A pickup only notices players within one metre. From the driver's seat of a truck or a bus it can't be reached at all, so
-- at elevators that allow vehicles it is enough when the vehicle touches the marker.
local VEHICLE_MARGIN = 1.5
local ELEVATOR_ALLOWS_VEHICLES = { [1] = true, [2] = true } -- players and vehicles, vehicles only

local function getElevatorAtVehicle(theVehicle)
    local minX, minY, minZ, maxX, maxY, maxZ = getElementBoundingBox(theVehicle)
    if not minX then
        minX, minY, minZ, maxX, maxY, maxZ = -1, -2.5, -1, 1, 2.5, 1
    end
    local matrix = getElementMatrix(theVehicle, false)
    local right, forward, up, position = matrix[1], matrix[2], matrix[3], matrix[4]
    local dimension, interior = getElementDimension(theVehicle), getElementInterior(theVehicle)

    local nearest, nearestDistance
    for _, pickup in ipairs(getElementsByType("pickup", root, true)) do
        local elevator = getElementParent(pickup)
        if elevator and getElementType(elevator) == "elevator" and getElementDimension(pickup) == dimension and getElementInterior(pickup) == interior then
            local x, y, z = getElementPosition(pickup)
            x, y, z = x - position[1], y - position[2], z - position[3]
            local side = x * right[1] + y * right[2] + z * right[3]
            local along = x * forward[1] + y * forward[2] + z * forward[3]
            local height = x * up[1] + y * up[2] + z * up[3]
            if side > minX - VEHICLE_MARGIN and side < maxX + VEHICLE_MARGIN and along > minY - VEHICLE_MARGIN and along < maxY + VEHICLE_MARGIN
                    and height > minZ - VEHICLE_MARGIN and height < maxZ + VEHICLE_MARGIN then
                local distance = x * x + y * y + z * z
                local status = getElementData(elevator, "status")
                if status and ELEVATOR_ALLOWS_VEHICLES[status[1]] and (not nearest or distance < nearestDistance) then
                    nearest, nearestDistance = pickup, distance
                end
            end
        end
    end
    return nearest
end

function checkVehicleElevator()
    local theVehicle = getPedOccupiedVehicle(localPlayer)
    local pickup = theVehicle and getVehicleOccupant(theVehicle, 0) == localPlayer and getElevatorAtVehicle(theVehicle) or nil
    if pickup then
        vehiclePickup = pickup
        usePickup(pickup)
    elseif vehiclePickup then
        vehiclePickup = nil
        usePickup(isElement(touchedPickup) and touchedPickup or nil)
    end
end
setTimer(checkVehicleElevator, 200, 0)

local scrWidth, scrHeight = guiGetScreenSize()
local yOffset = scrHeight-130 -- MS: Adjusted from 110 to 130 to account for a new line of text for address (Avoid clipping at bottom of screen)
local margin = 3
local textShadowDistance = 3
local intNameFont, BizNoteFont
local function makeFonts()
    intNameFont = intNameFont or dxCreateFont( "intNameFont.ttf", 30 ) or "default-bold"
    BizNoteFont = BizNoteFont or dxCreateFont( ":resources/BizNote.ttf", 21 ) or "default-bold"
end

function renderInteriorName()
    if hitPickup and isElement(hitPickup) then
        local theInterior = hitPickup
        makeFonts()
        local intInst = "Press F to enter"
        local intStatus = getElementData(theInterior, "status")
        --Draw int name
        local intName = "Elevator"
        if isLastSourceInterior then
            intName = getElementData(theInterior, "name")
        elseif intStatus and intStatus[1] == 2 then
            intName = "Vehicle Elevator"
            if not getPedOccupiedVehicle(localPlayer) then
                intInst = "Only for vehicles"
            end
        end
        local intName_width = dxGetTextWidth ( intName, 1, intNameFont )+textShadowDistance*2
        local intName_left = (scrWidth-intName_width)/2
        local intName_height = dxGetFontHeight ( 1, intNameFont )
        local intName_top = (yOffset-intName_height)
        local intName_right = intName_left + intName_width
        local intName_bottom = intName_top + intName_height

        --Determine the text color / MAXIME
        local textColor = tocolor(255,255,255,255)
        local protectedText, inactiveText = nil
        if canPlayerSeeActivity(theInterior) then
            local protected, details = isProtected(theInterior)
            if protected then
                textColor = tocolor(0, 255, 0,255)
                protectedText = "[Inactivity protection remaining: "..details.."]"
            else
                local active, details2 = isActive(theInterior)
                if not active then
                    textColor = tocolor(150,150,150,255)
                    inactiveText = "["..details2.."]"
                end
            end
        end

        -- interior name positions
        local n_l = intName_left
        local n_t = intName_top
        local n_r = intName_right
        local n_b = intName_bottom

        -- interior preview positions
        local img_w, img_h = math.max(400,intName_width+20), 125
        local img_l = (scrWidth-img_w)/2
        local img_t = scrHeight-img_h-40

        intName_top = intName_top + intName_height

        if isLastSourceInterior then
            --Draw biz note
            local intType = intStatus.type
            local bizNote = getElementData(theInterior, "business:note")
            if intType == 1 and bizNote and type(bizNote) == "string" and string.len(bizNote) > 0 then
                local bizNote_width = dxGetTextWidth ( bizNote, 1, BizNoteFont )+20
                local bizNote_left = (scrWidth-bizNote_width)/2
                local bizNote_height = dxGetFontHeight ( 1, BizNoteFont )
                intName_top = intName_top - margin
                local bizNote_right = bizNote_left + bizNote_width
                local bizNote_bottom = intName_top + bizNote_height
                dxDrawText ( bizNote , bizNote_left , intName_top , bizNote_right, bizNote_bottom, textColor,
                        1, BizNoteFont, "center", "center", false, true )
                intName_top = intName_top + bizNote_height
            end

			--MS: Draw Address - Only accounts for if it has an actual address set, doesn't account for the main interior's address if it's a sub-int, as that's not really needed here.
			local intAddress = getElementData(theInterior, "address")
			if intAddress and intAddress ~= "" then
				local intAddress = "Address: "..intAddress
				local intAddress_width = dxGetTextWidth ( intAddress, 1, "default" )
                local intAddress_left = (scrWidth-intAddress_width)/2
                local intAddress_height = dxGetFontHeight ( 1, "default" )
                intName_top = intName_top + margin
                local intAddress_right = intAddress_left + intAddress_width
                local intAddress_bottom = intName_top + intAddress_height
                dxDrawText ( intAddress , intAddress_left , intName_top , intAddress_right, intAddress_bottom, textColor,
                        1, "default", "center", "center", false, true )
                intName_top = intName_top + intAddress_height
			end

            --Draw owner
            if canPlayerKnowInteriorOwner(theInterior) then -- House or Biz
                local intOwner = ""
                if intStatus.owner > 0 then
                    local ownerName = exports.cache:getCharacterNameFromID(intStatus.owner)
                    if intType == 3 then
                        intOwner = "Rented by "..(ownerName or "..Loading..")
                        intInst = "Press F to enter"
                    elseif intType ~= 2 then
                        intOwner = "Owned by "..(ownerName or "..Loading..")
                        intInst = "Press F to enter"
                    end
                elseif intStatus.faction > 0 then
                    local ownerName = exports.cache:getFactionNameFromId(intStatus.faction)
                    if intType ~= 2 then
                        intOwner = "Owned by "..(ownerName or "..Loading..")
                        intInst = "Press F to enter"
                    end
                else
                    if intType == 2 then
                        intOwner = "Owned by no-one"
                        intInst = "Press F to enter"
                    elseif intType == 3 then
                        local intPrice = exports.global:formatMoney(intStatus.cost)
                        intOwner = "For rent: $"..intPrice
                        intInst = "Press F to rent"
                    else
                        local intPrice = exports.global:formatMoney(intStatus.cost)
                        intOwner = "For sale: $"..intPrice
                        intInst = "Press F to purchase"
                        local interiorId = getElementData(theInterior, 'interior_id')
                        if intType ~= REAL_ROOMS and InteriorList.hasPicture(interiorId) then
                            dxDrawImage ( img_l, img_t, img_w, img_h, InteriorPictures.get(interiorId) or ':resources/loading.jpg' )
                        end
                    end
                end
                local intOwner_width = dxGetTextWidth ( intOwner, 1, "default" )
                local intOwner_left = (scrWidth-intOwner_width)/2
                local intOwner_height = dxGetFontHeight ( 1, "default" )
                intName_top = intName_top + margin
                local intOwner_right = intOwner_left + intOwner_width
                local intOwner_bottom = intName_top + intOwner_height
                dxDrawText ( intOwner , intOwner_left , intName_top , intOwner_right, intOwner_bottom, textColor,
                        1, "default", "center", "center", false, true )
                intName_top = intName_top + intOwner_height
            end

            if protectedText then
                local intProtected_width = dxGetTextWidth ( protectedText, 1, "default" )
                local intProtected_left = (scrWidth-intProtected_width)/2
                local intProtected_height = dxGetFontHeight ( 1, "default" )
                intName_top = intName_top + margin
                local intProtected_right = intProtected_left + intProtected_width
                local intProtected_bottom = intName_top + intProtected_height

                dxDrawText ( protectedText , intProtected_left , intName_top , intProtected_right, intProtected_bottom, textColor,
                            1, "default", "center", "center", false, true )
                intName_top = intName_top + intProtected_height
            elseif inactiveText then
                local intProtected_width = dxGetTextWidth ( inactiveText, 1, "default" )
                local intProtected_left = (scrWidth-intProtected_width)/2
                local intProtected_height = dxGetFontHeight ( 1, "default" )
                intName_top = intName_top + margin
                local intProtected_right = intProtected_left + intProtected_width
                local intProtected_bottom = intName_top + intProtected_height

                dxDrawText ( inactiveText , intProtected_left , intName_top , intProtected_right, intProtected_bottom, textColor,
                            1, "default", "center", "center", false, true )
                intName_top = intName_top + intProtected_height
            end
        end

        dxDrawText ( intName or "Unknown Interior", n_l+textShadowDistance , n_t+textShadowDistance , n_r+textShadowDistance, n_b+textShadowDistance, tocolor(0,0,0,255),
                    1, intNameFont, "center", "center", false, true )
        dxDrawText ( intName or "Unknown Interior", n_l , n_t , n_r, n_b, textColor,
                    1, intNameFont, "center", "center", false, true )

        --Draw instructions
        if isLastSourceInterior and intStatus.type == REAL_ROOMS and not isInteriorForSale(theInterior) then
            intInst = "Walk in through the doors"
        end
        local intInst_width = dxGetTextWidth ( intInst, 1, "default" )
        local intInst_left = (scrWidth-intInst_width)/2
        local intInst_height = dxGetFontHeight ( 1, "default" )
        intName_top = intName_top + margin
        local intInst_right = intInst_left + intInst_width
        local intInst_bottom = intName_top + intInst_height
        dxDrawText ( intInst , intInst_left , intName_top , intInst_right, intInst_bottom, textColor,
                1, "default", "center", "center", false, true )
        intName_top = intName_top + intInst_height

        -- Interior ID for admins/factions with MDC access to interior information
        if isLastSourceInterior and canPlayerSeeInteriorID(theInterior) then
            local intId = "(( ID: " .. getElementData(theInterior, "dbid") .. " ))"
            local intId_width = dxGetTextWidth ( intId, 1, "default" )
            local intId_left = (scrWidth-intId_width)/2
            local intId_height = dxGetFontHeight ( 1, "default" )
            intName_top = intName_top + margin
            local intId_right = intId_left + intId_width
            local intId_bottom = intName_top + intId_height
            dxDrawText ( intId , intId_left , intName_top , intId_right, intId_bottom, textColor,
                    1, "default", "center", "center", false, true )
            intName_top = intName_top + intId_height
        end
    else
        --removeEventHandler("onClientRender", root, renderInteriorName)
        unbindKeys()
    end
end
addEventHandler("onClientRender", root, renderInteriorName)

function canPlayerKnowInteriorOwner(theInterior)
    return  (getElementData(theInterior, "status").owner == 0) -- unown.
        or  (exports.integration:isPlayerTrialAdmin(localPlayer) and (getElementData(localPlayer, "duty_admin") == 1))
        or  (getElementData(localPlayer, "dbid") == getElementData(theInterior, "status").owner)
end

function canPlayerSeeInteriorID(theInterior)
    local factionTable = getElementData(localPlayer, "faction")
    return  factionTable[1] -- LSPD
        or  factionTable[3] -- Gov
		or  factionTable[50] -- SCoSA
        or  factionTable[59] -- SAHP
        or  (exports.integration:isPlayerTrialAdmin(localPlayer) and (getElementData(localPlayer, "duty_admin") == 1))
        or  (exports.integration:isPlayerSupporter(localPlayer) and (getElementData(localPlayer, "duty_supporter") == 1))
        or  (exports.integration:isPlayerMappingTeamMember(localPlayer))
end

function canPlayerSeeActivity(theInterior)
    -- onduty admin & interior owner.
    if not (exports.integration:isPlayerTrialAdmin(localPlayer) and getElementData(localPlayer, "duty_admin") == 1) or (getElementData(localPlayer, "dbid") == getElementData(theInterior, "status").owner) then
        return false
    end

    return true
end