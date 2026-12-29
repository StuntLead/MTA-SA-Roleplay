--[[
	The star hall. The dome shows the sky as it is outside at the moment, just without clouds and without the day. Somebody
	starts the show, and then everybody in the hall sees the same.

	All of it is drawn on one picture: its middle is the top of the dome, its edge the horizon. The seats look to the east,
	and that is the lower edge, so a text in the lower half can be read well.
]]

StarShow = {}

local SIZE = 1400 -- pixels of the picture
local INTERVAL = 45 -- milliseconds between two pictures
local SOUND = "observatory/sounds/show.wav"
local VOLUME = 0.55
local QUIET_LIGHT, SHOW_LIGHT, LIGHT_SPEED = 0.8, 0.1, 0.35 -- the light in the hall, and how much it changes in a second
local SHOW_HOUR = 22.4 -- the sky of this hour has the most to see
local PI = math.pi
local sin, cos, floor, min, max, sqrt = math.sin, math.cos, math.floor, math.min, math.max, math.sqrt
local WHITE, GOLD, BLUE = { 240, 240, 248 }, { 255, 211, 122 }, { 150, 195, 255 }

local dome, target -- the shader and its picture
local lastDraw = 0
local startTick -- of the show
local light = QUIET_LIGHT
local music
local axes = {} -- three vectors in the sky: to the left (north), to the upper edge (west) and to the top of the dome

-- When something is on: 0 before and after it, 1 in between, with soft changes
local function getShare(time, from, to, soft)
	if time <= from or time >= to then
		return 0
	end
	return min(1, (time - from) / soft, (to - time) / soft)
end

---- The dome

local function setAxes(hour)
	local east, north, zenith = Sky.getAxes(hour)
	axes[1], axes[2], axes[3] = north, { -east[1], -east[2], -east[3] }, zenith
end

-- Where a place in the sky is on the picture, or nothing below the horizon
local function toPicture(x, y, z)
	local left, top, up = axes[1], axes[2], axes[3]
	local height = x * up[1] + y * up[2] + z * up[3]
	if height < 0.01 then
		return nil
	end
	local aside, back = x * left[1] + y * left[2] + z * left[3], x * top[1] + y * top[2] + z * top[3]
	local away = math.acos(min(1, height)) / PI -- 0.5 is the horizon
	local length = max(1e-5, sqrt(aside * aside + back * back))
	return (0.5 - away * aside / length) * SIZE, (0.5 - away * back / length) * SIZE
end

local function drawStars(alpha, glow)
	local field, figures = SkyView.getStars()
	local tick = getTickCount()
	for index = 1, #field do
		local star = field[index]
		local x, y = toPicture(star[1], star[2], star[3])
		if x then
			local bright = 6 - star[4]
			local size = bright > 1.8 and 4 or bright > 0.9 and 3 or 2
			dxDrawRectangle(floor(x), floor(y), size, size, tocolor(star[5], star[6], star[7], min(255, 70 + bright * 65) * alpha))
		end
	end
	for _, figure in ipairs(figures) do
		for _, star in ipairs(figure.stars) do
			local x, y = toPicture(star[1], star[2], star[3])
			if x then
				local size = 12 + (5.6 - star[4]) * 7
				dxDrawImage(x - size / 2, y - size / 2, size, size, glow, 0, 0, 0, tocolor(star[5], star[6], star[7], (210 + 40 * sin(tick / 160 + x)) * alpha))
			end
		end
	end
end

local function drawFigures(alpha, onlyNumber)
	local _, figures = SkyView.getStars()
	for number, figure in ipairs(figures) do
		local isChosen = onlyNumber == number
		local strength = alpha * (onlyNumber and not isChosen and 0.3 or 1)
		for index = 1, #figure.lines, 2 do
			local from, to = figure.stars[figure.lines[index]], figure.stars[figure.lines[index + 1]]
			local fromX, fromY = toPicture(from[1], from[2], from[3])
			local toX, toY = toPicture(to[1], to[2], to[3])
			if fromX and toX then
				dxDrawLine(fromX, fromY, toX, toY, tocolor(130, 180, 255, (isChosen and 230 or 120) * strength), isChosen and 4 or 2)
			end
		end
		local x, y = toPicture(figure.x, figure.y, figure.z)
		if x then
			SportUI.text(figure.name, x / SIZE * 1080 - 110, y / SIZE * 1080 + 8, 220, 22, isChosen and GOLD or BLUE, isChosen and 21 or 14, "center", "top", false, (isChosen and 255 or 170) * strength)
		end
	end
