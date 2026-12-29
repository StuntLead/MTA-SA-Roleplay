-- For the people of the bank: all loans, and giving a customer more time

local COLORS, ICONS = UI.COLORS, Bank.ICONS
local ROW = 62

local loans

local function load()
	Bank.ask("staff", nil, function(result, problem)
		loans = result or loans
		if problem then
			Bank.notify(problem, true)
		end
	end)
end

local function wait(loan)
	Bank.openDialog({
		title = "One week more?", text = ("%s has to pay %s. With one week more the warnings are gone too."):format(loan.customer, Bank.format(loan.payment)), button = "Give a week",
		run = function() Bank.send("staff.wait", { id = loan.id }, loan.customer .. " gets a message now.", load) end,
	})
end

local function describe(loan)
	if loan.state == "promise" then
		return "Promised until " .. Bank.getDate(loan.next), COLORS.soft
	elseif loan.state == "bad" then
		return "Not paid, the bank takes money each day", COLORS.danger
	elseif loan.warnings > 0 then
		return ("Warning %d of %d, pays %s until %s"):format(loan.warnings, Bank.WARNINGS, Bank.format(loan.payment), Bank.getDate(loan.next)), COLORS.danger
	end
	return ("Pays %s on %s"):format(Bank.format(loan.payment), Bank.getDate(loan.next)), COLORS.soft
end

Bank.addPage("staff", {
	name = "Customers", icon = ICONS.group,
	isAllowed = function() return Bank.isAt("counter") and exports.factions:isPlayerInFaction(localPlayer, Bank.FACTION) == true end,
	open = function()
		loans = nil
		load()
	end,
	reload = load,
	draw = function(area)
		local sum = 0
		for _, loan in ipairs(loans or {}) do
			sum = sum + (loan.state ~= "promise" and loan.remaining or 0)
		end
		Bank.drawTitle(area, "Loans of the customers", loans and ("%d loans, %s is still to pay. The interest goes to the account of the bank."):format(#loans, Bank.format(sum)) or nil)
		if not loans or #loans == 0 then
			return Bank.drawEmpty(loans and "Nobody has a loan." or "One moment...", area.x, area.y + 60, area.width, 300)
		end
		UI.list("staff", area.x, area.y + 74, area.width, area.height - 84, ROW, #loans, function(index, x, y, width)
			local loan = loans[index]
			Bank.drawPanel(x, y, width, ROW - 8)
			Bank.drawFace(loan.customer, false, x + 12, y + 8, 38)
			UI.text(loan.customer, x + 64, y + 5, 220, 24, COLORS.text, 11)
			UI.text(Bank.getLoanKind(loan.kind).name .. (loan.name ~= "" and ", " .. loan.name or ""), x + 64, y + 27, 220, 22, COLORS.soft, 10)
			local text, color = describe(loan)
			UI.text(text, x + 300, y, 320, ROW - 8, color, 10)
			UI.text(Bank.format(loan.state == "promise" and loan.amount or loan.remaining), x + 620, y, 110, ROW - 8, COLORS.text, 11, "right")
			if loan.state == "open" then
				UI.button("One week more", x + width - 142, y + 8, 130, 38, function() wait(loan) end, nil, loan.isOwn)
			end
		end)
	end,
})
