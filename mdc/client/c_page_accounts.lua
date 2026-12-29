-- Who can use the computer. Only for administrators of the faction.

local COLORS, ICONS = UI.COLORS, Mdc.ICONS
local LEVELS = { { false, "Officer: can use the computer" }, { true, "Administrator: can also manage accounts" } }

local accounts

local function load()
	Mdc.ask("accounts", nil, function(result)
		accounts = result or {}
	end)
end

local function add()
	Mdc.form({ title = "New account", button = "Create", fields = {
		{ id = "name", label = "Name of the character", length = 60, placeholder = "John Smith" },
		{ id = "isAdmin", label = "Level", kind = "choice", items = LEVELS, value = false },
	}, run = function(values)
		Mdc.send("addAccount", values, "The account was created.", load)
	end })
end

local function edit(account)
	Mdc.form({ title = account.name, button = "Save", fields = {
		{ id = "isAdmin", label = "Level", kind = "choice", items = LEVELS, value = account.level == 2 },
	}, run = function(values)
		Mdc.send("saveAccount", { id = account.id, isAdmin = values.isAdmin }, "The account was saved.", load)
	end })
end

Mdc.addPage("accounts", {
	name = "Accounts", icon = ICONS.users,
	isAllowed = function(access) return access.isAdmin end,
	open = load,
	draw = function(area)
		local top = Mdc.drawTitle("Accounts", area)
		UI.button("New account", area.x + area.width - 160, area.y - 3, 160, 42, add, "accent")
		if not accounts then
			return Mdc.drawEmpty("Loading...", area)
		end
		UI.list("accounts", area.x, area.y + top, area.width, area.height - top, 60, #accounts, function(index, x, y, width)
			local account = accounts[index]
			UI.box(x, y, width, 54, COLORS.panel)
			UI.icon(ICONS.person, x + 16, y + 15, 24, account.level == 2 and COLORS.accent or COLORS.soft)
			UI.text(account.name, x + 58, y, 420, 54, COLORS.text, 12)
			UI.text(account.level == 2 and "Administrator" or "Officer", x + 500, y, 200, 54, COLORS.soft, 11)
			UI.button("Change", x + width - 170, y + 7, 110, 40, function() edit(account) end)
			UI.iconButton(ICONS.trash, x + width - 48, y + 9, 36, function()
				Mdc.confirm("Delete this account", account.name .. " can't use the computer anymore.", "Delete", function()
					Mdc.send("removeAccount", { id = account.id }, "The account was deleted.", load)
				end)
			end)
		end)
	end,
})
