-- The ticket stand: tickets, day passes, and the shifts of the people who work in the park.

local WIDTH, HEIGHT = 940, 846
local X, Y = (1920 - WIDTH) / 2, (1080 - HEIGHT) / 2
local ROW = 82
local PINK, CYAN, GREEN = tocolor(255, 95, 208), tocolor(40, 232, 255), tocolor(77, 255, 154)
local MAX_TICKETS = 10
local LEAVE_DISTANCE = 6

local isOpen = false
local amounts = {} -- [ride] = how many tickets to buy
local owned = { tickets = {} } -- tickets = { [name of the ride] = number }, pass = until when

local function updateOwned()
	owned = { tickets = {} }
	local name, now = getPlayerName(localPlayer):gsub("_", " "), getRealTime().timestamp
	for _, item in pairs(exports["item-system"]:getItems(localPlayer) or {}) do
		if item[1] == Park.TICKET_ITEM then
			owned.tickets[item[2]] = (owned.tickets[item[2]] or 0) + 1
		elseif item[1] == Park.PASS_ITEM then
			local untilText, owner, ends = unpack(split(tostring(item[2]), ";"))
			if owner == name and (tonumber(ends) or 0) > now then
				owned.pass = untilText
			end
		end
	end
end

-- "pass", "ticket" or nothing: with what the player can take this ride. Good enough for the text on the screen, the server checks it.
function Park.getOwnAdmission(id)
	updateOwned()
	return owned.pass and "pass" or owned.tickets[Park.RIDES[id].name] and "ticket" or nil
end

local lowest, highest = math.huge, 0
for _, ride in pairs(Park.RIDES) do
	lowest, highest = math.min(lowest, ride.wage), math.max(highest, ride.wage)
end
local wages = lowest .. " to $" .. highest

local function draw()
	UI.begin()
	UI.rect(X, Y, WIDTH, HEIGHT, tocolor(16, 14, 44, 245))
	UI.frame(X, Y, WIDTH, HEIGHT, PINK, 4)
	UI.frame(X + 8, Y + 8, WIDTH - 16, HEIGHT - 16, tocolor(40, 232, 255, 120), 2)
	UI.area(X, Y, WIDTH, HEIGHT)
	UI.text("SANTA MARIA FUN PIER", X + 36, Y + 26, 500, 44, 26, CYAN)
	UI.text("Cash: $" .. UI.money(getElementData(localPlayer, "money") or 0), X + WIDTH - 336, Y + 26, 300, 44, 17, UI.WHITE, "right")

	local y = Y + 84
	for index, id in ipairs(Park.RIDE_ORDER) do
		local ride, amount = Park.RIDES[id], amounts[id] or 1
		local count = owned.tickets[ride.name]
		UI.rect(X + 28, y, WIDTH - 56, ROW - 8, tocolor(255, 255, 255, index % 2 == 1 and 18 or 10))
		UI.text(ride.name, X + 48, y + 6, 330, 36, 20, GREEN)
		UI.text(ride.kind .. ", $" .. UI.money(ride.price) .. " for one ride", X + 48, y + 40, 360, 28, 13, UI.WHITE)
		if count then
			UI.text(count == 1 and "You have 1 ticket" or "You have " .. count .. " tickets", X + 380, y + 20, 200, 36, 13, tocolor(255, 225, 74))
		end
		UI.button("-", X + 588, y + 15, 40, 44, amount > 1, function() amounts[id] = amount - 1 end, { 70, 60, 150 })
		UI.text(amount, X + 628, y + 15, 50, 44, 20, UI.WHITE, "center")
		UI.button("+", X + 678, y + 15, 40, 44, amount < MAX_TICKETS, function() amounts[id] = amount + 1 end, { 70, 60, 150 })
		UI.button("Buy  $" .. UI.money(ride.price * amount), X + 734, y + 15, 160, 44, true, function()
			triggerServerEvent("park:buy", resourceRoot, id, amount)
		end, { 200, 50, 140 })
		y = y + ROW
	end

	y = y + 6
	UI.rect(X + 28, y, WIDTH - 56, ROW, tocolor(255, 225, 74, 30))
	UI.text("Day pass", X + 48, y + 8, 330, 38, 20, tocolor(255, 225, 74))
	UI.text(owned.pass and "Yours is good until " .. owned.pass or "All rides, as often as you like, for " .. Park.PASS_HOURS .. " hours. It carries your name.", X + 48, y + 44, 640, 28, 13, UI.WHITE)
	UI.button("Buy  $" .. UI.money(Park.PASS_PRICE), X + 734, y + 18, 160, 46, not owned.pass, function()
		triggerServerEvent("park:buy", resourceRoot, "pass")
	end, { 200, 50, 140 })

	y = y + ROW + 12
	local isWorker = getElementData(localPlayer, "park:worker")
	UI.text("Work in the park", X + 48, y + 2, 360, 34, 18, CYAN)
	UI.text(isWorker and "You are at work. Go to the desk of any ride to run it." or "Run a ride and get $" .. wages .. " for every rider.", X + 48, y + 36, 640, 28, 14, UI.WHITE)
	UI.button(isWorker and "End shift" or "Start shift", X + 734, y + 12, 160, 46, true, function()
		triggerServerEvent("park:work", resourceRoot)
	end, isWorker and { 130, 44, 44 } or { 40, 130, 120 })
	UI.button("Close", X + (WIDTH - 160) / 2, Y + HEIGHT - 62, 160, 42, true, Park.closeBooth, { 60, 56, 90 })
end

local function onKey(key, isPressed)
	if not isPressed or isChatBoxInputActive() or isConsoleActive() then
		return
	end
	if key == "escape" or key == "backspace" then
		cancelEvent()
		Park.closeBooth()
	elseif key == "mouse1" then
		UI.click(false)
	end
end

local checkTimer

function Park.closeBooth()
	if not isOpen then
		return
	end
	isOpen = false
	killTimer(checkTimer)
	removeEventHandler("onClientRender", root, draw)
	removeEventHandler("onClientKey", root, onKey)
	UI.unload()
	showCursor(false)
	setElementData(localPlayer, "exclusiveGUI", false, false)
end

local function openBooth()
	if isOpen or getElementData(localPlayer, "exclusiveGUI") then
		return
	end
	isOpen, amounts = true, {}
	updateOwned()
	setElementData(localPlayer, "exclusiveGUI", true, false)
	showCursor(true)
	addEventHandler("onClientRender", root, draw)
	addEventHandler("onClientKey", root, onKey)
	checkTimer = setTimer(function()
		local x, y, z = getElementPosition(localPlayer)
		if isPedDead(localPlayer) or getDistanceBetweenPoints3D(x, y, z, unpack(Park.COUNTER)) > LEAVE_DISTANCE then
			Park.closeBooth()
		else
			updateOwned()
		end
	end, 1000, 0)
end

ParkPrompt.add(function()
	return { Park.COUNTER[1] - 0.9, Park.COUNTER[2], Park.COUNTER[3] + 0.5, radius = 2.4, text = "Buy tickets", action = openBooth }
end)

addEvent("park:bought", true)
addEventHandler("park:bought", resourceRoot, function()
	playSound("park/sounds/ticket.wav")
	setTimer(updateOwned, 300, 1)
end)

addEventHandler("onClientResourceStop", resourceRoot, Park.closeBooth)
