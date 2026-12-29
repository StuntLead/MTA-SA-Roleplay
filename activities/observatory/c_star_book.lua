--[[
	The star book: a page for each object of the sky, those that are not found yet are dark. /starbook opens it everywhere.
]]

StarBook = {}

local WIDTH, HEIGHT = 1060, 800
local COLUMNS, CARD_WIDTH, CARD_HEIGHT, GAP = 6, 160, 172, 8

local found, star = {}, nil
local isOpen = false
local isOwnWindow = false -- not over a telescope
local chosen

local function getObjects()
	local objects = {}
	for _, object in ipairs(Sky.OBJECTS) do
		if not object.isSecret or found[object.id] then
			table.insert(objects, object)
		end
	end
	return objects
end

function StarBook.getContent()
	return found, star
end

function StarBook.count(list)
	local count = 0
	for _, object in ipairs(Sky.OBJECTS) do
		if list[object.id] and not object.isSecret then
			count = count + 1
		end
	end
	return count
end

function StarBook.isOpen()
	return isOpen
end

function StarBook.close()
	if isOpen then
		isOpen = false
		showCursor(false)
		if isOwnWindow then
			setElementData(localPlayer, "exclusiveGUI", false, false)
			if not ObservatoryPlace.isNear() then
				SkyView.free()
			end
		end
	end
end

function StarBook.open()
	if isOpen or not Telescope.isActive() and getElementData(localPlayer, "exclusiveGUI") then
		return
	end
	isOpen, isOwnWindow, chosen = true, not Telescope.isActive(), nil
	showCursor(true)
	if isOwnWindow then
		setElementData(localPlayer, "exclusiveGUI", true, false)
	end
	triggerServerEvent("observatory:askBook", resourceRoot)
end

addEvent("observatory:book", true)
addEventHandler("observatory:book", resourceRoot, function(newFound, newStar, id)
	found, star = newFound, newStar or nil
	local object = id and Sky.byID[id]
	if object then
		Telescope.onFound(object)
	end
end)

addCommandHandler("starbook", function()
	if isOpen then
		StarBook.close()
	elseif getElementData(localPlayer, "loggedin") == 1 then
		StarBook.open()
	end
end)

addEventHandler("onClientClick", root, function(button, state, x, y)
	if isOpen and button == "left" and state == "down" then
		SportUI.press(x, y)
	end
end)

addEventHandler("onClientKey", root, function(key, isDown)
	if isOpen and isOwnWindow and isDown and (key == "backspace" or key == "escape") and not isChatBoxInputActive() and not isConsoleActive() then
		cancelEvent()
		StarBook.close()
	end
end)

addEventHandler("onClientResourceStop", resourceRoot, StarBook.close)

local function drawPage(object, x, y)
	local isFound = found[object.id] ~= nil
	local isHovered = SportUI.area(x, y, CARD_WIDTH, CARD_HEIGHT, function()
		chosen = object
		playSoundFrontEnd(41)
	end)
	SportUI.box(x, y, CARD_WIDTH, CARD_HEIGHT, isFound and { 30, 34, 66 } or { 20, 20, 34 }, isHovered and 255 or 215)
	if chosen == object then
		SportUI.box(x, y + CARD_HEIGHT - 3, CARD_WIDTH, 3, SkyView.GOLD)
	end
	local _, height = guiGetScreenSize()
	local scale = height / 1080
	if isFound then
		SkyView.drawObject(object, (x + CARD_WIDTH / 2) * scale, (y + 66) * scale, 104 * scale)
	else
		SportUI.circle(x + CARD_WIDTH / 2, y + 66, 38, { 34, 35, 56 })
		SportUI.text("?", x, y + 40, CARD_WIDTH, 52, { 84, 86, 120 }, 34, "center")
	end
	SportUI.text(object.name, x + 6, y + 124, CARD_WIDTH - 12, 20, isFound and SportUI.WHITE or SportUI.GRAY, 13, "center")
	SportUI.text(object.kind, x + 6, y + 143, CARD_WIDTH - 12, 18, isFound and SkyView.SKYBLUE or { 100, 100, 124 }, 12, "center")
end

local function getInfo()
	if not chosen then
		return star and "Your star" or "How it works", star and "You called it " .. star.name .. ". Everybody can see it in the telescopes."
			or "Look through a telescope at the observatory on a clear night. Bring an object into the middle, zoom in and hold still."
	elseif found[chosen.id] then
		local time = getRealTime(found[chosen.id])
		return chosen.name, chosen.fact .. string.format(" (Found on %02d.%02d.%d)", time.monthday, time.month + 1, time.year + 1900)
	end
	return chosen.name, "You haven't found it yet." .. (chosen.isMoving and " It crosses the sky every few minutes, so be quick." or "")
		.. (chosen.isFaint and Observatory.hasDome() and " Only the big telescope in the dome is strong enough." or "")
end

addEventHandler("onClientRender", root, function()
	if not isOpen then
		return
	end
	local width = SportUI.start()
	local x, y = (width - WIDTH) / 2, (1080 - HEIGHT) / 2
	SportUI.panel(x, y, WIDTH, HEIGHT, 246, SkyView.GOLD, SkyView.SKYBLUE)
	SportUI.text("Star book", x + 32, y + 18, 500, 42, SkyView.GOLD, 29)
	local count = StarBook.count(found)
	SportUI.text(count .. " of " .. Sky.COUNT .. " found", x + 32, y + 56, 300, 24, SportUI.GRAY, 15)
	SportUI.box(x + 190, y + 64, 420, 8, SportUI.WHITE, 24)
	SportUI.box(x + 190, y + 64, 420 * count / Sky.COUNT, 8, SkyView.GOLD)
	SportUI.text(count >= Sky.COUNT and "Complete!" or "Full book: $" .. exports.global:formatMoney(Observatory.REWARD) .. " and your own star", x + 626, y + 56, 290, 24, SportUI.WHITE, 14)
	SportUI.button("Close", x + WIDTH - 144, y + 20, 112, 34, StarBook.close)
	for index, object in ipairs(getObjects()) do
		drawPage(object, x + 30 + (index - 1) % COLUMNS * (CARD_WIDTH + GAP), y + 98 + math.floor((index - 1) / COLUMNS) * (CARD_HEIGHT + GAP))
	end
	local title, text = getInfo()
	SportUI.text(title, x + 32, y + HEIGHT - 148, WIDTH - 64, 34, SkyView.GOLD, 21)
	SportUI.text(text, x + 32, y + HEIGHT - 112, WIDTH - 64, 90, SportUI.WHITE, 17, "left", "top", true)
end)
