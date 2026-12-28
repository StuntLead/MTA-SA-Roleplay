--[[
	Things to do at a place: "E  Lie down". The nearest one is shown above its place, and E does it.

	Prompt.add({ x, y, z, interior = , dimension = , radius = , text = a text, or a function that returns a text or nothing,
		action = a function })
	Prompt.addFinder(function that returns such a table for the player's place, or nothing), for things that move.
]]

Prompt = {}

local KEY = "e"
local DEFAULT_RADIUS = 1.6
local INTERVAL = 150

local places = {}
local finders = {}
local current -- the place that is shown

local function canInteract()
	return getElementData(localPlayer, "loggedin") == 1 and not isPedDead(localPlayer) and not getPedOccupiedVehicle(localPlayer)
		and not isCursorShowing() and not isChatBoxInputActive() and not isConsoleActive() and not isMTAWindowActive()
end

function Prompt.add(place)
	table.insert(places, place)
	return place
end

function Prompt.addFinder(finder)
	table.insert(finders, finder)
end

local function getText(place)
	if type(place.text) == "function" then
		return place.text(place)
	end
	return place.text
end

local function update()
	current = nil
	if not canInteract() then
		return
	end
	local x, y, z = getElementPosition(localPlayer)
	local interior, dimension = getElementInterior(localPlayer), getElementDimension(localPlayer)
	local best
	local function try(place)
		if interior ~= (place.interior or 0) or dimension ~= (place.dimension or 0) then
			return
		end
		local distance = getDistanceBetweenPoints3D(x, y, z, place[1], place[2], place[3])
		if distance <= (place.radius or DEFAULT_RADIUS) and (not best or distance < best) then
			local text = getText(place)
			if text then
				best, current = distance, place
				place.shownText = text
			end
		end
	end
	for _, place in ipairs(places) do
		try(place)
	end
	for _, finder in ipairs(finders) do
		local place = finder(x, y, z)
		if place then
			try(place)
		end
	end
end
setTimer(update, INTERVAL, 0)

addEventHandler("onClientRender", root, function()
	if not current or isCursorShowing() then
		return
	end
	local x, y = getScreenFromWorldPosition(current[1], current[2], current[3] + (current.height or 0.3), 0.05)
	if not x then
		local width, height = guiGetScreenSize()
		x, y = width / 2, height * 0.72
	end
	local text = current.shownText
	local width = dxGetTextWidth(text, 1, "default-bold") + 42
	local left, top = math.floor(x - width / 2), math.floor(y - 13)
	dxDrawRectangle(left, top, width, 26, tocolor(12, 18, 24, 190))
	dxDrawRectangle(left + 4, top + 4, 20, 18, tocolor(235, 240, 245, 240))
	dxDrawText(KEY:upper(), left + 4, top + 4, left + 24, top + 22, tocolor(12, 18, 24), 1, "default-bold", "center", "center")
	dxDrawText(text, left + 32, top, left + width, top + 26, tocolor(255, 255, 255), 1, "default-bold", "left", "center")
end)

bindKey(KEY, "down", function()
	if current and canInteract() then
		local place = current
		current = nil
		place.action(place)
	end
end)
