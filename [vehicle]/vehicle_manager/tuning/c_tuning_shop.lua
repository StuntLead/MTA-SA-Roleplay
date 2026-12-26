-- The marker of the tuning shop, and the window that opens for a driver who waits in it.

local SHOP = VehicleTuning.SHOP
local CHECK_INTERVAL = 250
local WIDTH = 600
local ROW_HEIGHT, BUTTON_WIDTH, BUTTON_HEIGHT = 92, 184, 46

local screenWidth, screenHeight = guiGetScreenSize()
local waited = 0
local isAsked = false -- the window opens once, until the driver leaves the marker
local shop -- while the window is open

local function closeShop()
	if shop then
		destroyElement(shop.window)
		shop = nil
		showCursor(false)
	end
end

-- Why this part can't be bought, or nothing if it can.
local function getObstacle(category, level)
	local installed = shop.state.installed[category.key] or 0
	if level == installed then
		return "Installed"
	elseif level < installed then
		return "You have a better one"
	elseif category.parts[level].speed and category.parts[level].speed <= shop.state.stockLimit then
		return "Not faster than yours"
	end
end

local function getCurrentLimit()
	local engine = VehicleTuning.getCategory("engine").parts[shop.state.installed.engine]
	return math.max(shop.state.stockLimit, engine and engine.speed or 0)
end

local function refresh(message)
	guiSetText(shop.status, ("Speed limit of the engine: %d km/h          Your GameCoins: %s GCs"):format(getCurrentLimit(), exports.global:formatMoney(shop.state.credits)))
	for button, offer in pairs(shop.offers) do
		local part = offer.category.parts[offer.level]
		local obstacle = getObstacle(offer.category, offer.level)
		local name = part.speed and ("%s (%d km/h)"):format(part.name, part.speed) or part.name
		guiSetText(button, name .. "\n" .. (obstacle or part.cost .. " GCs"))
		guiSetEnabled(button, not obstacle)
	end
	shop.selected = nil
	guiSetText(shop.message, message or "Click on a part to choose it.")
	guiSetText(shop.buy, "Buy")
	guiSetEnabled(shop.buy, false)
end

local function select(offer)
	local part = offer.category.parts[offer.level]
	local current = offer.category.parts[shop.state.installed[offer.category.key]]
	local missing = part.cost - shop.state.credits
	shop.selected = offer
	guiSetText(shop.message, ("%s: %s instead of %s.%s"):format(offer.category.name, part.name, current and current.name or offer.category.stock:lower(),
		missing > 0 and (" You need %d more GCs."):format(missing) or ""))
	guiSetText(shop.buy, ("Buy for %d GCs"):format(part.cost))
	guiSetEnabled(shop.buy, missing <= 0)
end

local function onClick(button)
	if button ~= "left" then
		return
	elseif source == shop.close then
		closeShop()
	elseif source == shop.buy and shop.selected then
		guiSetEnabled(shop.buy, false) -- until the server has answered
		triggerServerEvent("tuning:buy", resourceRoot, shop.selected.category.key, shop.selected.level)
	elseif shop.offers[source] then
		select(shop.offers[source])
	end
end

local function openShop()
	local height = 60 + #VehicleTuning.CATEGORIES * ROW_HEIGHT + 60
	local window = guiCreateWindow((screenWidth - WIDTH) / 2, (screenHeight - height) / 2, WIDTH, height, "Vehicle Tuning - " .. exports.global:getVehicleName(getPedOccupiedVehicle(localPlayer)), false)
	guiWindowSetSizable(window, false)
	shop = { window = window, offers = {} }
	shop.status = guiCreateLabel(15, 28, WIDTH - 30, 18, "", false, window)

	for row, category in ipairs(VehicleTuning.CATEGORIES) do
		local y = 58 + (row - 1) * ROW_HEIGHT
		local title = guiCreateLabel(15, y, 70, 18, category.name, false, window)
		guiSetFont(title, "default-bold-small")
		guiLabelSetColor(title, 255, 194, 14)
		guiCreateLabel(85, y, WIDTH - 100, 18, category.info, false, window)
		for level in ipairs(category.parts) do
			local button = guiCreateButton(15 + (level - 1) * (BUTTON_WIDTH + 9), y + 22, BUTTON_WIDTH, BUTTON_HEIGHT, "", false, window)
			shop.offers[button] = { category = category, level = level }
		end
	end

	shop.message = guiCreateLabel(15, height - 52, WIDTH - 290, 36, "", false, window)
	guiLabelSetHorizontalAlign(shop.message, "left", true)
	guiLabelSetVerticalAlign(shop.message, "center")
	shop.buy = guiCreateButton(WIDTH - 265, height - 50, 140, 32, "Buy", false, window)
	shop.close = guiCreateButton(WIDTH - 115, height - 50, 100, 32, "Close", false, window)
	addEventHandler("onClientGUIClick", window, onClick)
	showCursor(true)
end

local function isWaitingInShop()
	local vehicle = getPedOccupiedVehicle(localPlayer)
	if not vehicle or getVehicleController(vehicle) ~= localPlayer or getElementInterior(localPlayer) ~= SHOP.interior or getElementDimension(localPlayer) ~= SHOP.dimension then
		return false
	end
	local x, y, z = getElementPosition(vehicle)
	return getDistanceBetweenPoints3D(x, y, z, SHOP.x, SHOP.y, SHOP.z) <= SHOP.radius
end

addEvent("tuning:show", true)
addEventHandler("tuning:show", resourceRoot, function(state, message)
	if not shop then
		-- The answer can come after the driver has left, or has closed the window.
		if message or not isWaitingInShop() then
			return
		end
		openShop()
	end
	shop.state = state
	refresh(message)
end)

addEventHandler("onClientResourceStart", resourceRoot, function()
	local marker = createMarker(SHOP.x, SHOP.y, SHOP.z - 1, "cylinder", SHOP.radius * 2, 255, 194, 14, 80)
	setElementInterior(marker, SHOP.interior)
	setElementDimension(marker, SHOP.dimension)

	setTimer(function()
		if not isWaitingInShop() then
			waited, isAsked = 0, false
			closeShop()
		elseif not isAsked then
			waited = waited + CHECK_INTERVAL
			if waited >= SHOP.wait then
				isAsked = true
				triggerServerEvent("tuning:open", resourceRoot)
			end
		end
	end, CHECK_INTERVAL, 0)
end)
