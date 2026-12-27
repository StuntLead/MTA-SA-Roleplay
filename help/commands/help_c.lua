--[[
* ***********************************************************************************************************************
* Copyright (c) 2015 OwlGaming Community - All Rights Reserved
* All rights reserved. This program and the accompanying materials are private property belongs to OwlGaming Community
* Unauthorized copying of this file, via any medium is strictly prohibited
* Proprietary and confidential
* ***********************************************************************************************************************
]]

local myWindow = nil
local loading = nil
local windowWidth = 800
local tabPanel, tabCommands
function bindKeys()
	bindKey("F1", "down", F1RPhelp)
end
addEventHandler("onClientResourceStart", resourceRoot, bindKeys)

local gui = { reportWindow = {} }

local perms = {
	[0] = "Player",
	[1] = "Trial Admin",
	[2] = "Admin",
	[3] = "Senior Admin",
	[4] = "Lead Admin",
	[5] = "Head Admin",
	[11] = "Supporter",
	[21] = "VCT Member",
	[31] = "Mapper",
	[41] = "Scripter",
}

function getPermIDFromName(name)
	for i, perm in pairs(perms) do
		if perm == name then
			return i
		end
	end
	return 0
end

function F1RPhelp( key, keyState )
	if getElementData(localPlayer, "loggedin") ~= 1 then return false end
	if not myWindow then
		triggerEvent( 'hud:blur', resourceRoot, 6, false, 0.5, nil )
		showCursor( true )
		local xmlExplained = xmlLoadFile( "commands/whatisroleplaying.xml" )
		local xmlOverview = xmlLoadFile( "commands/overview.xml" )
		local xmlRules = xmlLoadFile( "commands/rules.xml" )

		windowWidth = math.max(800, math.min(1000, (guiGetScreenSize()) - 20)) -- wider when it fits, so more of the commands can be read
		myWindow = guiCreateWindow ( 0, 0, windowWidth, 600, "OwlGaming - Help Center", false )
		exports.global:centerWindow(myWindow)
		guiWindowSetSizable(myWindow, false)
		tabPanel = guiCreateTabPanel ( 0, 0.04, 1, 0.95, true, myWindow )

		gui.reportWindow.main = guiCreateTab( "Report Center", tabPanel )
        -- draw the upper part of the tab.
        populateReportCenter()


		tabCommands = guiCreateTab( "Commands & Controls Help", tabPanel )
		createCommandsTab(tabCommands)

		local tabRules = guiCreateTab( "Server Rules", tabPanel )
		--[[local memoRules = guiCreateMemo (  0.02, 0.02, 0.96, 0.96, getElementData(getResourceRootElement(getResourceFromName("account-system")), "rules:text") or "Error fetching rules...", true, tabRules )
		guiMemoSetReadOnly(memoRules, true)]]
		
		local browserRules = guiCreateBrowser(0.02, 0.02, 0.96, 0.96, false, false, true, tabRules)
		local browser = guiGetBrowser(browserRules)
		
		addEventHandler("onClientBrowserCreated", browser, function()
			if isBrowserDomainBlocked("docs.owlgaming.net") or isBrowserDomainBlocked("media.readthedocs.org") then
				requestBrowserDomains({"docs.owlgaming.net", "media.readthedocs.org"}, false, function(accepted, newDomains)
					loadBrowserURL(source, "http://docs.owlgaming.net/")
				end)
			else
				loadBrowserURL(source, "http://docs.owlgaming.net/")
			end
		end)

		local tabExplained = guiCreateTab( "Roleplay Explained", tabPanel )
		local memoExplained = guiCreateMemo ( 0.02, 0.02, 0.96, 0.96, xmlNodeGetValue( xmlExplained ), true, tabExplained )
		guiMemoSetReadOnly(memoExplained, true)

		local tabOverview = guiCreateTab( "Roleplay Overview", tabPanel )
		local memoOverview = guiCreateMemo ( 0.02, 0.02, 0.96, 0.96, xmlNodeGetValue( xmlOverview ), true, tabOverview )
		guiMemoSetReadOnly(memoOverview, true)

		xmlUnloadFile( xmlRules )
		xmlUnloadFile( xmlExplained )
		xmlUnloadFile( xmlOverview )


		local tabMantis = guiCreateTab( "Bug Reporter", tabPanel )
		local browserMantis = guiCreateBrowser(0.02, 0.02, 0.96, 0.96, false, false, true, tabMantis)
		local mantisBrowser = guiGetBrowser(browserMantis)
		
		addEventHandler("onClientBrowserCreated", mantisBrowser, function()
			if isBrowserDomainBlocked("bugs.owlgaming.net") then
				requestBrowserDomains({"bugs.owlgaming.net"}, false, function(accepted, newDomains)
					--[[ The reason I don't use source here on the loadBrowser is that the source of this callback isn't the browser
					so to prevent the warning and the hassle of the user reopening the UI I just target the browser directly.]] 
					loadBrowserURL(mantisBrowser, "http://bugs.owlgaming.net/")
				end)
			else
				loadBrowserURL(source, "http://bugs.owlgaming.net/")
			end
		end)

		-- this is to prevent binds while typing.
		addEventHandler("onClientGUIFocus", myWindow, function()
			guiSetInputEnabled( true )
		end)
		addEventHandler("onClientGUIBlur", myWindow, function()
			guiSetInputEnabled( false )
		end)

		triggerEvent("hud:convertUI", localPlayer, myWindow)
	else
		closeF1RPhelp()
	end
