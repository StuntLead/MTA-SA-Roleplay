mods = {}
meta = xmlLoadFile ( "meta.xml" )
local vehicleMods = {}
local weaponMods = {}
local skinMods = {}

addEventHandler ( "onResourceStart", resourceRoot, function ( )
    setTimer ( function ( )
        if getResourceName ( resource ) == "modloader" then
            outputDebugString ( "It seems you use the default resource name for ModLoader." )
            outputDebugString ( "It's reccomanded to change the name to something unique." )
            outputDebugString ( "Please read the readme for more information." )
        end
        
        local reload = false
        
        local hasWindow = false
        
        for index,node in pairs ( xmlNodeGetChildren ( meta ) ) do
            if xmlNodeGetName ( node ) == "file" then
                mods[xmlNodeGetAttribute(node,"src")] = node
            elseif xmlNodeGetAttribute ( node, "src" ) == "gui_c.lua" then
                hasWindow = true
            end
        end  
        
        -- Older versions wrote their own copy of meta.xml back when they stopped, which removed the F4 window from it.
        if not hasWindow then
            reload = true
            local newChild = xmlCreateChild ( meta, "script" )
            xmlNodeSetAttribute ( newChild, "src", "gui_c.lua" )
            xmlNodeSetAttribute ( newChild, "type", "client" )
        end
        
        --------------------------------------------------
        
        function checkMod ( modDir, model )
            local txd = modDir.."/"..model..".txd"
            local dff = modDir.."/"..model..".dff"
            if fileExists ( txd ) then
                if not mods[txd] then 
                    addMod ( model, txd, modDir )
                else
                    loadMod ( modDir, model )
                end
            end
            if fileExists ( dff ) then
                if not mods[dff] then 
                    addMod ( model, dff, modDir )
                else
                    loadMod ( modDir, model )
                end
            end
        end

        function addMod ( model, path, modType )
            reload = true
            local newChild = xmlCreateChild ( meta, "file" )
            xmlNodeSetAttribute ( newChild, "src", path )
            outputDebugString ( "Added file entry for "..modType..": "..model.." - "..path )
        end

        function loadMod ( modDir, model )
            local tab,data
            
            if     modDir == "vehicles" then tab = vehicleMods; data = validVehicleModels
            elseif modDir == "weapons"  then tab = weaponMods; data = validWeaponModels
            elseif modDir == "skins"    then tab = skinMods; data = validPedModels end
            
            tab[model] = data[model]
        end
        
        --------------------------------------------------
        
        -- Vehicles
        for vehicle,_ in pairs ( validVehicleModels ) do
            checkMod ( "vehicles", vehicle )
        end
        for src, node in pairs ( mods ) do
            if type(src) == "string" and src:sub(1, 9) == "vehicles/" then
                local model = src:sub(10):match("^([^%.]+)")
                if model and not vehicleMods[model] then
                    local modelID = validVehicleModels[model] or getVehicleModelFromName(model)
                    if modelID then
                        vehicleMods[model] = modelID
                    end
                end
            end
        end
        
        -- Weapons
        for weapon,_ in pairs ( validWeaponModels ) do
            checkMod ( "weapons", weapon )
        end
        
        -- Peds
        for ped,_ in pairs ( validPedModels ) do
            checkMod ( "skins", ped )
        end
        
        if reload then
            outputDebugString ( "New mods saved. Restarting resource.." )
            restartResource ( )
            
            return true
        end
        
        for modelName,modelID in pairs ( validVehicleModels ) do
            if fileExists ( "vehicles/"..modelName..".hnd" ) then
                local file = fileOpen ( "vehicles/"..modelName..".hnd", true )
                local str = ""
                
                while not fileIsEOF ( file ) do
                    str = str..fileRead ( file, 100 )
                end
                
                fileClose ( file )
                
                local vIdentifierFound = false
                local item = 2
                
                for value in string.gmatch ( str, "[^%s]+" ) do
                    if not vIdentifierFound and tonumber ( value ) then
                        vIdentifierFound = true
                    end
                    
                    if vIdentifierFound then
                        local property = handlingProperties[item]
                        if property then
                            setHandling ( modelID, property, value )
                        end
                        
                        item = item+1
                    end
                end
            end
        end
        
        return true
    end, 100, 1 )
    
    return true
end )



-- meta.xml is only saved when a mod was added or deleted. Saving it on every stop would undo changes that were made by hand.
_restartResource = restartResource
function restartResource ( )
    if not xmlSaveFile ( meta ) then
        outputDebugString ( "ModLoader can't save meta.xml, so it isn't restarted.", 1 )
        return false
    end
    
    if hasObjectPermissionTo ( resource, "function.restartResource", true ) then
        setTimer ( function ( )
            _restartResource ( resource )
        end, 1000, 1 )
        
        return true
    end
    
    outputDebugString ( "ModLoader has no permission to restart the resource! Instead, do it manually or add this resource to the ACL." )
    return false
end



addEvent ( "requestReplacements", true )
addEventHandler ( "requestReplacements", root, function ( )
    outputDebugString ( "modloader server: Player "..getPlayerName(source).." requested replacing" )
    triggerClientEvent ( source, "replaceModels", source, vehicleMods, weaponMods, skinMods )
end )