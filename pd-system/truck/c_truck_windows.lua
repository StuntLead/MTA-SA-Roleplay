--[[
	The windows of the work places in the command truck: the rack with the tracker and the jammer, the red phone and the 911
	desk. The map has its own file.
]]

TruckWindows = {}

local rack = nil -- what the server sent about the tracker and the jammer
local rackSince = 0
local calls, units = nil, {}
local selected = nil -- the ID of a 911 call
local phoneMessage, isCalling = nil, false
local callsFirst = 1
local ROWS, UNIT_ROWS = 8, 10

local function ask(...)
	triggerServerEvent("truck:ask", resourceRoot, ...)
end

local function formatTime(milliseconds)
	local seconds = math.max(0, math.floor(milliseconds / 1000))
	return ("%d:%02d"):format(math.floor(seconds / 60), seconds % 60)
end

local function getState()
	return Truck.getState(TruckRoom.getTrailer()) or { broken = {} }
end

---- The rack

local function drawSwitch(title, text, x, y, width, button, action, style)
	TruckUI.box(x, y, width, 84, TruckUI.PANEL)
	TruckUI.text(title, x + 20, y + 10, width - 230, 34, nil, 19)
	TruckUI.text(text, x + 20, y + 44, width - 230, 28, TruckUI.GRAY, 14)
	TruckUI.button(button, x + width - 190, y + 20, 170, 44, action, style)
end

local function drawTracker(x, y, width, height, state)
	TruckUI.box(x, y, width, height, TruckUI.PANEL)
	TruckUI.text("Phone tracker", x + 20, y + 10, 400, 34, nil, 19)
	local text, color = "Type a phone number. The place is a circle on the map table, and gets smaller after one minute.", TruckUI.GRAY
	if rack and rack.track then
		text, color = "Searching for " .. rack.track.number .. (rack.track.isSmall and ": the circle is small now." or ": the circle gets smaller in a moment."), TruckUI.GOOD
	elseif state.broken.dish then
		text, color = "The satellite dish is broken.", TruckUI.BAD
	elseif rack and rack.trackMessage then
		text, color = rack.trackMessage, TruckUI.BAD
	end
	TruckUI.text(text, x + 20, y + 44, width - 40, 26, color, 14)
	TruckUI.numberField(x + 20, y + 80, 300, 48, "Phone number")
	TruckUI.button("Search", x + 336, y + 80, 140, 48, function()
		if TruckUI.getNumber() then
			ask("track", TruckUI.getNumber())
		end
	end, "main")
	if rack and rack.track then
		TruckUI.button("Stop", x + 488, y + 80, 110, 48, function() ask("track") end)
	end
	TruckUI.text("Last searches", x + 20, y + 144, 300, 28, TruckUI.BLUE, 15)
	for index, entry in ipairs(rack and rack.log or {}) do
		local rowY = y + 174 + (index - 1) * 28
		if rowY + 28 < y + height then
			TruckUI.text(Cams.formatDate(entry.time), x + 20, rowY, 190, 26, TruckUI.GRAY, 14)
			TruckUI.text(entry.officer, x + 215, rowY, 250, 26, nil, 14)
			TruckUI.text(entry.number, x + 470, rowY, 150, 26, nil, 14)
		end
	end
end

