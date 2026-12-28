--[[
	Looking at a bag in a boutique: MallShop.open(store, look). The camera goes to the counter, where the bag can be turned
	with the mouse. The panel on the right shows the colors, the limited editions and the price. One pays in cash, by bank
	or with GCs. The staff on duty can offer the bag to a customer instead.
]]

MallShop = {}

local FOV = 40
local DISTANCE = 2.7 -- times the size of the bag
local SPIN = 14 -- degrees per second, until somebody turns it
local START_TURN = -28
local SIDE = 0.34 -- how far the bag is left of the middle, because of the panel
local PANEL_WIDTH, PANEL_MARGIN = 400, 40
local GOLD, WHITE, GRAY, GOOD, BAD = MallPanel.GOLD, MallPanel.WHITE, MallPanel.GRAY, MallPanel.GOOD, MallPanel.BAD
local addArea, drawLine, drawButton, color = MallPanel.area, MallPanel.line, MallPanel.button, MallPanel.color

local view -- what is open: { store, bag, wares, selected, object, turn, height, zoom, isDragged, message, ... }

local function getBag()
	return Mall.BAGS[view.bag]
end

---- What can be chosen

local function updateWares()
	local bag, catalog = getBag(), Mall.getCatalog()
	view.wares = {}
	for look, entry in ipairs(bag.looks) do
		table.insert(view.wares, { look = look, name = entry[1], color = entry.pattern and entry[3] or entry[2], price = catalog.prices[view.bag] or bag.price })
	end
	for _, edition in ipairs(catalog.editions) do
		if edition.bag == view.bag then
			table.insert(view.wares, {
				look = edition.look, name = edition.name, color = Mall.getLook(view.bag, edition.look)[2], price = edition.price,
				edition = edition.id, left = edition.amount - edition.sold, amount = edition.amount, piece = edition.sold + 1,
			})
		end
	end
end

local function getWare()
	return view.wares[view.selected]
end

local function showBag()
	local look = getWare().look
	if view.shownLook ~= look then
		if view.object then
			destroyElement(view.object)
		end
		local stage = Mall.BOUTIQUES[view.store].stage
		view.object = MallBags.create(view.bag, look, true, stage[1], stage[2], stage[3], Mall.STORES[view.store].angle + view.turn)
		view.shownLook = look
	end
end

local function select(index)
	view.selected = (index - 1) % #view.wares + 1
	view.confirming, view.message = nil, nil
	showBag()
end

---- Buying

local function getBalance(method)
	local key = method == "cash" and "money" or method == "bank" and "bankmoney" or "credits"
	return tonumber(getElementData(localPlayer, key)) or 0
end

local function buy(method)
	local ware = getWare()
	if view.isWaiting then
		return
	elseif view.confirming ~= method then
		view.confirming, view.message = method, nil
		return
	end
	view.confirming, view.isWaiting = nil, true
	triggerServerEvent("mall:bag:buy", resourceRoot, view.bag, ware.look, ware.edition or false, method, ware.price)
end

addEvent("mall:bag:result", true)
addEventHandler("mall:bag:result", resourceRoot, function(isSold, message)
	if view then
		view.isWaiting = false
		view.message = isSold and message .. " is yours!" or message
		view.messageColor = isSold and GOOD or BAD
	end
end)

local function offer()
	local ware = getWare()
	view.isAsking = true
	MallBags.askCustomer("Offer the " .. getBag().name .. ", " .. ware.name, false, function(name)
		triggerServerEvent("mall:bag:offerWare", resourceRoot, view.bag, ware.look, ware.edition or false, name)
	end, function()
		if view then
			view.isAsking = false
		end
	end)
end

---- The panel

