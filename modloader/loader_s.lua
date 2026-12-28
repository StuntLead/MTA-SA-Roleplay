meta = xmlLoadFile ( "meta.xml" )
local vehicleMods = {}
local weaponMods = {}
local skinMods = {}

local MOD_DIRS = { "vehicles", "weapons", "skins" }

-- All files with the names of vehicles, weapons and skins that the server has: { "vehicles/infernus.dff", ... }
local function getModFiles ( )
    local files = {}
    for _,modDir in ipairs ( MOD_DIRS ) do
        for _,file in ipairs ( pathIsDirectory ( modDir ) and pathListDir ( modDir ) or {} ) do
            if file:find ( "%.txd$" ) or file:find ( "%.dff$" ) then
                table.insert ( files, modDir.."/"..file )
            end
        end
    end
    table.sort ( files )
    return files
end

--[[
    meta.xml has one line for all .txd files and one for all .dff files. With a line for each file, a single one that was
    renamed or deleted kept the whole resource from loading.
    MTA only looks for new files when meta.xml has changed, so the "models" of the info line tell which files it knows.
    Returns true if something had to be changed. It still has to be saved then.
]]
local function updateMeta ( )
    local files = getModFiles ( )
    local list = table.concat ( files, "|" )
    local models = #files > 0 and md5 ( list ) or "none"
    -- A line without any file is an error for MTA.
    local missing = { ["**/*.txd"] = list:find ( ".txd", 1, true ) ~= nil, ["**/*.dff"] = list:find ( ".dff", 1, true ) ~= nil }
    local hasWindow, changed = false, false
    
    for _,node in ipairs ( xmlNodeGetChildren ( meta ) ) do
        local name, src = xmlNodeGetName ( node ), xmlNodeGetAttribute ( node, "src" ) or ""
        if name == "info" and xmlNodeGetAttribute ( node, "models" ) ~= models then
            xmlNodeSetAttribute ( node, "models", models )
            changed = true
        elseif src == "gui_c.lua" then
            hasWindow = true
        elseif name == "file" and missing[src] then
            missing[src] = false
        elseif name == "file" and ( src:find ( "%.txd$" ) or src:find ( "%.dff$" ) ) then
            xmlDestroyNode ( node )
            changed = true
        end
    end
    
    for src,isMissing in pairs ( missing ) do
        if isMissing then
            xmlNodeSetAttribute ( xmlCreateChild ( meta, "file" ), "src", src )
            changed = true
        end
    end
    
    -- Older versions wrote their own copy of meta.xml back when they stopped, which removed the F4 window from it.
    if not hasWindow then
        local node = xmlCreateChild ( meta, "script" )
        xmlNodeSetAttribute ( node, "src", "gui_c.lua" )
        xmlNodeSetAttribute ( node, "type", "client" )
        changed = true
    end
    
    return changed
end

-- Finds out which model each file is for
local function findMods ( )
    local types = {
        vehicles = { mods = vehicleMods, models = validVehicleModels },
        weapons = { mods = weaponMods, models = validWeaponModels },
        skins = { mods = skinMods, models = validPedModels }
    }
    for _,path in ipairs ( getModFiles ( ) ) do
        local modDir, name = path:match ( "^(%a+)/(.+)%.%a+$" )
        if name then
            local model = types[modDir].models[name:lower ( )] or modDir == "vehicles" and getVehicleModelFromName ( name )
            if model then
                types[modDir].mods[name] = model
            else
                outputDebugString ( "modloader: "..path.." isn't used, the game has nothing with that name.", 2 )
            end
        end
    end
end

-- For other resources: which vehicle models look different, { [model ID] = true }
function getModdedVehicles ( )
    local models = {}
    for _,model in pairs ( vehicleMods ) do
        models[model] = true
    end
    return models
end

addEventHandler ( "onResourceStart", resourceRoot, function ( )
    setTimer ( function ( )
        if updateMeta ( ) then
            outputDebugString ( "modloader: The files have changed. Restarting to load them.." )
            restartResource ( )
            
            return true
        end
        
        findMods ( )
        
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
    updateMeta ( )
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