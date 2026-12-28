-- The window of Melina Dupont's shop for custom skins.

local WIDTH, HEIGHT, SCRIPTER_HEIGHT = 340, 400, 34
local MARGIN = 10
local PICTURE_TIMEOUT, BUY_PAUSE = 20000, 1500
local GREEN, YELLOW, RED = { 120, 220, 120 }, { 255, 210, 90 }, { 255, 110, 110 }

local screenWidth, screenHeight = guiGetScreenSize()
local shop -- while the window is open

local function getSelected()
	local row = guiGridListGetSelectedItem(shop.grid)
	return row and row ~= -1 and shop.skins[row + 1] or nil
end

local function getOwnerText(skin)
	return not skin.owner and "Everyone" or skin.canBuy and "Only you" or skin.owner
end

local function setStatus(text, color)
	guiSetText(shop.status, text)
	guiLabelSetColor(shop.status, unpack(color))
end

-- What the window says about a skin, and if it can be bought.
local function describe(skin)
	local price = "$" .. exports.global:formatMoney(skin.price)
	if not isClothingLoaded(skin.id) then
		if getTickCount() - shop.shownAt < PICTURE_TIMEOUT then
			return "Loading the picture...", YELLOW, false
		end
		return "The picture of this skin doesn't load.", RED, false
	elseif not skin.canBuy then
		return "Only " .. skin.owner .. " can buy it.", YELLOW, false
	elseif not exports.global:hasMoney(localPlayer, skin.price) then
		return "You need " .. price .. " in cash.", RED, false
	elseif shop.bought == skin.id then
		return "You bought it. It's in your inventory.", GREEN, true
	end
	return "It costs " .. price .. " in cash.", GREEN, true
end

local function showSelected()
	local skin = getSelected()
	local text, color, canBuy
	if skin then
		text, color, canBuy = describe(skin)
	else
		text, color, canBuy = #shop.skins == 0 and "There are no skins for sale right now." or "Click a skin to see it on Melina.", YELLOW, false
	end

	guiSetText(shop.info, skin and ("%s  -  skin ID %d"):format(skin.name, skin.model) or "")
	setStatus(text, color)
	canBuy = canBuy and getTickCount() >= (shop.buyAgainAt or 0)
	if canBuy ~= shop.canBuy then -- only on a change, otherwise a click could get lost
		shop.canBuy = canBuy
		guiSetEnabled(shop.buy, canBuy)
	end
	if shop.remove then
		guiSetEnabled(shop.remove, skin ~= nil)
	end
end

-- The picture arrives later and the money can change, so the text is checked again and again.
local function refreshSelected()
	if shop and getSelected() then
		showSelected()
	end
end

local function selectSkin()
	shop.shownAt = getTickCount()
	shop.bought = nil
	Preview.show(getSelected())
	showSelected()
end

local function fillGrid(selected)
	guiGridListClear(shop.grid)
	for index, skin in ipairs(shop.skins) do
		local row = guiGridListAddRow(shop.grid)
		guiGridListSetItemText(shop.grid, row, 1, skin.name, false, false)
		guiGridListSetItemText(shop.grid, row, 2, getOwnerText(skin), false, false)
		guiGridListSetItemText(shop.grid, row, 3, "$" .. exports.global:formatMoney(skin.price), false, false)
		if skin.owner then
			local color = skin.canBuy and GREEN or YELLOW
			guiGridListSetItemColor(shop.grid, row, 2, unpack(color))
		end
		if skin.id == selected then
			guiGridListSetSelectedItem(shop.grid, row, 1)
		end
	end
	selectSkin()
end

function closeCustomShop()
	if not shop then
		return
	end
	closeAddSkin()
	removeEventHandler("account:changingchar", root, closeCustomShop)
	removeEventHandler("onClientPlayerWasted", localPlayer, closeCustomShop)
	killTimer(shop.timer)
	if isElement(shop.window) then
		destroyElement(shop.window)
	end
	shop = nil
	showCursor(false)
	Preview.stop()
end

local function addScripterButtons()
	guiSetSize(shop.window, WIDTH, HEIGHT + SCRIPTER_HEIGHT, false)
	local half = (WIDTH - 3 * MARGIN) / 2
	shop.add = guiCreateButton(MARGIN, HEIGHT - 6, half, 28, "Add new custom skin", false, shop.window)
	shop.remove = guiCreateButton(2 * MARGIN + half, HEIGHT - 6, half, 28, "Remove from shop", false, shop.window)
	guiSetEnabled(shop.remove, false)

	addEventHandler("onClientGUIClick", shop.add, function()
		openAddSkin()
	end, false)
	addEventHandler("onClientGUIClick", shop.remove, function()
		local skin = getSelected()
		if not skin then
			return
		end
		if shop.confirm ~= skin.id then -- the first click only asks
			shop.confirm = skin.id
			return guiSetText(shop.remove, "Really remove it?")
		end
		triggerServerEvent("clothes:shop:remove", resourceRoot, skin.id)
	end, false)