local function drawPanel()
	local screenWidth, screenHeight = guiGetScreenSize()
	local scale = MallPanel.start(view.isAsking)
	local bag, ware = getBag(), getWare()
	local editions = #view.wares - #bag.looks
	local width = PANEL_WIDTH * scale
	local height = (560 + (editions > 0 and 34 + editions * 36 or 0) + (view.isStaff and 50 or 0)) * scale
	local x, y = screenWidth - width - PANEL_MARGIN * scale, (screenHeight - height) / 2
	local left, top, inner = MallPanel.background(view.store, x, y, width, height)
	drawLine(bag.name, left, top, inner, 26 * scale, WHITE, "center")
	drawLine(("%s, holds %d kg more"):format(bag.kind:gsub("^%l", string.upper), bag.space), left, top + 26 * scale, inner, 24 * scale, GRAY, "center")
	top = top + 72 * scale

	-- The colors
	drawLine("Color", left, top, inner, 24 * scale, GOLD)
	drawLine(ware.edition and "" or ware.name, left, top, inner, 24 * scale, WHITE, "right")
	top = top + 30 * scale
	local size, gap = 44 * scale, 12 * scale
	for index in ipairs(bag.looks) do
		MallPanel.swatch(view.wares[index].color, left + (index - 1) * (size + gap), top, size, index == view.selected, function() select(index) end)
	end
	top = top + size + 20 * scale

	if editions > 0 then
		drawLine("Limited editions", left, top, inner, 24 * scale, GOLD)
		top = top + 30 * scale
		for index = #bag.looks + 1, #view.wares do
			local entry = view.wares[index]
			local isHovered = addArea(left, top, inner, 32 * scale, function() select(index) end)
			dxDrawRectangle(left, top, inner, 32 * scale, index == view.selected and color(GOLD, 70) or tocolor(255, 255, 255, isHovered and 45 or 18))
			dxDrawRectangle(left + 6 * scale, top + 6 * scale, 20 * scale, 20 * scale, color(entry.color))
			drawLine(entry.name, left + 36 * scale, top, inner - 150 * scale, 32 * scale, WHITE)
			drawLine(("%d of %d left"):format(entry.left, entry.amount), left, top, inner - 8 * scale, 32 * scale, GRAY, "right")
			top = top + 36 * scale
		end
		top = top + 4 * scale
	end

	local cost = Mall.getPriceInGC(ware.price)
	MallTools.drawText(MallTools.formatMoney(ware.price), left, top, inner, 48 * scale, color(WHITE), math.floor(28 * scale))
	top = top + 50 * scale
	drawLine(ware.edition and ("Yours is number %02d/%02d"):format(ware.piece, ware.amount) or "or " .. cost .. " GCs", left, top, inner, 24 * scale, GRAY, "center")
	top = top + 36 * scale

	for _, entry in ipairs({
		{ "cash", "Pay in cash", MallTools.formatMoney(getBalance("cash")) },
		{ "bank", "Pay by bank", MallTools.formatMoney(getBalance("bank")) },
		{ "gc", "Pay " .. cost .. " GCs", getBalance("gc") .. " GCs" },
	}) do
		local method, text, balance = unpack(entry)
		local isConfirming = view.confirming == method
		drawButton(isConfirming and "Click again to buy it" or text, left, top, inner * 0.62, 38 * scale, function() buy(method) end, isConfirming)
		drawLine(balance, left, top, inner, 38 * scale, GRAY, "right")
		top = top + 44 * scale
	end
	if view.isStaff then
		drawButton("Offer it to a customer", left, top + 6 * scale, inner, 38 * scale, offer)
		top = top + 50 * scale
	end
	if view.message then
		dxDrawText(view.message, left, top + 2 * scale, left + inner, top + 44 * scale, color(view.messageColor), 1.1 * scale, "default", "center", "center", true, true)
	else
		drawLine("Turn it with the mouse. The wheel zooms.", left, top + 2 * scale, inner, 40 * scale, GRAY, "center")
	end
	drawButton("Close (Backspace)", left, y + height - 48 * scale, inner, 34 * scale, MallShop.close)
end

---- The camera

local function setCamera()
	local store, bag = Mall.STORES[view.store], getBag()
	local stage = Mall.BOUTIQUES[view.store].stage
	local distance = math.max(bag.size[1], bag.size[2] * 1.6) * DISTANCE * view.zoom
	local x, y, z = stage[1], stage[2], stage[3] + bag.size[2] * 0.48
	local side = distance * math.tan(math.rad(FOV / 2)) * SIDE
	local rightX, rightY = -store.outY * side, store.outX * side
	local flat, up = distance * math.cos(view.height), distance * math.sin(view.height)
	setCameraMatrix(x + store.outX * flat + rightX, y + store.outY * flat + rightY, z + up, x + rightX, y + rightY, z, 0, FOV)
end

local function render()
	local now = getTickCount()
	local time = math.min(100, now - view.tick) / 1000
	view.tick = now
	if not view.isTurned then
		view.turn = view.turn + SPIN * time
	end
	if view.object then
		setElementRotation(view.object, 0, 0, Mall.STORES[view.store].angle + view.turn)
	end
	setCamera()
	drawPanel()