end
addEvent("viewF1Help", true)
addEventHandler("viewF1Help", getRootElement(), F1RPhelp)
addCommandHandler('report', F1RPhelp)

local function checkReportLength()
	guiSetText(gui.reportWindow.memo_details_desc, "Length: " .. string.len(tostring(guiGetText(gui.reportWindow.memo_details)))-1 .. "/150")

	if (tonumber(string.len(tostring(guiGetText(gui.reportWindow.memo_details))))-1>150) then
		guiLabelSetColor(gui.reportWindow.memo_details_desc, 255, 0, 0)
		return false
	elseif (tonumber(string.len(tostring(guiGetText(gui.reportWindow.memo_details))))-1<3) then
		guiLabelSetColor(gui.reportWindow.memo_details_desc, 255, 0, 0)
		return false
	elseif (tonumber(string.len(tostring(guiGetText(gui.reportWindow.memo_details))))-1>130) then
		guiLabelSetColor(gui.reportWindow.memo_details_desc, 255, 255, 0)
		return true
	else
		guiLabelSetColor(gui.reportWindow.memo_details_desc,0, 255, 0)
		return true
	end
end

local function canISubmit()
	if checkReportLength() then
		local reportnum = getElementData( localPlayer, "reportNum")
		if reportnum then
			return false
		else
			guiSetEnabled(gui.reportWindow.btn_submit, true)
			return true
		end
	else
		guiSetEnabled(gui.reportWindow.btn_submit, false)
		return false
	end
end

local reportedPlayer = nil
local function checkNameExists()
	local found = nil
	local count = 0
	local text = guiGetText(gui.reportWindow.edit_player)
	if text and #text > 0 then
		local players = getElementsByType("player")
		if tonumber(text) then
			local id = tonumber(text)
			for key, value in ipairs(players) do
				if getElementData( value, 'loggedin' ) == 1 and getElementData(value, "playerid") == id then
					found = value
					count = 1
					break
				end
			end
		else
			for key, value in ipairs(players) do
				if getElementData( value, 'loggedin' ) == 1 then
					local username = string.lower(tostring(getPlayerName(value)))
					if string.find(username, string.lower(text)) then
						count = count + 1
						found = value
						break
					end
				end
			end
		end
	end

	if (count>1) then
		guiSetText(gui.reportWindow.label_player_desc, "Multiple Found - Will take yourself to submit.")
		guiLabelSetColor(gui.reportWindow.label_player_desc, 255, 255, 0)
	elseif (count==1) then
		guiSetText(gui.reportWindow.label_player_desc, "Player Found: " .. getPlayerName(found) .. " (ID #" .. getElementData(found, "playerid") .. ")")
		guiLabelSetColor(gui.reportWindow.label_player_desc, 0, 255, 0)
		reportedPlayer = found
	elseif (count==0) then
		guiSetText(gui.reportWindow.label_player_desc, "Player not found - Will take yourself to submit.")
		guiLabelSetColor(gui.reportWindow.label_player_desc, 255, 0, 0)
	end
