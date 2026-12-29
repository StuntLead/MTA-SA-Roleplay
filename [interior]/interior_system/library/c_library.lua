--[[
	The interior library: all interiors with their photos, and a form that makes a property out of the chosen one where the
	staff member stands. The second, small window asks for the name of a copy (/dupeint).
]]

local UI = InteriorUI
local COLORS = UI.COLORS

local MAX_NAME_LENGTH = 60 -- the server has the same limits
local MAX_PRICE = 2000000000
local PHOTO_RATIO = 187 / 600

local GAP, PADDING, HEADER = 16, 22, 74
local GROUPS_WIDTH, FORM_WIDTH, MIN_CARD_WIDTH = 246, 440, 290
local CARD_TEXT, CARD_GAP = 46, 14

local GOVERNMENT, REAL_ROOMS_TYPE = 2, 4
local TYPES = { [0] = "House", [1] = "Business", [2] = "Government", [3] = "For rent", [4] = "House (real rooms)" }
local ALL, REAL_ROOMS_GROUP = 0, -1

local interiors, counts = {}, {}
local shown, shownFor = {}, nil -- the cards in the middle, and the search and group that they belong to
local group, chosen, chosenType = ALL, nil, 0
local columns, visibleRows = 1, 1
local isScrollNeeded = false -- whether the chosen card has to be brought into view
local original -- the property that is copied
local isWaiting, problem = false, nil

local function close()
	isWaiting, problem, original = false, nil, nil
	UI.close()
	InteriorPictures.release()
end

local function formatPrice(price)
	return "$" .. exports.global:formatMoney(price)
end

---- What was typed

-- Returns the number, or nothing if it isn't a price. "$75,000" is fine too.
local function readPrice(text)
	local digits = text:gsub("[%s%$,%.]", "")
	local price = digits:match("^%d+$") and #digits <= 10 and tonumber(digits)
	return price and price <= MAX_PRICE and price or nil
end

local function readName(text)
	text = text:gsub("^%s+", ""):gsub("%s+$", "")
	return text ~= "" and text or nil
end

---- Parts of both windows

local function drawPhoto(interior, x, y, width, height)
	local photo = interior and InteriorPictures.get(interior.id)
	if photo then
		UI.picture(photo, x, y, width, height)
		return
	end
	UI.rectangle(x, y, width, height, COLORS.background)
	UI.text(not interior and "Click a photo on the left" or interior.hasPicture and "Loading..." or "No photo", x, y, width, height, COLORS.soft, 10, "center")
end

local function drawCross(x, y)
	local isHovered = UI.area(x, y, 36, 36, close)
	UI.box(x, y, 36, 36, isHovered and COLORS.hover or COLORS.row)
	UI.text("X", x, y, 36, 36, isHovered and COLORS.text or COLORS.soft, 11, "center")
end

---- The library

