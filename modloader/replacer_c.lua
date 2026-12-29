local allowCollisions = false -- Change this to true if you want to enable custom collisions! Please note that his might be unstable on some clients though!
local maxVehicles = 10 -- This represents the maximum amount of vehicles to be replaced again for it's custom collision. More vehicles means more lagg, less vehicles means more time.





----------------------------------------------------------------------------------------------------
----------------------------------------------------------------------------------------------------
----------------------------------------------------------------------------------------------------

loadedVehicleElements = loadedVehicleElements or {}

function loadMod ( modDir, file, model )
    local txdFile = modDir.."/"..file..".txd"
    local dffFile = modDir.."/"..file..".dff"
    
    if modDir == "vehicles" and loadedVehicleElements[model] then
        if isElement ( loadedVehicleElements[model].dff ) then destroyElement ( loadedVehicleElements[model].dff ) end
        if isElement ( loadedVehicleElements[model].txd ) then destroyElement ( loadedVehicleElements[model].txd ) end
        loadedVehicleElements[model] = nil
    end

    local loadedTXD = nil
    local loadedDFF = nil

    if fileExists ( txdFile ) then
        outputConsole ( "Replaced TXD for "..modDir.." "..file.." on ID "..tostring(model) )
        loadedTXD = engineLoadTXD ( txdFile )
        if loadedTXD then
            engineImportTXD ( loadedTXD, model )
        end
    end
    
    if fileExists ( dffFile ) then
        outputConsole ( "Replaced DFF for "..modDir.." "..file.." on ID "..tostring(model) )
        loadedDFF = engineLoadDFF ( dffFile, model )
        if loadedDFF then
            engineReplaceModel ( loadedDFF, model )
        end
    end

    if modDir == "vehicles" then
        loadedVehicleElements[model] = { txd = loadedTXD, dff = loadedDFF }
    end
end

function unloadMod ( model )
    engineRestoreModel ( model )
    if loadedVehicleElements[model] then
        if isElement ( loadedVehicleElements[model].dff ) then destroyElement ( loadedVehicleElements[model].dff ) end
        if isElement ( loadedVehicleElements[model].txd ) then destroyElement ( loadedVehicleElements[model].txd ) end
        loadedVehicleElements[model] = nil
    end
    outputConsole ( "Restored model on ID "..tostring(model) )
end



----------------------------------------------------------------------------------------------------
-- Every player can turn the replaced vehicles off and on for themselves, in the F4 window (gui_c.lua)
----------------------------------------------------------------------------------------------------

local SETTINGS_FILE = "@vehicle_mods.xml" -- the vehicles that this player turned off
local SWITCH_INTERVAL = 100 -- ms between two vehicles, the game would freeze for seconds with all of them at once

vehicleMods = {} -- [file name] = model ID, all vehicles that the server replaces
local disabledVehicles = {} -- [file name] = true
local switchTimer = nil

local function loadSettings ( )
    local xml = fileExists ( SETTINGS_FILE ) and xmlLoadFile ( SETTINGS_FILE )
    if xml then
        for _,node in ipairs ( xmlNodeGetChildren ( xml ) ) do
            disabledVehicles[xmlNodeGetAttribute ( node, "name" )] = true
        end
        xmlUnloadFile ( xml )
    end
end

local function saveSettings ( )
    local xml = xmlCreateFile ( SETTINGS_FILE, "disabled_vehicles" )
    if xml then
        for file in pairs ( disabledVehicles ) do
            xmlNodeSetAttribute ( xmlCreateChild ( xml, "vehicle" ), "name", file )
        end
        xmlSaveFile ( xml )
        xmlUnloadFile ( xml )
    end
end

function isVehicleModEnabled ( file )
    return not disabledVehicles[file]
end

function isVehicleModLoaded ( file )
    return loadedVehicleElements[vehicleMods[file]] ~= nil
end

-- For other resources: whether this player sees the vehicle of the Modloader for this model at the moment
function isVehicleModelReplaced ( model )
    return loadedVehicleElements[model] ~= nil
end

