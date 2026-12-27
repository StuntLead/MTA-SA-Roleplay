-- The packages of Stevie: the bag on the ground, the way to it, and what was in it.

local TAKE_KEY = "e"
local GROUND_DISTANCE = 50
local SPIN_TIME, SHOW_TIME, FADE_TIME = 3000, 6000, 500
local SPIN_STEPS = 22
local CARD_WIDTH, CARD_HEIGHT = 340, 165

local screenWidth, screenHeight = guiGetScreenSize()
local order -- while a bag is waiting: { name, price, area, bag, ends }
local blip, marker
local isTaking = false -- until the server has answered
local grounded = {} -- the bags that this game has put on the ground
local reveal -- while the card is on the screen

---- The bag

local function isAtBag()
	if not order or not isElement(order.bag) or isPedInVehicle(localPlayer) or isPedDead(localPlayer) or getElementInterior(localPlayer) ~= 0 or getElementDimension(localPlayer) ~= 0 then
		return false
	end
	local x, y, z = getElementPosition(localPlayer)
	local bagX, bagY, bagZ = getElementPosition(order.bag)
	return getDistanceBetweenPoints2D(x, y, bagX, bagY) <= Dealers.TAKE_DISTANCE and math.abs(z - bagZ) < 3
end

local function take()
	if isAtBag() and not isTaking and not isChatBoxInputActive() and not isConsoleActive() and not guiGetInputEnabled() then
		isTaking = true
		setTimer(function()
			isTaking = false
		end, 2000, 1)
		triggerServerEvent("dealers:take", resourceRoot)
	end
end

local function drawOrder()
	local seconds = math.max(0, math.ceil((order.ends - getTickCount()) / 1000))
	local text = ("Stevie's package in %s: %d:%02d left"):format(order.area, math.floor(seconds / 60), seconds % 60)
	dxDrawText(text, 1, 31, screenWidth + 1, 0, tocolor(0, 0, 0, 200), 1.2, "default-bold", "center")
	dxDrawText(text, 0, 30, screenWidth, 0, tocolor(255, 194, 14, 255), 1.2, "default-bold", "center")
	if isAtBag() then
		text = "Press E to leave $" .. exports.global:formatMoney(order.price) .. " and take the bag"
		dxDrawText(text, 1, screenHeight * 0.8 + 1, screenWidth + 1, 0, tocolor(0, 0, 0, 200), 1.5, "default-bold", "center")
		dxDrawText(text, 0, screenHeight * 0.8, screenWidth, 0, tocolor(255, 255, 255, 255), 1.5, "default-bold", "center")
	end
end

local function hideOrder()
	if order then
		removeEventHandler("onClientRender", root, drawOrder)
		unbindKey(TAKE_KEY, "down", take)
		order = nil
	end
	for _, element in pairs({ blip, marker }) do
		if isElement(element) then
			destroyElement(element)
		end
	end
	blip, marker = nil, nil
end

addEvent("dealers:order", true)
addEventHandler("dealers:order", resourceRoot, function(newOrder)
	hideOrder()
	if not newOrder or not isElement(newOrder.bag) then
		return
	end
	order = newOrder
	order.ends = getTickCount() + order.seconds * 1000
	local x, y, z = getElementPosition(order.bag)
	blip = createBlip(x, y, z, 0, 3, 255, 194, 14)
	marker = createMarker(x, y, z + 2, "arrow", 0.8, 255, 194, 14, 150)
	addEventHandler("onClientRender", root, drawOrder)
	bindKey(TAKE_KEY, "down", take)
end)

-- The server only knows about how high the ground is.
setTimer(function()
	local x, y, z = getElementPosition(localPlayer)
	for _, bag in ipairs(getElementsByType("object", resourceRoot)) do
		local bagX, bagY, bagZ = getElementPosition(bag)
		if not grounded[bag] and isElementStreamedIn(bag) and getDistanceBetweenPoints3D(x, y, z, bagX, bagY, bagZ) < GROUND_DISTANCE then
			local isFound, _, _, groundZ = processLineOfSight(bagX, bagY, bagZ + 1.5, bagX, bagY, bagZ - 6, true, false, false, true)
			if isFound then
				local _, _, bottom = getElementBoundingBox(bag)
				grounded[bag] = true
				setElementPosition(bag, bagX, bagY, groundZ - (bottom or -0.1))
				if order and order.bag == bag and isElement(marker) then
					setElementPosition(marker, bagX, bagY, groundZ + 2)
				end
			end
		end
	end
end, 1000, 0)

addEventHandler("onClientElementDestroy", resourceRoot, function()
	grounded[source] = nil
end)

