--[[
	The bags people carry. Everybody sees them: in the left hand, over the left shoulder or on the back. The server says
	who has which one with the data "mall:bag", and every client puts them on the bones of the peds it sees.
]]

local SWING = 0.18 -- how much a bag in the hand follows the arm
local STRAP = 0.03 -- metres from the bone of the shoulder to its side
local PELVIS, SPINE, NECK, RIGHT_SHOULDER, LEFT_SHOULDER, LEFT_ELBOW, LEFT_WRIST, LEFT_HAND = 1, 4, 5, 22, 32, 33, 34, 35

local worn = {} -- by player: { object, bag, look }

local function subtract(a, b)
	return { a[1] - b[1], a[2] - b[2], a[3] - b[3] }
end

local function dot(a, b)
	return a[1] * b[1] + a[2] * b[2] + a[3] * b[3]
end

local function cross(a, b)
	return { a[2] * b[3] - a[3] * b[2], a[3] * b[1] - a[1] * b[3], a[1] * b[2] - a[2] * b[1] }
end

local function normalize(a)
	local length = math.max(0.0001, math.sqrt(dot(a, a)))
	return { a[1] / length, a[2] / length, a[3] / length }
end

-- The part of a that is at a right angle to b, 1 metre long
local function straighten(a, b)
	local along = dot(a, b)
	return normalize({ a[1] - b[1] * along, a[2] - b[2] * along, a[3] - b[3] * along })
end

local function getBone(ped, bone)
	local x, y, z = getPedBonePosition(ped, bone)
	return x and { x, y, z }
end

--[[
	Returns the axes of the bag and its place. Its front looks to -y: that is to the left, away from the body, or behind
	for a backpack. offset: metres to the right, forward and up.
]]
local PLACES = {
	hand = function(ped, right, offset)
		local elbow, wrist, hand = getBone(ped, LEFT_ELBOW), getBone(ped, LEFT_WRIST), getBone(ped, LEFT_HAND)
		if not elbow or not wrist or not hand then
			return
		end
		-- It hangs down and only follows the arm a little
		right = normalize({ right[1], right[2], 0 })
		local forward = cross({ 0, 0, 1 }, right)
		local arm = normalize(subtract(wrist, elbow))
		local up = normalize({ -SWING * arm[1], -SWING * arm[2], 1 - SWING * (arm[3] + 1) })
		local y = straighten(right, up)
		return cross(y, up), y, up, {
			hand[1] + right[1] * offset[1] + forward[1] * offset[2], hand[2] + right[2] * offset[1] + forward[2] * offset[2], hand[3] + offset[3],
		}
	end,
	shoulder = function(ped, right, offset)
		local shoulder, pelvis, neck = getBone(ped, LEFT_SHOULDER), getBone(ped, PELVIS), getBone(ped, NECK)
		if not shoulder or not pelvis or not neck then
			return
		end
		local spine = normalize(subtract(neck, pelvis))
		local up = normalize({ spine[1] * 0.4, spine[2] * 0.4, spine[3] * 0.4 + 0.6 })
		local y = straighten(right, up)
		local forward = cross(up, y)
		local place = {}
		for i = 1, 3 do
			place[i] = shoulder[i] + y[i] * (offset[1] + STRAP) + forward[i] * offset[2] + up[i] * offset[3]
		end
		return cross(y, up), y, up, place
	end,
	back = function(ped, right, offset)
		local left, rightShoulder, pelvis, spine = getBone(ped, LEFT_SHOULDER), getBone(ped, RIGHT_SHOULDER), getBone(ped, PELVIS), getBone(ped, SPINE)
		if not left or not rightShoulder or not pelvis or not spine then
			return
		end
		local up = normalize(subtract(spine, pelvis))
		local x = straighten(right, up)
		local y = cross(up, x)
		local place = {}
		for i = 1, 3 do
			place[i] = (left[i] + rightShoulder[i]) / 2 + y[i] * offset[2] + up[i] * offset[3]
		end
		return x, y, up, place
	end,
}

local function getMatrix(ped, bag)
	local left, right = getBone(ped, LEFT_SHOULDER), getBone(ped, RIGHT_SHOULDER)
	if not left or not right then
		return
	end
	local x, y, z, place = PLACES[bag.wear[1]](ped, normalize(subtract(right, left)), { bag.wear[2], bag.wear[3], bag.wear[4] })
	if not x then
		return
	end
	local grip = bag.grip
	for i = 1, 3 do
		place[i] = place[i] - x[i] * grip[1] - y[i] * grip[2] - z[i] * grip[3]
	end
	return { { x[1], x[2], x[3], 0 }, { y[1], y[2], y[3], 0 }, { z[1], z[2], z[3], 0 }, { place[1], place[2], place[3], 1 } }
end

local function removeBag(player)
	if worn[player] then
		if isElement(worn[player].object) then
			destroyElement(worn[player].object)
		end
		worn[player] = nil
	end
end

local function isVisible(player)
	return not getPedOccupiedVehicle(player) and not isPedDead(player) and not isElementInWater(player)
end

local function updateBag(player)
	local data = getElementData(player, "mall:bag")
	local entry = worn[player]
	if not data or not isElementStreamedIn(player) or not isVisible(player) then
		return removeBag(player)
	elseif entry and (entry.bag ~= data.bag or entry.look ~= data.look) then
		removeBag(player)
		entry = nil
	end
	if not entry then
		local object = MallBags.create(data.bag, data.look, false, getElementPosition(player))
		if object then
			worn[player] = { object = object, bag = data.bag, look = data.look }
		end
	end
end

-- A little later than the peds: who gets on a bike or dies loses sight of the bag
setTimer(function()
	for _, player in ipairs(getElementsByType("player", root, true)) do
		updateBag(player)
	end
	for player in pairs(worn) do
		if not isElement(player) or not isElementStreamedIn(player) then
			removeBag(player)
		end
	end
end, 250, 0)

addEventHandler("onClientPedsProcessed", root, function()
	for player, entry in pairs(worn) do
		if isElement(player) and isElement(entry.object) then
			local matrix = getMatrix(player, Mall.BAGS[entry.bag])
			if matrix then
				setElementMatrix(entry.object, matrix)
				setElementInterior(entry.object, getElementInterior(player))
				setElementDimension(entry.object, getElementDimension(player))
				setElementAlpha(entry.object, getElementAlpha(player))
			end
		end
	end
end)

addEventHandler("onClientElementDataChange", root, function(key)
	if key == "mall:bag" and getElementType(source) == "player" then
		updateBag(source)
	end
end)

addEventHandler("onClientPlayerQuit", root, function()
	removeBag(source)
end)

addEventHandler("mall:bagsChanged", resourceRoot, function(store)
	for player, entry in pairs(worn) do
		if Mall.BAGS[entry.bag].store == store then
			removeBag(player) -- the timer makes a new one
		end
	end
end)
