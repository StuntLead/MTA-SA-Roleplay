--[[
	What the Verona Mall looks like: the shop fronts, benches, plants, lamps, screens and maps are models of our own that
	every client loads here. The shutter of a store is an object that slides down when the store is closed. The names over
	the doors, the map and the adverts are drawn here and put on the models with a shader.
]]

local FILES = "mall/files/"
local VIEW_DISTANCE = 300
local NEAR = 250 -- metres around the mall in which the pictures are loaded and change

local MODELS = {
	-- file, position
	{ "mall_fronts_down", 1128, -1475, 14.796 },
	{ "mall_fronts_up", 1128, -1482, 21.745 },
	{ "mall_things_down", 1128, -1480, 14.796 },
	{ "mall_things_up", 1130, -1482, 21.745 },
	{ "mall_glass", 1128, -1478, 18, isSeeThrough = true },
}

-- The shutter of a store downstairs and upstairs: the file, and how far it goes up into the wall
local SHUTTERS = { [false] = { "mall_shutter_small", 2.62 }, [true] = { "mall_shutter_wide", 3.02 } }
local SHUTTER_TIME = 1800

local SIGN_WIDTH, SIGN_HEIGHT = 1024, 128
local MAP_SIZE = 1024
local MAP_SCALE = 4 -- pixels per metre
local STANDS = { { 1129, -1426 }, { 1126, -1523.2 }, { 1104.2, -1490.5 }, { 1155, -1489.8 }, { 1138.5, -1489.3, isUpstairs = true } }

local SCREEN_TIME, POSTER_TIME = 9000, 40000
local POSTERS = 8 -- different ones, some hang twice
local DEFAULT_ADVERTS = { screen = 3, poster = 4 } -- pictures of our own, for as long as there are no others
local FADE_STEPS = 16

local GLOW_DISTANCE = 130
local WARM = { 255, 214, 150 }
local LAMPS = {
	{ 1111, -1428, 18.05 }, { 1147, -1428, 18.05 }, { 1111, -1450.8, 18.05 }, { 1147, -1450.8, 18.05 },
	{ 1111, -1470.5, 18.05 }, { 1147, -1470.5, 18.05 }, { 1116, -1514.5, 18.05 }, { 1141.5, -1514.5, 18.05 },
}
local LIGHTS = { -- these also shine on people and vehicles
	{ 1129, -1434, 19, 17 }, { 1129, -1460, 19, 17 }, { 1112, -1492, 18.5, 14 }, { 1146, -1492, 18.5, 14 }, { 1129, -1512, 18.5, 14 },
}

local shutters = {} -- by store: { object, isClosed }
local looks = {} -- by store: what its sign shows, as one text
local signsToDraw, isMapOld = {}, true
local signs, mapShaders, mapTexture = {}, {}, nil
local slides = {} -- the screens and the posters: { shader, kind, index, offset }
local adverts = { screen = {}, poster = {} } -- the textures
local glows, lights = {}, {}
local isNear = false

local loadModel, placeModel, createPictureShader = MallTools.loadModel, MallTools.placeModel, MallTools.createPictureShader
local drawText, drawTexture = MallTools.drawText, MallTools.drawTexture

---- Shutters

local function getShutterPosition(number, isClosed)
	local store = Mall.STORES[number]
	return Mall.getPosition(store, store.door, 0, isClosed and 0 or SHUTTERS[store.isUpstairs == true][2])
end

local function setShutter(number, isClosed)
	local shutter = shutters[number]
	if not shutter or shutter.isClosed == isClosed then
		return
	end
	local x, y, z = getShutterPosition(number, isClosed)
	if shutter.isClosed == nil then
		setElementPosition(shutter.object, x, y, z)
	else
		moveObject(shutter.object, SHUTTER_TIME, x, y, z, 0, 0, 0, "InOutQuad")
		if isNear then
			local sound = playSound3D(FILES .. "shutter.wav", x, y, Mall.STORES[number].floor + 2)
			if sound then
				setSoundMaxDistance(sound, 40)
				setSoundVolume(sound, 0.6)
			end
		end
	end
	shutter.isClosed = isClosed
