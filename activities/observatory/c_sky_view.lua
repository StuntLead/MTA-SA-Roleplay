--[[
	Draws the night sky and everything in it. The telescopes, the star book and the cards of a discovery use it.
]]

SkyView = {}

local FOLDER = "observatory/pictures/"
local FIELD_COUNT = 2200 -- weak stars all over the sky
local CELL = 2 -- degrees: with a strong zoom even weaker stars appear, some in each cell
local CELL_STARS = 3
local CELL_FIELD = 14 -- degrees, from this zoom on

local pictures = {}
local shaders = {}
local field -- { x, y, z, brightness, red, green, blue }
local figures -- the constellations with vectors
local cells, cellCount = {}, 0
local axes -- east, north and up in this frame

local cos, sin, rad, floor, sqrt, max, min = math.cos, math.sin, math.rad, math.floor, math.sqrt, math.max, math.min

function SkyView.getPicture(name)
	if pictures[name] == nil then
		local path = FOLDER .. name .. ".png"
		path = fileExists(path) and path or FOLDER .. name .. ".jpg"
		pictures[name] = dxCreateTexture(path, "argb", false, "clamp") or false
	end
	return pictures[name] or nil
end

function SkyView.getShader(name)
	if shaders[name] == nil then
		shaders[name] = dxCreateShader("observatory/shaders/" .. name .. ".fx") or false
		if not shaders[name] then
			outputDebugString("[Observatory] The shader " .. name .. " doesn't work.", 1)
		end
	end
	return shaders[name] or nil
end

-- Everything goes away when nobody needs it any more
function SkyView.free()
	for _, list in ipairs({ pictures, shaders }) do
		for name, element in pairs(list) do
			if isElement(element) then
				destroyElement(element)
			end
			list[name] = nil
		end
	end
	cells, cellCount = {}, 0
end

---- Time

local lastMinute, minuteTick

-- The hour with a fraction. Between two minutes of the clock the sky goes on turning
function SkyView.getHour()
	local hour, minute = getTime()
	if minute ~= lastMinute then
		lastMinute, minuteTick = minute, getTickCount()
	end
	return hour + (minute + min((getTickCount() - minuteTick) / 60000, 1)) / 60
end

local startStamp, startTick

function SkyView.getSeconds()
	if not startStamp then
		startStamp, startTick = getRealTime().timestamp, getTickCount()
	end
	return startStamp + (getTickCount() - startTick) / 1000
end

function SkyView.getAxes()
	return axes
end

---- Stars

local function getRandom(seed)
	return function()
		seed = (seed * 16807) % 2147483647
		return seed / 2147483647
	end
end

local function getStarColor(random)
	local warm = random()
	if warm > 0.75 then
		return 255, 214, 170
	elseif warm < 0.35 then
		return 176, 204, 255
	end
	return 240, 242, 255
end

local function createStars()
	field, figures = {}, {}
	local random = getRandom(4711)
	for index = 1, FIELD_COUNT do
		local angle, z = random() * 2 * math.pi, random() * 2 - 1
		local radius = sqrt(1 - z * z)
		field[index] = { cos(angle) * radius, sin(angle) * radius, z, 2.5 + 3.4 * sqrt(random()), getStarColor(random) }
	end
	for number, figure in ipairs(Sky.CONSTELLATIONS) do
		local new = { name = figure.name, stars = {}, lines = figure.lines }
		local x, y, z = 0, 0, 0
		for index, star in ipairs(figure.stars) do
			local starX, starY, starZ = Sky.toVector(star[1], star[2])
			new.stars[index] = { starX, starY, starZ, star[3], getStarColor(random) }
			x, y, z = x + starX, y + starY, z + starZ
		end
		local length = sqrt(x * x + y * y + z * z)
		new.x, new.y, new.z = x / length, y / length, z / length
		figures[number] = new
	end
end

-- The weak stars { x, y, z, how weak, red, green, blue } and the constellations { name =, x, y, z, stars =, lines = }
function SkyView.getStars()
	if not field then
		createStars()
	end
	return field, figures
end

local function getCell(column, row)
	local key = row * 1000 + column
	if not cells[key] then
		if cellCount > 600 then
			cells, cellCount = {}, 0
		end
		local random = getRandom(key * 7919 + 13)
		random()
		local stars = {}
		local width = CELL / max(0.1, cos(rad(row * CELL)))
		for index = 1, CELL_STARS do
			local x, y, z = Sky.toVector((column + random()) * width / 15, max(-89, min(89.9, (row + random()) * CELL)))
			stars[index] = { x, y, z, 7 + 2.5 * random(), getStarColor(random) }
		end
		cells[key], cellCount = stars, cellCount + 1
	end
	return cells[key]
