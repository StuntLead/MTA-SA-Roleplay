-- Warrants, APBs and the plates that the ANPR looks for.

local COLORS, ICONS = UI.COLORS, Mdc.ICONS
local GAP, CARD = 16, 124

local lists, tab = {}, nil

local TABS = {
	{ id = "warrants", name = "Warrants", right = "canSeeWarrants" },
	{ id = "apbs", name = "APBs" },
	{ id = "plates", name = "Plates for the ANPR", right = "canSeeWarrants" },
}

local function load()
	for _, entry in ipairs(TABS) do
		if not entry.right or Mdc.may(entry.right) then
			Mdc.ask(entry.id, nil, function(result)
				lists[entry.id] = result or {}
			end)
		end
	end
end

local function canEdit()
	return Mdc.may("canSeeWarrants") or Mdc.may("canAddAPB")
end

local function addAPB()
	Mdc.form({ title = "New APB", button = "Send", fields = {
		{ id = "person", label = "Person involved", length = 60, placeholder = "Name, or how they look" },
		{ id = "text", label = "What happened", kind = "memo", length = 250 },
	}, run = function(values)
		Mdc.send("addAPB", values, "All units see the APB now.")
	end })
end

local function drawWarrants(area, list)
	if #list == 0 then
		return Mdc.drawEmpty("Nobody is wanted.", area)
	end
	local width = (area.width - 14 - GAP) / 2
	UI.list("warrants", area.x, area.y, area.width, area.height, CARD + GAP, math.ceil(#list / 2), function(row, x, y)
		for column = 0, 1 do
			local person = list[(row - 1) * 2 + column + 1]
			if person then
				Mdc.drawWarrant(person, x + column * (width + GAP), y, width, CARD)
			end
		end
	end)
end

local function drawEntries(area, list, isPlate)
	if #list == 0 then
		return Mdc.drawEmpty(isPlate and "The ANPR looks for no plates." or "There are no APBs.", area)
	end
	UI.list(tab, area.x, area.y, area.width, area.height, 84, #list, function(index, x, y, width)
		local entry = list[index]
		UI.box(x, y, width, 76, COLORS.panel)
		UI.box(x, y + 12, 4, 52, isPlate and COLORS.accent or COLORS.warning, 255, 2)
		local name = entry.name and entry.name ~= "" and entry.name or "Unknown"
		UI.text(name, x + 20, y + 6, 260, 30, COLORS.text, 12)
		UI.text(tostring(entry.organization) .. ", " .. tostring(entry.officer), x + 20, y + 34, 260, 20, COLORS.soft, 10)
		UI.text(Mdc.getDate(entry.time), x + 20, y + 52, 260, 18, COLORS.soft, 9)
		UI.lines(tostring(entry.text), x + 300, y + 8, width - 300 - 190, 3, COLORS.text, 11)
		if name ~= "Unknown" then
			UI.button("Search", x + width - 172, y + 18, 110, 40, function()
				Mdc.show("results", name)
			end)
		end
		if canEdit() then
			UI.iconButton(ICONS.trash, x + width - 50, y + 19, 38, function()
				Mdc.confirm(isPlate and "Delete this plate" or "Delete this APB", name .. ": " .. tostring(entry.text), "Delete", function()
					Mdc.send(isPlate and "removePlate" or "removeAPB", { id = entry.id }, "It was deleted.")
				end)
			end)
		end
	end)
end

Mdc.addPage("wanted", {
	name = "Wanted", icon = ICONS.warning,
	open = function()
		tab = tab and tab or Mdc.may("canSeeWarrants") and "warrants" or "apbs"
		load()
	end,
	changed = function(topic)
		if topic == "wanted" then
			load()
		end
	end,
	draw = function(area)
		local top = Mdc.drawTitle("Wanted", area)
		local x = area.x + 110
		for _, entry in ipairs(TABS) do
			if not entry.right or Mdc.may(entry.right) then
				local list = lists[entry.id]
				x = x + 8 + UI.chip(entry.name .. (list and "  " .. #list or ""), x, area.y + 2, 32, tab == entry.id, function()
					tab = entry.id
				end)
			end
		end
		if tab ~= "warrants" and canEdit() then
			UI.button(tab == "plates" and "Add a plate" or "New APB", area.x + area.width - 150, area.y - 3, 150, 42, function()
				if tab == "plates" then
					Mdc.addPlate()
				else
					addAPB()
				end
			end, "accent")
		end
		local room = { x = area.x, y = area.y + top, width = area.width, height = area.height - top }
		local list = lists[tab]
		if not list then
			Mdc.drawEmpty("Loading...", room)
		elseif tab == "warrants" then
			drawWarrants(room, list)
		else
			drawEntries(room, list, tab == "plates")
		end
	end,
})
