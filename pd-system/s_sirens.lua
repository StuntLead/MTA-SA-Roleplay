function vehicleBlown()
    exports.anticheat:changeProtectedElementDataEx(source, "lspd:siren", false)
    setVehicleSirensOn ( source , false )
end
addEventHandler("onVehicleRespawn", getRootElement(), vehicleBlown)

--[[

1 - PD Wail
2 - PD/Firetruck Priority
3 - PD/Firetruck Yelp
4 - Horn
5 - Firetruck Wail
6 - Ambulance Wail
7 - Ambulance Priority
8 - Ambulance Yelp

]]

function setSirenState(type)
    if exports.global:hasItem(source, 85) or exports.global:hasItem(source, 261) or exports.global:hasItem(source, 269) then -- sirens
    	if type == "horn" then
            exports.anticheat:changeProtectedElementDataEx(source, "lspd:siren", 4)
            return
        elseif type == "wail" then
            setVehicleSirensOn (source, true)
            exports.anticheat:changeProtectedElementDataEx(source, "lspd:siren", (exports.global:hasItem(source, 269) and 6) or (exports.global:hasItem(source, 261) and 5) or 1)
            return
        elseif type == "priority" then
            exports.anticheat:changeProtectedElementDataEx(source, "lspd:siren", (exports.global:hasItem(source, 269) and 7) or 2)
            setVehicleSirensOn (source, true)
            return
        elseif type == "yelp" then
            exports.anticheat:changeProtectedElementDataEx(source, "lspd:siren", (exports.global:hasItem(source, 269) and 8) or 3)
            setVehicleSirensOn (source, true)
            return
    	end
        exports.anticheat:changeProtectedElementDataEx(source, "lspd:siren", false)
        setVehicleSirensOn ( source , false )
    end
end
addEvent( "lspd:setSirenState", true )
addEventHandler( "lspd:setSirenState", getRootElement(), setSirenState )

addEventHandler( "onVehicleExit", getRootElement(), function()
	if getElementData(source, "lspd:siren") and getElementData(source, "lspd:siren") ~=  1 and getElementData(source, "lspd:siren") ~= 5 then
		exports.anticheat:changeProtectedElementDataEx(source, "lspd:siren", (exports.global:hasItem(source, 269) and 6) or (exports.global:hasItem(source, 261) and 5) or 1)
        setVehicleSirensOn (source, true)
    end
end)

function isOwnedByFactionType(vehicle, factiontypes)
	local vehicleFactionID = getElementData(vehicle, "faction")
	local vehicleFactionElement = exports.pool:getElement("team", vehicleFactionID)
	if vehicleFactionElement then
		local vehicleFactionType = getElementData(vehicleFactionElement, "type")
		for key, factionType in ipairs(factiontypes) do
			if factionType == vehicleFactionType then
				return true
			end
		end
	end
	return false
end
