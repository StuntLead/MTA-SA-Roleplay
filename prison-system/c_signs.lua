--[[
	How the prison looks beyond its two maps: the signs at the doors and cells, the name on the front wall and the main
	gates, calm walls and floors for the staff, and buildings that can be seen from further away.
]]

local SIGN_DISTANCE = 22 -- metres
local NAME_DISTANCE = 200
local PIXELS_PER_METRE = 220

local SIGNS = {
	-- text, x, y, z, the side it faces, width, height
	{ "CELL BLOCK", 2539.51, -1295.6, 1032.67, "W", 1.45, 0.3 },
	{ "SECURITY LOCK", 2539.99, -1295.6, 1032.67, "E", 1.45, 0.3 },
	{ "PRISON", 2534.49, -1295.6, 1032.67, "W", 1.45, 0.3 },
	{ "WAY OUT", 2534.97, -1295.6, 1032.67, "E", 1.45, 0.3 },
	{ "SECURITY LOCK", 2535.45, -1296.56, 1032.67, "S", 1.45, 0.3 },
	{ "INTAKE", 2535.45, -1296.08, 1032.67, "N", 1.45, 0.3 },
	{ "VISITORS", 2530.35, -1291.72, 1032.67, "S", 1.45, 0.3 },
	{ "WAY OUT", 2530.35, -1291.24, 1032.67, "N", 1.45, 0.3 },
	{ "VISITING ROOM", 2535.45, -1291.72, 1032.67, "S", 1.45, 0.3 },
	{ "SECURITY LOCK", 2535.45, -1291.24, 1032.67, "N", 1.45, 0.3 },
	{ "SECURITY LOCK", 2529.06, -1294.65, 1032.67, "W", 1.45, 0.3 },
	{ "WAY OUT", 2529.54, -1294.65, 1032.67, "E", 1.45, 0.3 },
	{ "SECURITY", 2525.41, -1300.14, 1032.67, "S", 1.45, 0.3 },
	{ "RECEPTION", 2525.41, -1299.66, 1032.67, "N", 1.45, 0.3 },
	{ "YARD", 2561.02, -1282.01, 1032.67, "S", 1.45, 0.3 },
	{ "CELL BLOCK", 2561.02, -1281.53, 1032.67, "N", 1.45, 0.3 },
	{ "SOLITARY - MESS HALL", 2565.54, -1302.55, 1032.67, "W", 1.45, 0.3 },
	{ "CELL BLOCK", 2566.02, -1302.55, 1032.67, "E", 1.45, 0.3 },
	{ "CONTROL ROOM", 2568.63, -1300.19, 1039.02, "S", 1.45, 0.3 },
	{ "CHECKPOINT", 2568.63, -1299.71, 1039.02, "N", 1.45, 0.3 },
	{ "MESS HALL - GYM", 2577.64, -1306.35, 1039.02, "W", 1.45, 0.3 },
	{ "CHECKPOINT", 2578.12, -1306.35, 1039.02, "E", 1.45, 0.3 },
	{ "ARMORY", 2573.01, -1286.6, 1039.02, "W", 1.45, 0.3 },
	{ "CONTROL ROOM", 2573.49, -1286.6, 1039.02, "E", 1.45, 0.3 },
	{ "STAIRS DOWN", 2577.63, -1290.55, 1045.37, "W", 1.45, 0.3 },
	{ "MESS HALL - GYM", 2578.11, -1290.55, 1045.37, "E", 1.45, 0.3 },
	{ "STAIRS", 2571.21, -1302.55, 1045.37, "W", 1.45, 0.3 },
	{ "MESS HALL", 2571.69, -1302.55, 1045.37, "E", 1.45, 0.3 },
	{ "KITCHEN", 2555.18, -1282.6, 1045.37, "W", 1.45, 0.3 },
	{ "MESS HALL", 2555.66, -1282.6, 1045.37, "E", 1.45, 0.3 },
	{ "MESS HALL", 2546.89, -1295.6, 1045.37, "W", 1.45, 0.3 },
	{ "GYM", 2547.37, -1295.6, 1045.37, "E", 1.45, 0.3 },
	{ "STAFF ONLY", 2533.65, -1291.34, 1045.37, "S", 1.45, 0.3 },
	{ "GYM", 2533.65, -1290.86, 1045.37, "N", 1.45, 0.3 },
	{ "GANGWAY", 2530.76, -1306.31, 1049.54, "W", 1.45, 0.3 },
	{ "ADMINISTRATION", 2531.24, -1306.31, 1049.54, "E", 1.45, 0.3 },
	{ "ADMINISTRATION", 2521.96, -1302.55, 1049.54, "W", 1.45, 0.3 },
	{ "STAFF FLOOR", 2522.44, -1302.55, 1049.54, "E", 1.45, 0.3 },
	{ "STAFF FLOOR", 2521.96, -1286.55, 1055.89, "W", 1.45, 0.3 },
	{ "STAIRS DOWN", 2522.44, -1286.55, 1055.89, "E", 1.45, 0.3 },
	{ "BRIEFING ROOM", 2530.96, -1286.55, 1055.89, "W", 1.45, 0.3 },
	{ "STAIRS", 2531.44, -1286.55, 1055.89, "E", 1.45, 0.3 },
	{ "CORRIDOR", 2543.76, -1305.55, 1055.89, "W", 1.45, 0.3 },
	{ "STAFF ROOM", 2544.24, -1305.55, 1055.89, "E", 1.45, 0.3 },
	{ "CORRIDOR", 2560.55, -1298.75, 1055.89, "S", 1.45, 0.3 },
	{ "HEARING ROOM", 2560.55, -1298.27, 1055.89, "N", 1.45, 0.3 },
	{ "LIBRARY", 2560.55, -1290.54, 1055.89, "S", 1.45, 0.3 },
	{ "CORRIDOR", 2560.55, -1290.06, 1055.89, "N", 1.45, 0.3 },
	{ "WARDEN'S OFFICE", 2577.36, -1285.55, 1055.89, "W", 1.45, 0.3 },
	{ "STAFF FLOOR", 2577.84, -1285.55, 1055.89, "E", 1.45, 0.3 },
	{ "BRIEFING ROOM", 2536.95, -1298.24, 1055.89, "S", 1.45, 0.3 },
	{ "STAFF ROOM", 2536.95, -1297.76, 1055.89, "N", 1.45, 0.3 },
	{ "STAIRS DOWN", 2577.36, -1301.05, 1062.25, "W", 1.45, 0.3 },
	{ "WARDEN'S OFFICE", 2577.84, -1301.05, 1062.25, "E", 1.45, 0.3 },
	{ "WARDEN'S OFFICE", 2550.55, -1290.64, 1062.25, "S", 1.45, 0.3 },
	{ "EVIDENCE ROOM", 2550.55, -1290.16, 1062.25, "N", 1.45, 0.3 },
}

