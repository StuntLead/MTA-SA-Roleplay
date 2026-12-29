--[[
	Things to do at a place of the park: "E  Sit down". The nearest one is shown above its place, and E does it.
	ParkPrompt.add(function(x, y, z) that returns { x, y, z, text = , radius = , action = } for the player's place, or nothing)
	With isAnywhere it also works outside of the park, like at the pool tables.
]]

ParkPrompt = {}

local KEY = "e"
local INTERVAL = 150
local REACH = 180 -- further away from the park nothing has to be checked

local finders = {}
local current

local function canInteract()
	return getElementData(localPlayer, "loggedin") == 1 and not isPedDead(localPlayer) and not getPedOccupiedVehicle(localPlayer)
		and not isCursorShowing() and not isChatBoxInputActive() and not isConsoleActive() and not isMTAWindowActive()
end

function ParkPrompt.add(finder, isAnywhere)
	table.insert(finders, { find = finder, isAnywhere = isAnywhere })
end

setTimer(function()
	current = nil
	local x, y, z = getElementPosition(localPlayer)
	if RideView.isRiding() or not canInteract() then
		return
	end
	local isInPark = getDistanceBetweenPoints2D(x, y, Park.CENTER[1], Park.CENTER[2]) <= REACH and getElementDimension(localPlayer) == 0
		and getElementInterior(localPlayer) == 0
	local best
	for _, finder in ipairs(finders) do
		local place = (isInPark or finder.isAnywhere) and finder.find(x, y, z)
		local distance = place and getDistanceBetweenPoints3D(x, y, z, place[1], place[2], place[3])
		if place and distance <= place.radius and (not best or distance < best) then
			current, best = place, distance
		end
	end
end, INTERVAL, 0)

addEventHandler("onClientRender", root, function()
	if not current or isCursorShowing() then
		return
	end
	local x, y = getScreenFromWorldPosition(current[1], current[2], current[3], 0.05)
	if not x then
		local width, height = guiGetScreenSize()
		x, y = width / 2, height * 0.72
	end
	local width = dxGetTextWidth(current.text, 1, "default-bold") + 42
	local left, top = math.floor(x - width / 2), math.floor(y - 13)
	dxDrawRectangle(left, top, width, 26, tocolor(16, 14, 44, 210))
	dxDrawRectangle(left + 4, top + 4, 20, 18, tocolor(255, 95, 208, 240))
	dxDrawText(KEY:upper(), left + 4, top + 4, left + 24, top + 22, tocolor(16, 14, 44), 1, "default-bold", "center", "center")
	dxDrawText(current.text, left + 32, top, left + width, top + 26, tocolor(255, 255, 255), 1, "default-bold", "left", "center")
end)

bindKey(KEY, "down", function()
	if current and canInteract() then
		local place = current
		current = nil
		place.action()
	end
end)
