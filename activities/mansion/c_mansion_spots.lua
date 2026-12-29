--[[
	The "E" prompts of the mansion: bells, tablets, butler, closet, bars, beds, seats, the gym, the diving boards, the secret
	bookshelf, and forcing a door.
]]

local ACCESS_INTERVAL = 1500
local access, accessTick
local floor = Mansion.FLOORS

local function hasAccess()
	local now = getTickCount()
	if not accessTick or now - accessTick > ACCESS_INTERVAL then
		access, accessTick = Mansion.hasAccess(localPlayer), now
	end
	return access
end

local function getSpot()
	return getElementData(localPlayer, "mansion:spot")
end

local function isTaken(number)
	for _, player in ipairs(getElementsByType("player", root, true)) do
		if player ~= localPlayer and getElementData(player, "mansion:spot") == number then
			return true
		end
	end
	return false
end

-- The finder is only asked while the player stands on the plot
local function add(finder)
	ParkPrompt.add(function(x, y, z)
		if Mansion.isOnPlot(x, y, z) and Mansion.isInWorld(localPlayer) and not getSpot() then
			return finder(x, y, z)
		end
	end, true)
end

local function addPlace(place, text, radius, action, isWanted)
	add(function()
		if not isWanted or isWanted() then
			return { place[1], place[2], place[3], text = type(text) == "function" and text() or text, radius = radius, action = action }
		end
	end)
end

local function send(event, value)
	return function()
		Mansion.send(event, value)
	end
end

---- Sitting, lying and training

ParkPrompt.add(function(x, y, z)
	if getSpot() then
		return { x, y, z, text = "Stand up", radius = 2, action = send("spot", false) }
	end
end, true)

add(function(x, y, z)
	local best, nearest
	for number, spot in ipairs(Mansion.SPOTS) do
		local distance = getDistanceBetweenPoints3D(x, y, z, spot.x, spot.y, spot.z)
		if distance < 1.9 and (not nearest or distance < nearest) and not isTaken(number) then
			best, nearest = number, distance
		end
	end
	if best then
		local spot = Mansion.SPOTS[best]
		return { spot.x, spot.y, spot.z, text = spot.text, radius = 1.9, action = send("spot", best) }
	end
end)

---- Bells, tablets, butler and rooms

addPlace(Mansion.GATE_BELL, "Ring the bell", 2.4, send("ring", "gate"))
addPlace(Mansion.FRONT_BELL, "Ring the bell", 1.7, send("ring", "front"), function()
	return not hasAccess()
end)
for _, tablet in ipairs(Mansion.TABLETS) do
	addPlace(tablet, "Smart Home", 1.3, MansionTablet.open)
end
addPlace({ Mansion.BUTLER.x, Mansion.BUTLER.y, Mansion.BUTLER.z }, "Talk to Winston", 2.2, MansionTablet.openButler)
addPlace(Mansion.CLOSET, "Change clothes", 2.4, MansionTablet.openCloset)
for number, bar in ipairs(Mansion.BARS) do
	addPlace(bar, "Take a drink", 2, send("drink", number))
end

---- The diving boards

for _, board in ipairs(Mansion.BOARDS) do
	addPlace(board, "Dive into the pool", 1.6, function()
		setElementRotation(localPlayer, 0, 0, 270, "default", true)
		setElementVelocity(localPlayer, 0.13, 0, 0.17)
		Mansion.playSound("dive", board[1], board[2], board[3], 30)
	end)
end

---- The panic room

local shelf = Mansion.SHELF

addPlace({ shelf.x + 0.9, shelf.y, shelf.z + 1 }, function()
	return Mansion.getOpen().shelf and "Close the bookshelf" or "Pull the red book"
end, 1.4, send("shelf"), hasAccess)

addPlace({ 1343.2, -733.35, floor[1] + 1 }, function()
	return Mansion.getOpen().shelf and "Close the panic room" or "Open the panic room"
end, 1.3, send("shelf"))

addPlace(Mansion.PANIC_BUTTON, "Panic button: call the LSPD", 1.2, send("panic"))
addPlace(Mansion.CAMERA_WALL, "Look at the cameras", 1.5, function()
	MansionView.start(1)
end)

---- Forcing a locked door from the outside

add(function(x, y, z)
	if z > floor[1] + 3 or hasAccess() then
		return nil
	end
	for _, door in ipairs(Mansion.DOORS) do
		if not door.isUpstairs and door.name ~= "front" and not Mansion.getOpen()[door.name] then
			local behind, beside = Mansion.getAtDoor(door, x, y)
			if behind < 0 and behind > -1.8 and beside == 0 then
				return { x, y, z, text = "Force the door", radius = 1, action = send("force", door.name) }
			end
		end
	end
end)