end

-- Who is in a store walks out through its closed shutter, so nobody is locked in.
local function updateShutterCollisions()
	local x, y, z = getElementPosition(localPlayer)
	local inside = Mall.getStoreAt(x, y, z, 0.7)
	for number, shutter in ipairs(shutters) do
		local isSolid = inside ~= number
		if shutter.isSolid ~= isSolid then
			shutter.isSolid = isSolid
			setElementCollidableWith(shutter.object, localPlayer, isSolid)
			local vehicle = getPedOccupiedVehicle(localPlayer)
			if vehicle then
				setElementCollidableWith(shutter.object, vehicle, isSolid)
			end
		end
	end
end

---- Drawing the signs and the map

local function isStoreFree(number)
	local element = Mall.getElement(number)
	local status = element and getElementData(element, "status")
	return status and status.owner == 0 and status.faction == 0 and not Mall.STORES[number].boutique or false
end

local function drawSign(number)
	local element = Mall.getElement(number)
	local colors = Mall.SIGNS[element and getElementData(element, "sign") or 1] or Mall.SIGNS[1]
	local logo = MallTools.getLogo(number)
	if logo then
		dxDrawRectangle(0, 0, SIGN_WIDTH, SIGN_HEIGHT, logo.background)
		MallTools.drawLogo(number, SIGN_WIDTH * 0.03, SIGN_HEIGHT * 0.07, SIGN_WIDTH * 0.94, SIGN_HEIGHT * 0.86)
	else
		dxDrawRectangle(0, 0, SIGN_WIDTH, SIGN_HEIGHT, tocolor(unpack(colors[2])))
		local text = MallTools.toUpper(Mall.getName(number)) .. (isStoreFree(number) and "  -  AVAILABLE" or "")
		drawText(text, 40, 0, SIGN_WIDTH - 80, SIGN_HEIGHT, tocolor(unpack(colors[3])), 52)
	end
end

local GROUND_DOWN = {
	{ 1102, -1420 }, { 1155, -1420 }, { 1155.4, -1465 }, { 1161, -1482 }, { 1184, -1482 }, { 1184, -1497 }, { 1161, -1499 }, { 1147, -1521 },
	{ 1134, -1525 }, { 1134, -1555 }, { 1123, -1555 }, { 1123, -1525 }, { 1109, -1520 }, { 1096, -1500 }, { 1074, -1498 }, { 1074, -1486 }, { 1095, -1482 }, { 1102, -1461 },
}
local GROUND_UP = {
	{ 1094, -1424 }, { 1163, -1424 }, { 1163, -1463 }, { 1171.6, -1485 }, { 1171.6, -1495 }, { 1166, -1514 }, { 1150, -1531 }, { 1136, -1537 },
	{ 1118, -1537 }, { 1104, -1530 }, { 1089, -1514 }, { 1085, -1498 }, { 1085, -1487 }, { 1094, -1462 },
}
local HOLES = { -- upstairs, where one looks down
	{ { 1102, -1424 }, { 1155, -1424 }, { 1155, -1461 }, { 1160, -1483 }, { 1097, -1483 }, { 1102, -1461 } },
	{ { 1098, -1497 }, { 1159, -1497 }, { 1148, -1520 }, { 1134, -1525 }, { 1122, -1525 }, { 1109, -1520 } },
}

local function toMap(x, y, isUpstairs)
	return (isUpstairs and 532 or 12) + (x - 1070) * MAP_SCALE, 112 + (-1412 - y) * MAP_SCALE
end

local function drawArea(points, color, isUpstairs)
	local vertices = {}
	for index, point in ipairs(points) do
		local x, y = toMap(point[1], point[2], isUpstairs)
		vertices[index] = { x, y, color }
	end
	dxDrawPrimitive("trianglefan", false, unpack(vertices))
