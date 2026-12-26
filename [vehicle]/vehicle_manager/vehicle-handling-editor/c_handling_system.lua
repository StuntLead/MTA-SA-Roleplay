local realVeh = nil

function math.round(number, decimals, method)
    decimals = decimals or 0
    local factor = 10 ^ decimals
    if (method == "ceil" or method == "floor") then return math[method](number * factor) / factor
    else return tonumber(("%."..decimals.."f"):format(number)) end
end

function playError()
	playSoundFrontEnd(4)
end

local statsWindow

-- mode 0 edits all vehicles of this kind, 1 edits only this vehicle, 2 shows the values to a customer of a car shop.
function createHandlingWindow(mode)
	local vehicle = getPedOccupiedVehicle(localPlayer)
	if not vehicle or not mode then
		return false
	end

	if mode == 2 then
		showVehicleStats(vehicle)
	else
		openHandlingEditor(vehicle, mode)
	end
end
addEvent("veh-manager:handling:edithandling", true)
addEventHandler("veh-manager:handling:edithandling", localPlayer, createHandlingWindow)

function showVehicleStats(vehicle)
	closeHandlingWindows()

	local _, screenHeight = guiGetScreenSize()
	local width, height = 400, 400
	statsWindow = guiCreateWindow(0, screenHeight - height, width, height, "Vehicle Stats - " .. exports.global:getVehicleName(vehicle), false)
	guiWindowSetMovable(statsWindow, false)
	guiWindowSetSizable(statsWindow, false)

	local list = guiCreateGridList(0, 0.05, 1, 0.875, true, statsWindow)
	guiGridListSetSortingEnabled(list, false)
	guiGridListAddColumn(list, "Name", 0.73)
	guiGridListAddColumn(list, "Value", 0.2)
	local values = Handling.read(vehicle)
	for _, value in ipairs(handlingValues) do
		local row = guiGridListAddRow(list)
		guiGridListSetItemText(list, row, 1, value[1], false, false)
		guiGridListSetItemText(list, row, 2, tostring(math.round(values[value.ref], 2)), false, false)
	end
	local row = guiGridListAddRow(list)
	guiGridListSetItemText(list, row, 1, "Drive Type", false, false)
	guiGridListSetItemText(list, row, 2, values.driveType, false, false)

	local closeButton = guiCreateButton(0.01, 0.925, 0.2, 0.05, "Close", true, statsWindow)
	addEventHandler("onClientGUIClick", closeButton, function(button)
		if button == "left" then
			closeHandlingWindows()
		end
	end, false)

	exports.social:showCursor(false)
end

function closeHandlingWindows()
	if statsWindow and isElement(statsWindow) then
		destroyElement(statsWindow)
	end
	statsWindow = nil
	closeHandlingEditor()
	closeConfirmReloadAllInstances()
end

local GUIEditor_Window = {}
local GUIEditor_Button = {}
local GUIEditor_Label = {}
local driveTestTimer = nil

function showConfirmReloadAllInstances(vehicle_shop_id, vehName)
	closeConfirmReloadAllInstances()
	local width, height = 522,252
	local scrWidth, scrHeight = guiGetScreenSize()
	local x = (scrWidth-width)/2
	local y = (scrHeight-height)/2
	
	GUIEditor_Window["reloadconfirmw"] = guiCreateWindow(x, y, width, height, "Reload all vehicles instances of #"..vehicle_shop_id.."("..vehName..")",false)
	GUIEditor_Label["reloadconfirml"] = guiCreateLabel(0.0383,0.1429,0.931,0.6468,"You have changed handlings for all instances of vehicle shop ID #"..vehicle_shop_id.."("..vehName.."). \n\nHowever, vehicles existed in game before this moment didn't get effected until next vehicle system restart. \n\nDo you want to force reload all vehicles instances of this model?\n\n*Reloading all vehicle instances might causes server's massive lag, try to avoid reloading all instances unnecessarily by using /reloadveh [id] instead*",true,GUIEditor_Window["reloadconfirmw"])
	guiLabelSetHorizontalAlign(GUIEditor_Label["reloadconfirml"],"left",true)
	GUIEditor_Button["reloadconfirm_ok"] = guiCreateButton(0.0172,0.8294,0.4808,0.127,"Reload ALL, I know what I'm doing",true,GUIEditor_Window["reloadconfirmw"])
	addEventHandler( "onClientGUIClick", GUIEditor_Button["reloadconfirm_ok"],
		function( button )
			if button == "left" then
				triggerServerEvent("vehicle-manager:handling:reloadAllInstancesOf", localPlayer, vehicle_shop_id )
				playSuccess()
				closeConfirmReloadAllInstances()
			end
		end,
	false)
	GUIEditor_Button["reloadconfirml_cancel"] = guiCreateButton(0.4981,0.8294,0.4789,0.127,"Cancel",true,GUIEditor_Window["reloadconfirmw"])
	addEventHandler( "onClientGUIClick", GUIEditor_Button["reloadconfirml_cancel"],
		function( button )
			if button == "left" then
				closeConfirmReloadAllInstances()
			end
		end,
	false)
