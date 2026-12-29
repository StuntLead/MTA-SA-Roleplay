-- ATMs: a right click on one, putting in the card, and the PIN

local WIDTH, HEIGHT = 460, 700
local KEYS = { "1", "2", "3", "4", "5", "6", "7", "8", "9", "clear", "0", "back" }
local MAX_DISTANCE, OTHER_DISTANCE = 1.6, 1.3
local COOLDOWN = 1000
local COLORS, ICONS = UI.COLORS, Bank.ICONS

local zone, inserted, pocket -- the name of the place, the card in the ATM, and the ones that the player carries
local pin, problem, isBusy, isSwallowed
local lastClick = 0

local function sendPin()
	isBusy, problem = true, nil
	Bank.ask("atm.pin", { pin = pin }, function(result, newProblem)
		isBusy, pin = false, ""
		if newProblem then
			problem = newProblem
		elseif result.isSwallowed then
			inserted, isSwallowed = nil, true
		else
			UI.playSound(true)
			result.place, result.page, result.zone = "atm", "cash", zone
			Bank.openMain(result)
		end
	end)
end

local function press(key)
	if isBusy or not inserted then
		return
	elseif key == "clear" then
		pin = ""
	elseif key == "back" then
		pin = pin:sub(1, -2)
	elseif #pin < 4 then
		pin, problem = pin .. key, nil
		if #pin == 4 then
			sendPin()
		end
	end
	playSoundFrontEnd(42)
end

local function insert(card)
	if isBusy then
		return
	end
	isBusy, problem = true, nil
	Bank.ask("atm.insert", { number = card.number }, function(result, newProblem)
		isBusy, inserted, problem = false, result, newProblem
	end)
end

local function drawPocket(x, y)
	if isSwallowed then
		UI.icon(ICONS.lock, x + WIDTH / 2 - 34, y + 170, 68, COLORS.danger)
		UI.text("The ATM kept the card", x, y + 262, WIDTH, 34, COLORS.text, 15, "center")
		UI.text("The PIN was wrong three times. The card is locked,", x, y + 304, WIDTH, 26, COLORS.soft, 11, "center")
		UI.text("its owner gets a new one at the bank.", x, y + 330, WIDTH, 26, COLORS.soft, 11, "center")
		return UI.button("Close", x + 130, y + HEIGHT - 84, 200, 48, Bank.close, "accent")
	elseif #pocket == 0 then
		UI.icon(ICONS.card, x + WIDTH / 2 - 34, y + 190, 68, COLORS.soft)
		UI.text("You don't have a bank card", x, y + 282, WIDTH, 34, COLORS.text, 15, "center")
		UI.text("You get one at the counter of the bank.", x, y + 322, WIDTH, 26, COLORS.soft, 11, "center")
		return
	end
	UI.text("Click your card to put it in", x, y + 84, WIDTH, 30, COLORS.text, 13, "center")
	UI.list("pocket", x + 60, y + 132, WIDTH - 110, HEIGHT - 170, 230, #pocket, function(index, rowX, rowY)
		local card = pocket[index]
		if UI.area(rowX, rowY, 340, 212, function() insert(card) end) then
			UI.box(rowX - 5, rowY - 5, 350, 222, COLORS.accent, 255, 20)
		end
		Bank.drawCard(rowX, rowY, 340, card.kind, card.name, card.number)
	end)
	if problem then
		UI.text(problem, x + 20, y + HEIGHT - 40, WIDTH - 40, 26, COLORS.danger, 10, "center")
	end
end