end

local function drawPlanets(alpha, glow)
	local sky = { Sky.getAxes(SkyView.getHour()) }
	for _, object in ipairs(Sky.OBJECTS) do
		if object.map and not object.isFaint then
			local x, y = toPicture(Sky.getPlace(object, sky, SkyView.getSeconds()))
			if x then
				local size = object.id == "moon" and 54 or object.hasRing and 58 or 26
				dxDrawImage(x - size, y - size, size * 2, size * 2, glow, 0, 0, 0, tocolor(255, 236, 205, 60 * alpha))
				SkyView.drawObject(object, x, y, size, 255 * alpha)
				SportUI.text(object.name, x / SIZE * 1080 - 80, y / SIZE * 1080 + size * 0.42, 160, 20, GOLD, 13, "center", "top", false, 200 * alpha)
			end
		end
	end
end

-- dusk: 0 to 1, the Sun is just below the horizon
local function drawBackground(strength, dusk, isMorning)
	local shader, map = SkyView.getShader("sky_dome"), SkyView.getPicture("sky")
	if not shader or not map then
		dxDrawRectangle(0, 0, SIZE, SIZE, tocolor(5, 7, 18))
		return
	end
	dxSetShaderValue(shader, "map", map)
	dxSetShaderValue(shader, "east", unpack(axes[1]))
	dxSetShaderValue(shader, "north", unpack(axes[2]))
	dxSetShaderValue(shader, "zenith", unpack(axes[3]))
	dxSetShaderValue(shader, "strength", strength)
	if isMorning then
		dxSetShaderValue(shader, "dusk", 1.1 * dusk, 0.66 * dusk, 0.36 * dusk, 0.25 + 0.75 * dusk)
	else
		dxSetShaderValue(shader, "dusk", 0.95 * dusk, 0.36 * dusk, 0.3 * dusk, 0.2 + 0.65 * dusk)
	end
	dxSetShaderValue(shader, "dusk_way", 0, isMorning and -1 or 1)
	dxDrawImage(0, 0, SIZE, SIZE, shader)
end

---- The parts of the show. Texts are in units of a picture that is 1080 high

local function drawTitle(title, text, alpha, top)
	if alpha > 0 then
		local shade = SkyView.getPicture("glow") -- in black, so that no star is behind the letters
		for _ = 1, shade and 2 or 0 do
			dxDrawImage(0.12 * SIZE, (top - 70) / 1080 * SIZE, 0.76 * SIZE, 290 / 1080 * SIZE, shade, 0, 0, 0, tocolor(4, 6, 16, 255 * alpha))
		end
		SportUI.text(title, 140, top, 800, 64, GOLD, 50, "center", "center", false, 255 * alpha)
		SportUI.text(text, 260, top + 66, 560, 110, WHITE, 23, "center", "top", true, 245 * alpha)
	end
end

local TALK = { -- { from, to, title, text }
	{ 2, 12, "Journey to the Stars", "Lean back. The Sun goes down over Los Santos, and we leave the lights of the city behind." },
	{ 14, 24, "The night sky", "Every point is a sun like ours. The light of some of them started when there were still dinosaurs." },
	{ 25, 36, "Pictures made of stars", "For thousands of years people have seen heroes and animals here. Sailors found their way home with them." },
	{ 37, 47, "Orion, the hunter", "Three stars in a row are his belt. The red one at his shoulder will explode one day. Maybe tonight." },
}

local PLANETS_FROM, PLANET_TIME = 50, 8.5
local PLANETS = {
	{ id = "moon", text = "Our first stop is only 384,000 kilometres away. Twelve people have walked here." },
	{ id = "venus", text = "Clouds of acid, and hot enough to melt lead. We don't stop here." },
	{ id = "mars", text = "Cold red deserts, and a volcano that is three times as high as Mount Everest." },
	{ id = "jupiter", text = "The giant. The red spot is a storm that is bigger than the Earth." },
	{ id = "saturn", text = "The rings are billions of pieces of ice. Some are like sand, others like a house." },
	{ id = "uranus", text = "Something hit it long ago. Since then it has been lying on its side." },
	{ id = "neptune", text = "The last planet. The wind here is faster than the sound." },
}

