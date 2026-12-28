--[[
	What can be done in the hospital with E: lying down, treating, the doctor, the pharmacy and the computers. Also the
	heart monitors beside the beds, and how healthy somebody is who gets better.
]]

local INSIDE = { interior = Hospital.INTERIOR, dimension = Hospital.DIMENSION }

local function isInAnyBed(player)
	for _, patient in pairs(getElementData(resourceRoot, "hospital:patients") or {}) do
		if patient == player then
			return true
		end
	end
	return false
end

local function getPatientIn(bed)
	local patients = getElementData(resourceRoot, "hospital:patients") or {}
	local patient = patients[tostring(bed)]
	return isElement(patient) and patient or nil
end

local function addInside(x, y, z, radius, text, action, height)
	return Prompt.add({ x, y, z, interior = INSIDE.interior, dimension = INSIDE.dimension, radius = radius, text = text, action = action, height = height })
end

local function getName(player)
	return (exports.global:getPlayerName(player):gsub("_", " "))
end

addEventHandler("lses:built", resourceRoot, function()
	for bed, place in ipairs(Hospital.BEDS) do
		if place.room ~= "morgue" then
			addInside(place.x, place.y, place.z - 0.5, 1.9, function()
				local patient = getPatientIn(bed)
				if patient == localPlayer or isInAnyBed(localPlayer) then
					return nil
				elseif not patient then
					return "Lie down"
				end
				return LSES.isMedic(localPlayer) and "Treat " .. getName(patient) or nil
			end, function()
				local patient = getPatientIn(bed)
				if patient then
					triggerServerEvent("medical:open", resourceRoot, patient)
				else
					triggerServerEvent("hospital:lieDown", resourceRoot, bed)
				end
			end)
		end
	end
	addInside(1144, -1378.2, 1011, 2.2, "Talk to Dr. Emily Hart", function()
		triggerServerEvent("hospital:doctor:talk", resourceRoot)
	end, 0.8)
	addInside(1156.8, -1365.2, 1011, 2.2, "Pharmacy", function()
		triggerServerEvent("hospital:pharmacy:talk", resourceRoot)
	end, 0.8)
	addInside(1157.9, -1373, 1011, 1.8, "Talk to the reception", function()
		triggerEvent("lses:ped:hospitalfrontdesk", localPlayer, getElementData(resourceRoot, "hospital:receptionist"))
	end, 0.8)
	for _, computer in ipairs(Hospital.COMPUTERS) do
		addInside(computer[1], computer[2], computer[3], 1.9, function()
			return LSES.isMedic(localPlayer) and "Patient files" or nil
		end, openPatientFiles)
	end
end)

-- Somebody who just died can be saved everywhere.
Prompt.addFinder(function(x, y, z)
	if not LSES.isBuilt() or not LSES.isMedic(localPlayer) then
		return nil
	end
	for _, player in ipairs(getElementsWithinRange(x, y, z, 2.5, "player", getElementInterior(localPlayer), getElementDimension(localPlayer))) do
		if player ~= localPlayer and isPedDead(player) then
			local px, py, pz = getElementPosition(player)
			return { px, py, pz, interior = getElementInterior(player), dimension = getElementDimension(player), radius = 2.5, text = "Medical care", action = function()
				triggerServerEvent("medical:open", resourceRoot, player)
			end }
		end
	end
end)

bindKey("space", "down", function()
	if not isChatBoxInputActive() and isInAnyBed(localPlayer) then
		triggerServerEvent("hospital:getUp", resourceRoot)
	end
end)

-- GETTING BETTER

local screenWidth, screenHeight = guiGetScreenSize()

addEventHandler("onClientRender", root, function()
	if not getElementData(localPlayer, "hospital:recovering") or isPedDead(localPlayer) then
		return
	end
	local isResting = Hospital.isPatientRoom(Hospital.getRoom(localPlayer))
	if not isResting and not Hospital.isInside(localPlayer) then
		return
	end
	local health = getElementHealth(localPlayer)
	local width, x, y = 300, (screenWidth - 300) / 2, 24
	dxDrawRectangle(x, y, width, 46, tocolor(12, 18, 24, 190))
	dxDrawText(isResting and ("Recovering: %d %%"):format(health) or "Go back to a patient room to recover", x, y + 5, x + width, y + 25, tocolor(255, 255, 255), 1, "default-bold", "center", "center")
	dxDrawRectangle(x + 12, y + 30, width - 24, 6, tocolor(70, 80, 88, 200))
	dxDrawRectangle(x + 12, y + 30, (width - 24) * math.min(1, health / 100), 6, isResting and tocolor(80, 210, 110) or tocolor(230, 170, 60))
end)

-- HEART MONITORS

