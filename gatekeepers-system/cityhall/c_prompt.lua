-- "E  Ask for a job": what one can do in City Hall at the place where the player stands. The nearest one is shown.

local KEY = "e"
local INTERVAL = 150
local COUNTER_REACH, DOOR_REACH = 2.6, 1.7
local BACKGROUND, GOLD, INK, WHITE = tocolor(16, 22, 38, 225), tocolor(217, 184, 104), tocolor(30, 24, 10), tocolor(236, 238, 243)

local current -- { x, y, z, text = , reach = , action = }

local function isFree()
	return getElementData(localPlayer, "loggedin") == 1 and not isPedDead(localPlayer) and not getElementData(localPlayer, "exclusiveGUI")
		and not isCursorShowing() and not isChatBoxInputActive() and not isConsoleActive() and not isMTAWindowActive()
end

local function mayUseGavel()
	return exports.factions:isPlayerInFaction(localPlayer, CityHall.GOVERNMENT) == true or exports.factions:isPlayerInFaction(localPlayer, CityHall.COURT) == true
		or getElementData(localPlayer, "duty_admin") == 1
end

local function getPlaces()
	local list = {}
	local function add(x, y, z, text, reach, action)
		x, y, z = CityHall.toWorld(x, y, z)
		table.insert(list, { x, y, z, text = text, reach = reach, action = action })
	end
	for _, person in ipairs(CityHall.PEOPLE) do
		add(person.x, person.y, 1.35, person.text, COUNTER_REACH, person.action)
	end
	for name, door in pairs(CityHall.DOORS) do
		if not CityHall.isDoorOpen(name) then
			add(door.x, door.y, door.z + 0.3, "Open: " .. door.text, DOOR_REACH, function()
				triggerServerEvent("cityhall:openDoor", resourceRoot, name)
			end)
		end
	end
	if mayUseGavel() then
		add(CityHall.JUDGE[1], CityHall.JUDGE[2], CityHall.JUDGE[3], "Knock with the gavel", CityHall.GAVEL_REACH, function()
			triggerServerEvent("cityhall:gavel", resourceRoot)
		end)
	end
	return list
end

setTimer(function()
	current = nil
	if not CityHall.isInCityHall(localPlayer) or not isFree() then
		return
	end
	local x, y, z = getElementPosition(localPlayer)
	local best
	for _, place in ipairs(getPlaces()) do
		local distance = getDistanceBetweenPoints3D(x, y, z, place[1], place[2], place[3])
		if distance <= place.reach and (not best or distance < best) then
			current, best = place, distance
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
