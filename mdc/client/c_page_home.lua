-- The start page, and the results of a search.

local COLORS, ICONS = UI.COLORS, Mdc.ICONS
local TILE_HEIGHT, GAP = 104, 16

local home -- what the server sent

local function load()
	Mdc.ask("home", nil, function(result)
		home = result or home
	end)
end

local function drawTile(x, y, width, icon, color, number, text, page)
	local isHovered = page and UI.area(x, y, width, TILE_HEIGHT, function()
		Mdc.show(page)
	end)
	UI.box(x, y, width, TILE_HEIGHT, isHovered and COLORS.row or COLORS.panel, 255, 10)
	UI.box(x + 20, y + 26, 52, 52, color, 40, 12)
	UI.icon(icon, x + 32, y + 38, 28, color)
	UI.text(number or "-", x + 90, y + 18, width - 100, 40, COLORS.text, 21)
	UI.text(text, x + 90, y + 56, width - 100, 26, COLORS.soft, 11)
end

-- A row of a 911 call, also for the page of the calls
function Mdc.drawCall(call, x, y, width)
	local color = not call.isOpen and COLORS.line or call.officer and COLORS.warning or COLORS.danger
	UI.box(x, y + 6, 4, 44, color, 255, 2)
	UI.text(call.text or "", x + 18, y + 4, width - 150, 26, call.isOpen and COLORS.text or COLORS.soft, 11)
	UI.text(("#%s%s%s"):format(tostring(call.number or "?"), call.name and "  " .. call.name or "", call.officer and "  |  " .. call.officer .. " took this call" or ""),
		x + 18, y + 28, width - 150, 22, COLORS.soft, 10)
	local age = call.age
	local text = age < 1 and "now" or age < 60 and age .. " min ago" or age < 1440 and math.floor(age / 60) .. " h ago" or math.floor(age / 1440) .. " d ago"
	UI.text(text, x + width - 130, y + 4, 120, 26, COLORS.soft, 10, "right")
end

Mdc.addPage("home", {
	name = "Overview", icon = ICONS.home,
	open = load,
	changed = function(topic)
		if topic ~= "photo" then
			load()
		end
	end,
	draw = function(area)
		Mdc.drawTitle("Overview", area)
		if not home then
			return Mdc.drawEmpty("Loading...", area)
		end
		local x, y = area.x, area.y + 54
		local tiles = {
			Mdc.may("canSeeCalls") and { ICONS.phone, COLORS.danger, home.openCalls, "Open 911 calls", "calls" } or false,
			Mdc.may("canSeeWarrants") and { ICONS.person, COLORS.warning, home.warrantCount, "People wanted", "wanted" } or false,
			{ ICONS.warning, COLORS.accent, home.apbs, "APBs", "wanted" },
			{ ICONS.users, COLORS.good, home.units, "Units on duty", "map" },
		}
		local width, column = (area.width - 3 * GAP) / 4, 0
		for _, tile in ipairs(tiles) do
			if tile then
				drawTile(x + column * (width + GAP), y, width, unpack(tile))
				column = column + 1
			end
		end
		y = y + TILE_HEIGHT + GAP

		local height = area.y + area.height - y
		local left = home.warrants and 660 or area.width
		if home.calls then
			Mdc.drawPanel(x, y, left, height, "Latest 911 calls")
			for index, call in ipairs(home.calls) do
				local top = y + 50 + (index - 1) * 66
				if top + 60 < y + height then
					if UI.area(x + 8, top, left - 16, 58, function() Mdc.show("calls") end) then
						UI.box(x + 8, top, left - 16, 58, COLORS.row)
					end
					Mdc.drawCall(call, x + 20, top + 1, left - 36)
				end
			end
			if #home.calls == 0 then
				Mdc.drawEmpty("There are no calls.", { x = x, y = y, width = left, height = height })
			end
		end
		if home.warrants then
			local start = home.calls and x + left + GAP or x
			local panel = area.x + area.width - start
			Mdc.drawPanel(start, y, panel, height, "Wanted people")
			for index, person in ipairs(home.warrants) do
				local top = y + 50 + (index - 1) * 124
				if top + 114 < y + height then
					Mdc.drawWarrant(person, start + 14, top, panel - 28, 114)
				end
			end
			if #home.warrants == 0 then
				Mdc.drawEmpty("Nobody is wanted.", { x = start, y = y, width = panel, height = height })
			end
		end
	end,
})

