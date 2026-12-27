-- The illegal NPCs: the window for talking to them and for buying from Hunter and Rook.

local WIDTH, BUTTON_HEIGHT = 420, 34
local TALK_DISTANCE = 4

local screenWidth, screenHeight = guiGetScreenSize()
local talk -- while the window is open: { window, ped, actions = { [button] = function } }

local function close()
	if talk then
		destroyElement(talk.window)
		talk = nil
		showCursor(false)
	end
end
addEvent("dealers:close", true)
addEventHandler("dealers:close", resourceRoot, close)

-- buttons: { { text, action, isLocked }, ... }
local function open(ped, dealer, line, buttons)
	close()
	local height = 90 + #buttons * (BUTTON_HEIGHT + 6)
	local window = guiCreateWindow((screenWidth - WIDTH) / 2, (screenHeight - height) / 2, WIDTH, height, getElementData(ped, "rpp.npc.name") or dealer.name, false)
	guiWindowSetSizable(window, false)
	talk = { window = window, ped = ped, actions = {} }

	local label = guiCreateLabel(15, 28, WIDTH - 30, 46, "\"" .. line .. "\"", false, window)
	guiSetFont(label, "default-bold-small")
	guiLabelSetHorizontalAlign(label, "left", true)
	guiLabelSetVerticalAlign(label, "center")

	for index, data in ipairs(buttons) do
		local button = guiCreateButton(15, 80 + (index - 1) * (BUTTON_HEIGHT + 6), WIDTH - 30, BUTTON_HEIGHT, data[1], false, window)
		guiSetEnabled(button, not data[3])
		talk.actions[button] = data[2]
	end
	addEventHandler("onClientGUIClick", window, function(mouseButton)
		if mouseButton == "left" and talk and talk.actions[source] then
			talk.actions[source]()
		end
	end)
	showCursor(true)
end

-- The first talk, before the NPC wants to deal.
local function introduce(ped, key, step)
	local dealer = Dealers.LIST[key]
	local buttons = {}
	for index, answer in ipairs(dealer.talk[step].answers) do
		buttons[index] = { answer[1], function()
			if answer.leave then
				close()
			elseif answer.done then
				close()
				triggerServerEvent("dealers:meet", ped)
			else
				introduce(ped, key, step + 1)
			end
		end }
	end
	open(ped, dealer, dealer.talk[step].line, buttons)
end

addEvent("dealers:introduce", true)
addEventHandler("dealers:introduce", root, function(key)
	introduce(source, key, 1)
end)

addEvent("dealers:goods", true)
addEventHandler("dealers:goods", root, function(key, line, deals)
	local ped, dealer = source, Dealers.LIST[key]
	local buttons = {}
	for index, good in ipairs(dealer.goods) do
		local isLocked = deals < good.trust
		buttons[index] = { isLocked and "He doesn't trust you enough for this yet" or good.name .. "  -  $" .. exports.global:formatMoney(good.price), function()
			for button in pairs(talk.actions) do
				guiSetEnabled(button, false) -- until the server has answered
			end
			triggerServerEvent("dealers:buy", ped, index)
		end, isLocked }
		if isLocked then
			break -- the others are a surprise
		end
	end
	table.insert(buttons, { "Leave", close })
	open(ped, dealer, line, buttons)
end)

setTimer(function()
	if talk then
		local x, y, z = getElementPosition(localPlayer)
		if not isElement(talk.ped) or isPedDead(localPlayer) or getDistanceBetweenPoints3D(x, y, z, getElementPosition(talk.ped)) > TALK_DISTANCE then
			close()
		end
	end
end, 500, 0)
