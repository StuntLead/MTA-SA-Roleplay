--[[
	What E does at the place where one stands: a small sign with the text is shown there. Other files add what they have with
	MallPrompt.add(find). find(x, y, z, store) returns { x, y, z, text =, action = } or nothing.
]]

MallPrompt = {}

local KEY = "e"
local GOLD = { 226, 186, 98 }

local finders = {}
local prompt

function MallPrompt.add(find)
	table.insert(finders, find)
end

local function canInteract()
	return getElementData(localPlayer, "loggedin") == 1 and not isPedDead(localPlayer) and not getPedOccupiedVehicle(localPlayer)
		and not getElementData(localPlayer, "exclusiveGUI") and not isCursorShowing() and not isChatBoxInputActive() and not isConsoleActive() and not isMTAWindowActive()
end

local function findPrompt()
	if not canInteract() then
		return
	end
	local x, y, z = getElementPosition(localPlayer)
	local isOutside = getElementDimension(localPlayer) == 0 and getElementInterior(localPlayer) == 0
	local store = isOutside and Mall.getStoreAt(x, y, z) or nil
	for _, find in ipairs(finders) do
		local found = find(x, y, z, store)
		if found then
			return found
		end
	end
end

setTimer(function()
	prompt = findPrompt()
end, 150, 0)

addEventHandler("onClientRender", root, function()
	if not prompt or isCursorShowing() then
		return
	end
	local x, y = getScreenFromWorldPosition(prompt[1], prompt[2], prompt[3], 0.05)
	if not x then
		local width, height = guiGetScreenSize()
		x, y = width / 2, height * 0.72
	end
	local width = dxGetTextWidth(prompt.text, 1, "default-bold") + 42
	local left, top = math.floor(x - width / 2), math.floor(y - 13)
	dxDrawRectangle(left, top, width, 26, tocolor(16, 16, 18, 215))
	dxDrawRectangle(left + 4, top + 4, 20, 18, tocolor(GOLD[1], GOLD[2], GOLD[3], 240))
	dxDrawText(KEY:upper(), left + 4, top + 4, left + 24, top + 22, tocolor(16, 16, 18), 1, "default-bold", "center", "center")
	dxDrawText(prompt.text, left + 32, top, left + width, top + 26, tocolor(255, 255, 255), 1, "default-bold", "left", "center")
end)

bindKey(KEY, "down", function()
	if prompt and canInteract() then
		local action = prompt.action
		prompt = nil
		action()
	end
end)

-- Nobody hurts a seller
addEventHandler("onClientPedDamage", root, function()
	if getElementData(source, "mall:seller") then
		cancelEvent()
	end
end)