local function drawRack(screenWidth)
	local width, height = 1240, 760
	local left, top = (screenWidth - width) / 2, 150
	local state, passed = getState(), getTickCount() - rackSince
	TruckUI.panel(left, top, width, height)
	TruckUI.text("Equipment", left + 28, top + 14, 500, 44, nil, 25)
	TruckUI.button("Close", left + width - 138, top + 18, 110, 40, TruckUI.close)

	local x, y, column = left + 28, top + 80, 570
	drawSwitch("Set up the truck", state.up and "Everything is out. The truck can't drive." or "Mast, steps, awning and the wider room. Only when parked.", x, y, column,
		state.up and "Fold in" or "Fold out", function()
			local trailer = TruckRoom.getTrailer()
			ask("setUp", trailer and isElementStreamedIn(trailer) and TruckOutside.isBlocked(trailer) or false)
		end, "main")
	drawSwitch("Blue lights", state.blue and "On" or "Off", x, y + 96, column, state.blue and "Turn off" or "Turn on", function() ask("switch", "blue") end)
	drawSwitch("Floodlights", state.lights and "On" or "Off. Six strong lamps around the trailer.", x, y + 192, column, state.lights and "Turn off" or "Turn on",
		function() ask("switch", "lights") end)

	local jammer, style = "Phones and radios within " .. Truck.JAMMER_RANGE .. " metres are dead.", "bad"
	if state.broken.mast then
		jammer = "The mast is broken."
	elseif rack and rack.jammerLeft then
		jammer, style = "On, " .. formatTime(rack.jammerLeft - passed) .. " left", nil
	elseif rack and rack.cooling and rack.cooling > passed then
		jammer, style = "Cools down, " .. formatTime(rack.cooling - passed) .. " left", "off"
	end
	drawSwitch("Jammer", jammer, x, y + 288, column, state.jammer and "Turn off" or "Turn on", function() ask("jammer") end, style)

	TruckUI.box(x, y + 384, column, 170, TruckUI.PANEL)
	TruckUI.text("State", x + 20, y + 394, 300, 34, nil, 19)
	local lines = {
		{ "Satellite dish", state.broken.dish and "Broken" or "Works", state.broken.dish },
		{ "Mast", state.broken.mast and "Broken" or state.up and "10 metres high" or "Folded in", state.broken.mast },
		{ "Roof drone", (state.drone and "On the roof, " or "Away, ") .. math.floor(rack and rack.battery or 100) .. "%", false },
	}
	for index, line in ipairs(lines) do
		TruckUI.text(line[1], x + 20, y + 400 + index * 34, 250, 30, TruckUI.GRAY, 16)
		TruckUI.text(line[2], x + 280, y + 400 + index * 34, 270, 30, line[3] and TruckUI.BAD or TruckUI.GOOD, 16)
	end
	TruckUI.text("Broken antennas are repaired at the ladder behind the trailer.", x, y + 566, column, 30, TruckUI.GRAY, 14)

	drawTracker(left + 618, top + 80, width - 646, height - 110, state)
end

function TruckWindows.openRack()
	ask("rack")
	TruckUI.open({ draw = drawRack })
end

---- The red phone

local function drawPhone(screenWidth)
	local width, height = 620, 330
	local left, top = (screenWidth - width) / 2, 420
	TruckUI.panel(left, top, width, height)
	TruckUI.box(left, top, width, 4, TruckUI.BAD)
	TruckUI.text("Red phone", left + 28, top + 14, 400, 44, nil, 25)
	TruckUI.button("Close", left + width - 138, top + 18, 110, 40, TruckUI.close)
	TruckUI.numberField(left + 28, top + 84, 340, 54, "Phone number")
	TruckUI.button("Call", left + 382, top + 84, 100, 54, function()
		if TruckUI.getNumber() then
			phoneMessage = nil
			ask("redPhone", TruckUI.getNumber())
		end
	end, "main", 19)
	TruckUI.button("Hang up", left + 492, top + 84, 100, 54, function()
		isCalling, phoneMessage = false, nil
		ask("redPhone")
	end, "bad", 17)
	TruckUI.text(phoneMessage or isCalling and "It rings. Close this window and talk with /p and your text." or "The other side sees the name LSPD Negotiator.",
		left + 28, top + 150, width - 56, 34, phoneMessage and TruckUI.BAD or isCalling and TruckUI.GOOD or TruckUI.GRAY, 16)
	TruckUI.text("Talk with /p and your text. Everybody in the truck hears both sides. The phone has a cable: stay near it. It also works when the jammer is on.",
		left + 28, top + 200, width - 56, 100, TruckUI.GRAY, 15, "left", true)
end

function TruckWindows.openPhone()
	phoneMessage, isCalling = nil, false
	TruckUI.open({ draw = drawPhone })
end

---- The 911 desk

local function getCall()
	for _, call in ipairs(calls or {}) do
		if call.id == selected then
			return call
		end
	end
end

local function getDistance(unit, call)
	return call.x and getDistanceBetweenPoints2D(unit.x, unit.y, call.x, call.y) or 0
end

