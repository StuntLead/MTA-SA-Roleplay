--[[
	The window of the medics: what a patient has, and what can be done about it. The server decides both, see
	s_treatment.lua. Also what everybody sees of a treatment: the bar with its progress, and the X-ray pictures.
]]

local WIDTH = 380
local MAX_DISTANCE = 6
local XRAY_SECONDS = 8

local screenWidth, screenHeight = guiGetScreenSize()
local window, patient
local progress -- { text = , startedAt = , duration = }
local xray -- { name = , part = , shownUntil = , texture = }

-- THE WINDOW

local function closeWindow()
	if window then
		destroyElement(window)
		window, patient = nil, nil
		showCursor(false)
	end
end

local function openWindow(state)
	local oldX, oldY
	if window then
		oldX, oldY = guiGetPosition(window, false)
		destroyElement(window)
	else
		showCursor(true)
	end

	local lines = state.wounds
	if state.isDead then
		lines = { "No heartbeat" }
	elseif not state.isExamined then
		lines = { "Examine the patient first" }
	elseif #lines == 0 then
		lines = { "No injuries" }
	end
	local height = 122 + #lines * 18 + #state.actions * 32
	window = guiCreateWindow(oldX or screenWidth - WIDTH - 40, oldY or (screenHeight - height) / 2, WIDTH, height, "Medical care", false)
	guiWindowSetSizable(window, false)

	local name = guiCreateLabel(14, 26, WIDTH - 28, 18, state.name, false, window)
	guiSetFont(name, "default-bold-small")
	guiCreateLabel(14, 44, WIDTH - 28, 18, (state.isDead and "Dead" or "Health: " .. state.health .. " %") .. (state.room and "  -  " .. state.room or ""), false, window)
	local y = 68
	for _, line in ipairs(lines) do
		local label = guiCreateLabel(14, y, WIDTH - 28, 18, "- " .. line, false, window)
		if state.isExamined and #state.wounds > 0 or state.isDead then
			guiLabelSetColor(label, 255, 120, 110)
		end
		y = y + 18
	end
	y = y + 6
	for _, action in ipairs(state.actions) do
		local button = guiCreateButton(14, y, WIDTH - 28, 27, action.label, false, window)
		if action.problem then
			guiSetAlpha(button, 0.55)
		end
		addEventHandler("onClientGUIClick", button, function()
			triggerServerEvent("medical:do", resourceRoot, patient, action.id)
		end, false)
		y = y + 32
	end
	local close = guiCreateButton(14, y + 6, WIDTH - 28, 27, "Close", false, window)
	addEventHandler("onClientGUIClick", close, closeWindow, false)
end

addEvent("medical:state", true)
addEventHandler("medical:state", resourceRoot, function(player, state, isUpdate)
	if isUpdate and not (window and patient == player) then
		return -- the medic closed the window in the meantime
	end
	openWindow(state)
	patient = player
end)

setTimer(function()
	if window then
		local isNear = false
		if isElement(patient) and not isPedDead(localPlayer) then
			local x, y, z = getElementPosition(patient)
			isNear = LSES.isWithin(localPlayer, x, y, z, MAX_DISTANCE, getElementInterior(patient), getElementDimension(patient))
		end
		if not isNear then
			closeWindow()
		end
	end
end, 1000, 0)

--Exported
function canGiveMedicalCare()
	return LSES.isBuilt() and LSES.isMedic(localPlayer)
end

-- "Medical care" in the menu of another player, see social/c_player_rightclick.lua
addEvent("medical:openFor", false)
addEventHandler("medical:openFor", root, function(player)
	triggerServerEvent("medical:open", resourceRoot, player)
end)

-- PROGRESS

addEvent("medical:progress", true)
addEventHandler("medical:progress", resourceRoot, function(text, seconds, sound)
	progress = text and { text = text, startedAt = getTickCount(), duration = seconds * 1000 } or nil
	if text and sound then
		local x, y, z = getElementPosition(localPlayer)
		local element = playSound3D("sounds/" .. sound .. ".wav", x, y, z)
		if element then
			setElementInterior(element, getElementInterior(localPlayer))
			setElementDimension(element, getElementDimension(localPlayer))
			setSoundVolume(element, 0.6)
		end
	end
end)

