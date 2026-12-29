--[[
	The rooms of the seven boutiques: the furniture, the logo on the wall and on the packaging, the bags on the shelves and
	light at night. At a bag or at the seller one presses E to look at what the boutique sells.
]]

local MODELS = {
	{ "mall_prada", 1112.81, -1528.431, 14.796 },
	{ "mall_kate_spade", 1143.565, -1528.533, 14.796 },
	{ "mall_ysl", 1164.755, -1506.355, 14.796 },
	{ "mall_louis_vuitton", 1090.751, -1527.642, 21.745 },
	{ "mall_gucci", 1165.227, -1527.589, 21.745 },
	{ "mall_chanel", 1171.45, -1434.725, 21.745 },
	{ "mall_hermes", 1085.95, -1451.465, 21.745 },
	{ "mall_glass_inside", 1128, -1478, 20, isSeeThrough = true },
}
local VIEW_DISTANCE = 150
local BAG_DISTANCE = 38 -- metres from the camera to the middle of a boutique
local PICTURE_DISTANCE = 200
local TRUNK = { { 79, 51, 31 }, { 173, 134, 80 } } -- the canvas of the trunks at Louis Vuitton

local BAG_REACH, SELLER_REACH = 1.7, 3
local LIGHT_RADIUS, LIGHT_COLOR = 9, { 255, 226, 180 }

local rooms = {} -- by store: { x, y, z, bags = { object, ... }, lights = { ... }, shaders = { ... } }
local waiting = {} -- the stores whose pictures have to be drawn

for number in pairs(Mall.BOUTIQUES) do
	local store = Mall.STORES[number]
	local x, y, z = Mall.getPosition(store, store.width / 2, -store.depth / 2, 1.5)
	rooms[number] = { x = x, y = y, z = z, lights = {}, shaders = {} }
end

---- The logo on the wall and on the packaging

local function drawName(number, x, y, width, height, ink, part)
	if not MallTools.drawLogo(number, x, y, width, height, ink, part) then
		MallTools.drawText(MallTools.toUpper(Mall.STORES[number].boutique), x, y, width, height, tocolor(unpack(ink)), 40)
	end
end

local function drawWall(number)
	local background, ink = unpack(Mall.BOUTIQUES[number].wall)
	dxDrawRectangle(0, 0, 512, 256, tocolor(unpack(background)))
	drawName(number, 46, 23, 420, 210, ink)
end

-- Above for the paper bags, below for the boxes, which are lower
local function drawPackaging(number)
	local background, ink = unpack(Mall.BOUTIQUES[number].pack)
	dxDrawRectangle(0, 0, 256, 512, tocolor(unpack(background)))
	drawName(number, 34, 60, 188, 136, ink)
	drawName(number, 30, 270, 196, 52, ink, Mall.BOUTIQUES[number].strip)
end

local function showPicture(room, kind, texture, draw, width, height)
	local picture = MallTools.drawTexture(width, height, draw)
	local shader = room.shaders[kind] or MallTools.createPictureShader("bag-picture.fx", texture)
	room.shaders[kind] = shader
	if picture and shader then
		dxSetShaderValue(shader, "gPicture", picture)
		if isElement(room[kind]) then
			destroyElement(room[kind])
		end
		room[kind] = picture
	end
end

local function drawPictures(number)
	local room = rooms[number]
	MallTools.getLogo(number) -- before drawing starts, because loading a big one draws too
	showPicture(room, "wall", "vb_logo" .. number, function() drawWall(number) end, 512, 256)
	showPicture(room, "packaging", "vb_pack" .. number, function() drawPackaging(number) end, 256, 512)
	if number == Mall.BAGS[1].store and MallBags.getPattern() then
		local shader = room.shaders.trunk or MallTools.createPictureShader("bag-pattern.fx", "vb_trunk")
		room.shaders.trunk = shader
		if shader then
			dxSetShaderValue(shader, "gPicture", MallBags.getPattern())
			for index, name in ipairs({ "tint", "ink" }) do
				dxSetShaderValue(shader, name, TRUNK[index][1] / 255, TRUNK[index][2] / 255, TRUNK[index][3] / 255)
			end
		end
	end
