--[[
	The windows of the mansion: the smart home on the tablets, the butler and the walk-in closet.
]]

MansionTablet = {}

local WIDTH, HEIGHT = 1060, 640
local MENU_WIDTH = 230
local SMALL_WIDTH = 560
local CLOTHES = 16 -- the item
local CLOTHES_ROWS = 9

local window -- { kind = "tablet", "butler" or "closet", page =, edit = , top = }
local pages = {}
local PAGE_LIST = { "Lights and music", "Gate and doors", "Alarm and cameras", "Garden and windows", "Cinema" }

---- Opening and closing

local function close()
	if not window then
		return
	end
	if isElement(window.edit) then
		destroyElement(window.edit)
	end
	window = nil
	showCursor(false)
	guiSetInputMode("allow_binds")
	setElementData(localPlayer, "exclusiveGUI", false, false)
end

local function open(kind)
	if window or getElementData(localPlayer, "exclusiveGUI") or MansionView.isOpen() then
		return
	end
	window = { kind = kind, page = 1, top = 1, x = 0, y = 0, z = 0, isResident = Mansion.hasAccess(localPlayer) and true or false }
	window.x, window.y, window.z = getElementPosition(localPlayer)
	showCursor(true)
	setElementData(localPlayer, "exclusiveGUI", true, false)
end

function MansionTablet.open()
	if Mansion.hasAccess(localPlayer) then
		open("tablet")
	else
		outputChatBox("[Smart Home] #ffffffThe tablet only knows the people who have a key of this house.", 95, 215, 255, true)
	end
end

function MansionTablet.openButler()
	open("butler")
end

function MansionTablet.openCloset()
	open("closet")
end

local function send(event, ...)
	local values = { ... }
	return function()
		Mansion.send(event, unpack(values))
		playSoundFrontEnd(41)
	end
end

---- Parts of a page

local function drawSwitch(name, text, key, x, y, width)
	local isOn = Mansion.getState()[key]
	SportUI.box(x, y, width, 66, SportUI.WHITE, 13)
	SportUI.text(name, x + 20, y + 8, width - 150, 28, SportUI.WHITE, 18)
	SportUI.text(text, x + 20, y + 34, width - 150, 24, SportUI.GRAY, 14)
	local isHovered = SportUI.area(x, y, width, 66, send("set", key, not isOn))
	local left = x + width - 96
	SportUI.box(left, y + 17, 72, 32, isOn and SportUI.TEAL or SportUI.WHITE, isOn and 255 or isHovered and 70 or 40)
	SportUI.box(left + (isOn and 42 or 4), y + 21, 26, 24, SportUI.WHITE, isOn and 255 or 170)
end

local function drawColors(name, key, x, y, width)
	SportUI.text(name, x, y, width, 28, SportUI.WHITE, 18)
	local count = #Mansion.COLORS
	local size = (width - (count - 1) * 10) / count
	for index, color in ipairs(Mansion.COLORS) do
		local left = x + (index - 1) * (size + 10)
		local isChosen = Mansion.getState()[key] == index
		local isHovered = SportUI.area(left, y + 38, size, 52, send("set", key, index))
		SportUI.box(left, y + 38, size, 52, color, (isChosen or isHovered) and 255 or 190)
		if isChosen then
			SportUI.box(left, y + 95, size, 4, SportUI.WHITE)
		end
	end
end

pages[1] = function(x, y, width)
	drawSwitch("Lights", "All lamps and light strips of the house and the garden", "lights", x, y, width)
	drawColors("Color of the light strips", "color", x, y + 88, width)
	drawSwitch("Music", "Calm music in the rooms and at the pool", "music", x, y + 212, width)
	drawSwitch("Party mode", "Moving lights and loud music, everywhere", "party", x, y + 288, width)
end

pages[2] = function(x, y, width)
	drawSwitch("Keep the gate open", "For a party or a delivery", "gateOpen", x, y, width)
	drawSwitch("Keep the doors open", "The front door and all glass doors downstairs, for everybody", "doorsOpen", x, y + 76, width)
	SportUI.text("Let somebody in for 20 seconds", x, y + 172, width, 28, SportUI.WHITE, 18)
	SportUI.button("Open the gate", x, y + 210, 230, 48, send("letIn", "gate"))
	SportUI.button("Open the front door", x + 246, y + 210, 230, 48, send("letIn", "front"))
	SportUI.button("Look at the gate", x + 492, y + 210, 230, 48, function()
		close()
		MansionView.start(1)
	end)
	SportUI.text("The owner opens the gate and every door with /gate. From the inside everybody can. A friend with a copy of your key can use the tablets, but not open the doors from the outside.", x, y + 290, width, 52,
		SportUI.GRAY, 15, "left", "top", true)
end