-- Somebody who is wanted, with their picture. A click opens the file.
function Mdc.drawWarrant(person, x, y, width, height)
	local isHovered = UI.area(x, y, width, height, function()
		Mdc.show("person", person.id)
	end)
	UI.box(x, y, width, height, isHovered and COLORS.hover or COLORS.row)
	local photoWidth = (height - 16) * 10 / 11
	Mdc.drawPhoto(person, x + 8, y + 8, photoWidth)
	local left = x + photoWidth + 24
	local inner = x + width - left - 10
	UI.text(person.name, left, y + 8, inner, 28, COLORS.text, 13)
	UI.lines(person.text or "", left, y + 36, inner, 2, COLORS.soft, 10)
	UI.text("Warrant by " .. person.officer, left, y + height - 28, inner, 20, COLORS.warning, 9)
end

---- The results of a search

local results, searched

local function getRows()
	local rows = {}
	local function add(title, list, page, icon, getTexts)
		if #list > 0 then
			table.insert(rows, { title = title .. "  (" .. #list .. ")" })
		end
		for _, entry in ipairs(list) do
			local name, text, tag = getTexts(entry)
			table.insert(rows, { page = page, id = entry.id, person = page == "person" and entry, icon = icon, name = name, text = text, tag = tag })
		end
	end
	add("People", results.people, "person", ICONS.person, function(entry)
		return entry.name, ("%s, %s years%s"):format(entry.isWoman and "Female" or "Male", tostring(entry.age or "?"), entry.phone and entry.phone ~= "" and "  |  Phone " .. entry.phone or ""), entry.isWanted and "WANTED"
	end)
	add("Vehicles", results.vehicles, "vehicle", ICONS.car, function(entry)
		return entry.name, "Plate " .. tostring(entry.plate) .. "  |  VIN " .. entry.id .. (entry.owner and "  |  " .. entry.owner or ""), entry.isStolen and "STOLEN"
	end)
	add("Properties", results.properties, "property", ICONS.house, function(entry)
		return entry.name, "ZIP code " .. entry.id .. (entry.owner and "  |  " .. entry.owner or "")
	end)
	return rows
end

local rows

Mdc.addPage("results", {
	parent = "home",
	open = function(text)
		results, rows, searched = nil, nil, text
		Mdc.ask("search", { text = text }, function(result, problem)
			if not result then
				Mdc.notify(problem, true)
			end
			results = result or { people = {}, vehicles = {}, properties = {} }
			rows = getRows()
			UI.scrollTo("results", 0)
		end)
	end,
	draw = function(area)
		local top = Mdc.drawTitle("Search", area, "for \"" .. searched .. "\"")
		if not rows then
			return Mdc.drawEmpty("Searching...", area)
		elseif #rows == 0 then
			return Mdc.drawEmpty("Nothing was found. Check how it is written.", area)
		end
		UI.list("results", area.x, area.y + top, area.width, area.height - top, 68, #rows, function(index, x, y, width)
			local row = rows[index]
			if row.title then
				UI.text(row.title, x + 4, y + 26, width, 36, COLORS.soft, 11)
				return
			end
			local isHovered = UI.area(x, y, width, 60, function()
				Mdc.show(row.page, row.id)
			end)
			UI.box(x, y, width, 60, isHovered and COLORS.row or COLORS.panel)
			if row.person then
				Mdc.drawPhoto(row.person, x + 6, y + 4, 47)
			else
				UI.icon(row.icon, x + 16, y + 16, 28, COLORS.accent)
			end
			UI.text(row.name, x + 70, y + 6, width - 220, 26, COLORS.text, 12)
			UI.text(row.text, x + 70, y + 30, width - 220, 22, COLORS.soft, 10)
			if row.tag then
				Mdc.drawTag(row.tag, x + width - 110, y + 19, COLORS.danger)
			end
		end)
	end,
})
