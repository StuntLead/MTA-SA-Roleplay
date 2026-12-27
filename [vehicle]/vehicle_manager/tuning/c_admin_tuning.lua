-- The window of "ADM: Tuning" in the right-click menu of a vehicle. A click on a part puts it on at once, for free.

local WIDTH = 600
local ROW_HEIGHT, BUTTON_WIDTH, BUTTON_HEIGHT = 74, 136, 32
local COLOR_INSTALLED, COLOR_NORMAL = "FF78E678", "FFAAAAAA"

local screenWidth, screenHeight = guiGetScreenSize()
local panel -- while the window is open

local function closePanel()
	if panel then
		destroyElement(panel.window)
		panel = nil
		showCursor(false)
	end
end

local function getPart(offer)
	return offer.category.parts[offer.level]
end

-- An engine that isn't faster than the own one of the vehicle does nothing.
local function isUseless(offer)
	local part = getPart(offer)
	return part ~= nil and part.speed ~= nil and part.speed <= panel.state.stockLimit
end

local function refresh(message)
	local engine = VehicleTuning.getCategory("engine").parts[panel.state.installed.engine]
	guiSetText(panel.status, ("Speed limit of the engine: %d km/h (stock: %d km/h)"):format(math.max(panel.state.stockLimit, engine and engine.speed or 0), panel.state.stockLimit))
	for button, offer in pairs(panel.offers) do
		local part = getPart(offer)
		local isInstalled = (panel.state.installed[offer.category.key] or 0) == offer.level
		local text = part and part.name or offer.category.stock
		if part and part.speed then
			text = isUseless(offer) and not isInstalled and text .. " (not faster)" or ("%s (%d km/h)"):format(text, part.speed)
		end
		guiSetText(button, text)
		guiSetProperty(button, "NormalTextColour", isInstalled and COLOR_INSTALLED or COLOR_NORMAL)
		guiSetEnabled(button, isInstalled or not isUseless(offer))
	end
	panel.isRemovalAsked = false
	guiSetText(panel.stock, "All stock")
	guiSetText(panel.message, message or "Green is what the vehicle has now. Click on another part to put it on.")
end

local function install(parts)
	triggerServerEvent("tuning:admin:install", resourceRoot, panel.vehicle, parts)
end

local function installBest()
	local parts = {}
	for _, category in ipairs(VehicleTuning.CATEGORIES) do
		local offer = { category = category, level = #category.parts }
		if not isUseless(offer) then
			parts[category.key] = offer.level
		end
	end
	install(parts)
end

-- The owner may have paid for the parts, so this needs a second click.
local function installStock()
	if not panel.isRemovalAsked then
		panel.isRemovalAsked = true
		guiSetText(panel.stock, "Click again")
		guiSetText(panel.message, "This takes all parts off, also the ones that the owner has paid for. Click again to do that.")
		return
	end
	local parts = {}
	for _, category in ipairs(VehicleTuning.CATEGORIES) do
		parts[category.key] = 0
	end
	install(parts)
end

local function onClick(button)
	if button ~= "left" then
		return
	elseif source == panel.close then
		closePanel()
	elseif source == panel.best then
		installBest()
	elseif source == panel.stock then
		installStock()
	elseif panel.offers[source] then
		local offer = panel.offers[source]
		install({ [offer.category.key] = offer.level })
	end
end

local function openPanel(vehicle)
	closePanel()
	local height = 58 + #VehicleTuning.CATEGORIES * ROW_HEIGHT + 86
	local id = getElementData(vehicle, "dbid")
	local window = guiCreateWindow((screenWidth - WIDTH) / 2, (screenHeight - height) / 2, WIDTH, height,
		("ADM: Tuning - %s (%s)"):format(exports.global:getVehicleName(vehicle), id > 0 and "VIN " .. id or "temporary"), false)
	guiWindowSetSizable(window, false)
	panel = { window = window, vehicle = vehicle, offers = {} }
	panel.status = guiCreateLabel(15, 28, WIDTH - 30, 18, "", false, window)

	for row, category in ipairs(VehicleTuning.CATEGORIES) do
		local y = 58 + (row - 1) * ROW_HEIGHT
		local title = guiCreateLabel(15, y, 70, 18, category.name, false, window)
		guiSetFont(title, "default-bold-small")
		guiLabelSetColor(title, 255, 194, 14)
		guiCreateLabel(85, y, WIDTH - 100, 18, category.info, false, window)
		for level = 0, #category.parts do
			local button = guiCreateButton(15 + level * (BUTTON_WIDTH + 8), y + 22, BUTTON_WIDTH, BUTTON_HEIGHT, "", false, window)
			panel.offers[button] = { category = category, level = level }
		end
	end

	panel.message = guiCreateLabel(15, height - 82, WIDTH - 30, 34, "", false, window)
	guiLabelSetHorizontalAlign(panel.message, "left", true)
	panel.best = guiCreateButton(15, height - 42, 136, 30, "Best parts", false, window)
	panel.stock = guiCreateButton(159, height - 42, 136, 30, "All stock", false, window)
	panel.close = guiCreateButton(WIDTH - 151, height - 42, 136, 30, "Close", false, window)
	addEventHandler("onClientGUIClick", window, onClick)
	showCursor(true)
end

-- From the right-click menu.
addEvent("tuning:admin", false)
addEventHandler("tuning:admin", root, function(vehicle)
	triggerServerEvent("tuning:admin:open", resourceRoot, vehicle)
end)

addEvent("tuning:admin:show", true)
addEventHandler("tuning:admin:show", resourceRoot, function(vehicle, state, message)
	if not isElement(vehicle) then
		return
	elseif not message then
		openPanel(vehicle)
	elseif not panel or panel.vehicle ~= vehicle then
		return -- the answer came after the window was closed
	end
	panel.state = state
	refresh(message)
end)

-- The vehicle was deleted, or it was loaded again.
addEventHandler("onClientElementDestroy", root, function()
	if panel and source == panel.vehicle then
		closePanel()
	end
end)