end

---- A view: { x, y, z = where it looks, fov = degrees for the height }, drawn into a square

local view = {} -- of the picture that is drawn now

local function setView(x, y, z, fov, left, top, size)
	local zenith = axes[3]
	-- right = front x zenith
	local rightX, rightY, rightZ = y * zenith[3] - z * zenith[2], z * zenith[1] - x * zenith[3], x * zenith[2] - y * zenith[1]
	local length = max(1e-6, sqrt(rightX * rightX + rightY * rightY + rightZ * rightZ))
	rightX, rightY, rightZ = rightX / length, rightY / length, rightZ / length
	view.x, view.y, view.z, view.rightX, view.rightY, view.rightZ = x, y, z, rightX, rightY, rightZ
	view.upX, view.upY, view.upZ = rightY * z - rightZ * y, rightZ * x - rightX * z, rightX * y - rightY * x
	view.fov, view.tangent = fov, math.tan(rad(fov / 2))
	view.half, view.middleX, view.middleY = size / 2, left + size / 2, top + size / 2
	view.nearest = cos(rad(min(88, fov * 0.72)))
	view.left, view.top, view.size = left, top, size
end

-- Where a place of the sky is on the screen, or nothing
local function toScreen(x, y, z)
	local depth = x * view.x + y * view.y + z * view.z
	if depth < view.nearest then
		return nil
	end
	local factor = view.half / (depth * view.tangent)
	return view.middleX + (x * view.rightX + y * view.rightY + z * view.rightZ) * factor, view.middleY - (x * view.upX + y * view.upY + z * view.upZ) * factor
end

SkyView.toScreen = toScreen

-- Pixels for an angle in degrees
local function toPixels(degrees)
	return degrees / view.fov * view.size
end

local function drawStar(star, limit, glow)
	local x, y, z = star[1], star[2], star[3]
	if star[4] > limit or x * view.x + y * view.y + z * view.z < view.nearest then
		return
	end
	local zenith = axes[3]
	if x * zenith[1] + y * zenith[2] + z * zenith[3] < 0.004 then
		return
	end
	local screenX, screenY = toScreen(x, y, z)
	local bright = limit - star[4]
	if bright > 3.2 then
		local size = min(46, 5 + bright * 3.4) * view.size / 1080
		local shine = 215 + 40 * sin(getTickCount() / 130 + x * 900)
		dxDrawImage(screenX - size / 2, screenY - size / 2, size, size, glow, 0, 0, 0, tocolor(star[5], star[6], star[7], shine))
	else
		local size = (bright > 1.5 and 3 or 2) * max(0.5, view.size / 1080)
		dxDrawRectangle(screenX, screenY, size, size, tocolor(star[5], star[6], star[7], 60 + bright * 60))
	end
end

---- Objects

local BALL = { right = { 0, 1, 0 }, up = { 0, 0, 1 }, front = { 1, 0, 0 } }

-- The ball of a planet, light comes from the side that belongs to phase (0 is new, 180 is full)
local function drawBall(object, x, y, size, alpha, phase)
	local shader, map = SkyView.getShader("planet"), SkyView.getPicture(object.map)
	if not shader or not map then
		return
	end
	local angle = rad(phase or object.phase or 180)
	dxSetShaderValue(shader, "map", map)
	dxSetShaderValue(shader, "right", unpack(BALL.right))
	dxSetShaderValue(shader, "up", unpack(BALL.up))
	dxSetShaderValue(shader, "front", unpack(BALL.front))
	dxSetShaderValue(shader, "sun", -cos(angle), sin(angle), 0.12)
	dxSetShaderValue(shader, "spin", object.id == "moon" and 0.35 or (getTickCount() / 90000) % 1)
	dxSetShaderValue(shader, "dark", object.id == "moon" and 0.05 or 0.03)
	dxSetShaderValue(shader, "glow", 0)
	dxSetShaderValue(shader, "softness", min(0.5, 6 / max(size, 1)))
	dxSetShaderValue(shader, "rim", 0, 0, 0, 0)
	dxDrawImage(x - size / 2, y - size / 2, size, size, shader, object.id == "jupiter" and 12 or 0, 0, 0, tocolor(255, 255, 255, alpha))
end