local CLOUDS_FROM, CLOUD_TIME = 111, 9
local CLOUDS = {
	{ id = "pleiades", title = "The Seven Sisters", text = "Young stars that were born together, 440 light-years from home." },
	{ id = "orion", title = "The Orion Nebula", text = "A cloud where new suns are born, right now." },
	{ id = "whirlpool", title = "The Whirlpool Galaxy", text = "Two galaxies that dance with each other for millions of years." },
	{ id = "andromeda", title = "Andromeda", text = "A trillion suns. In four billion years it will meet our own galaxy." },
}

local RAIN_FROM, RAIN_TO, METEORS = 148, 170, 46
local MORNING = 170

-- Stars that fly past
local function drawFlight(alpha, time, speed)
	for index = 1, 260 do
		local angle = index * 2.39996
		local depth = 1 - (time * speed * (0.6 + index % 7 * 0.1) + index * 0.6180339) % 1
		local away = (0.02 + (index * 0.7548777) % 1 * 0.12) / max(0.05, depth)
		if away < 0.52 then
			local x, y = 0.5 + cos(angle) * away, 0.6 + sin(angle) * away
			local tail = away * (1 + min(0.25, speed * 0.55))
			local shine = tocolor(210, 225, 255, min(1, (1 - depth) * 1.6) * 230 * alpha)
			dxDrawLine(x * SIZE, y * SIZE, (0.5 + cos(angle) * tail) * SIZE + 2, (0.6 + sin(angle) * tail) * SIZE + 2, shine, 1 + (1 - depth) * 3)
		end
	end
end

local function drawJourney(time)
	local number = floor((time - PLANETS_FROM) / PLANET_TIME) + 1
	local stop = PLANETS[number]
	if not stop then
		return
	end
	local object = Sky.byID[stop.id]
	local part = ((time - PLANETS_FROM) / PLANET_TIME) % 1
	-- it comes from far away, stays for a while and flies past
	local size, x = 0, 0.5
	if part < 0.22 then
		size = (part / 0.22) ^ 3
	else
		size = 1 + (part - 0.22) * 0.12
	end
	local leaving = max(0, (part - 0.86) / 0.14)
	size, x = size * (1 + leaving * leaving * 2.4), x + leaving * leaving * (number % 2 == 0 and 0.9 or -0.9)
	local pixels = size * SIZE * (object.hasRing and 0.62 or 0.33)
	if pixels > 2 then
		SkyView.drawObject(object, x * SIZE, 0.5 * SIZE, pixels, 255)
	end
	local alpha = getShare(part, 0.2, 0.88, 0.08)
	drawTitle(object.name, stop.text, alpha, 742)
end

local function drawClouds(time)
	local number = floor((time - CLOUDS_FROM) / CLOUD_TIME) + 1
	local stop = CLOUDS[number]
	if not stop then
		return
	end
	local part = ((time - CLOUDS_FROM) / CLOUD_TIME) % 1
	local alpha = getShare(part, 0, 1, 0.16)
	SkyView.drawObject(Sky.byID[stop.id], 0.5 * SIZE, 0.47 * SIZE, SIZE * (0.52 + part * 0.14), 255 * alpha)
	drawTitle(stop.title, stop.text, alpha, 792)
end

local function drawMeteors(time, glow)
	for index = 1, METEORS do
		local start = RAIN_FROM + 1 + (index * 0.6180339) % 1 * (RAIN_TO - RAIN_FROM - 3)
		local part = (time - start) / (0.7 + index % 5 * 0.14)
		if part > 0 and part < 1 then
			-- all of them come from the same place in the sky
			local angle = index * 2.39996
			local from = 0.05 + (index * 0.7548777) % 1 * 0.16
			local head, tail = from + part * 0.3, from + max(0, part - 0.35) * 0.3
			local shine = sin(part * PI)
			local x, y = 0.56 + cos(angle) * head, 0.42 + sin(angle) * head
			dxDrawLine((0.56 + cos(angle) * tail) * SIZE, (0.42 + sin(angle) * tail) * SIZE, x * SIZE, y * SIZE, tocolor(190, 220, 255, 190 * shine), index % 6 == 0 and 5 or 3)
			local size = index % 6 == 0 and 46 or 24
			dxDrawImage(x * SIZE - size / 2, y * SIZE - size / 2, size, size, glow, 0, 0, 0, tocolor(255, 250, 230, 255 * shine))
		end
	end
	drawTitle("Falling stars", "Most of them are as small as a grain of sand. Make a wish.", getShare(time, RAIN_FROM + 1, RAIN_TO - 1, 1.5), 792)
