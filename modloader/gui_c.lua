-- The F4 window: shows which vehicles are replaced, and turns them off or on.
-- It only changes what this player sees. The switching itself is in replacer_c.lua.

local WINDOW_WIDTH, WINDOW_HEIGHT = 520, 430
local MARGIN = 15
local GREEN, RED, YELLOW = { 80, 220, 80 }, { 235, 90, 80 }, { 255, 194, 14 }

local gui = {}
local rows = {} -- [row] = file name

local function getName ( file )
    return getVehicleNameFromModel ( vehicleMods[file] ) or file
end

local function getStatus ( file )
    local enabled, loaded = isVehicleModEnabled ( file ), isVehicleModLoaded ( file )
    if enabled ~= loaded then
        return enabled and "Turning on..." or "Turning off...", YELLOW
    elseif enabled then
        return "Enabled", GREEN
    end
    return "Disabled", RED
end

local function getSelectedFile ( )
    return rows[guiGridListGetSelectedItem ( gui.list )]
end

local function updateButtons ( )
    local file = getSelectedFile ( )
    guiSetEnabled ( gui.switch, file ~= nil )
    guiSetText ( gui.switch, ( file and not isVehicleModEnabled ( file ) ) and "Enable" or "Disable" )
end

-- Only the status, so the selected row and the scroll bar stay where they are.
function updateVehicleModList ( )
    if not gui.window then
        return
    end

    local total, enabled = 0, 0
    for row, file in pairs ( rows ) do
        local text, color = getStatus ( file )
        guiGridListSetItemText ( gui.list, row, gui.status, text, false, false )
        guiGridListSetItemColor ( gui.list, row, gui.status, unpack ( color ) )
        total = total + 1
        enabled = enabled + ( isVehicleModEnabled ( file ) and 1 or 0 )
    end

    guiSetText ( gui.info, total == 0 and "No vehicles are replaced."
        or total .. " vehicles are replaced: " .. enabled .. " enabled, " .. total - enabled .. " disabled." )
    guiSetEnabled ( gui.enableAll, enabled < total )
    guiSetEnabled ( gui.disableAll, enabled > 0 )
    updateButtons ( )
end

function fillVehicleModList ( )
    if not gui.window then
        return
    end

    local files = {}
    for file in pairs ( vehicleMods ) do
        table.insert ( files, file )
    end
    table.sort ( files, function ( a, b )
        return getName ( a ) < getName ( b )
    end )

    rows = {}
    guiGridListClear ( gui.list )
    for _, file in ipairs ( files ) do
        local row = guiGridListAddRow ( gui.list, getName ( file ), file, tostring ( vehicleMods[file] ), "" )
        rows[row] = file
    end
    updateVehicleModList ( )
end

local function switchSelected ( )
    local file = getSelectedFile ( )
    if file then
        setVehicleModEnabled ( file, not isVehicleModEnabled ( file ) )
        updateVehicleModList ( )
    end
end

local function switchAll ( enabled )
    setAllVehicleModsEnabled ( enabled )
    updateVehicleModList ( )
end

local function closeWindow ( )
    destroyElement ( gui.window )
    gui, rows = {}, {}
    showCursor ( false )
end

local function openWindow ( )
    local screenWidth, screenHeight = guiGetScreenSize ( )
    local width = WINDOW_WIDTH - MARGIN * 2

    gui.window = guiCreateWindow ( ( screenWidth - WINDOW_WIDTH ) / 2, ( screenHeight - WINDOW_HEIGHT ) / 2, WINDOW_WIDTH, WINDOW_HEIGHT, "Replaced vehicles", false )
    guiWindowSetSizable ( gui.window, false )

    gui.info = guiCreateLabel ( MARGIN, 28, width, 18, "", false, gui.window )

    gui.list = guiCreateGridList ( MARGIN, 52, width, 300, false, gui.window )
    guiGridListAddColumn ( gui.list, "Vehicle", 0.36 )
    guiGridListAddColumn ( gui.list, "File", 0.23 )
    guiGridListAddColumn ( gui.list, "ID", 0.11 )
    gui.status = guiGridListAddColumn ( gui.list, "Status", 0.23 )
    guiGridListSetSortingEnabled ( gui.list, false )

    local buttonWidth = ( width - 3 * 10 ) / 4
    local function createButton ( index, text )
        return guiCreateButton ( MARGIN + ( index - 1 ) * ( buttonWidth + 10 ), 364, buttonWidth, 32, text, false, gui.window )
    end
    gui.switch = createButton ( 1, "Disable" )
    gui.enableAll = createButton ( 2, "Enable all" )
    gui.disableAll = createButton ( 3, "Disable all" )
    gui.close = createButton ( 4, "Close (F4)" )

    local hint = guiCreateLabel ( MARGIN, 402, width, 18, "Double-clicking works too. Disabled vehicles look like the original ones. Only you see the change.", false, gui.window )
    guiLabelSetColor ( hint, 170, 170, 170 )
    guiSetFont ( hint, "default-small" )

    addEventHandler ( "onClientGUIClick", gui.list, updateButtons, false )
    addEventHandler ( "onClientGUIDoubleClick", gui.list, switchSelected, false )
    addEventHandler ( "onClientGUIClick", gui.switch, switchSelected, false )
    addEventHandler ( "onClientGUIClick", gui.enableAll, function ( ) switchAll ( true ) end, false )
    addEventHandler ( "onClientGUIClick", gui.disableAll, function ( ) switchAll ( false ) end, false )
    addEventHandler ( "onClientGUIClick", gui.close, closeWindow, false )

    showCursor ( true )
    fillVehicleModList ( )
end

local function toggleWindow ( )
    if gui.window then
        closeWindow ( )
    elseif getElementData ( localPlayer, "loggedin" ) == 1 then
        openWindow ( )
    end
end

bindKey ( "F4", "down", toggleWindow )
addCommandHandler ( "vehmods", toggleWindow )
addCommandHandler ( "vmods", toggleWindow )