local function drawVisitor(x, y, size, alpha)
	local blink = floor(getTickCount() / 160)
	dxDrawCircle(x, y - size * 0.04, size * 0.17, 180, 360, tocolor(150, 230, 255, alpha * 0.8), tocolor(190, 245, 255, alpha * 0.8), 20)
	for step = 0, 6 do
		local width = size * (0.5 - step * step * 0.011)
		dxDrawRectangle(x - width, y + size * (step * 0.018 - 0.05), width * 2, max(1, size * 0.02), tocolor(150 - step * 12, 158 - step * 12, 172 - step * 12, alpha))
	end
	for lamp = -2, 2 do
		local isLit = (lamp + blink) % 3 == 0
		dxDrawCircle(x + lamp * size * 0.17, y + size * 0.01, max(1, size * 0.028), 0, 360, tocolor(255, isLit and 235 or 90, isLit and 120 or 60, alpha), tocolor(255, isLit and 235 or 90, 60, alpha), 12)
	end
end

-- size: pixels, for something with a ring or a tail the whole picture
function SkyView.drawObject(object, x, y, size, alpha, phase)
	alpha = alpha or 255
	if object.isStar then
		local glow = SkyView.getPicture("glow")
		if glow then
			local shine = 1 + 0.06 * sin(getTickCount() / 110)
			local rgb = object.id == "sirius" and { 190, 215, 255 } or { 255, 244, 214 }
			dxDrawImage(x - size * shine / 2, y - size * shine / 2, size * shine, size * shine, glow, 0, 0, 0, tocolor(rgb[1], rgb[2], rgb[3], alpha))
			dxDrawImage(x - size * 0.5, y - size * 0.015, size, size * 0.03, glow, 0, 0, 0, tocolor(rgb[1], rgb[2], rgb[3], alpha))
			dxDrawImage(x - size * 0.015, y - size * 0.5, size * 0.03, size, glow, 0, 0, 0, tocolor(rgb[1], rgb[2], rgb[3], alpha))
		end
	elseif object.isSecret then
		drawVisitor(x, y, size * 0.5, alpha)
	elseif object.hasRing then
		local ring = SkyView.getPicture("ring")
		local ball, width = size * 0.44, size
		local height = width * 0.36
		if ring then
			dxDrawImageSection(x - width / 2, y - height / 2, width, height / 2, 0, 0, 512, 256, ring, 0, 0, 0, tocolor(235, 235, 235, alpha))
			drawBall(object, x, y, ball, alpha, phase)
			dxDrawImageSection(x - width / 2, y, width, height / 2, 0, 256, 512, 256, ring, 0, 0, 0, tocolor(255, 255, 255, alpha))
		end
	elseif object.map then
		drawBall(object, x, y, size, alpha, phase or object.id == "moon" and Sky.getMoonAngle(SkyView.getSeconds()) or nil)
	else
		local picture = SkyView.getPicture(object.picture)
		if picture then
			dxDrawImage(x - size / 2, y - size / 2, size, size, picture, 0, 0, 0, tocolor(255, 255, 255, alpha))
		end
	end
end

-- The whole width of an object in the sky, in degrees
function SkyView.getSize(object)
	return object.hasRing and object.size / 0.44 or object.size or 0
end

local POINTS = {
	venus = { 255, 244, 214, 40 }, mars = { 255, 150, 100, 30 }, jupiter = { 255, 236, 205, 36 }, saturn = { 246, 222, 170, 28 }, station = { 255, 255, 255, 26 },
	uranus = { 160, 235, 240, 9 }, neptune = { 130, 165, 255, 8 }, visitor = { 140, 255, 190, 14 },
}

-- isStrong: the big telescope, which also shows what is faint
local function drawObjects(found, isStrong, seconds)
	local glow = SkyView.getPicture("glow")
	local zenith = axes[3]
	for _, object in ipairs(Sky.OBJECTS) do
		local x, y, z = Sky.getPlace(object, axes, seconds)
		if x and x * zenith[1] + y * zenith[2] + z * zenith[3] > 0.004 then
			local screenX, screenY = toScreen(x, y, z)
			if screenX then
				local size = toPixels(SkyView.getSize(object))
				local alpha = object.isFaint and not isStrong and 40 or 255
				if object.isStar then
					size = 70 * view.size / 1080 * (object.id == "sirius" and 1.7 or 0.9) * min(3, sqrt(60 / view.fov))
				elseif object.picture and object.id ~= "station" then
					alpha = alpha * max(0.45, min(1, size / (view.size * 0.12))) -- only a weak cloud without zoom
				end
				local point = POINTS[object.id]
				if point and size < point[4] * 1.3 and glow then -- so far away it's only a bright point
					local width = point[4] * view.size / 1080
					dxDrawImage(screenX - width / 2, screenY - width / 2, width, width, glow, 0, 0, 0, tocolor(point[1], point[2], point[3], alpha))
				end
				if size >= 3 then
					SkyView.drawObject(object, screenX, screenY, size, alpha)
				end
				if found[object.id] then
					SkyView.drawLabel(object.name, screenX, screenY + max(14, size * 0.5 + 8), SkyView.GOLD)
				end
			end
		end
	end