end

function closeConfirmReloadAllInstances()
	if GUIEditor_Window["reloadconfirmw"] and isElement(GUIEditor_Window["reloadconfirmw"]) then
		destroyElement(GUIEditor_Window["reloadconfirmw"])
		GUIEditor_Window["reloadconfirmw"] = nil
	end
end

function showDriveTestTimer(veh, driveTestTimeSec, thePed)
	realVeh = veh
	closeCountdownDriveTest()
	local width, height = 314,83
	local scrWidth, scrHeight = guiGetScreenSize()
	local x = scrWidth/2 - (width/2)
	local y = 20
	setElementData(localPlayer, "exclusiveGUI", true, false)
	GUIEditor_Window["drivetest"] = guiCreateWindow(x, y, width, height,"",false)
	guiSetAlpha(GUIEditor_Window["drivetest"],0.80000001192093)
	guiWindowSetMovable(GUIEditor_Window["drivetest"],false)
	guiWindowSetSizable(GUIEditor_Window["drivetest"],false)
	guiSetProperty(GUIEditor_Window["drivetest"],"AlwaysOnTop","true")
	--guiSetProperty(GUIEditor_Window["drivetest"],"TitlebarEnabled","false")
	GUIEditor_Label["second"] = guiCreateLabel(5,22,305,18,"You have "..driveTestTimeSec.." seconds before this test drive ends.",false,GUIEditor_Window["drivetest"])
	guiLabelSetHorizontalAlign(GUIEditor_Label["second"],"center",false)
	GUIEditor_Button["finish"] = guiCreateButton(15,46,286,26,"FINISH",false,GUIEditor_Window["drivetest"])
	addEventHandler( "onClientGUIClick", GUIEditor_Button["finish"], function()
		if source == GUIEditor_Button["finish"] then
			exports.global:fadeToBlack()
			setTimer(function ()
				closeCountdownDriveTest()
				triggerServerEvent("vehicle-manager:handling:finishTestDrive", localPlayer, veh, thePed )
			end, 1000, 1)
			playSuccess()
			
			setTimer(function ()
				exports.global:fadeFromBlack(source)
			end, 3000, 1)
		end
	end)
	if thePed then
		guiSetSize(GUIEditor_Window["drivetest"], width, height+28, false)
		GUIEditor_Button["orderfinish"] = guiCreateButton(15,46+28,286,26,"ORDER & FINISH",false,GUIEditor_Window["drivetest"])
		addEventHandler( "onClientGUIClick", GUIEditor_Button["orderfinish"], function()
			if source == GUIEditor_Button["orderfinish"] then
				exports.global:fadeToBlack()
				setTimer(function ()
					closeCountdownDriveTest()
					triggerServerEvent("vehicle-manager:handling:finishTestDrive", localPlayer, veh, thePed, true )
				end, 1000, 1)
				playSuccess()
				
				setTimer(function ()
					exports.global:fadeFromBlack(source)
				end, 3000, 1)
			end
		end)
	end
	countdownDriveTest(driveTestTimeSec)
	setTimer(function()
		exports.global:fadeFromBlack()
	end, 1000, 1)
end
addEvent("veh-manager:handling:testdrivetimerGUI", true)
addEventHandler("veh-manager:handling:testdrivetimerGUI",localPlayer, showDriveTestTimer)



function countdownDriveTest(driveTestTimeSec)
	if isElement(GUIEditor_Label["second"]) then
		driveTestTimer = setTimer(function()
			driveTestTimeSec = driveTestTimeSec - 1
			guiSetText(GUIEditor_Label["second"], "You have "..driveTestTimeSec.." seconds before this test drive ends.")
			if driveTestTimeSec <= 0 then
				closeCountdownDriveTest()
			end
		end, 1000, 0)
	end
end


function closeCountdownDriveTest()
	if GUIEditor_Window["drivetest"] and isElement(GUIEditor_Window["drivetest"]) then
		
		destroyElement(GUIEditor_Window["drivetest"])
		GUIEditor_Window["drivetest"] = nil
		
	end
	setElementData(localPlayer, "exclusiveGUI", false, false)
	killDriveTestTimer()
	closeHandlingWindows()
	realVeh = nil
end

function killDriveTestTimer()
	if isTimer(driveTestTimer) then
		killTimer(driveTestTimer)
	end
end

function start_cl_resource()
	exports.global:fadeFromBlack()
end
addEventHandler("onClientResourceStart",getResourceRootElement(getThisResource()),start_cl_resource)

function killTestDrive()
	if realVeh then
		closeCountdownDriveTest()
		triggerServerEvent("vehicle-manager:handling:finishTestDrive", localPlayer, realVeh, thePed, false, true )
	end
end
-- changing chars should kill dis
addEventHandler('onClientChangeChar', root, killTestDrive)
addEventHandler('onClientPlayerChangeNick', localPlayer, killTestDrive)
