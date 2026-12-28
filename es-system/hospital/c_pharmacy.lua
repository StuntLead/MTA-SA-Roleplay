-- The window of the pharmacy, and how morphine feels.

local WIDTH, ROW = 460, 58
local screenWidth, screenHeight = guiGetScreenSize()
local window
local morphineUntil

local function closeWindow()
	if window then
		destroyElement(window)
		window = nil
		showCursor(false)
	end
end

addEvent("hospital:pharmacy:open", true)
addEventHandler("hospital:pharmacy:open", resourceRoot, function(hasPrescription)
	local oldX, oldY
	if window then
		oldX, oldY = guiGetPosition(window, false)
		destroyElement(window)
	else
		showCursor(true)
	end
	local height = 80 + #Medicine.LIST * ROW
	window = guiCreateWindow(oldX or (screenWidth - WIDTH) / 2, oldY or (screenHeight - height) / 2, WIDTH, height, "All Saints Pharmacy", false)
	guiWindowSetSizable(window, false)
	for index, medicine in ipairs(Medicine.LIST) do
		local y = 28 + (index - 1) * ROW
		local name = guiCreateLabel(14, y, 300, 16, medicine.name .. "  (" .. medicine.amount .. " in a package)", false, window)
		guiSetFont(name, "default-bold-small")
		local text = guiCreateLabel(14, y + 17, 310, 32, medicine.text, false, window)
		guiLabelSetHorizontalAlign(text, "left", true)
		local isLocked = medicine.needsPrescription and not hasPrescription[medicine.name]
		local button = guiCreateButton(WIDTH - 130, y + 4, 116, 32, isLocked and "Prescription needed" or "Buy  $" .. medicine.price, false, window)
		guiSetEnabled(button, not isLocked)
		addEventHandler("onClientGUIClick", button, function()
			triggerServerEvent("hospital:pharmacy:buy", resourceRoot, medicine.name)
		end, false)
	end
	local close = guiCreateButton(14, height - 42, WIDTH - 28, 28, "Close", false, window)
	addEventHandler("onClientGUIClick", close, closeWindow, false)
end)

addEventHandler("onClientPlayerWasted", localPlayer, closeWindow)

addEventHandler("onClientResourceStop", resourceRoot, function()
	if window then
		showCursor(false)
	end
end)

-- The world swims a little.
local function drawMorphine()
	local left = morphineUntil - getTickCount()
	if left <= 0 or isPedDead(localPlayer) then
		morphineUntil = nil
		removeEventHandler("onClientHUDRender", root, drawMorphine)
		return
	end
	local strength = math.min(1, left / 10000)
	dxDrawRectangle(0, 0, screenWidth, screenHeight, tocolor(190, 210, 255, (18 + 14 * math.sin(getTickCount() / 900)) * strength))
end

addEvent("hospital:morphine", true)
addEventHandler("hospital:morphine", resourceRoot, function(seconds)
	if not morphineUntil then
		addEventHandler("onClientHUDRender", root, drawMorphine)
	end
	morphineUntil = getTickCount() + seconds * 1000
end)