end

---- The bags on the shelves

local function removeBags(room)
	for _, object in ipairs(room.bags or {}) do
		destroyElement(object)
	end
	room.bags = nil
end

local function placeBags(number)
	local room = rooms[number]
	room.bags = {}
	for _, place in ipairs(Mall.DISPLAYS[number]) do
		local x, y, z, angle, look = unpack(place)
		table.insert(room.bags, MallBags.create(Mall.BOUTIQUES[number].bag, look, true, x, y, z, angle))
	end
end

local function isOutside()
	return getElementDimension(localPlayer) == 0 and getElementInterior(localPlayer) == 0
end

local function update()
	local x, y, z = getCameraMatrix()
	local brightness = MallBags.getShopBrightness()
	local isDark = MallBags.getNight() > 0
	for number, room in pairs(rooms) do
		local distance = isOutside() and getDistanceBetweenPoints3D(x, y, z, room.x, room.y, room.z) or math.huge
		if distance < BAG_DISTANCE and not room.bags then
			placeBags(number)
		elseif distance > BAG_DISTANCE + 5 and room.bags then
			removeBags(room)
		end
		if distance < PICTURE_DISTANCE and not room.isDrawn then
			room.isDrawn = true
			table.insert(waiting, number)
		end
		if room.brightness ~= brightness then
			room.brightness = brightness
			for _, shader in pairs(room.shaders) do
				dxSetShaderValue(shader, "brightness", brightness)
			end
		end
		local isLit = isDark and distance < BAG_DISTANCE
		for index, lamp in ipairs(Mall.BOUTIQUES[number].lamps) do
			if isLit and not room.lights[index] then
				room.lights[index] = createLight(0, lamp[1], lamp[2], lamp[3], LIGHT_RADIUS, unpack(LIGHT_COLOR))
			elseif not isLit and room.lights[index] then
				destroyElement(room.lights[index])
				room.lights[index] = nil
			end
		end
	end
	-- One room at a time, so the game doesn't stop for a moment
	local number = table.remove(waiting, 1)
	if number then
		drawPictures(number)
		rooms[number].brightness = nil -- the shaders are new
	end
end

addEventHandler("mall:picturesChanged", resourceRoot, function(name)
	for number, room in pairs(rooms) do
		if name == Mall.getPictureName(number) then
			room.isDrawn = false
		end
	end
end)

addEventHandler("mall:bagsChanged", resourceRoot, function(number)
	removeBags(rooms[number])
end)

---- E

MallPrompt.add(function(x, y, z, number)
	local boutique = Mall.BOUTIQUES[number]
	if not boutique then
		return
	end
	local bag = Mall.BAGS[boutique.bag]
	local best, found = BAG_REACH
	for _, place in ipairs(Mall.DISPLAYS[number]) do
		local distance = getDistanceBetweenPoints2D(x, y, place[1], place[2])
		if distance < best then
			best = distance
			found = {
				place[1], place[2], place[3] + bag.size[2] + 0.12, text = "Look at the " .. bag.name .. ", " .. bag.looks[place[5]][1],
				action = function() MallShop.open(number, place[5]) end,
			}
		end
	end
	local name, _, sellerX, sellerY, sellerZ = unpack(boutique.seller)
	if not found and getDistanceBetweenPoints2D(x, y, sellerX, sellerY) < SELLER_REACH then
		found = { sellerX, sellerY, sellerZ + 0.4, text = "Talk to " .. name, action = function() MallShop.open(number, 1) end }
	end
	return found
end)

addEventHandler("onClientResourceStart", resourceRoot, function()
	local textures = engineLoadTXD("mall/models/boutiques.txd")
	for _, entry in ipairs(MODELS) do
		local model = MallTools.loadModel(entry[1], textures, { isSeeThrough = entry.isSeeThrough, distance = VIEW_DISTANCE })
		if model then
			MallTools.placeModel(model, entry[2], entry[3], entry[4])
		end
	end
	update()
	setTimer(update, 400, 0)
end)