local function drawPin(x, y)
	Bank.drawCard(x + 120, y + 72, 220, inserted.kind, inserted.name, inserted.number)
	UI.text(isBusy and "One moment..." or "Type your PIN", x, y + 220, WIDTH, 28, COLORS.text, 13, "center")
	for index = 1, 4 do
		local dotX = x + WIDTH / 2 + (index - 2.5) * 44 - 9
		UI.box(dotX, y + 260, 18, 18, index <= #pin and COLORS.accent or COLORS.line, 255, 9)
	end
	UI.text(problem or "", x + 20, y + 288, WIDTH - 40, 28, COLORS.danger, 10, "center")
	for index, key in ipairs(KEYS) do
		local keyX, keyY = x + 80 + (index - 1) % 3 * 104, y + 326 + math.floor((index - 1) / 3) * 74
		local isHovered = UI.area(keyX, keyY, 92, 62, function() press(key) end)
		UI.box(keyX, keyY, 92, 62, isHovered and COLORS.hover or COLORS.row, 255, 12)
		local isDigit = tonumber(key) ~= nil
		UI.text(key == "clear" and "Clear" or key == "back" and "Delete" or key, keyX, keyY, 92, 60, isDigit and COLORS.text or COLORS.soft, isDigit and 17 or 11, "center")
	end
	UI.button("Take the card out", x + 130, y + HEIGHT - 62, 200, 42, Bank.close)
end

local view = {}

function view.draw()
	local x, y = (UI.width - WIDTH) / 2, (UI.height - HEIGHT) / 2
	UI.box(x - 1, y - 1, WIDTH + 2, HEIGHT + 2, COLORS.line, 255, 19)
	UI.box(x, y, WIDTH, HEIGHT, COLORS.background, 255, 18)
	UI.icon(ICONS.bank, x + 24, y + 18, 30, COLORS.accent)
	UI.text("ATM", x + 66, y + 16, 80, 34, COLORS.text, 14)
	UI.text(zone, x + 112, y + 18, 250, 34, COLORS.soft, 10)
	Bank.drawClose(x + WIDTH - 54, y + 13)
	if inserted then
		drawPin(x, y)
	else
		drawPocket(x, y)
	end
end

function view.key(key)
	local digit = key:match("^num_(%d)$") or key:match("^(%d)$")
	if key == "escape" then
		Bank.close()
	elseif digit then
		cancelEvent() -- the number keys also change the weapon
		press(digit)
	elseif key == "backspace" then
		press("back")
	end
end

addEvent("bank:openATM", true)
addEventHandler("bank:openATM", resourceRoot, function(newInserted, newPocket, newZone)
	inserted, pocket, zone = newInserted or nil, newPocket, newZone
	pin, problem, isBusy, isSwallowed = "", nil, false, false
	Bank.openView(view)
end)

---- The click

local function isATM(element)
	return isElement(element) and getElementType(element) == "object" and getElementModel(element) == Bank.ATM_MODEL and getElementParent(getElementParent(element)) == resourceRoot
end

addEventHandler("onClientClick", root, function(button, state, _, _, _, _, _, element)
	if button ~= "right" or state ~= "up" or not isATM(element) or getElementData(localPlayer, "exclusiveGUI") or getTickCount() - lastClick < COOLDOWN then
		return
	end
	local x, y, z = getElementPosition(element)
	if getDistanceBetweenPoints3D(x, y, z, getElementPosition(localPlayer)) > MAX_DISTANCE then
		return
	end
	lastClick = getTickCount()
	for _, player in ipairs(getElementsByType("player", root, true)) do
		if player ~= localPlayer and getDistanceBetweenPoints3D(x, y, z, getElementPosition(player)) < OTHER_DISTANCE then
			return exports.hud:sendBottomNotification(localPlayer, Bank.NAME, "Somebody else is using this ATM. Please wait in line.")
		end
	end
	triggerServerEvent("bank:visit", resourceRoot, "atm", element)
end)

local function harden(element)
	if isATM(element) then
		setObjectBreakable(element, false)
	end
end

addEventHandler("onClientResourceStart", resourceRoot, function()
	setElementData(localPlayer, "exclusiveGUI", false, false)
	for _, object in ipairs(getElementsByType("object", resourceRoot)) do
		harden(object)
	end
end)

addEventHandler("onClientElementStreamIn", resourceRoot, function()
	harden(source)
end)
