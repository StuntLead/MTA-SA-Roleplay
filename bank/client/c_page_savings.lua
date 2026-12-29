-- Savings: up to four goals, each with a bar that fills up, and interest every day

local COLORS, ICONS = UI.COLORS, Bank.ICONS
local GAP = 20

local data -- { goals, rate }
local isAdding, isBusy = false, false

local function load()
	Bank.ask("savings", nil, function(result, problem)
		data = result or data
		if problem then
			Bank.notify(problem, true)
		end
	end)
end

local function move(goal, isIn)
	local missing = goal.goal - goal.amount
	Bank.openDialog({
		title = isIn and "Save for " .. goal.name or "Take money out", button = isIn and "Save it" or "Take it out", label = "Amount", placeholder = "For example 5000 or 5k", length = 14,
		text = isIn and ("You have %s on the account. %s"):format(Bank.format(Bank.getMoney()), missing > 0 and Bank.format(missing) .. " is missing for your goal." or "You have reached your goal!")
			or ("There is %s in it. The money goes back to your account at once."):format(Bank.format(goal.amount)),
		run = function(text)
			local amount = Bank.readAmount(text)
			Bank.send(isIn and "savings.in" or "savings.out", { id = goal.id, amount = amount }, isIn and "Saved " .. Bank.format(amount or 0) .. "." or Bank.format(amount or 0) .. " is on your account.", function(result)
				if result and result.isReached then
					Bank.notify("You did it! There is enough for: " .. goal.name)
				end
				load()
			end)
		end,
	})
end

local function remove(goal)
	Bank.openDialog({
		title = "Remove this goal?", text = goal.name .. " disappears from your savings.", button = "Remove", style = "warn",
		run = function() Bank.send("savings.remove", { id = goal.id }, "The goal is gone.", load) end,
	})
end

local function add()
	local name, goal = UI.getFieldText("page:name") or "", Bank.readAmount(UI.getFieldText("page:goal"))
	if isBusy then
		return
	elseif name == "" or not goal then
		return Bank.notify("Type a name and how much you need, for example 50k.", true)
	end
	isBusy = true
	Bank.send("savings.new", { name = name, goal = goal }, "A good plan! Now put the first money in.", function(result)
		isBusy = false
		if result then
			isAdding = false
			UI.removeFields("page:")
			load()
		end
	end)
end

local function drawGoal(goal, x, y, width, height)
	local progress = math.min(1, goal.amount / goal.goal)
	local isReached = progress >= 1
	Bank.drawPanel(x, y, width, height)
	UI.box(x + 22, y + 20, 44, 44, isReached and COLORS.good or COLORS.accent, 45, 22)
	UI.icon(isReached and ICONS.check or ICONS.star, x + 33, y + 31, 22, isReached and COLORS.good or COLORS.accent)
	UI.text(goal.name, x + 80, y + 18, width - 140, 26, COLORS.text, 13)
	UI.text(isReached and "You have reached your goal" or Bank.format(goal.goal - goal.amount) .. " to go", x + 80, y + 43, width - 140, 22, COLORS.soft, 10)
	if goal.amount == 0 then
		UI.iconButton(ICONS.trash, x + width - 54, y + 22, 38, function() remove(goal) end)
	end
	UI.text(Bank.format(goal.amount), x + 22, y + 84, width - 160, 36, COLORS.text, 18)
	UI.text("of " .. Bank.format(goal.goal), x + width - 182, y + 90, 160, 26, COLORS.soft, 11, "right")
	UI.box(x + 22, y + 126, width - 44, 10, COLORS.line, 255, 5)
	if progress > 0.03 then
		UI.rectangle(x + 22, y + 126, (width - 44) * progress, 10, isReached and COLORS.good or COLORS.accent)
	end
	local interest = goal.interest > 0 and ("Interest: %s for the last day, %s until now"):format(Bank.format(goal.interest), Bank.format(goal.earned)) or "The first interest comes tomorrow."
	UI.text(interest, x + 22, y + 146, width - 44, 24, COLORS.soft, 10)
	local half = (width - 56) / 2
	UI.button("Put in", x + 22, y + height - 62, half, 42, function() move(goal, true) end, "accent")
	UI.button("Take out", x + 34 + half, y + height - 62, half, 42, function() move(goal, false) end, nil, goal.amount == 0)
end

local function drawForm(x, y, width, height)
	Bank.drawPanel(x, y, width, height)
	UI.text("What do you save for?", x + 22, y + 16, width - 44, 26, COLORS.text, 13)
	UI.field("page:name", x + 22, y + 52, width - 44, 44, { placeholder = "A house on the beach", length = Bank.GOAL_LENGTH, isFocused = true })
	UI.text("How much do you need?", x + 22, y + 104, width - 44, 24, COLORS.soft, 10)
	UI.field("page:goal", x + 22, y + 130, width - 44, 44, { placeholder = "For example 250k", length = 14, hint = "$" })
	local half = (width - 56) / 2
	UI.button("Start saving", x + 22, y + height - 62, half, 42, add, "accent", isBusy)
	UI.button("Cancel", x + 34 + half, y + height - 62, half, 42, function()
		isAdding = false
		UI.removeFields("page:")
	end)
end

local function drawFree(x, y, width, height)
	local isHovered = UI.area(x, y, width, height, function()
		isAdding = true
	end)
	UI.box(x, y, width, height, isHovered and COLORS.row or COLORS.panel, isHovered and 255 or 130, 12)
	UI.box(x + width / 2 - 26, y + height / 2 - 48, 52, 52, isHovered and COLORS.accent or COLORS.line, 255, 26)
	UI.icon(ICONS.plus, x + width / 2 - 13, y + height / 2 - 35, 26, isHovered and COLORS.onAccent or COLORS.soft)
	UI.text("New goal", x, y + height / 2 + 14, width, 26, isHovered and COLORS.text or COLORS.soft, 12, "center")
end

Bank.addPage("savings", {
	name = "Savings", icon = ICONS.star,
	isAllowed = function() return not Bank.isFaction() and not Bank.isAt("atm") end,
	open = function()
		data, isAdding, isBusy = nil, false, false
		load()
	end,
	reload = load,
	draw = function(area)
		Bank.drawTitle(area, "Savings", data and ("%s%% interest every day, for up to %s in each goal.%s"):format(data.rate, Bank.format(Bank.SAVINGS_LIMIT), data.rate == Bank.SAVINGS_RATE and (" With a black card: %s%%."):format(Bank.SAVINGS_RATE_BLACK) or ""))
		if not data then
			return Bank.drawEmpty("One moment...", area.x, area.y + 60, area.width, 300)
		end
		local width, height = (area.width - GAP) / 2, 250
		local total = 0
		for index = 1, Bank.SAVINGS do
			local x, y = area.x + (index - 1) % 2 * (width + GAP), area.y + 74 + math.floor((index - 1) / 2) * (height + GAP)
			local goal = data.goals[index]
			if goal then
				total = total + goal.amount
				drawGoal(goal, x, y, width, height)
			elseif index == #data.goals + 1 and isAdding then
				drawForm(x, y, width, height)
			elseif index == #data.goals + 1 then
				drawFree(x, y, width, height)
			end
		end
		UI.text(("Saved: %s        On the account: %s"):format(Bank.format(total), Bank.format(Bank.getMoney())), area.x, area.y + area.height - 38, area.width, 30, COLORS.soft, 11)
	end,
	key = function(key)
		if key == "enter" and isAdding then
			add()
		end
	end,
})