local function drawProgress()
	local share = (getTickCount() - progress.startedAt) / progress.duration
	if share >= 1.1 then
		progress = nil
		return
	end
	local width, x, y = 320, (screenWidth - 320) / 2, screenHeight * 0.8
	dxDrawRectangle(x, y, width, 46, tocolor(12, 18, 24, 200))
	dxDrawText(progress.text, x, y + 5, x + width, y + 25, tocolor(255, 255, 255), 1, "default-bold", "center", "center")
	dxDrawRectangle(x + 12, y + 30, width - 24, 6, tocolor(70, 80, 88, 200))
	dxDrawRectangle(x + 12, y + 30, (width - 24) * math.min(1, share), 6, tocolor(40, 190, 170))
end

-- X-RAY

addEvent("medical:xray", true)
addEventHandler("medical:xray", resourceRoot, function(name, part)
	xray = { name = name, part = part, shownUntil = getTickCount() + XRAY_SECONDS * 1000, texture = xray and xray.texture or dxCreateTexture("buildings/images/xray.png") }
end)

local function drawXray()
	if getTickCount() > xray.shownUntil then
		if xray.texture then
			destroyElement(xray.texture)
		end
		xray = nil
		return
	end
	local width, height = 300, 340
	local x, y = 40, (screenHeight - height) / 2
	dxDrawRectangle(x - 10, y - 10, width + 20, height + 62, tocolor(8, 12, 16, 235))
	if xray.texture then
		dxDrawImage(x, y, width, height, xray.texture)
	end
	dxDrawText("X-RAY: " .. xray.name, x, y + height + 6, x + width, y + height + 26, tocolor(200, 230, 255), 1, "default-bold", "center", "center")
	dxDrawText("Broken bone: " .. xray.part, x, y + height + 26, x + width, y + height + 46, tocolor(255, 120, 110), 1, "default-bold", "center", "center")
end

addEventHandler("onClientRender", root, function()
	if progress then
		drawProgress()
	end
	if xray then
		drawXray()
	end
end)

-- DEFIBRILLATOR

addEvent("hospital:defibrillator", true)
addEventHandler("hospital:defibrillator", resourceRoot, function(player, seconds)
	if not isElement(player) then
		return
	end
	local x, y, z = getElementPosition(player)
	local sound = playSound3D("sounds/shock.wav", x, y, z)
	if sound then
		setElementInterior(sound, getElementInterior(player))
		setElementDimension(sound, getElementDimension(player))
		setSoundMaxDistance(sound, 40)
	end
	setTimer(function()
		if isElement(player) then
			fxAddSparks(x, y, z - 0.7, 0, 0, 1, 1, 6)
		end
	end, seconds * 1000, 1)
end)

-- THE DOCTOR OF THE SERVER

local offerWindow

local function closeOffer()
	if offerWindow then
		destroyElement(offerWindow)
		offerWindow = nil
		showCursor(false)
	end
end

addEvent("hospital:doctor:offer", true)
addEventHandler("hospital:doctor:offer", resourceRoot, function(price, lines)
	closeOffer()
	local width, height = 380, 156 + math.max(1, #lines) * 18
	offerWindow = guiCreateWindow((screenWidth - width) / 2, (screenHeight - height) / 2, width, height, "Dr. Emily Hart", false)
	guiWindowSetSizable(offerWindow, false)
	guiCreateLabel(14, 28, width - 28, 18, "No medic is on duty, so I can treat you myself:", false, offerWindow)
	local text = #lines > 0 and table.concat(lines, "\n") or "General treatment"
	guiCreateLabel(14, 50, width - 28, math.max(1, #lines) * 18, text, false, offerWindow)
	local y = 60 + math.max(1, #lines) * 18
	guiCreateLabel(14, y, width - 28, 18, "You are healthy right after it. Paid in cash.", false, offerWindow)
	local accept = guiCreateButton(14, y + 26, width - 28, 28, "Treat me for $" .. exports.global:formatMoney(price), false, offerWindow)
	local decline = guiCreateButton(14, y + 58, width - 28, 28, "No, thanks", false, offerWindow)
	showCursor(true)
	addEventHandler("onClientGUIClick", accept, function()
		closeOffer()
		triggerServerEvent("hospital:doctor:accept", resourceRoot)
	end, false)
	addEventHandler("onClientGUIClick", decline, closeOffer, false)
end)

addEventHandler("onClientPlayerWasted", localPlayer, function()
	closeWindow()
	closeOffer()
end)

addEventHandler("onClientResourceStop", resourceRoot, function()
	if window or offerWindow then
		showCursor(false)
	end
end)
