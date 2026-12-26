--[[
	What a player notices of hunger and thirst. The server keeps the values, see s_needs.lua.

	Thirst: decides how long you can sprint before you are tired. While tired you can walk and jog, but not sprint.
	Hunger: when it is low, the vision fades out and in again, as if about to black out.
]]

local REPORT_INTERVAL = 5000

local function getNeed(key)
	return getElementData(localPlayer, "loggedin") == 1 and not getElementData(localPlayer, "needs:paused")
		and not isPedDead(localPlayer) and tonumber(getElementData(localPlayer, key)) or nil
end

-- SPRINTING

local energy = 1 -- how much of a full sprint is left
local tiredSeconds = 0
local shownTired = false
local sprintedSeconds = 0 -- not told to the server yet

local function showTired()
	local value = tiredSeconds > 0 and math.ceil(tiredSeconds) or false
	if value ~= shownTired then
		shownTired = value
		setElementData(localPlayer, "needs:tired", value, false) -- shown by hud
	end
end

local function updateSprinting(milliseconds)
	local seconds = math.min(milliseconds, 200) / 1000
	local thirst = getNeed("thirst")
	if not thirst then
		energy, tiredSeconds = 1, 0
		showTired()
		return
	end

	local isOnFoot = not getPedOccupiedVehicle(localPlayer)
	if tiredSeconds > 0 then
		tiredSeconds = tiredSeconds - seconds
		if isOnFoot then
			-- Only lets go of the key. Switching the control off would get in the way of handcuffs and injuries, which do that too.
			setPedControlState(localPlayer, "sprint", false)
		end
		if tiredSeconds <= 0 then
			energy = 1
		end
	elseif isOnFoot and getPedMoveState(localPlayer) == "sprint" then
		energy = energy - seconds / Needs.getSprintSeconds(thirst)
		sprintedSeconds = sprintedSeconds + seconds
		if energy <= 0 then
			tiredSeconds = Needs.REST_SECONDS
		end
	else
		energy = math.min(1, energy + seconds / Needs.REST_SECONDS)
	end
	showTired()
end
addEventHandler("onClientPreRender", root, updateSprinting)

setTimer(function()
	if sprintedSeconds > 0 then
		triggerServerEvent("needs:sprinted", resourceRoot, sprintedSeconds)
		sprintedSeconds = 0
	end
end, REPORT_INTERVAL, 0)

-- VISION

local screenWidth, screenHeight = guiGetScreenSize()
local shader, screenSource
local strength = 0 -- goes smoothly to 1 when the effect starts and back to 0 after eating
local severity = 0 -- 0 when hunger is at LOW, 1 when it is 0
local progress = 0 -- seconds since the vision last started to fade
local lastFrame = getTickCount()

local function between(low, high, position)
	return low + (high - low) * position
end

local function createVision()
	if not shader then
		shader = dxCreateShader("needs/vision.fx") or nil
		screenSource = dxCreateScreenSource(screenWidth, screenHeight) or nil
		if shader and screenSource then
			dxSetShaderValue(shader, "ScreenTexture", screenSource)
			dxSetShaderValue(shader, "ScreenSize", screenWidth, screenHeight)
		end
	end
end

local function destroyVision()
	for _, element in pairs({ shader, screenSource }) do
		destroyElement(element)
	end
	shader, screenSource = nil, nil
end

-- Drawn over the world but under the HUD, the chat and all windows, so that eating something always stays possible.
local function drawVision()
	local now = getTickCount()
	local seconds = math.min(now - lastFrame, 200) / 1000
	lastFrame = now

	local hunger = getNeed("hunger")
	local isHungry = hunger and hunger <= Needs.LOW
	if isHungry then
		if strength == 0 then
			progress = 0
			createVision()
		end
		severity = 1 - hunger / Needs.LOW
		strength = math.min(1, strength + seconds)
	elseif strength > 0 then
		strength = math.max(0, strength - seconds)
		if strength == 0 then
			destroyVision()
		end
	end
	if strength == 0 then
		return
	end

	-- The vision fades out and in again, then stays clear for a while. The hungrier, the longer, darker and more often.
	local fadeSeconds = between(2.5, 4.5, severity)
	progress = progress + seconds
	if progress >= between(20, 6, severity) then
		progress = 0
	end
	local fade = progress < fadeSeconds and math.sin(math.pi * progress / fadeSeconds) ^ 2 or 0

	local darkness = fade * between(0.4, 0.96, severity) * strength
	local blur = math.min(1, fade * between(0.4, 1, severity) + math.max(0, severity - 0.5) * 0.4) * strength
	if darkness < 0.005 and blur < 0.005 then
		return
	end

	if shader and screenSource then
		dxUpdateScreenSource(screenSource)
		dxSetShaderValue(shader, "Darkness", darkness)
		dxSetShaderValue(shader, "Blur", blur)
		dxDrawImage(0, 0, screenWidth, screenHeight, shader)
	else -- a graphics card that can't do it still gets the fading
		dxDrawRectangle(0, 0, screenWidth, screenHeight, tocolor(0, 0, 0, 255 * darkness))
	end
end
addEventHandler("onClientHUDRender", root, drawVision)