end

local function click(button, state, x, y)
	if button ~= "left" then
		return
	elseif state == "up" then
		view.isDragged = false
		return
	elseif view.isAsking then
		return
	end
	if MallPanel.press(x, y) then
		return
	end
	view.isDragged, view.cursor = true, { x, y }
end

local function moveCursor(_, _, x, y)
	if view.isDragged then
		view.turn = view.turn + (x - view.cursor[1]) * 0.4
		view.height = math.max(-0.05, math.min(1.1, view.height + (y - view.cursor[2]) * 0.004))
		view.isTurned, view.cursor = true, { x, y }
	end
end

local function zoom(key)
	if not view.isAsking then
		view.zoom = math.max(0.45, math.min(1.15, view.zoom + (key == "mouse_wheel_up" and -0.06 or 0.06)))
	end
end

local function pressKey(key)
	if view.isAsking then
		return
	elseif key == "backspace" then
		MallShop.close()
	else
		select(view.selected + (key == "arrow_r" and 1 or -1))
	end
end

local KEYS = { mouse_wheel_up = zoom, mouse_wheel_down = zoom, backspace = pressKey, arrow_l = pressKey, arrow_r = pressKey }

---- Opening and closing

-- Something has happened to the player, or the shutter came down
local function mustClose()
	local x, y, z = getElementPosition(localPlayer)
	local status = getElementData(Mall.getElement(view.store), "status")
	return isPedDead(localPlayer) or getElementData(localPlayer, "loggedin") ~= 1 or getElementDimension(localPlayer) ~= 0
		or getElementInterior(localPlayer) ~= 0 or Mall.getStoreAt(x, y, z, 2) ~= view.store or status and status.locked
end

function MallShop.close()
	if not view then
		return
	end
	local old = view
	removeEventHandler("onClientRender", root, render)
	removeEventHandler("onClientClick", root, click)
	removeEventHandler("onClientCursorMove", root, moveCursor)
	for key, handler in pairs(KEYS) do
		unbindKey(key, "down", handler)
	end
	killTimer(old.timer)
	if old.isAsking then
		MallBags.closeDialog()
	end
	view = nil
	if old.object then
		destroyElement(old.object)
	end
	setElementAlpha(localPlayer, old.alpha)
	setCameraTarget(localPlayer)
	MallTools.setCursor("shop", false)
	setElementData(localPlayer, "exclusiveGUI", false, false)
end

function MallShop.open(store, look)
	if view or getElementData(localPlayer, "exclusiveGUI") then
		return
	end
	local element = Mall.getElement(store)
	local status = element and getElementData(element, "status")
	if not status or status.locked then
		return outputChatBox("This boutique is closed.", 255, 0, 0)
	end
	view = {
		store = store, bag = Mall.BOUTIQUES[store].bag, selected = 1, turn = START_TURN, height = 0.24, zoom = 1, tick = getTickCount(),
		alpha = getElementAlpha(localPlayer), isStaff = Mall.isStaffOnDuty(localPlayer),
	}
	updateWares()
	select(look)
	view.timer = setTimer(function()
		if mustClose() then
			MallShop.close()
		end
	end, 300, 0)
	setElementAlpha(localPlayer, 0) -- only on this screen: they stand between the camera and the bag
	setElementData(localPlayer, "exclusiveGUI", true, false)
	MallTools.setCursor("shop", true)
	addEventHandler("onClientRender", root, render)
	addEventHandler("onClientClick", root, click)
	addEventHandler("onClientCursorMove", root, moveCursor)
	for key, handler in pairs(KEYS) do
		bindKey(key, "down", handler)
	end
end

addEventHandler("onClientElementDataChange", resourceRoot, function(key)
	if view and key == "mall:bags" then
		local old = getWare()
		updateWares()
		view.selected = 1
		for index, ware in ipairs(view.wares) do
			if ware.edition == old.edition and ware.look == old.look then
				view.selected = index
			end
		end
		showBag()
	end
end, false)

addEventHandler("mall:bagsChanged", resourceRoot, function(store)
	if view and view.store == store then
		view.shownLook = nil
		showBag()
	end
end)

addEventHandler("onClientResourceStop", resourceRoot, MallShop.close)