local CELL_SIGNS = {
	{ "1A", 2540.77, -1302.83, 1032.37, "N", 0.62, 0.31 },
	{ "1B", 2540.77, -1284.47, 1032.37, "S", 0.62, 0.31 },
	{ "2A", 2544.13, -1302.83, 1032.37, "N", 0.62, 0.31 },
	{ "2B", 2544.13, -1284.47, 1032.37, "S", 0.62, 0.31 },
	{ "3A", 2547.49, -1302.83, 1032.37, "N", 0.62, 0.31 },
	{ "3B", 2547.49, -1284.47, 1032.37, "S", 0.62, 0.31 },
	{ "4A", 2550.85, -1302.83, 1032.37, "N", 0.62, 0.31 },
	{ "4B", 2550.85, -1284.47, 1032.37, "S", 0.62, 0.31 },
	{ "5A", 2554.21, -1302.83, 1032.37, "N", 0.62, 0.31 },
	{ "5B", 2554.21, -1284.47, 1032.37, "S", 0.62, 0.31 },
	{ "6A", 2557.57, -1302.83, 1032.37, "N", 0.62, 0.31 },
	{ "6B", 2557.57, -1284.47, 1032.37, "S", 0.62, 0.31 },
	{ "7A", 2540.77, -1302.83, 1035.11, "N", 0.62, 0.31 },
	{ "7B", 2540.77, -1284.47, 1035.11, "S", 0.62, 0.31 },
	{ "8A", 2544.13, -1302.83, 1035.11, "N", 0.62, 0.31 },
	{ "8B", 2544.13, -1284.47, 1035.11, "S", 0.62, 0.31 },
	{ "9A", 2547.49, -1302.83, 1035.11, "N", 0.62, 0.31 },
	{ "9B", 2547.49, -1284.47, 1035.11, "S", 0.62, 0.31 },
	{ "10A", 2550.85, -1302.83, 1035.11, "N", 0.62, 0.31 },
	{ "10B", 2550.85, -1284.47, 1035.11, "S", 0.62, 0.31 },
	{ "11A", 2554.21, -1302.83, 1035.11, "N", 0.62, 0.31 },
	{ "11B", 2554.21, -1284.47, 1035.11, "S", 0.62, 0.31 },
	{ "12A", 2557.57, -1302.83, 1035.11, "N", 0.62, 0.31 },
	{ "12B", 2557.57, -1284.47, 1035.11, "S", 0.62, 0.31 },
	{ "1S", 2567.82, -1284.06, 1032.37, "S", 0.62, 0.31 },
	{ "2S", 2571.713, -1284.06, 1032.37, "S", 0.62, 0.31 },
	{ "3S", 2575.607, -1284.06, 1032.37, "S", 0.62, 0.31 },
}