local function updateShown(search)
	local key = group .. ":" .. search
	if key == shownFor then
		return
	end
	shownFor, shown = key, {}
	local words = {}
	for word in search:lower():gmatch("%S+") do
		table.insert(words, (word:gsub("^#", "")))
	end
	local others = {} -- only the name of their group fits, so they come after the ones whose own name fits
	for _, interior in ipairs(interiors) do
		local isFound, isOwnName = group == ALL or interior.group == group, true
		for _, word in ipairs(words) do
			local isNumber = word:match("^%d+$") and tostring(interior.id):sub(1, #word) == word
			if not isNumber and not interior.text:find(word, 1, true) then
				isOwnName = false
				isFound = isFound and InteriorList.GROUPS[interior.group].name:lower():find(word, 1, true) ~= nil
			end
		end
		if isFound then
			table.insert(isOwnName and shown or others, interior)
		end
	end
	for _, interior in ipairs(others) do
		table.insert(shown, interior)
	end
	UI.scrollTo("cards", 0)
end

local function chooseGroup(newGroup)
	group, problem = newGroup, nil
	if newGroup == REAL_ROOMS_GROUP then
		chosenType = REAL_ROOMS_TYPE
	elseif chosenType == REAL_ROOMS_TYPE then
		chosenType = 0
	end
end

local function drawGroups(x, y, height)
	local function row(value, name, top, count)
		local isHovered = UI.area(x, top, GROUPS_WIDTH, 40, function() chooseGroup(value) end)
		if group == value or isHovered then
			UI.box(x, top, GROUPS_WIDTH, 40, group == value and COLORS.row or COLORS.panel)
		end
		if group == value then
			UI.box(x, top + 8, 4, 24, COLORS.accent, 255, 2)
		end
		UI.text(name, x + 16, top, GROUPS_WIDTH - 66, 40, group == value and COLORS.text or COLORS.soft, 11)
		UI.text(count or "", x + GROUPS_WIDTH - 50, top, 38, 40, COLORS.soft, 10, "right")
	end
	row(ALL, "All interiors", y, #interiors)
	for index, content in ipairs(InteriorList.GROUPS) do
		row(index, content.name, y + index * 44, counts[index] or 0)
	end
	local bottom = y + (#InteriorList.GROUPS + 1) * 44 + 8
	UI.rectangle(x, bottom, GROUPS_WIDTH, 1, COLORS.line)
	row(REAL_ROOMS_GROUP, "House with real rooms", bottom + 9)
	UI.paragraph("The photos are from the Interior Library of the Ultimate Roleplay Wiki (CC BY-SA).", x + 4, y + height - 50, GROUPS_WIDTH - 8, 50, COLORS.soft, 9)
end

local function drawCard(interior, x, y, width)
	local photoHeight = math.floor(width * PHOTO_RATIO)
	local isChosen = chosen == interior
	local isHovered = UI.area(x, y, width, photoHeight + CARD_TEXT, function()
		chosen, problem = interior, nil
	end)
	UI.box(x - 2, y - 2, width + 4, photoHeight + CARD_TEXT + 4, isChosen and COLORS.accent or isHovered and COLORS.line or COLORS.panel, 255, 6)
	UI.rectangle(x, y, width, photoHeight + CARD_TEXT, isHovered and COLORS.hover or COLORS.row)
	drawPhoto(interior, x, y, width, photoHeight)
	UI.text(interior.name, x + 12, y + photoHeight, width - 70, CARD_TEXT, COLORS.text, 11)
	UI.text("#" .. interior.id, x + width - 60, y + photoHeight, 48, CARD_TEXT, isChosen and COLORS.accent or COLORS.soft, 11, "right")
end

-- The place of the chosen interior in the cards that are shown, or 0
local function getChosenIndex()
	for index, interior in ipairs(shown) do
		if interior == chosen then
			return index
		end
	end
	return 0
end

local function drawCards(x, y, width, height)
	if #shown == 0 then
		UI.text("Nothing found. Try another word, or the number of the interior.", x, y, width, 80, COLORS.soft, 11, "center")
		return
	end
	local room = width - 18 -- the bar on the right
	columns = math.max(1, math.floor((room + CARD_GAP) / (MIN_CARD_WIDTH + CARD_GAP)))
	local cardWidth = math.floor((room - (columns - 1) * CARD_GAP) / columns)
	local rowHeight = math.floor(cardWidth * PHOTO_RATIO) + CARD_TEXT + CARD_GAP
	visibleRows = math.max(1, math.floor(height / rowHeight))
	if isScrollNeeded then
		isScrollNeeded = false
		UI.scrollTo("cards", math.ceil(getChosenIndex() / columns) - 1)
	end
	UI.list("cards", x, y, width, height, rowHeight, math.ceil(#shown / columns), 1, function(row, left, top)
		for column = 1, columns do
			local interior = shown[(row - 1) * columns + column]
			if interior then
				drawCard(interior, left + 2 + (column - 1) * (cardWidth + CARD_GAP), top + 2, cardWidth)
			end
		end
	end)
end

local function drawRealRooms(x, y, width)
	UI.text("A building that you can walk into", x, y, width, 40, COLORS.text, 15)
	UI.paragraph("For a house whose rooms are really there in the city, like the mansion above the Vinewood Sign. Players walk in through its doors, "
		.. "so it needs no interior and no photo.\n\nStand outside at the door, type a price and a name on the right and make it. Then stand where the owner "
		.. "should appear and type /setintexit [property ID].", x, y + 52, math.min(width, 640), 300, COLORS.soft, 11)
end

local function send(name, price)
	isWaiting, problem = true, nil
	triggerServerEvent("interiorLibrary:make", resourceRoot, chosen and chosen.id or false, chosenType, price, name)
end

local function getMissing(name, price)
	if chosenType ~= REAL_ROOMS_TYPE and not chosen then
		return "Choose an interior first."
	elseif not price then
		return "Type a price."
	elseif not name then
		return "Type a name."
	end
end

local function readForm()
	local name = readName(UI.getFieldText("library:name"))
	local price = chosenType == GOVERNMENT and 0 or readPrice(UI.getFieldText("library:price"))
	return name, price
end

local function makeProperty()
	local name, price = readForm()
	if not isWaiting and not getMissing(name, price) then
		send(name, price)
	end
end

local function drawForm(x, y, width, height)
	UI.box(x, y, width, height, COLORS.background, 255, 10)
	local left, inner, top = x + PADDING, width - 2 * PADDING, y + PADDING
	local isRealRooms = chosenType == REAL_ROOMS_TYPE
	if not isRealRooms then
		local photoHeight = math.floor(inner * PHOTO_RATIO)
		drawPhoto(chosen, left, top, inner, photoHeight)
		top = top + photoHeight + 12
	end
	UI.text(isRealRooms and "House with real rooms" or chosen and chosen.name or "Choose an interior", left, top, inner, 34, COLORS.text, 15)
	top = top + 34
	UI.text(isRealRooms and "No interior needed" or chosen and "Interior " .. chosen.id .. "  -  " .. InteriorList.GROUPS[chosen.group].name or "", left, top, inner, 24, COLORS.soft, 10)
	top = top + 42

	if not isRealRooms then
		UI.text("Type", left, top, inner, 22, COLORS.soft, 10)
		local chipX = left
		for value = 0, 3 do
			chipX = chipX + UI.chip(TYPES[value], chipX, top + 26, 32, chosenType == value, function() chosenType = value end) + 8
		end
		top = top + 76
	end
	UI.text("Price", left, top, inner, 22, COLORS.soft, 10)
	if chosenType == GOVERNMENT then
		UI.text("Nobody can buy it, so it has no price.", left, top + 26, inner, 42, COLORS.soft, 11)
	else
		local typed = UI.getFieldText("library:price")
		local price = readPrice(typed)
		UI.field("library:price", left, top + 26, inner, 42, { placeholder = "For example 75000", length = 16, error = typed ~= "" and not price, hint = price and formatPrice(price) })
	end
	top = top + 86
	UI.text("Name", left, top, inner, 22, COLORS.soft, 10)
	UI.field("library:name", left, top + 26, inner, 42, { placeholder = "For example 12 Grove Street", length = MAX_NAME_LENGTH })
	top = top + 86

	local name, price = readForm()
	local missing = getMissing(name, price)
	local bottom = y + height - PADDING - 46
	UI.paragraph(problem or missing or "The entrance is made where you stand now.", left, bottom - 50, inner, 44, problem and COLORS.danger or COLORS.soft, 10)
	UI.button(isWaiting and "One moment..." or "Make the property here", left, bottom, inner, 46, makeProperty, "accent", isWaiting or missing)
end

local function drawLibrary()
	local width, height = math.min(1760, UI.width - 60), math.min(960, UI.height - 60)
	local x, y = (UI.width - width) / 2, (UI.height - height) / 2
	UI.box(x, y, width, height, COLORS.panel, 252, 12)
	UI.text("Interior Library", x + PADDING, y + 12, 300, 50, COLORS.text, 18)
	drawCross(x + width - PADDING - 36, y + 19)
	UI.rectangle(x, y + HEADER, width, 1, COLORS.line)

	local top, inner = y + HEADER + GAP, height - HEADER - 2 * GAP
	local cardsX = x + GAP + GROUPS_WIDTH + GAP
	local cardsWidth = width - GROUPS_WIDTH - FORM_WIDTH - 4 * GAP
	drawGroups(x + GAP, top, inner)
	if group == REAL_ROOMS_GROUP then
		drawRealRooms(cardsX + GAP, top + 10, cardsWidth - 2 * GAP)
	else
		updateShown(UI.field("library:search", cardsX, y + 16, math.min(420, cardsWidth), 42, { placeholder = "Search a name or a number", length = 40 }))
		UI.text(#shown == 1 and "1 interior" or #shown .. " interiors", cardsX + math.min(420, cardsWidth) + 16, y + 16, 200, 42, COLORS.soft, 10)
		drawCards(cardsX, top, cardsWidth, inner)
	end
	drawForm(x + width - GAP - FORM_WIDTH, top, FORM_WIDTH, inner)
end

-- Moves the choice in the cards, for the arrow keys.
local function moveChoice(steps)
	local index = getChosenIndex()
	index = index == 0 and 1 or math.max(1, math.min(#shown, index + steps))
	if shown[index] then
		chosen, problem = shown[index], nil
		UI.showRow("cards", math.ceil(index / columns), visibleRows)
	end
end

local function pressLibraryKey(key)
	if key == "escape" then
		close()
	elseif key == "enter" or key == "num_enter" then
		makeProperty()
	elseif group ~= REAL_ROOMS_GROUP and (key == "arrow_u" or key == "arrow_d") then
		moveChoice(key == "arrow_u" and -columns or columns)
	elseif group ~= REAL_ROOMS_GROUP and not UI.isTyping() and (key == "arrow_l" or key == "arrow_r") then
		moveChoice(key == "arrow_l" and -1 or 1)
	end
end

addEvent("interiorLibrary:open", true)
addEventHandler("interiorLibrary:open", resourceRoot, function(names, id)
	close()
	interiors, counts = InteriorList.fill(names), {}
	group, chosen, chosenType, shownFor = ALL, nil, 0, nil
	for _, interior in ipairs(interiors) do
		counts[interior.group] = (counts[interior.group] or 0) + 1
		if interior.id == id then
			chosen, group = interior, interior.group
		end
	end
	isScrollNeeded = chosen ~= nil
	UI.open({ draw = drawLibrary, key = pressLibraryKey })
end)

---- The name of a copy

local COPY_WIDTH = 560

local function makeCopy()
	local name = readName(UI.getFieldText("copy:name"))
	if name and not isWaiting then
		isWaiting, problem = true, nil
		triggerServerEvent("interiorLibrary:makeCopy", resourceRoot, original.id, name)
	end
end

local function getCopiedText()
	local extra = {}
	if original.objects > 0 then
		table.insert(extra, original.objects == 1 and "1 own object" or original.objects .. " own objects")
	end
	if original.textures > 0 then
		table.insert(extra, original.textures == 1 and "1 own texture" or original.textures .. " own textures")
	end
	local isRealRooms = original.type == REAL_ROOMS_TYPE
	return "Copied: type, price" .. (isRealRooms and "" or ", interior, spawn point and settings") .. (not isRealRooms and #extra > 0 and ", " .. table.concat(extra, " and ") or "") .. ".\n"
		.. "Not copied: owner, keys, items, safe, elevators, gates and NPCs."
end

local function drawCopy()
	local interior = original.type ~= REAL_ROOMS_TYPE and InteriorList.get(original.interiorId)
	local inner = COPY_WIDTH - 2 * PADDING
	local photoHeight = interior and interior.hasPicture and math.floor(inner * PHOTO_RATIO) or 0
	local height = photoHeight + 372
	local x, y = (UI.width - COPY_WIDTH) / 2, (UI.height - height) / 2
	local left, top = x + PADDING, y + 68
	UI.box(x, y, COPY_WIDTH, height, COLORS.panel, 252, 12)
	UI.text("Copy property #" .. original.id, left, y + 12, inner - 50, 44, COLORS.text, 16)
	drawCross(x + COPY_WIDTH - PADDING - 36, y + 16)
	if photoHeight > 0 then
		drawPhoto(interior, left, top, inner, photoHeight)
		top = top + photoHeight + 8
	end
	UI.text(original.name, left, top, inner, 30, COLORS.text, 12)
	UI.text(TYPES[original.type] .. (original.type ~= GOVERNMENT and "  -  " .. formatPrice(original.price) or "") .. (interior and "  -  " .. interior.name or ""), left, top + 28, inner, 24, COLORS.soft, 10)
	UI.text("Name of the new one", left, top + 64, inner, 22, COLORS.soft, 10)
	local name = readName(UI.field("copy:name", left, top + 90, inner, 42, { placeholder = "Type the new name", length = MAX_NAME_LENGTH, isFocused = true }))
	UI.paragraph(problem or getCopiedText(), left, top + 144, inner, 62, problem and COLORS.danger or COLORS.soft, 10)
	UI.button("Cancel", left, top + 218, 150, 46, close)
	UI.button(isWaiting and "One moment..." or "Make the copy here", left + 162, top + 218, inner - 162, 46, makeCopy, "accent", isWaiting or not name)
end

addEvent("interiorLibrary:copy", true)
addEventHandler("interiorLibrary:copy", resourceRoot, function(property)
	close()
	original = property
	UI.open({ draw = drawCopy, key = function(key)
		if key == "escape" then
			close()
		elseif key == "enter" or key == "num_enter" then
			makeCopy()
		end
	end })
end)

---- The server has answered

addEvent("interiorLibrary:answer", true)
addEventHandler("interiorLibrary:answer", resourceRoot, function(isDone, message)
	UI.playSound(isDone)
	if isDone then
		close()
	else
		isWaiting, problem = false, message
	end
end)