end

local function resetRemoveButton()
	shop.confirm = nil
	if shop.remove then
		guiSetText(shop.remove, "Remove from shop")
	end
end

-- Exported: called when a player talks to Melina.
function openClothesWizard()
	closeCustomShop()
	closeClothesWizard()
	closeWindow()

	shop = { skins = {}, shownAt = getTickCount(), canBuy = false }
	local window = guiCreateWindow(screenWidth - WIDTH - 25, (screenHeight - HEIGHT - SCRIPTER_HEIGHT) / 2, WIDTH, HEIGHT, "Dupont Fashion - Custom skins", false)
	guiWindowSetSizable(window, false)
	shop.window = window

	local inner = WIDTH - 2 * MARGIN
	shop.grid = guiCreateGridList(MARGIN, 26, inner, 200, false, window)
	guiGridListAddColumn(shop.grid, "Skin", 0.52)
	guiGridListAddColumn(shop.grid, "For", 0.24)
	guiGridListAddColumn(shop.grid, "Price", 0.16)
	guiGridListSetSortingEnabled(shop.grid, false)

	shop.info = guiCreateLabel(MARGIN, 233, inner, 18, "", false, window)
	guiSetFont(shop.info, "default-bold-small")
	shop.status = guiCreateLabel(MARGIN, 252, inner, 18, "", false, window)
	setStatus("Melina gets her collection...", YELLOW)

	guiCreateLabel(MARGIN, 281, 40, 18, "Turn", false, window)
	shop.turn = guiCreateScrollBar(MARGIN + 40, 279, inner - 150, 20, true, false, window)
	guiSetProperty(shop.turn, "StepSize", "0.05")
	shop.face = guiCreateButton(WIDTH - MARGIN - 100, 276, 100, 26, "Show the face", false, window)

	shop.buy = guiCreateButton(MARGIN, 314, inner, 34, "Buy", false, window)
	guiSetEnabled(shop.buy, false)
	local half = (WIDTH - 3 * MARGIN) / 2
	shop.designs = guiCreateButton(MARGIN, 356, half, 30, "My own designs", false, window)
	shop.close = guiCreateButton(2 * MARGIN + half, 356, half, 30, "Close", false, window)

	addEventHandler("onClientGUIClick", shop.grid, function()
		resetRemoveButton()
		selectSkin()
	end, false)
	addEventHandler("onClientGUIScroll", shop.turn, function()
		Preview.setTurn(guiScrollBarGetScrollPosition(shop.turn) * 3.6)
	end, false)
	addEventHandler("onClientGUIClick", shop.face, function()
		guiSetText(shop.face, Preview.toggleFace() and "Show it all" or "Show the face")
	end, false)
	addEventHandler("onClientGUIClick", shop.buy, function()
		local skin = getSelected()
		if skin then
			shop.buyAgainAt = getTickCount() + BUY_PAUSE
			showSelected()
			triggerServerEvent("clothes:shop:buy", resourceRoot, skin.id)
		end
	end, false)
	addEventHandler("onClientGUIClick", shop.designs, function()
		closeCustomShop()
		openDesigns(dupont_ped)
	end, false)
	addEventHandler("onClientGUIClick", shop.close, closeCustomShop, false)

	addEventHandler("account:changingchar", root, closeCustomShop)
	addEventHandler("onClientPlayerWasted", localPlayer, closeCustomShop)
	shop.timer = setTimer(refreshSelected, 500, 0)

	showCursor(true)
	Preview.start()
	triggerServerEvent("clothes:shop:open", resourceRoot)
	triggerServerEvent("clothes:pedSay", localPlayer, getElementData(dupont_ped, "name"), "greet")
end

addEvent("clothes:shop:list", true)
addEventHandler("clothes:shop:list", resourceRoot, function(skins, isScripter, selected)
	if not shop then
		return
	end
	shop.skins = skins
	if isScripter and not shop.add then
		addScripterButtons()
	end
	resetRemoveButton()
	fillGrid(selected)
end, false)

addEvent("clothes:shop:bought", true)
addEventHandler("clothes:shop:bought", resourceRoot, function(id)
	playSoundFrontEnd(12)
	if shop then
		shop.bought = id
		refreshSelected()
	end
end, false)

-- The windows of the shop belong together: the one for a new skin blocks this one.
function setCustomShopEnabled(isEnabled)
	if shop then
		guiSetEnabled(shop.window, isEnabled)
	end
end

addEventHandler("onClientElementStreamOut", dupont_ped, function()
	closeCustomShop()
end, false)
addEventHandler("onClientResourceStop", resourceRoot, function()
	closeCustomShop()
end, false)