local function switchNextVehicle ( )
    for file,model in pairs ( vehicleMods ) do
        if isVehicleModEnabled ( file ) ~= isVehicleModLoaded ( file ) then
            if isVehicleModEnabled ( file ) then
                loadMod ( "vehicles", file, model )
            else
                unloadMod ( model )
            end
            
            if updateVehicleModList then
                updateVehicleModList ( )
            end
            return
        end
    end
    
    killTimer ( switchTimer )
    switchTimer = nil
end

local function switchVehicles ( )
    if not switchTimer then
        switchTimer = setTimer ( switchNextVehicle, SWITCH_INTERVAL, 0 )
    end
end

function setVehicleModEnabled ( file, enabled )
    disabledVehicles[file] = not enabled or nil
    saveSettings ( )
    switchVehicles ( )
end

function setAllVehicleModsEnabled ( enabled )
    for file in pairs ( vehicleMods ) do
        disabledVehicles[file] = not enabled or nil
    end
    saveSettings ( )
    switchVehicles ( )
end

-- Two files can be for the same vehicle, such as copcarla and police_la. Only one of them can be used.
local function getOneModPerVehicle ( replacedVehicles )
    local files, usedModels, result = {}, {}, {}
    for file in pairs ( replacedVehicles ) do
        table.insert ( files, file )
    end
    table.sort ( files )
    for _,file in ipairs ( files ) do
        local model = replacedVehicles[file]
        if not usedModels[model] then
            usedModels[model] = true
            result[file] = model
        end
    end
    return result
end



function replaceVehicleCollisions ( replacedVehicles )
    local totalReplaces = table.size ( replacedVehicles )
    local models = {}
    local vehicles = {}
    local num = 1
    
    
    
    for file,model in pairs ( replacedVehicles ) do
        table.insert ( models, {file,model} )
    end
    
    
    
    function replace ( vehicle, file, model )
        if isVehicleModEnabled ( file ) then
            loadMod ( "vehicles", file, model )
        end
        
        destroyElement ( vehicle )
    end
    
    
    
    setTimer ( function ( )
        local posX, posY, posZ = getElementPosition ( localPlayer )
        local rotZ = math.rad ( -getPedRotation ( localPlayer ) )
        posX = posX + ( math.sin ( rotZ ) * 10 )
        posY = posY + ( math.cos ( rotZ ) * 10 )
        
        local vehicle = createVehicle ( models[num][2], posX, posY, posZ )
        setElementCollisionsEnabled ( vehicle, false )
        setVehicleDamageProof ( vehicle, true )
        setElementAlpha ( vehicle, 0 )
        setVehicleGravity ( vehicle, 0, 0, 0 )
        table.insert ( vehicles, vehicle )
        
        setTimer ( replace, 3000, 1, vehicle, models[num][1], models[num][2] )
        
        num = num+1
    end, 30*maxVehicles, totalReplaces )
    
    return true
end



function table.size ( tab )
    local length = 0
    
    for _ in pairs ( tab ) do
        length = length + 1
    end
    
    return length
end



addEventHandler ( "onClientResourceStart", resourceRoot, function ( )
    setTimer ( function ( )
        outputDebugString ( "modloader client: Finished downloading, requesting server for mods." )
        triggerServerEvent ( "requestReplacements", localPlayer )
    end, 1000, 1 )
end )



addEvent ( "replaceModels", true )
addEventHandler ( "replaceModels", root, function ( replacedVehicles, replacedWeapons, replacedSkins )
    outputDebugString ( "modloader client: Replacing mods! #vehicles:"..tostring(table.size(replacedVehicles)).." | #weapons:"..tostring(table.size(replacedWeapons)).." | #skins:"..tostring(table.size(replacedSkins)) )
    
    -- Vehicles
    vehicleMods = getOneModPerVehicle ( replacedVehicles )
    loadSettings ( )
    if allowCollisions and next ( vehicleMods ) then
        replaceVehicleCollisions ( vehicleMods )
    else
        switchVehicles ( )
    end

    -- Weapons
    for modelName,modelID in pairs ( replacedWeapons ) do
        loadMod ( "weapons", modelName, modelID )
    end
    
    -- Peds
    for modelName,modelID in pairs ( replacedSkins ) do
        loadMod ( "skins", modelName, modelID )
    end

    if fillVehicleModList then
        fillVehicleModList ( )
    end
end )