end

function populateReportCenter( submited )
	if gui.reportWindow.topPanel and isElement(gui.reportWindow.topPanel) then
		destroyElement( gui.reportWindow.topPanel )
		gui.reportWindow.topPanel = nil
	end

	local margin = 20
	gui.reportWindow.topPanel = guiCreateScrollPane(10+margin+(windowWidth-800)/2, 8+margin, 762, 454, false, gui.reportWindow.main)
	local pending_report = getElementData( localPlayer, "reportNum")
	if submited then
		local l = guiCreateLabel ( 0, 0, 1, 1, "Thank you for submitting your report. Please allow us a couple of minutes to reach back to you.", true, gui.reportWindow.topPanel )
		guiLabelSetVerticalAlign( l, 'center' )
		guiLabelSetHorizontalAlign( l, 'center' )
		exports.global:playSoundSuccess()
	elseif pending_report then
		local l = guiCreateLabel ( 0, 0, 1, 1, "Your report ID #" .. (pending_report[8] or "").. " is still pending.\nPlease wait or type /er to close this report before submitting another one.", true, gui.reportWindow.topPanel )
		guiLabelSetVerticalAlign( l, 'center' )
		guiLabelSetHorizontalAlign( l, 'center' )
	else
		gui.reportWindow.label_type = guiCreateLabel(23, 22, 351, 22, "What are you reporting about?", false, gui.reportWindow.topPanel)
        guiSetFont(gui.reportWindow.label_type, "default-bold-small")

        gui.reportWindow.combo_type = guiCreateComboBox(23, 44, 351, 27, "Report type", false, gui.reportWindow.topPanel)
        local reportTypes = exports.report:getReportTypes()
        for key, value in ipairs( reportTypes ) do
			guiComboBoxAddItem(gui.reportWindow.combo_type, value[1])
		end
		exports.global:guiComboBoxAdjustHeight( gui.reportWindow.combo_type, #reportTypes )

		gui.reportWindow.label_type_desc = guiCreateLabel(390, 22, 347, 49, "", false, gui.reportWindow.topPanel)
        guiLabelSetHorizontalAlign(gui.reportWindow.label_type_desc, "center", true)
        guiLabelSetVerticalAlign(gui.reportWindow.label_type_desc, "center")

        gui.reportWindow.label_details = guiCreateLabel(23, 81, 351, 22, "Please add any details that might help us help you:", false, gui.reportWindow.topPanel)
        guiSetFont(gui.reportWindow.label_details, "default-bold-small")

        gui.reportWindow.memo_details = guiCreateMemo(23, 109, 714, 139, "", false, gui.reportWindow.topPanel)
        --guiSetEnabled( gui.reportWindow.memo_details, false )
        addEventHandler("onClientGUIChanged", gui.reportWindow.memo_details, canISubmit, false )

        gui.reportWindow.memo_details_desc = guiCreateLabel(454, 252, 273, 25, "", false, gui.reportWindow.topPanel)
        guiSetFont(gui.reportWindow.memo_details_desc, "default-bold-small")
        guiLabelSetHorizontalAlign(gui.reportWindow.memo_details_desc, "right", false)

        gui.reportWindow.label_player = guiCreateLabel(23, 265, 351, 22, "Player you wish to report (Optional):", false, gui.reportWindow.topPanel)
        guiSetFont(gui.reportWindow.label_player, "default-bold-small")

        gui.reportWindow.edit_player = guiCreateEdit(23, 287, 351, 34, "Player Partial Name / ID", false, gui.reportWindow.topPanel)
        addEventHandler("onClientGUIChanged", gui.reportWindow.edit_player, checkNameExists, false)

        gui.reportWindow.label_player_desc = guiCreateLabel(390, 287, 347, 34, "", false, gui.reportWindow.topPanel)
        guiSetFont(gui.reportWindow.label_player_desc, "default-bold-small")
        guiLabelSetVerticalAlign(gui.reportWindow.label_player_desc, "center")

        gui.reportWindow.btn_submit = guiCreateButton(23, 343, 143, 34, "Submit", false, gui.reportWindow.topPanel)
        guiSetAlpha(gui.reportWindow.btn_submit, 0.50)
        guiSetEnabled( gui.reportWindow.btn_submit, canISubmit() )

        addEventHandler("onClientGUIClick", gui.reportWindow.topPanel, function()
        	if source == gui.reportWindow.edit_player then
				guiSetText( source,"" )
			elseif source == gui.reportWindow.btn_submit then
				if checkReportLength() then
					triggerServerEvent("clientSendReport", localPlayer, reportedPlayer or localPlayer, guiGetText(gui.reportWindow.memo_details), (guiComboBoxGetSelected(gui.reportWindow.combo_type)+1))
					populateReportCenter( true )
					reportedPlayer = nil
				end
			end
		end )
		
		triggerEvent("hud:convertUI", localPlayer, gui.reportWindow.btn_submit)
	end
end

function togF1Menu(state)
	if myWindow and isElement(myWindow) then
		guiSetEnabled(myWindow, state)
	end
end

function closeF1RPhelp()
	if myWindow and isElement(myWindow) and not loading then
		destroyElement(myWindow)
		myWindow = nil
		showCursor(false)
		closeNewCommand()
		guiSetInputEnabled( false )
		triggerEvent( 'hud:blur', resourceRoot, 'off' )
	end
end

local gui = {}
-- Without a command it makes a new one
function openNewCommand(command)
	command = command or {}
	local id, cmd, key, ex = command.id, command.command, command.key, command.text
	local perm = perms[command.permission] or "Player"
	local currentCate = Commands.CATEGORIES[command.category] or getSelectedCategoryName()
	closeNewCommand()
	togF1Menu(false)
	exports.global:playSoundSuccess()
	local w, h = 500, 225
	gui.wNewStation = guiCreateStaticImage(0, 0, w, h, ":resources/window_body.png", false)
	exports.global:centerWindow(gui.wNewStation)
	local margin = 20
	local lineH = 25
	local lineH2 = lineH
	local col1 = 100
	gui.l1 = guiCreateLabel(margin, margin, w-margin*2, lineH, "CREATE A NEW COMMAND", false, gui.wNewStation)
	guiSetFont(gui.l1, "default-bold-small")
	guiLabelSetHorizontalAlign(gui.l1, "center", true)
	guiLabelSetVerticalAlign(gui.l1, "center", true)

	gui.l5 = guiCreateLabel(margin, margin+lineH2, col1, lineH, "Category:", false, gui.wNewStation)
	guiSetFont(gui.l5, "default-bold-small")
	guiLabelSetVerticalAlign(gui.l5, "center", true)
	gui.eCate = guiCreateComboBox(margin+col1, margin+lineH2, w-margin*2-col1, lineH, currentCate, false, gui.wNewStation)
	for i, cateName in ipairs(Commands.CATEGORIES) do
		guiComboBoxAddItem(gui.eCate, cateName)
	end
	exports.global:guiComboBoxAdjustHeight(gui.eCate, 5)

	lineH2 = lineH2 + lineH

	gui.l6 = guiCreateLabel(margin, margin+lineH2, col1, lineH, "Permission:", false, gui.wNewStation)
	guiSetFont(gui.l6, "default-bold-small")
	guiLabelSetVerticalAlign(gui.l6, "center", true)
	gui.ePerm = guiCreateComboBox(margin+col1, margin+lineH2, w-margin*2-col1, lineH, perm or "Player", false, gui.wNewStation)
	local count = 0
	for i, permName in pairs(perms) do
		guiComboBoxAddItem(gui.ePerm, permName)
		count = count + 1
	end
	exports.global:guiComboBoxAdjustHeight(gui.ePerm, 5)

	lineH2 = lineH2 + lineH

	gui.l2 = guiCreateLabel(margin, margin+lineH2, col1, lineH, "Command Name:", false, gui.wNewStation)
	guiSetFont(gui.l2, "default-bold-small")
	guiLabelSetVerticalAlign(gui.l2, "center", true)
	gui.eName = guiCreateEdit(margin+col1, margin+lineH2, w-margin*2-col1, lineH, cmd or "", false, gui.wNewStation)

	lineH2 = lineH2 + lineH

	gui.l3 = guiCreateLabel(margin, margin+lineH2, col1, lineH, "Hotkey (if any):", false, gui.wNewStation)
	guiSetFont(gui.l3, "default-bold-small")
	guiLabelSetVerticalAlign(gui.l3, "center", true)
	gui.eKey = guiCreateEdit(margin+col1, margin+lineH2, w-margin*2-col1, lineH, key or "", false, gui.wNewStation)

	lineH2 = lineH2 + lineH

	gui.l4 = guiCreateLabel(margin, margin+lineH2, col1, lineH, "Explanation:", false, gui.wNewStation)
	guiSetFont(gui.l4, "default-bold-small")
	guiLabelSetVerticalAlign(gui.l4, "center", true)
	gui.eEx = guiCreateEdit(margin+col1, margin+lineH2, w-margin*2-col1, lineH, ex or "", false, gui.wNewStation)

	lineH2 = lineH2 + lineH



	local buttons = 3
	local buttonW = (w-margin*2)/buttons
	gui.bOk = guiCreateButton(margin, margin+lineH/2+lineH2, buttonW , lineH, id and "Save" or "Create",false,gui.wNewStation)
	guiSetFont(gui.bOk, buyNew and "default-small" or "default-bold-small")
	addEventHandler("onClientGUIClick", gui.bOk, function()
		if source == gui.bOk then
			exports.global:playSoundCreate()
			local cate1 = guiComboBoxGetItemText(gui.eCate, guiComboBoxGetSelected ( gui.eCate )) or currentCate
			cate1 = Commands.getCategoryID(cate1) or Commands.getCategoryID(currentCate)
			local perm1 = guiComboBoxGetItemText(gui.ePerm, guiComboBoxGetSelected ( gui.ePerm )) or perm or "Player"
			perm1 = getPermIDFromName(perm1)
			local cmd1 = guiGetText(gui.eName)
			local key1 = guiGetText(gui.eKey)
			local ex1 = guiGetText(gui.eEx)
			triggerServerEvent("saveCommand", localPlayer, {id, cate1, perm1, cmd1, key1, ex1})
			--loading = true
			closeNewCommand()
		end
	end)

	gui.bDel = guiCreateButton(margin+buttonW, margin+lineH/2+lineH2, buttonW , lineH, "Delete",false,gui.wNewStation)
	guiSetFont(gui.bDel, "default-bold-small")
	addEventHandler("onClientGUIClick", gui.bDel, function()
		if source == gui.bDel then
			triggerServerEvent("deleteCommand", localPlayer, id)
			--loading = true
			closeNewCommand()
		end
	end)
	if not id then
		guiSetEnabled(gui.bDel, false)
	end

	gui.bClose1 = guiCreateButton(margin+buttonW*2, margin+lineH/2+lineH2, buttonW , lineH, "Cancel",false,gui.wNewStation)
	guiSetFont(gui.bClose1, "default-bold-small")
	addEventHandler("onClientGUIClick", gui.bClose1, function()
		if source == gui.bClose1 then
			closeNewCommand()
		end
	end)

	showCursor(true)
	guiSetInputEnabled(true)
end


function closeNewCommand()
	if gui.wNewStation and isElement(gui.wNewStation) then
		destroyElement(gui.wNewStation)
		gui.wNewStation = nil
		togF1Menu(true)
		--showCursor(true)
		guiSetInputEnabled(false)
	end
end

function canEditCmds()
	return exports.integration:isPlayerTrialAdmin(localPlayer) -- the server only takes changes from them
end

-- While you type in the search box, the key F1 doesn't reach its bind. It should still close the window.
addEventHandler("onClientKey", root, function(key, isPressed)
	if key == "F1" and isPressed and myWindow and guiGetInputEnabled() and guiGetSelectedTab(tabPanel) == tabCommands and guiGetEnabled(myWindow) then
		cancelEvent()
		closeF1RPhelp()
	end
end)
