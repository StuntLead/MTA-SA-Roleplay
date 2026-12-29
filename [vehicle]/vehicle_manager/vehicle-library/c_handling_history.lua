--[[
	The page "Handling history" of the vehicle library: every change of the handling on top, and below what the chosen one
	did to the values.
]]

local UI, COLORS = LibraryUI, LibraryUI.COLORS
local ROW, VALUE_ROW = 66, 34
local TOP = 116

local history -- { entry, list = the changes or nothing while they are on the way, hasFailed, chosen = number in the list }

local function getSummary(change)
	local names = {}
	for index, value in ipairs(change.values) do
		names[index] = value[1]
	end
	return ("%d %s: %s"):format(#names, #names == 1 and "value" or "values", table.concat(names, ", "))
end

local function drawChange(index, x, y, width)
	local change = history.list[index]
	local isChosen = index == history.chosen
	local isHovered = UI.area(x, y, width, ROW - 6, function()
		history.chosen = index
		UI.scrollTo("history:values", 0)
	end)
	UI.box(x, y, width, ROW - 6, isChosen and COLORS.hover or isHovered and COLORS.row or COLORS.panel)
	if isChosen then
		UI.rectangle(x, y + 12, 4, ROW - 30, COLORS.accent)
	end
	UI.text(VehicleLibrary.getUsername(change.account), x + 18, y + 7, width - 190, 25, COLORS.text, 12)
	UI.text(change.time:sub(1, 16), x, y + 7, width - 16, 25, COLORS.soft, 10, "right")
	local right = width - 34
	if change.vehicle > 0 then
		local text = ("Only vehicle #%d"):format(change.vehicle)
		right = right - UI.getTextWidth(text, 10) - 12
		UI.text(text, x, y + 31, width - 16, 23, COLORS.warning, 10, "right")
	end
	UI.text(getSummary(change), x + 18, y + 31, right, 23, COLORS.soft, 10)
end

local function drawValue(index, x, y, width)
	local value = history.list[history.chosen].values[index]
	if index % 2 == 1 then
		UI.box(x, y, width, VALUE_ROW, COLORS.panel, 255, 6)
	end
	UI.text(value[1], x + 18, y, width - 270, VALUE_ROW, COLORS.text, 11)
	UI.text(value[2], x + width - 250, y, 100, VALUE_ROW, COLORS.soft, 11, "right")
	UI.text(">", x + width - 146, y, 24, VALUE_ROW, COLORS.soft, 10, "center")
	UI.text(value[3], x + width - 116, y, 100, VALUE_ROW, COLORS.accent, 11, "right")
end

local function draw(x, width)
	UI.button("< Back", x, 26, 96, 36, function() VehicleLibrary.setPage() end)
	UI.text("Handling history", x + 112, 26, width - 112, 36, COLORS.text, 17)
	UI.text(("%s, ID %d"):format(history.entry.name, history.entry.id), x, 74, width, 26, COLORS.soft, 11)

	local list = history.list
	if not list or #list == 0 then
		local text = history.hasFailed and "The history couldn't be loaded from the database." or not list and "Loading..."
			or "No changes yet. From now on, every saved change of the handling is written down here."
		UI.paragraph(text, x, TOP + 40, width, 60, COLORS.soft, 11, "center")
		return
	end
	local room = UI.height - TOP - 28
	local height = math.min(#list * ROW, math.floor(room * 0.5 / ROW) * ROW)
	UI.list("history:changes", x, TOP, width, height, ROW, #list, drawChange)

	local y = TOP + height + 14
	local change = list[history.chosen]
	UI.text("What was changed", x, y, width - 260, 28, COLORS.text, 13)
	UI.text("Before", x + width - 250, y, 100, 28, COLORS.soft, 10, "right")
	UI.text("After", x + width - 116, y, 100, 28, COLORS.soft, 10, "right")
	UI.list("history:values", x, y + 34, width, UI.height - y - 62, VALUE_ROW, #change.values, drawValue)
end

local HISTORY = {
	draw = draw,
	cancel = function() VehicleLibrary.setPage() end,
	close = function() history = nil end,
	key = function(key)
		local step = key == "arrow_d" and 1 or key == "arrow_u" and -1
		if step and history.list and history.list[history.chosen + step] then
			history.chosen = history.chosen + step
			UI.scrollTo("history:values", 0)
		end
	end,
}

function VehicleLibrary.openHistory(entry)
	history = { entry = entry, chosen = 1 }
	UI.scrollTo("history:changes", 0)
	UI.scrollTo("history:values", 0)
	VehicleLibrary.setPage(HISTORY)
	triggerServerEvent("vehlib:handlingHistory", resourceRoot, entry.id)
end

addEvent("vehlib:handlingHistory", true)
addEventHandler("vehlib:handlingHistory", resourceRoot, function(id, list)
	if history and history.entry.id == id then
		history.list, history.hasFailed = list or nil, not list
	end
end)