pages[3] = function(x, y, width)
	local alarm = Mansion.getAlarm()
	if alarm then
		SportUI.box(x, y, width, 66, SportUI.BAD, 60)
		SportUI.text("ALARM", x + 20, y + 8, 300, 28, SportUI.BAD, 18)
		SportUI.text(alarm, x + 20, y + 34, width - 220, 24, SportUI.WHITE, 14)
		SportUI.button("Turn it off", x + width - 180, y + 12, 160, 42, send("alarmOff"), "main")
	else
		drawSwitch("Alarm", "Goes off when somebody without a key is in the house", "isArmed", x, y, width)
	end
	drawSwitch("Call the LSPD", "15 seconds after an alarm has started", "callsPolice", x, y + 76, width)
	SportUI.text("Cameras", x, y + 162, width, 28, SportUI.WHITE, 18)
	local size = (width - 30) / 4
	for index, camera in ipairs(Mansion.CAMERAS) do
		local column, row = (index - 1) % 4, math.floor((index - 1) / 4)
		SportUI.button(camera[1], x + column * (size + 10), y + 200 + row * 58, size, 48, function()
			close()
			MansionView.start(index)
		end, nil, 16)
	end
end

pages[4] = function(x, y, width)
	drawSwitch("Curtains", "Closes the curtains of all big windows", "curtains", x, y, width)
	drawSwitch("Fountain and waterfall", "The fountain at the driveway and the waterfall at the pool", "fountain", x, y + 76, width)
	drawColors("Color of the pool", "pool", x, y + 166, width)
end

pages[5] = function(x, y, width)
	local state = Mansion.getState()
	SportUI.text("What is on the screen of the cinema", x, y, width, 28, SportUI.WHITE, 18)
	local size = (width - 30) / 4
	SportUI.button("Off", x, y + 40, size, 52, send("set", "film", 0), state.film == 0 and "chosen" or nil)
	for index, name in ipairs(Mansion.FILMS) do
		SportUI.button(name, x + index * (size + 10), y + 40, size, 52, send("set", "film", index), state.film == index and "chosen" or nil)
	end
	SportUI.text("Or a link to a page or a video from the internet", x, y + 124, width, 28, SportUI.WHITE, 18)
	SportUI.text("Everybody in the cinema sees it. MTA asks each player once if the page may open.", x, y + 152, width, 24, SportUI.GRAY, 14)
	SportUI.button("Play the link", x + width - 180, y + 190, 180, 44, function()
		local link = isElement(window.edit) and guiGetText(window.edit):gsub("%s", "") or ""
		if not link:find("^https?://") or #link > Mansion.MAX_LINK then
			window.error = "The link starts with https:// and has up to " .. Mansion.MAX_LINK .. " letters."
			return
		end
		window.error = nil
		Mansion.send("set", "link", link)
		Mansion.send("set", "film", Mansion.LINK)
		playSoundFrontEnd(41)
	end, state.film == Mansion.LINK and "chosen" or "main")
	if window.error then
		SportUI.text(window.error, x, y + 244, width, 26, SportUI.BAD, 15)
	end
end

-- The field for the link is a real edit box, because of copy and paste
local function placeEdit(isWanted, x, y, width)
	if isWanted and not window.edit then
		local _, height = guiGetScreenSize()
		local scale = height / 1080
		window.edit = guiCreateEdit(x * scale, y * scale, width * scale, 44 * scale, Mansion.getState().link, false)
		guiEditSetMaxLength(window.edit, Mansion.MAX_LINK)
		guiSetInputMode("no_binds_when_editing")
	elseif not isWanted and window.edit then
		destroyElement(window.edit)
		window.edit = nil
	end
end

---- The three windows

local windows = {}

function windows.tablet(screenWidth)
	local x, y = (screenWidth - WIDTH) / 2, (1080 - HEIGHT) / 2
	SportUI.panel(x, y, WIDTH, HEIGHT, 244, SportUI.TEAL, SportUI.BLUE)
	SportUI.box(x, y + 3, MENU_WIDTH, HEIGHT - 3, SportUI.WHITE, 8)
	SportUI.text("Smart Home", x + 24, y + 20, MENU_WIDTH - 30, 40, SportUI.WHITE, 24)
	local hour, minute = getTime()
	SportUI.text(("%02d:%02d"):format(hour, minute), x + 24, y + 56, MENU_WIDTH - 30, 26, SportUI.GRAY, 16)
	for index, name in ipairs(PAGE_LIST) do
		SportUI.button(name, x + 14, y + 104 + (index - 1) * 58, MENU_WIDTH - 28, 48, function()
			window.page, window.error = index, nil
			playSoundFrontEnd(41)
		end, window.page == index and "chosen" or nil, 16)
	end
	SportUI.button("Close", x + 14, y + HEIGHT - 62, MENU_WIDTH - 28, 46, close)
	local left, width = x + MENU_WIDTH + 34, WIDTH - MENU_WIDTH - 68
	SportUI.text(PAGE_LIST[window.page], left, y + 24, width, 40, SportUI.TEAL, 24)
	placeEdit(window.page == 5, left, y + 88 + 190, width - 200)
	pages[window.page](left, y + 88, width)