local function drawCallList(x, y, width)
	if not calls then
		return TruckUI.text("Loading...", x, y, width, 60, TruckUI.GRAY, 17)
	elseif #calls == 0 then
		return TruckUI.text("There are no open calls.", x, y, width, 60, TruckUI.GRAY, 17)
	end
	callsFirst = math.max(1, math.min(callsFirst, #calls - ROWS + 1))
	for index = callsFirst, math.min(#calls, callsFirst + ROWS - 1) do
		local call = calls[index]
		local rowY = y + (index - callsFirst) * 78
		local isHovered = TruckUI.area(x, rowY, width, 70, function() selected = call.id end)
		TruckUI.box(x, rowY, width, 70, TruckUI.PANEL)
		if isHovered or selected == call.id then
			TruckUI.box(x, rowY, width, 70, TruckUI.WHITE, 14)
		end
		TruckUI.box(x, rowY, 4, 70, call.officer and TruckUI.GOOD or TruckUI.BAD)
		TruckUI.text("#" .. call.id .. "  " .. tostring(call.text), x + 18, rowY + 6, width - 30, 32, nil, 16)
		TruckUI.text(call.age .. " min ago, from " .. (call.name or "#" .. tostring(call.number)) .. (call.x and ", " .. getZoneName(call.x, call.y, 10) or "")
			.. (call.officer and "  |  " .. call.officer or ""), x + 18, rowY + 38, width - 30, 26, call.officer and TruckUI.GOOD or TruckUI.GRAY, 14)
	end
end

local function drawUnits(x, y, width, call)
	local list = {}
	for _, unit in ipairs(units) do
		if isElement(unit.player) then
			table.insert(list, unit)
		end
	end
	if call then
		table.sort(list, function(a, b) return getDistance(a, call) < getDistance(b, call) end)
	end
	if #list == 0 then
		return TruckUI.text("Nobody is on duty.", x, y, width, 40, TruckUI.GRAY, 16)
	end
	for index = 1, math.min(#list, UNIT_ROWS) do
		local unit = list[index]
		local rowY = y + (index - 1) * 52
		TruckUI.box(x, rowY, width, 46, TruckUI.PANEL)
		TruckUI.text((unit.callsign and unit.callsign .. "  " or "") .. unit.name, x + 14, rowY + 2, width - 130, 24, nil, 15)
		TruckUI.text((unit.vehicle or (unit.isInside and "In a building" or "On foot")) .. (call and call.x and (", %.1f km"):format(getDistance(unit, call) / 1000) or ""),
			x + 14, rowY + 23, width - 130, 20, TruckUI.GRAY, 13)
		if call then
			TruckUI.button("Send", x + width - 104, rowY + 5, 94, 36, function()
				ask("sendUnit", call.id, unit.player, call.x, call.y, call.text)
			end, "main", 15)
		end
	end
end

local function drawDesk(screenWidth)
	local width, height = 1400, 800
	local left, top = (screenWidth - width) / 2, 130
	local call = getCall()
	TruckUI.panel(left, top, width, height)
	TruckUI.text("911 desk", left + 28, top + 14, 500, 44, nil, 25)
	TruckUI.button("Close", left + width - 138, top + 18, 110, 40, TruckUI.close)
	drawCallList(left + 28, top + 84, 820)
	TruckUI.text("Wheel: scroll  |  Red: nobody goes there yet  |  Green: a unit is on it", left + 28, top + height - 56, 820, 40, TruckUI.GRAY, 14)

	local x = left + 876
	TruckUI.text(call and "Send a unit to call #" .. call.id or "Choose a call", x, top + 76, 500, 36, TruckUI.BLUE, 18)
	drawUnits(x, top + 120, width - 904, call)
	if call then
		TruckUI.button("Close this call", x, top + height - 66, width - 904, 44, function()
			ask("closeCall", call.id)
			selected = nil
		end)
	end
end

function TruckWindows.openDesk()
	calls, selected, callsFirst = nil, nil, 1
	ask("calls", true)
	TruckUI.open({
		draw = drawDesk,
		close = function() ask("calls", false) end,
		key = function(key)
			if key == "mouse_wheel_up" or key == "mouse_wheel_down" then
				callsFirst = math.max(1, callsFirst + (key == "mouse_wheel_up" and -1 or 1))
				return true
			end
		end,
	})
end

---- From the server

addEvent("truck:window", true)
addEventHandler("truck:window", resourceRoot, function(name, ...)
	if name == "rack" then
		rack, rackSince = ..., getTickCount()
	elseif name == "calls" then
		calls, units = ...
	elseif name == "phone" then
		phoneMessage, isCalling = ...
	end
end)

addEvent("truck:destination", true)
addEventHandler("truck:destination", resourceRoot, function(x, y)
	triggerEvent("gps:setDestination", localPlayer, x, y)
end)