end

local function drawMap()
	local gold, white, dark = tocolor(226, 186, 98), tocolor(240, 240, 240), tocolor(24, 26, 32)
	dxDrawRectangle(0, 0, MAP_SIZE, MAP_SIZE, dark)
	drawText("VERONA MALL", 0, 4, MAP_SIZE, 66, gold, 34)
	drawText("DOWNSTAIRS", 12, 68, 480, 40, white, 18)
	drawText("UPSTAIRS", 532, 68, 480, 40, white, 18)
	-- The middle comes first, all parts of a fan can be seen from there
	drawArea({ { 1129, -1490 }, unpack(GROUND_DOWN) }, tocolor(74, 78, 90), false)
	drawArea({ { 1129, -1490 }, GROUND_DOWN[#GROUND_DOWN], GROUND_DOWN[1] }, tocolor(74, 78, 90), false)
	drawArea({ { 1129, -1490 }, unpack(GROUND_UP) }, tocolor(74, 78, 90), true)
	drawArea({ { 1129, -1490 }, GROUND_UP[#GROUND_UP], GROUND_UP[1] }, tocolor(74, 78, 90), true)
	for _, hole in ipairs(HOLES) do
		drawArea(hole, tocolor(36, 39, 47), true)
	end
	for _, isUpstairs in ipairs({ false, true }) do
		for _, y in ipairs({ -1476.7, -1502 }) do -- the escalators
			local x1, y1 = toMap(1127, y + 6.5, isUpstairs)
			for step = 0, 8 do
				dxDrawRectangle(x1, y1 + step * 6, 4 * MAP_SCALE, 3, tocolor(170, 175, 188))
			end
		end
	end

	local rows = { [false] = 0, [true] = 0 }
	for number, store in ipairs(Mall.STORES) do
		local isUpstairs = store.isUpstairs == true
		local isFree = isStoreFree(number)
		local color = store.boutique and gold or isFree and tocolor(118, 122, 134) or tocolor(92, 160, 226)
		local corners = {}
		for index, corner in ipairs({ { 0.3, 0 }, { store.width - 0.3, 0 }, { store.width - 0.3, -store.depth }, { 0.3, -store.depth } }) do
			corners[index] = { Mall.getPosition(store, corner[1], corner[2]) }
		end
		drawArea(corners, color, isUpstairs)
		local doorX, doorY = Mall.getPosition(store, store.door, 0)
		doorX, doorY = toMap(doorX, doorY, isUpstairs)
		dxDrawRectangle(doorX - 5, doorY - 5, 10, 10, white)
		local middleX, middleY = Mall.getPosition(store, store.width / 2, -store.depth / 2 - 0.5)
		middleX, middleY = toMap(middleX, middleY, isUpstairs)
		drawText(tostring(number), middleX - 30, middleY - 20, 60, 40, dark, 16)

		rows[isUpstairs] = rows[isUpstairs] + 1
		local x, y = isUpstairs and 540 or 20, 696 + (rows[isUpstairs] - 1) * 32
		dxDrawRectangle(x, y + 3, 36, 26, color)
		drawText(tostring(number), x, y, 36, 32, dark, 14)
		drawText(Mall.getName(number) .. (isFree and " (free)" or ""), x + 48, y, 400, 32, white, 14, "left")
	end
	drawText("The red dot: you are here.", 540, 920, 460, 32, tocolor(255, 110, 100), 14, "left")
	drawText("/mall shows you the way to a store.", 540, 956, 460, 32, white, 14, "left")
end

local function updateSign(number)
	local sign = signs[number] or { shader = createPictureShader("picture.fx", "vm_sign" .. number) }
	signs[number] = sign
	if not sign.shader then
		return
	end
	MallTools.getLogo(number) -- before drawing starts, because loading a big one draws too
	local texture = drawTexture(SIGN_WIDTH, SIGN_HEIGHT, function() drawSign(number) end)
	if texture then
		dxSetShaderValue(sign.shader, "gPicture", texture)
		if isElement(sign.texture) then
			destroyElement(sign.texture)
		end
		sign.texture = texture
	end
end

local function updateMap()
	local texture = drawTexture(MAP_SIZE, MAP_SIZE, drawMap)
	if not texture then
		return
	end
	for index, stand in ipairs(STANDS) do
		local shader = mapShaders[index] or createPictureShader("map.fx", "vm_map" .. index)
		if shader then
			mapShaders[index] = shader
			local x, y = toMap(stand[1], stand[2], stand.isUpstairs)
			dxSetShaderValue(shader, "gPicture", texture)
			dxSetShaderValue(shader, "here", x / MAP_SIZE, y / MAP_SIZE)
		end
	end
	if isElement(mapTexture) then
		destroyElement(mapTexture)
	end
	mapTexture = texture
end

-- One picture for each frame, so the game doesn't stop for a moment
local isDrawing = false
local function drawNext()
	local number = next(signsToDraw)
	if number then
		signsToDraw[number] = nil
		updateSign(number)
	elseif isMapOld then
		isMapOld = false
		updateMap()
	else
		isDrawing = false
		removeEventHandler("onClientRender", root, drawNext)
	end
end

local function drawSoon()
	if not isDrawing and isNear and (isMapOld or next(signsToDraw)) then
		isDrawing = true
		addEventHandler("onClientRender", root, drawNext)
	end
end

local function updateStores()
	for number in ipairs(Mall.STORES) do
		local element = Mall.getElement(number)
		local status = element and getElementData(element, "status")
		if status then
			setShutter(number, status.locked == true)
			local look = table.concat({ Mall.getName(number), tostring(getElementData(element, "sign")), tostring(isStoreFree(number)) }, "|")
			if looks[number] ~= look then
				looks[number] = look
				signsToDraw[number], isMapOld = true, true
			end
		end
	end
	drawSoon()
end

---- Screens and posters

local function getAdvertPaths(kind)
	local paths = {}
	for index = 1, Mall.ADVERTS do
		local path = Mall.pictures[kind .. "-" .. index]
		if path then
			table.insert(paths, path)
		end
	end
	if #paths == 0 then
		for index = 1, DEFAULT_ADVERTS[kind] do
			table.insert(paths, FILES .. kind .. "-" .. index .. ".jpg")
		end
	end
	return paths
end

local function getAdvert(slide, step)
	local list = adverts[slide.kind]
	return list[(slide.index + slide.offset + step) % #list + 1]
end

local function showAdvert(slide)
	local texture = slide.shader and #adverts[slide.kind] > 0 and getAdvert(slide, 0)
	if texture then
		dxSetShaderValue(slide.shader, "gPicture", texture)
		dxSetShaderValue(slide.shader, "gNext", texture)
		dxSetShaderValue(slide.shader, "fade", 0)
	end
end

local areAdvertsOld = true
local isLoadingAdverts = false

local function loadAdverts()
	if isLoadingAdverts or not areAdvertsOld then
		return
	end
	isLoadingAdverts, areAdvertsOld = true, false
	local queue = {}
	for _, kind in ipairs({ "screen", "poster" }) do
		for _, path in ipairs(getAdvertPaths(kind)) do
			table.insert(queue, { kind, path })
		end
	end
	local new = { screen = {}, poster = {} }
	local timer
	timer = setTimer(function()
		local entry = table.remove(queue, 1)
		if entry then
			local texture = dxCreateTexture(entry[2], "dxt1", true, "clamp")
			if texture then
				table.insert(new[entry[1]], texture)
			end
			return
		end
		killTimer(timer)
		isLoadingAdverts = false
		local old = adverts
		adverts = new
		for _, slide in ipairs(slides) do
			showAdvert(slide)
		end
		for _, list in pairs(old) do
			for _, texture in ipairs(list) do
				destroyElement(texture)
			end
		end
	end, 100, 0)
end

local function showNextAdvert(kind)
	if not isNear or #adverts[kind] < 2 then
		return
	end
	local changing = {}
	for _, slide in ipairs(slides) do
		if slide.kind == kind and slide.shader then
			dxSetShaderValue(slide.shader, "gNext", getAdvert(slide, 1))
			slide.index = slide.index + 1
			table.insert(changing, slide)
		end
	end
	local step = 0
	setTimer(function()
		step = step + 1
		for _, slide in ipairs(changing) do
			if step < FADE_STEPS then
				dxSetShaderValue(slide.shader, "fade", step / FADE_STEPS)
			elseif #adverts[kind] > 0 then
				showAdvert(slide)
			end
		end
	end, 50, FADE_STEPS)
end

addEventHandler("mall:picturesChanged", resourceRoot, function()
	for number in ipairs(Mall.STORES) do
		signsToDraw[number] = true
	end
	areAdvertsOld = true
	drawSoon()
end)

---- Night

local function updateLamps()
	local hour = getTime()
	local isDark = (hour >= 20 or hour < 6) and isNear and getElementDimension(localPlayer) == 0 and getElementInterior(localPlayer) == 0
	local x, y, z = getCameraMatrix()
	for index, lamp in ipairs(LAMPS) do
		local isShining = isDark and getDistanceBetweenPoints3D(x, y, z, lamp[1], lamp[2], lamp[3]) < GLOW_DISTANCE
		if isShining and not glows[index] then
			glows[index] = createMarker(lamp[1], lamp[2], lamp[3], "corona", 1.5, WARM[1], WARM[2], WARM[3], 130)
		elseif not isShining and glows[index] then
			destroyElement(glows[index])
			glows[index] = nil
		end
	end
	for index, light in ipairs(LIGHTS) do
		if isDark and not lights[index] then
			lights[index] = createLight(0, light[1], light[2], light[3], light[4], WARM[1], WARM[2], WARM[3])
		elseif not isDark and lights[index] then
			destroyElement(lights[index])
			lights[index] = nil
		end
	end
end

---- Start

local function update()
	local x, y, z = getCameraMatrix()
	local wasNear = isNear
	isNear = Mall.getDistance(x, y, z) < NEAR
	if isNear and not wasNear and #slides == 0 then
		table.insert(slides, { shader = createPictureShader("picture.fx", "vm_screen"), kind = "screen", index = 0, offset = 0 })
		for index = 1, POSTERS do
			table.insert(slides, { shader = createPictureShader("picture.fx", "vm_poster" .. index), kind = "poster", index = 0, offset = index - 1 })
		end
	end
	updateStores()
	if isNear then
		loadAdverts()
		updateShutterCollisions()
	end
end

addEventHandler("onClientResourceStart", resourceRoot, function()
	local textures = engineLoadTXD("mall/models/mall.txd")
	for _, entry in ipairs(MODELS) do
		local model = loadModel(entry[1], textures, { isSeeThrough = entry.isSeeThrough, distance = VIEW_DISTANCE })
		if model then
			placeModel(model, entry[2], entry[3], entry[4])
		end
	end
	local shutterModels = {}
	for isUpstairs, shutter in pairs(SHUTTERS) do
		shutterModels[isUpstairs] = loadModel(shutter[1], textures, { distance = VIEW_DISTANCE })
	end
	for number, store in ipairs(Mall.STORES) do
		local model = shutterModels[store.isUpstairs == true]
		if model then
			local x, y, z = getShutterPosition(number, false)
			shutters[number] = { object = placeModel(model, x, y, z, store.angle), isSolid = true }
		end
	end
	update()
	updateLamps()
	setTimer(update, 400, 0)
	setTimer(updateLamps, 2000, 0)
	setTimer(showNextAdvert, SCREEN_TIME, 0, "screen")
	setTimer(showNextAdvert, POSTER_TIME, 0, "poster")
end)