end

function windows.butler(screenWidth)
	local state = Mansion.getState()
	local orders = {}
	if window.isResident then
		orders = {
			{ "Who is here?", "who" }, { state.party and "Please end the party" or "Start a party, please", "party" },
			{ "Close the house for the night", "night" }, { "Good morning, open the house", "morning" },
		}
	end
	table.insert(orders, { "Please tell them that I'm here", "announce" })
	local height = 126 + #orders * 58 + 66
	local x, y = (screenWidth - SMALL_WIDTH) / 2, (1080 - height) / 2
	SportUI.panel(x, y, SMALL_WIDTH, height, 244, SportUI.TEAL, SportUI.GOLD)
	SportUI.text(Mansion.BUTLER.name, x + 28, y + 20, SMALL_WIDTH - 56, 36, SportUI.WHITE, 24)
	SportUI.text("What can I do for you?", x + 28, y + 58, SMALL_WIDTH - 56, 28, SportUI.GRAY, 17)
	for index, order in ipairs(orders) do
		SportUI.button(order[1], x + 28, y + 106 + (index - 1) * 58, SMALL_WIDTH - 56, 48, function()
			Mansion.send("butler", order[2])
			close()
		end)
	end
	SportUI.button("Goodbye", x + 28, y + height - 70, SMALL_WIDTH - 56, 46, close, "main")
end

local function getClothes()
	local list = {}
	for slot, item in ipairs(exports["item-system"]:getItems(localPlayer) or {}) do
		if item[1] == CLOTHES then
			table.insert(list, { slot = slot, name = exports["item-system"]:getItemName(item[1], item[2], item[5]) or "Clothes", skin = tostring(item[2]):match("^%d+") })
		end
	end
	return list
end

function windows.closet(screenWidth)
	local clothes = getClothes()
	local rows = math.max(1, math.min(#clothes, CLOTHES_ROWS))
	local height = 126 + rows * 58 + 66
	local x, y = (screenWidth - SMALL_WIDTH) / 2, (1080 - height) / 2
	window.top = math.max(1, math.min(window.top, #clothes - CLOTHES_ROWS + 1))
	SportUI.panel(x, y, SMALL_WIDTH, height, 244, SportUI.CORAL, SportUI.GOLD)
	SportUI.text("Walk-in closet", x + 28, y + 20, SMALL_WIDTH - 56, 36, SportUI.WHITE, 24)
	SportUI.text(#clothes > CLOTHES_ROWS and "Your clothes. The mouse wheel shows more." or "Your clothes. Click to change.", x + 28, y + 58, SMALL_WIDTH - 56, 28,
		SportUI.GRAY, 17)
	if #clothes == 0 then
		SportUI.text("You have no other clothes with you. Any clothes shop sells them.", x + 28, y + 106, SMALL_WIDTH - 56, 48, SportUI.WHITE, 17, "left", "center", true)
	end
	for row = 1, rows do
		local item = clothes[window.top + row - 1]
		if item then
			SportUI.button(item.name .. (item.skin and "  (" .. item.skin .. ")" or ""), x + 28, y + 106 + (row - 1) * 58, SMALL_WIDTH - 56, 48, function()
				triggerServerEvent("useItem", localPlayer, item.slot)
				close()
			end)
		end
	end
	SportUI.button("Close", x + 28, y + height - 70, SMALL_WIDTH - 56, 46, close, "main")
end

addEventHandler("onClientRender", root, function()
	if not window then
		return
	end
	local x, y, z = getElementPosition(localPlayer)
	if isPedDead(localPlayer) or getDistanceBetweenPoints3D(x, y, z, window.x, window.y, window.z) > 3 then
		close()
		return
	end
	windows[window.kind](SportUI.start())
end)

addEventHandler("onClientClick", root, function(button, state, x, y)
	if window and button == "left" and state == "down" then
		SportUI.press(x, y)
	end
end)

addEventHandler("onClientKey", root, function(key, isPressed)
	if not window or not isPressed then
		return
	elseif key == "backspace" and not window.edit and not isChatBoxInputActive() then
		close()
	elseif key == "mouse_wheel_up" then
		window.top = window.top - 1
	elseif key == "mouse_wheel_down" then
		window.top = window.top + 1
	end
end)

addEventHandler("onClientResourceStop", resourceRoot, close)
