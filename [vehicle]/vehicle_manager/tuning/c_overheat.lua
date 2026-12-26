-- The warning beside the speedometer while the engine is too hot. s_overheat.lua decides how hot it is.

local WIDTH, HEIGHT = 230, 62
local RIGHT, BOTTOM = 285, 150 -- its place to the left of the fuel gauge
local KM_PER_MILE = 1.609344

local screenWidth, screenHeight = guiGetScreenSize()
local hotVehicle, heat

local function drawWarning()
	if getPedOccupiedVehicle(localPlayer) ~= hotVehicle then
		removeEventHandler("onClientRender", root, drawWarning)
		hotVehicle = nil
		return
	elseif isPlayerMapVisible() then
		return
	end

	local limit, unit = VehicleTuning.getLimit(getVehicleHandling(hotVehicle)), "km/h"
	local isTooFast = VehicleTuning.getSpeed(hotVehicle) > limit + 1
	if getElementData(localPlayer, "speedo") == "2" then
		limit, unit = math.floor(limit / KM_PER_MILE), "mph"
	end

	local title, text = "ENGINE COOLING DOWN", ("The limit is %d %s"):format(limit, unit)
	local background, color = tocolor(20, 0, 0, 200), tocolor(255, 150, 0)
	if isTooFast then
		title, text = "ENGINE OVERHEATING!", ("Slow down below %d %s"):format(limit, unit)
		-- It blinks faster when it gets hotter.
		local period = 1000 - 700 * heat
		if getTickCount() % period < period / 2 then
			background, color = tocolor(210, 0, 0, 230), tocolor(255, 255, 255)
		else
			color = tocolor(255, 40, 40)
		end
	end

	local x, y = screenWidth - RIGHT - WIDTH, screenHeight - BOTTOM
	dxDrawRectangle(x, y, WIDTH, HEIGHT, background)
	dxDrawText(title, x, y + 6, x + WIDTH, y + 26, color, 1.2, "default-bold", "center", "center")
	dxDrawText(text, x, y + 27, x + WIDTH, y + 43, tocolor(255, 255, 255), 1, "default", "center", "center")
	dxDrawRectangle(x + 10, y + 48, WIDTH - 20, 6, tocolor(0, 0, 0, 180))
	dxDrawRectangle(x + 10, y + 48, (WIDTH - 20) * heat, 6, tocolor(255, 150 * (1 - heat), 0))
end

addEvent("tuning:heat", true)
addEventHandler("tuning:heat", resourceRoot, function(vehicle, newHeat)
	if hotVehicle and (newHeat == 0 or vehicle ~= hotVehicle) then
		removeEventHandler("onClientRender", root, drawWarning)
		hotVehicle = nil
	end
	heat = newHeat
	if newHeat > 0 and not hotVehicle and isElement(vehicle) then
		hotVehicle = vehicle
		addEventHandler("onClientRender", root, drawWarning)
	end
end)
