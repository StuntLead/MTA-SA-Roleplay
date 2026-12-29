-- "E  Go to the counter": what one can do at the place where the player stands. The nearest one is shown.

local KEY = "e"
local INTERVAL = 150
local DOOR_RADIUS = 1.7
local VAULT_TABLE = { 33.4, 8.7, 1.2 }
local BACKGROUND, GOLD, INK, WHITE = tocolor(16, 20, 26, 225), tocolor(214, 176, 104), tocolor(34, 25, 10), tocolor(232, 233, 236)

local sources = {} -- functions that return a list of places, or nothing
local current -- { x, y, z, text = , radius = , action = }

local function isFree()
	return getElementData(localPlayer, "loggedin") == 1 and not isPedDead(localPlayer) and not getPedOccupiedVehicle(localPlayer) and not getElementData(localPlayer, "exclusiveGUI")
		and not isCursorShowing() and not isChatBoxInputActive() and not isConsoleActive() and not isMTAWindowActive()
end

function Bank.isStaff()
	return exports.factions:isPlayerInFaction(localPlayer, Bank.FACTION) == true or getElementData(localPlayer, "duty_admin") == 1
end

local function visit(page)
	return function()
		triggerServerEvent("bank:visit", resourceRoot, "counter", nil, page)
	end
end

local function useDoor(name)
	return function()
		triggerServerEvent("bank:openDoor", resourceRoot, name)
	end
end

local function getPlaces()
	local list = {}
	local function add(x, y, z, text, radius, action)
		x, y, z = Bank.toWorld(x, y, z)
		table.insert(list, { x, y, z, text = text, radius = radius, action = action })
	end
	add(0.3, 0, 1.3, "Leave the bank", 1.9, function() triggerServerEvent("bank:door", resourceRoot, false) end)
	for _, person in ipairs(Bank.PEDS) do
		if person.page then
			table.insert(list, { person.x, person.y, person.z + 0.35, text = person.text, radius = person.reach, action = visit(person.page) })
		end
	end
	add(VAULT_TABLE[1], VAULT_TABLE[2], VAULT_TABLE[3], "Open my deposit box", 2.3, visit("vault"))
	add(Bank.BAR[1] + 1.1, Bank.BAR[2], 1.2, "Order a drink", 2.2, function() Bank.openBar("The bar of the lounge", "Oscar pours. It's on the house.", "bank:drink") end)
	for name, door in pairs(Bank.DOORS) do
		local isOpen = Bank.isDoorOpen(name)
		if (not isOpen or door.stays) and (name ~= "vault" and name ~= "grille" or Bank.isStaff()) then
			add(door.x, door.y, door.z + 0.3, (isOpen and "Close: " or "Open: ") .. door.text, DOOR_RADIUS, useDoor(name))
		end
	end
	add(Bank.DESK[1] + 0.8, Bank.DESK[2], 1.3, "Look through the cameras", 1.9, Bank.openCameras)
	for _, object in ipairs(getElementsByType("object", resourceRoot, true)) do
		if getElementModel(object) == Bank.ATM_MODEL and getElementDimension(object) == Bank.DIMENSION then
			local x, y, z = getElementPosition(object)
			table.insert(list, { x, y, z + 0.5, text = "Use the ATM", radius = 1.5, action = function() triggerServerEvent("bank:visit", resourceRoot, "atm", object) end })
		end
	end
	return list
end

-- getList(x, y) gets where the player is and returns places { x, y, z, text = , radius = , action = }, or nothing.
function Bank.addPrompts(getList)
	table.insert(sources, getList)
end

local street = { Bank.STREET[1] + 1, Bank.STREET[2], Bank.STREET[3] + 0.3, text = "Go into the bank", radius = 2.4, action = function() triggerServerEvent("bank:door", resourceRoot, true) end }

Bank.addPrompts(function(x, y)
	if Bank.isInside(localPlayer) then
		return getPlaces()
	elseif getElementDimension(localPlayer) == 0 and getElementInterior(localPlayer) == 0 and getDistanceBetweenPoints2D(x, y, street[1], street[2]) <= 10 then
		return { street }
	end
end)

setTimer(function()
	current = nil
	if not isFree() then
		return
	end
	local x, y, z = getElementPosition(localPlayer)
	local best
	for _, getList in ipairs(sources) do
		for _, place in ipairs(getList(x, y) or {}) do
			local distance = getDistanceBetweenPoints3D(x, y, z, place[1], place[2], place[3])
			if distance <= place.radius and (not best or distance < best) then
				current, best = place, distance
			end
		end
	end
end, INTERVAL, 0)

addEventHandler("onClientRender", root, function()
	if not current or isCursorShowing() then
		return
	end
	local x, y = getScreenFromWorldPosition(current[1], current[2], current[3], 0.05)
	local screenWidth, screenHeight = guiGetScreenSize()
	if not x then
		x, y = screenWidth / 2, screenHeight * 0.72
	end
	local width = dxGetTextWidth(current.text, 1, "default-bold") + 46
	local left, top = math.floor(x - width / 2), math.floor(y - 14)
	dxDrawRectangle(left, top, width, 28, BACKGROUND)
	dxDrawRectangle(left, top + 27, width, 1, GOLD)
	dxDrawRectangle(left + 5, top + 5, 20, 18, GOLD)
	dxDrawText(KEY:upper(), left + 5, top + 5, left + 25, top + 23, INK, 1, "default-bold", "center", "center")
	dxDrawText(current.text, left + 34, top, left + width, top + 28, WHITE, 1, "default-bold", "left", "center")
end)

bindKey(KEY, "down", function()
	if current and isFree() then
		local place = current
		current = nil
		place.action()
	end
end)
