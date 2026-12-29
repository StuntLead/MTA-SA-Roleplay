--[[
	What one can do at the airport with E: seats, the reception, the showroom, the valet, the bar, the lift, the radar and the
	hangar doors. And, in an aircraft, fuel and repairs.
]]

local PILOT_INTERVAL = 200
local HANGAR_RADIUS = 2.6

local function getSpot()
	return getElementData(localPlayer, "airport:spot")
end

local function isTaken(number)
	for _, player in ipairs(getElementsByType("player", root, true)) do
		if player ~= localPlayer and getElementData(player, "airport:spot") == number then
			return true
		end
	end
	return false
end

local function send(event, ...)
	local values = { ... }
	return function()
		VipAirport.send(event, unpack(values))
	end
end

-- The finder is only asked while the player is at the airport. Places are in the system of the airport
local function add(finder)
	ParkPrompt.add(function()
		if VipAirport.isNearby() and not getSpot() then
			local u, v, z = VipAirport.getPlace(localPlayer)
			if VipAirport.isOnPlot(u, v, z) then
				local place = finder(u, v, z)
				if place then
					place[1], place[2] = VipAirport.toWorld(place[1], place[2])
				end
				return place
			end
		end
	end, true)
end

local function addPlace(place, text, radius, action)
	add(function()
		return { place[1], place[2], place[3], text = text, radius = radius, action = action }
	end)
end

---- Seats

ParkPrompt.add(function(x, y, z)
	if getSpot() then
		return { x, y, z, text = "Stand up", radius = 2, action = send("spot", false) }
	end
end, true)

add(function(u, v, z)
	local best, nearest
	for number, spot in ipairs(VipAirport.SEATS) do
		if math.abs(spot.u - u) < 1.9 and math.abs(spot.v - v) < 1.9 then
			local distance = getDistanceBetweenPoints3D(u, v, z, spot.u, spot.v, spot.z)
			if distance < 1.8 and (not nearest or distance < nearest) and not isTaken(number) then
				best, nearest = number, distance
			end
		end
	end
	if best then
		local spot = VipAirport.SEATS[best]
		return { spot.u, spot.v, spot.z, text = spot.text, radius = 1.8, action = send("spot", best) }
	end
end)

---- People and things

addPlace({ -28, -102.6, VipAirport.FLOOR + 1.1 }, "Talk to Olivia", 2.4, function()
	AirportWindows.openReception()
end)
addPlace({ -62.4, -92.4, VipAirport.FLOOR + 1.1 }, "Look at the aircraft for sale", 2.4, AirportShowroom.open)
addPlace({ -38.4, -114.2, VipAirport.GROUND + 1.1 }, "Talk to Danny, the valet", 2.6, send("valet"))
addPlace(VipAirport.BAR, "Get a drink", 1.8, send("drink"))
addPlace(VipAirport.LIFT.bottom, "Go up to the tower", 2, send("lift"))
addPlace(VipAirport.LIFT.top, "Go down", 1.7, send("lift"))
addPlace(VipAirport.PODIUM, "Speak into the microphone", 1.4, function()
	outputChatBox("[VIP Airport] #ffffffType /podium and what you want to say. Everybody in the building hears it.", 224, 184, 104, true)
end)
for _, radar in ipairs(VipAirport.RADARS) do
	addPlace(radar, "Look at the radar", 1.5, AirportWindows.openTower)
end
add(function(u)
	local along = math.max(-55.5, math.min(u, -47.4))
	return { along, VipAirport.BUFFET[2], VipAirport.BUFFET[3], text = "Take something to eat", radius = 1.6, action = send("snack") }
end)

---- Hangar doors

add(function(u, v)
	local number = VipAirport.getHangarAt(u, v, 6)
	if not number then
		return
	end
	local hangar, name = VipAirport.HANGARS[number], "hangar" .. number
	local isInside = VipAirport.getHangarAt(u, v) == number
	local place = isInside and hangar.inner or hangar.panel
	local isOpen = VipAirport.getOpen()[name]
	if isInside or VipAirport.isOwnHangar(number) then
		return { place[1], place[2], place[3], text = isOpen and "Close hangar " .. number or "Open hangar " .. number, radius = HANGAR_RADIUS, action = send("hangar", number) }
	end
	return { place[1], place[2], place[3], text = VipAirport.getHangars()[number] and "Hangar " .. number .. " is rented" or "Hangar " .. number .. " is free", radius = HANGAR_RADIUS,
		action = function()
			outputChatBox("[VIP Airport] #ffffffOlivia at the reception rents the hangars to members.", 224, 184, 104, true)
		end }
end)

---- Fuel and repairs: the pilot stays in the aircraft

local offer -- { event, text }
local service -- { kind, startTick, time }

local function canPilot()
	local vehicle = getPedOccupiedVehicle(localPlayer)
	return vehicle and getVehicleController(vehicle) == localPlayer and VipAirport.isAircraft(vehicle) and VipAirport.isInWorld(vehicle) and not isCursorShowing()
		and not isChatBoxInputActive() and not isConsoleActive() and not isMTAWindowActive() and vehicle or nil
end

setTimer(function()
	offer = nil
	local vehicle = VipAirport.isNearby() and not service and canPilot()
	if not vehicle then
		return
	end
	local u, v, z = VipAirport.getPlace(vehicle)
	local x, y, height = getElementVelocity(vehicle)
	if z < VipAirport.GROUND + 5 and x * x + y * y + height * height < 0.0001 then
		if VipAirport.isInBox(VipAirport.FUEL_STAND, u, v) then
			offer = { "fuel", "Fill the tank, " .. VipAirport.formatMoney(VipAirport.FUEL_PRICE) .. " for a litre" }
		elseif VipAirport.isInBox(VipAirport.WORKSHOP, u, v) then
			offer = { "repair", "Have it repaired for " .. VipAirport.formatMoney(VipAirport.getRepairPrice(vehicle)) }
		end
	end
end, PILOT_INTERVAL, 0)

bindKey("e", "down", function()
	if offer and canPilot() then
		VipAirport.send(offer[1])
		offer = nil
	end
end)

addEvent("airport:service", true)
addEventHandler("airport:service", resourceRoot, function(kind, time)
	service = { kind = kind, startTick = getTickCount(), time = time }
end)

addEventHandler("onClientRender", root, function()
	if not offer and not service then
		return
	end
	local screenWidth = SportUI.start()
	local middle = screenWidth / 2
	if service then
		local share = (getTickCount() - service.startTick) / service.time
		if share >= 1 then
			service = nil
			return
		end
		SportUI.panel(middle - 210, 800, 420, 74, 225, SportUI.GOLD, SportUI.TEAL)
		SportUI.text(service.kind == "fuel" and "Filling the tank, please don't move" or "Rosa repairs your aircraft, please don't move", middle - 190, 808, 380, 30, SportUI.WHITE, 16, "center")
		SportUI.box(middle - 190, 846, 380, 10, SportUI.WHITE, 40)
		SportUI.box(middle - 190, 846, 380 * share, 10, SportUI.GOLD)
	elseif not isCursorShowing() then
		SportUI.panel(middle - 210, 800, 420, 56, 225, SportUI.GOLD, SportUI.TEAL)
		SportUI.box(middle - 194, 814, 32, 30, SportUI.GOLD)
		SportUI.text("E", middle - 194, 814, 32, 30, SportUI.DARK, 18, "center")
		SportUI.text(offer[2], middle - 150, 800, 350, 58, SportUI.WHITE, 17)
	end
end)