-- The game forgets the new height when the bag is out of sight.
addEventHandler("onClientElementStreamOut", resourceRoot, function()
	grounded[source] = nil
end)

---- What was in it: many prizes pass by, slower and slower, until it stops at the right one.

-- The name, the picture and the other things of a prize. The first thing is the big one.
local function getEntry(rarity, prize)
	local lines, image = {}
	if prize.weapon then
		lines[1] = Dealers.WEAPONS[prize.weapon]
		image = exports["item-system"]:getImage(115, prize.weapon .. "::" .. lines[1] .. ":0")
		if prize.boxes then
			lines[2] = prize.boxes .. (prize.boxes == 1 and " box of " or " boxes of ") .. exports.weapon:getAmmoForWeapon(prize.weapon).cartridge .. " ammo"
		end
	end
	local count = {}
	for _, name in ipairs(prize.gear or {}) do
		count[name] = (count[name] or 0) + 1
	end
	for _, name in ipairs(prize.gear or {}) do
		if count[name] then
			local gear = Dealers.GEAR[name]
			table.insert(lines, (count[name] > 1 and count[name] .. "x " or "") .. gear.name)
			image = image or exports["item-system"]:getImage(gear.item, gear.value or 1)
			count[name] = nil -- the second one is already counted
		end
	end
	return { rarity = rarity, name = table.remove(lines, 1), others = lines, image = image }
end

local function drawReveal()
	local time = getTickCount() - reveal.start
	if time > SPIN_TIME + SHOW_TIME then
		removeEventHandler("onClientRender", root, drawReveal)
		reveal = nil
		return
	end

	local left = 1 - math.min(1, time / SPIN_TIME)
	local step = math.min(SPIN_STEPS, math.floor((1 - left * left * left) * SPIN_STEPS) + 1)
	if time >= SPIN_TIME then
		step = SPIN_STEPS
	elseif step == SPIN_STEPS then
		step = SPIN_STEPS - 1 -- the right one only comes at the end
	end
	if step ~= reveal.step then
		reveal.step = step
		playSoundFrontEnd(step == SPIN_STEPS and 13 or 4)
	end

	local entry = reveal.entries[step]
	local isDone = step == SPIN_STEPS
	local alpha = math.min(1, time / FADE_TIME, (SPIN_TIME + SHOW_TIME - time) / FADE_TIME)
	local r, g, b = unpack(Dealers.RARITIES[entry.rarity].color)
	local x, y = (screenWidth - CARD_WIDTH) / 2, screenHeight * 0.62
	local strength = isDone and 0.75 + 0.25 * math.sin(time / 150) or 0.6

	dxDrawRectangle(x - 3, y - 3, CARD_WIDTH + 6, CARD_HEIGHT + 6, tocolor(r, g, b, 255 * alpha * strength))
	dxDrawRectangle(x, y, CARD_WIDTH, CARD_HEIGHT, tocolor(20, 20, 24, 245 * alpha))
	dxDrawText(reveal.title, x + 15, y + 10, 0, 0, tocolor(170, 170, 170, 255 * alpha), 1, "default-bold")
	dxDrawImage(x + 15, y + 38, 96, 96, entry.image, 0, 0, 0, tocolor(255, 255, 255, 255 * alpha))
	dxDrawText(entry.name, x + 126, y + 34, x + CARD_WIDTH - 10, 0, tocolor(255, 255, 255, 255 * alpha), 1.5, "default-bold", "left", "top", true)
	dxDrawText(Dealers.RARITIES[entry.rarity].name, x + 126, y + 60, 0, 0, tocolor(r, g, b, 255 * alpha), 1.2, "default-bold")
	if isDone then
		for index, text in ipairs(entry.others) do
			dxDrawText("+ " .. text, x + 126, y + 70 + index * 16, 0, 0, tocolor(200, 200, 200, 255 * alpha), 1, "default-bold")
		end
	end
end

addEvent("dealers:reveal", true)
addEventHandler("dealers:reveal", resourceRoot, function(say, rarity, index)
	local package
	for _, other in ipairs(Dealers.PACKAGES) do
		if other.say == say then
			package = other
		end
	end
	local entries = {}
	for step = 1, SPIN_STEPS - 1 do
		local otherRarity = math.random(#package.prizes)
		local prizes = package.prizes[otherRarity]
		entries[step] = getEntry(otherRarity, prizes[math.random(#prizes)])
	end
	entries[SPIN_STEPS] = getEntry(rarity, package.prizes[rarity][index])

	if not reveal then
		addEventHandler("onClientRender", root, drawReveal)
	end
	reveal = { title = package.name, entries = entries, start = getTickCount(), step = 0 }
end)