local MONITOR_DISTANCE = 11
local MAX_MONITORS = 4
local PICTURE_WIDTH, PICTURE_HEIGHT = 220, 146 -- pixels
local WIDTH, HEIGHT = 0.44, 0.29 -- metres
local SHOWN_SECONDS = 2.6
local FACES = { N = { 0, 1 }, E = { 1, 0 }, S = { 0, -1 }, W = { -1, 0 } }
local WAVES = { { 0.18, 0.025, 0.14 }, { 0.30, 0.008, -0.16 }, { 0.33, 0.010, 1 }, { 0.365, 0.010, -0.28 }, { 0.58, 0.040, 0.24 } } -- place, width, height

local targets = {}
local nextBeep = {}

local function getPulse(health) -- beats per minute
	return 72 + math.max(0, 80 - health) * 0.8
end

local function getSignal(time, pulse)
	local phase = (time * pulse / 60) % 1
	local value = 0
	for _, wave in ipairs(WAVES) do
		value = value + wave[3] * math.exp(-((phase - wave[1]) / wave[2]) ^ 2 / 2)
	end
	return value
end

local function drawPicture(target, patient, now)
	local health = getElementHealth(patient)
	local pulse = getPulse(health)
	local color = health < 40 and tocolor(255, 90, 80) or tocolor(70, 235, 120)
	dxSetRenderTarget(target, true)
	dxDrawRectangle(0, 0, PICTURE_WIDTH, PICTURE_HEIGHT, tocolor(4, 16, 18))
	for x = 0, PICTURE_WIDTH, 22 do
		dxDrawLine(x, 0, x, PICTURE_HEIGHT, tocolor(18, 48, 50))
	end
	for y = 0, PICTURE_HEIGHT, 22 do
		dxDrawLine(0, y, PICTURE_WIDTH, y, tocolor(18, 48, 50))
	end
	-- The line runs from left to right and wipes what was there before.
	local head = (now / SHOWN_SECONDS) % 1 * PICTURE_WIDTH
	local oldX, oldY
	for x = 0, PICTURE_WIDTH, 2 do
		local age = (head - x) / PICTURE_WIDTH * SHOWN_SECONDS
		if age < 0 then
			age = age + SHOWN_SECONDS
		end
		local y = 92 - getSignal(now - age, pulse) * 52
		if oldX and not (x > head and x < head + 14) then
			dxDrawLine(oldX, oldY, x, y, color, 2)
		end
		oldX, oldY = x, y
	end
	dxDrawText(tostring(math.floor(pulse)), 8, 4, 90, 34, color, 1.6, "default-bold")
	dxDrawText(("%d %%"):format(health), 90, 4, PICTURE_WIDTH - 8, 34, tocolor(120, 200, 255), 1.6, "default-bold", "right")
	dxDrawText(getName(patient), 8, PICTURE_HEIGHT - 22, PICTURE_WIDTH - 8, PICTURE_HEIGHT - 4, tocolor(210, 225, 230), 1, "default-bold", "left", "center", true)
	dxSetRenderTarget()
end

local function beep(index, screen, pulse, now)
	if now >= (nextBeep[index] or 0) then
		nextBeep[index] = math.max(now, (nextBeep[index] or 0)) + 60 / pulse
		local sound = playSound3D("sounds/beep.wav", screen[1], screen[2], screen[3])
		if sound then
			setElementInterior(sound, INSIDE.interior)
			setElementDimension(sound, INSIDE.dimension)
			setSoundMaxDistance(sound, 9)
			setSoundVolume(sound, 0.25)
		end
	end
end

addEventHandler("onClientPreRender", root, function()
	if not Hospital.isInside(localPlayer) then
		return
	end
	local patients = getElementData(resourceRoot, "hospital:patients")
	if not patients or not next(patients) then
		return
	end
	local cameraX, cameraY, cameraZ = getCameraMatrix()
	local now = getTickCount() / 1000
	local count = 0
	for index, screen in ipairs(Hospital.SCREENS) do
		local x, y, z, side, bed = unpack(screen)
		local patient = getPatientIn(bed)
		local face = FACES[side]
		if patient and count < MAX_MONITORS and getDistanceBetweenPoints3D(x, y, z, cameraX, cameraY, cameraZ) <= MONITOR_DISTANCE then
			count = count + 1
			beep(index, screen, getPulse(getElementHealth(patient)), now)
			if (cameraX - x) * face[1] + (cameraY - y) * face[2] > 0 then
				targets[count] = targets[count] or dxCreateRenderTarget(PICTURE_WIDTH, PICTURE_HEIGHT, false)
				if targets[count] then
					drawPicture(targets[count], patient, now)
					local px, py = x + face[1] * 0.012, y + face[2] * 0.012
					dxDrawMaterialLine3D(px, py, z + HEIGHT / 2, px, py, z - HEIGHT / 2, targets[count], WIDTH, tocolor(255, 255, 255), px + face[1], py + face[2], z)
				end
			end
		end
	end
end)