end

local function drawShow(time, glow)
	local length = Inside.SHOW_TIME
	setAxes(SHOW_HOUR + time / 60) -- the sky turns a lot faster than in reality
	local isJourney = time >= PLANETS_FROM - 2 and time < CLOUDS_FROM
	local evening, morning = max(0, 1 - time / 15), max(0, min(1, (time - MORNING) / (length - MORNING - 4)))
	local stars = min(1, max(0, (time - 6) / 8)) * (1 - morning) * (1 - getShare(time, PLANETS_FROM - 2, CLOUDS_FROM + CLOUD_TIME * #CLOUDS, 2) * 0.85)
	drawBackground(0.25 + 0.75 * stars, max(evening, morning), morning > 0)
	if stars > 0.02 then
		drawStars(stars, glow)
	end
	local lines = getShare(time, 25, PLANETS_FROM - 1, 2)
	if lines > 0 then
		local chosen
		if time > 37 then
			for number, figure in ipairs(Sky.CONSTELLATIONS) do
				chosen = figure.name:find("Orion") and number or chosen
			end
		end
		drawFigures(lines, chosen)
	end
	if isJourney then
		drawFlight(getShare(time, PLANETS_FROM - 2, CLOUDS_FROM, 1.5), time, 0.3)
		if time >= PLANETS_FROM then
			drawJourney(time)
		end
	elseif time >= CLOUDS_FROM and time < RAIN_FROM then
		drawClouds(time)
	elseif time >= RAIN_FROM and time < RAIN_TO then
		drawMeteors(time, glow)
	end
	for _, talk in ipairs(TALK) do
		drawTitle(talk[3], talk[4], getShare(time, talk[1], talk[2], 1.2), 770)
	end
	drawTitle("Good morning, Los Santos", "Thank you for flying with us. Tonight the real sky is waiting, and the telescopes on the terrace are too.", getShare(time, MORNING + 3, length, 1.5), 740)
end

local function drawQuiet(glow)
	setAxes(SkyView.getHour())
	drawBackground(1, 0.25, false)
	drawStars(1, glow)
	drawFigures(0.7)
	drawPlanets(1, glow)
	SportUI.text("The sky over Los Santos at this moment", 240, 866, 600, 34, GOLD, 24, "center", "center", false, 235)
	SportUI.text("Sit down and press SPACE, or start the show at the desk by the door.", 240, 900, 600, 28, WHITE, 17, "center", "center", false, 215)
end

-- Seconds since the beginning, or nothing
function StarShow.getTime()
	if startTick then
		local time = (getTickCount() - startTick) / 1000
		return time < Inside.SHOW_TIME and time or nil
	end
end

local function draw()
	local glow = SkyView.getPicture("glow")
	if not glow then
		return
	end
	local time = StarShow.getTime()
	dxSetRenderTarget(target, true)
	local last = SportUI.setScale(SIZE / 1080)
	if time then
		drawShow(time, glow)
	else
		drawQuiet(glow)
	end
	SportUI.setScale(last)
	dxSetRenderTarget()
end

---- Music and light

local function setMusic(isOn)
	if isOn and not isElement(music) then
		music = playSound(SOUND, true)
		if music then
			setSoundVolume(music, 0)
		end
	elseif not isOn and isElement(music) then
		destroyElement(music)
		music = nil
	end
end

function StarShow.start(shader)
	dome = shader
	target = InsidePaint.keep(dxCreateRenderTarget(SIZE, SIZE, false))
	if dome and target then
		dxSetShaderValue(dome, "picture", target)
		dxSetShaderValue(dome, "light", 1)
	end
	light, lastDraw = QUIET_LIGHT, 0
	InsidePaint.setHallLight(light)
end

function StarShow.stop()
	setMusic(false)
	dome, target, startTick = nil, nil, nil
end

addEvent("observatory:show", true)
addEventHandler("observatory:show", resourceRoot, function(time)
	startTick = time and getTickCount() - time * 1000 or nil
	lastDraw = 0
end)

local lastTick = getTickCount()

addEventHandler("onClientRender", root, function()
	local tick = getTickCount()
	local passed = min(0.2, (tick - lastTick) / 1000)
	lastTick = tick
	if not dome or not target then
		return
	end
	local time = StarShow.getTime()
	local isInHall = Inside.isInRoom(localPlayer, Inside.HALL_ROOM)
	setMusic(time ~= nil and isInHall)
	if isElement(music) then
		setSoundVolume(music, VOLUME * min(1, time / 4, (Inside.SHOW_TIME - time) / 5))
	end
	local wanted = time and time < Inside.SHOW_TIME - 8 and SHOW_LIGHT or QUIET_LIGHT
	if light ~= wanted then
		light = light < wanted and min(wanted, light + LIGHT_SPEED * passed) or max(wanted, light - LIGHT_SPEED * passed)
		InsidePaint.setHallLight(light)
	end
	-- one can look into the hall from the entrance too
	local x, y = Inside.toLocal(getElementPosition(localPlayer))
	if x > -4 and y < 24 and tick - lastDraw >= (isInHall and INTERVAL or 250) and not Telescope.isActive() then
		lastDraw = tick
		draw()
	end
end)

---- In a seat: the camera is the head, and the mouse turns it

local seated -- { x, y, z = the eyes, turn =, height = }
local EYES = 0.62
local ZOOM = 82
local MOUSE = 0.09

local function sitDown(number)
	local seat = Inside.SEATS[number]
	if not seat then
		return
	end
	local x, y, z = Inside.toWorld(seat[1] + 0.12, seat[2], Inside.SEAT_HEIGHT + EYES)
	seated = { x = x, y = y, z = z, turn = 90, height = 42 }
	setElementData(localPlayer, "exclusiveGUI", true, false)
	toggleAllControls(false, true, false)
end

local function getUp()
	if seated then
		seated = nil
		setElementData(localPlayer, "exclusiveGUI", false, false)
		toggleAllControls(true)
		setCameraTarget(localPlayer)
	end
end

function StarShow.isSeated()
	return seated ~= nil
end

addEventHandler("onClientElementDataChange", localPlayer, function(name)
	if name == "observatory:seat" then
		local number = getElementData(localPlayer, name)
		if number then
			sitDown(number)
		else
			getUp()
		end
	end
end)

addEventHandler("onClientResourceStop", resourceRoot, getUp)

addEventHandler("onClientCursorMove", root, function(_, _, x, y)
	if seated and not isCursorShowing() and not isMTAWindowActive() then
		local width, height = guiGetScreenSize()
		seated.turn = max(-20, min(200, seated.turn + (x - floor(width / 2)) * MOUSE))
		seated.height = max(-15, min(86, seated.height + (floor(height / 2) - y) * MOUSE))
	end
end)

addEventHandler("onClientPreRender", root, function()
	if seated then
		local turn, height = math.rad(seated.turn), math.rad(seated.height)
		setCameraMatrix(seated.x, seated.y, seated.z, seated.x + sin(turn) * cos(height), seated.y + cos(turn) * cos(height), seated.z + sin(height), 0, ZOOM)
	end
end)

addEventHandler("onClientKey", root, function(key, isDown)
	if not seated or not isDown or isChatBoxInputActive() or isConsoleActive() or isMTAWindowActive() or isCursorShowing() then
		return
	end
	if key == "e" or key == "backspace" then
		cancelEvent()
		triggerServerEvent("observatory:sit", resourceRoot)
	elseif key == "space" and not StarShow.getTime() then
		cancelEvent()
		triggerServerEvent("observatory:startShow", resourceRoot)
	end
end)

addEventHandler("onClientRender", root, function()
	if seated then
		local width = SportUI.start()
		local text = StarShow.getTime() and "Mouse: look around     E: stand up" or "Mouse: look around     SPACE: start the show     E: stand up"
		SportUI.text(text, width / 2 - 400, 1030, 800, 30, WHITE, 16, "center", "center", false, 150)
	end
end)