end

SkyView.GOLD, SkyView.SKYBLUE = { 255, 211, 122 }, { 130, 180, 255 }

function SkyView.drawLabel(text, x, y, rgb, alpha)
	dxDrawText(text, x + 1, y + 1, x + 1, y + 1, tocolor(0, 0, 0, alpha or 230), 1, "default-bold", "center", "top")
	dxDrawText(text, x, y, x, y, tocolor(rgb[1], rgb[2], rgb[3], alpha or 230), 1, "default-bold", "center", "top")
end

--[[
	options: found = the star book, named = stars with a name, hasLines = with constellations, isStrong = the big telescope
]]
function SkyView.draw(x, y, z, fov, left, top, size, options)
	if not field then
		createStars()
	end
	axes = { Sky.getAxes(SkyView.getHour()) }
	setView(x, y, z, fov, left, top, size)
	local shader, map, glow = SkyView.getShader("sky"), SkyView.getPicture("sky"), SkyView.getPicture("glow")
	if shader and map then
		local width = view.tangent
		dxSetShaderValue(shader, "map", map)
		dxSetShaderValue(shader, "front", x, y, z)
		dxSetShaderValue(shader, "right", view.rightX * width, view.rightY * width, view.rightZ * width)
		dxSetShaderValue(shader, "up", view.upX * width, view.upY * width, view.upZ * width)
		dxSetShaderValue(shader, "zenith", unpack(axes[3]))
		dxSetShaderValue(shader, "strength", max(0.55, min(1.25, fov / 40 + 0.4)))
		dxDrawImage(left, top, size, size, shader)
	else
		dxDrawRectangle(left, top, size, size, tocolor(6, 8, 18))
	end
	if not glow then
		return
	end
	local limit = 5.6 + min(4.4, math.log(60 / fov) / math.log(2) * 1.1)
	for index = 1, #field do
		drawStar(field[index], limit, glow)
	end
	for _, figure in ipairs(figures) do
		if options.hasLines then
			local lines = figure.lines
			for index = 1, #lines, 2 do
				local from, to = figure.stars[lines[index]], figure.stars[lines[index + 1]]
				local fromX, fromY = toScreen(from[1], from[2], from[3])
				local toX, toY = toScreen(to[1], to[2], to[3])
				if fromX and toX then
					dxDrawLine(fromX, fromY, toX, toY, tocolor(130, 180, 255, 85), 1.4)
				end
			end
			local nameX, nameY = toScreen(figure.x, figure.y, figure.z)
			if nameX and fov > 12 then
				SkyView.drawLabel(figure.name, nameX, nameY, SkyView.SKYBLUE, 150)
			end
		end
		for _, star in ipairs(figure.stars) do
			drawStar(star, limit, glow)
		end
	end
	if fov < CELL_FIELD then
		local dec = math.deg(math.asin(z))
		local ra = math.deg(math.atan2(y, x)) % 360
		local reach = fov * 0.75
		for row = floor((dec - reach) / CELL), floor((dec + reach) / CELL) do
			local width = CELL / max(0.1, cos(rad(row * CELL)))
			for column = floor((ra - reach * width / CELL) / width), floor((ra + reach * width / CELL) / width) do
				for _, star in ipairs(getCell(column % floor(360 / width + 1), row)) do
					drawStar(star, limit, glow)
				end
			end
		end
	end
	drawObjects(options.found, options.isStrong, SkyView.getSeconds())
	for _, star in ipairs(options.named or {}) do
		local starX, starY, starZ = Sky.toVector(star.ra, star.dec)
		drawStar({ starX, starY, starZ, 2.4, 255, 226, 150 }, limit, glow)
		local zenith = axes[3]
		local screenX, screenY = toScreen(starX, starY, starZ)
		if screenX and fov < 26 and starX * zenith[1] + starY * zenith[2] + starZ * zenith[3] > 0 then
			SkyView.drawLabel(star.name, screenX, screenY + 14, SkyView.GOLD)
		end
	end
end

addEventHandler("onClientRestore", root, function(didClear)
	if didClear then
		SkyView.free()
	end
end)
