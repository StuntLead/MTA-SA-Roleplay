-- The bars of the lounge and of the stock exchange: free drinks for the guests

local WIDTH, ROW = 380, 58

local isOpen = false
local title, text, event -- of the bar that is open

local function closeBar()
	if not isOpen then
		return
	end
	isOpen = false
	UI.close()
	setElementData(localPlayer, "exclusiveGUI", false, false)
end

local bar = {}

function bar.hasDialog()
	return false
end

function bar.key(key)
	if key == "escape" or key == "backspace" then
		closeBar()
	end
end

function bar.draw()
	local colors = UI.COLORS
	local height = 108 + #Bank.DRINKS * ROW
	local x, y = (UI.width - WIDTH) / 2, UI.height * 0.56
	UI.box(x - 1, y - 1, WIDTH + 2, height + 2, colors.line, 255, 15)
	UI.box(x, y, WIDTH, height, colors.background, 255, 14)
	UI.text(title, x + 24, y + 14, WIDTH - 90, 30, colors.text, 14)
	UI.text(text, x + 24, y + 42, WIDTH - 90, 24, colors.soft, 10)
	UI.iconButton(Bank.ICONS.close, x + WIDTH - 50, y + 12, 38, closeBar)
	for index, drink in ipairs(Bank.DRINKS) do
		UI.button(drink[2], x + 24, y + 78 + (index - 1) * ROW, WIDTH - 48, 46, function()
			triggerServerEvent(event, resourceRoot, index)
			closeBar()
		end)
	end
end

-- newEvent: gets the number of the drink on the server
function Bank.openBar(newTitle, newText, newEvent)
	if getElementData(localPlayer, "exclusiveGUI") then
		return
	end
	setElementData(localPlayer, "exclusiveGUI", true, false)
	isOpen, title, text, event = true, newTitle, newText, newEvent
	UI.open(bar)
end

addEventHandler("onClientResourceStop", resourceRoot, closeBar)
addEventHandler("account:changingchar", root, closeBar)
addEventHandler("onClientPlayerWasted", localPlayer, closeBar)