-- The name on the front wall: from its left to its right end, seen from the gate.
local NAME = { x = 1038, y = -331.74, z = 76.8, width = 13, height = 1.625 }

local FACES = { N = { 0, 1 }, E = { 1, 0 }, S = { 0, -1 }, W = { -1, 0 } }

-- In this interior only: { the picture that is shown instead, the texture of the game }
local INSIDE = { { "wall.png", "walp29s" }, { "floor.png", "mp_carter_pcarpet" } }
local GATE_SIGN = { { "sign_gate1.png", "airport1_64" }, { "sign_gate2.png", "airport2_64" } }
local GATE_MODEL = 980

local VIEW_DISTANCE = 300
local FAR_MODELS = { 4079, 4012, 8417, 8210, 8661, 987, 985, 980, 3279, 3286, 3398, 10183 }

local pictures = {} -- by the text of the sign
local nameTexture
local insideShaders = {}
local gateShaders = {}

-- SIGNS

local function drawPicture(text, width, height, isCell)
	local target = dxCreateRenderTarget(width * PIXELS_PER_METRE, height * PIXELS_PER_METRE, false)
	if not target then
		return nil
	end
	local w, h = dxGetMaterialSize(target)
	dxSetRenderTarget(target, true)
	dxDrawRectangle(0, 0, w, h, isCell and tocolor(225, 228, 232) or tocolor(24, 42, 74))
	dxDrawRectangle(0, 0, w, 3, tocolor(150, 155, 160))
	dxDrawRectangle(0, h - 3, w, 3, tocolor(150, 155, 160))
	local scale = h / dxGetFontHeight(1, "default-bold") * 0.8
	scale = math.min(scale, (w - 16) / dxGetTextWidth(text, 1, "default-bold"))
	dxDrawText(text, 0, 0, w, h, isCell and tocolor(20, 24, 30) or tocolor(255, 255, 255), scale, "default-bold", "center", "center")
	dxSetRenderTarget()
	return target
end

local function drawSign(sign, cameraX, cameraY, cameraZ, isCell)
	local text, x, y, z, face, width, height = unpack(sign)
	local faceX, faceY = FACES[face][1], FACES[face][2]
	if (cameraX - x) * faceX + (cameraY - y) * faceY <= 0 or getDistanceBetweenPoints3D(x, y, z, cameraX, cameraY, cameraZ) > SIGN_DISTANCE then
		return
	end
	if not pictures[text] then
		pictures[text] = drawPicture(text, width, height, isCell)
	end
	if pictures[text] then
		dxDrawMaterialLine3D(x, y, z + height / 2, x, y, z - height / 2, pictures[text], width, tocolor(255, 255, 255), x + faceX, y + faceY, z)
	end
end

addEventHandler("onClientPreRender", root, function()
	local interior, dimension = getElementInterior(localPlayer), getElementDimension(localPlayer)
	local x, y, z = getCameraMatrix()
	if interior == PRISON.interior and dimension == PRISON.dimension then
		for _, sign in ipairs(SIGNS) do
			drawSign(sign, x, y, z, false)
		end
		for _, sign in ipairs(CELL_SIGNS) do
			drawSign(sign, x, y, z, true)
		end
	elseif interior == 0 and dimension == 0 and y < NAME.y and getDistanceBetweenPoints3D(x, y, z, NAME.x, NAME.y, NAME.z) < NAME_DISTANCE then
		nameTexture = nameTexture or dxCreateTexture("sign_front.png")
		if nameTexture then
			dxDrawMaterialLine3D(NAME.x, NAME.y, NAME.z + NAME.height / 2, NAME.x, NAME.y, NAME.z - NAME.height / 2, nameTexture, NAME.width,
				tocolor(255, 255, 255), NAME.x, NAME.y - 1, NAME.z)
		end
	end
end)

-- Drawn pictures can be empty after the game was minimized.
addEventHandler("onClientRestore", root, function(isCleared)
	if isCleared then
		for text, picture in pairs(pictures) do
			destroyElement(picture)
			pictures[text] = nil
		end
	end
end)

-- WALLS, FLOORS AND THE MAIN GATES

local function createReplacement(file, elementTypes)
	local shader = dxCreateShader("texture.fx", 0, 0, false, elementTypes)
	local texture = shader and dxCreateTexture(file)
	if texture then
		dxSetShaderValue(shader, "tex", texture)
		return shader
	end
end

local function updateInside()
	local isInside = getElementInterior(localPlayer) == PRISON.interior and getElementDimension(localPlayer) == PRISON.dimension
	if isInside and not insideShaders[1] then
		for index, change in ipairs(INSIDE) do
			local shader = createReplacement(change[1], "world,object")
			if shader then
				engineApplyShaderToWorldTexture(shader, change[2])
				insideShaders[index] = shader
			end
		end
	elseif not isInside and next(insideShaders) then
		for index, shader in pairs(insideShaders) do
			destroyElement(shader)
			insideShaders[index] = nil
		end
	end
end
setTimer(updateInside, 1000, 0)

local function isPrisonGate(element)
	return getElementType(element) == "object" and getElementModel(element) == GATE_MODEL
		and tostring(getElementData(element, "gate:description") or ""):find("Prison: ", 1, true) == 1
end

local function changeGateSign(element)
	if isPrisonGate(element) then
		for index, change in ipairs(GATE_SIGN) do
			gateShaders[index] = gateShaders[index] or createReplacement(change[1], "object")
			if gateShaders[index] then
				engineApplyShaderToWorldTexture(gateShaders[index], change[2], element)
			end
		end
	end
end

addEventHandler("onClientElementStreamIn", root, function()
	changeGateSign(source)
end)

addEventHandler("onClientResourceStart", resourceRoot, function()
	updateInside()
	for _, model in ipairs(FAR_MODELS) do
		if (engineGetModelLODDistance(model) or VIEW_DISTANCE) < VIEW_DISTANCE then
			engineSetModelLODDistance(model, VIEW_DISTANCE)
		end
	end
	for _, object in ipairs(getElementsByType("object", root, true)) do
		changeGateSign(object)
	end
end)

addEventHandler("onClientResourceStop", resourceRoot, function()
	for _, model in ipairs(FAR_MODELS) do
		engineResetModelLODDistance(model)
	end
end)
