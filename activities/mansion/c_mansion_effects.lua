--[[
	What the smart home changes in the house and the garden: light strips, pool lamps, curtains, waterfall and fountain, fire
	pits, music, the party and the siren.
]]

MansionEffects = {}

local FOLDER = "mansion/shaders/"
local BEAT = 60000 / 124 -- of the party music
local FALL, CURTAINS = { "ma_fall", 1345.4, -776.5, 93 }, { "ma_curtains", 1370, -745, 97 }
local FOUNTAIN = { { "water_fountain", 1370, -713.2, 94.5 }, { "water_fnt_tme", 1370, -713.2, 93.6 } }
local FIRE_PITS = { { 1357, -790.4, 92.35 }, { 1385, -790.4, 92.35 } }
local SPEAKERS = { { 1356, -745.5, 94.5, 55 }, { 1386, -745.5, 94.5, 45 }, { 1371, -770, 95, 80 } } -- place and how far it can be heard
local MUSIC_VOLUME, PARTY_VOLUME = 0.3, 0.75
local SIREN = { 1370, -745, 103, 260 }
local BEAMS = { -- searchlights on the roof: from, the middle of where they look, how far they swing
	{ 1342, -751, 102, 1330, -800, 160, 45 }, { 1398, -751, 102, 1415, -800, 160, 45 }, { 1342, -729, 102, 1325, -690, 160, 45 },
	{ 1398, -729, 102, 1415, -690, 160, 45 },
}
local LASERS = { { 1351.5, -745.4, 96.4, 92.2, 6 }, { 1388, -745.4, 96.4, 92.2, 6 }, { 1405.5, -770, 95.2, 91.8, 11 } } -- from, floor, how far they swing
local LASER_COUNT, LASER_DISTANCE = 7, 70
local LAMPS = { { 1351, -745, 94.5, 14 }, { 1388, -745, 94.5, 14 }, { 1370, -735, 95, 14 }, { 1360, -771, 95, 22 }, { 1385, -771, 95, 22 } }

local isBuilt = false
local shaders = {}
local isShaded = false
local fall, curtains
local waterEffects, fires, sounds, beams, lamps = {}, {}, {}, {}, {}
local track -- the music that plays
local siren

local function destroyAll(list)
	for key, element in pairs(list) do
		if isElement(element) then
			destroyElement(element)
		end
		list[key] = nil
	end
end

local function addShader(name, texture, priority)
	local shader = dxCreateShader(FOLDER .. name .. ".fx", priority, 0, false, "world,object")
	if not shader then
		outputDebugString("[Mansion] The shader " .. name .. " doesn't work.", 1)
		return
	end
	shaders[name] = shader
	if texture then
		engineApplyShaderToWorldTexture(shader, texture)
	end
end

-- 1 at night, 0 by day
function MansionEffects.getNight()
	local hour, minute = getTime()
	hour = hour + minute / 60
	if hour >= 12 then
		return math.max(0, math.min((hour - 19) / 2, 1))
	end
	return math.max(0, math.min((7 - hour) / 2, 1))
end

local function getBeatColor(offset)
	local beat = getTickCount() / BEAT
	local color = Mansion.COLORS[3 + (math.floor(beat) + (offset or 0) * 3) % (#Mansion.COLORS - 2)]
	return color, 1 - beat % 1
end

local function setColor(shader, color, brightness)
	if shader then
		dxSetShaderValue(shader, "color", color[1] / 255 * brightness, color[2] / 255 * brightness, color[3] / 255 * brightness)
	end
end

---- What is there

local function setPlaced(object, isWanted, place)
	if isWanted and not object then
		local model = MansionLand.models[place[1]]
		return model and MansionLand.place(model, place[2], place[3], place[4]) or nil
	elseif not isWanted and object then
		destroyElement(object)
		return nil
	end
	return object
end

local function updateMusic(name, volume)
	if track == name then
		return
	end
	track = name
	destroyAll(sounds)
	if name then
		for index, speaker in ipairs(SPEAKERS) do
			local sound = playSound3D("mansion/sounds/" .. name .. ".wav", speaker[1], speaker[2], speaker[3], true)
			if sound then
				setSoundMaxDistance(sound, speaker[4] * (name == "party" and 1.4 or 1))
				setSoundMinDistance(sound, speaker[4] / 6)
				setSoundVolume(sound, volume)
				sounds[index] = sound
			end
		end
	end
end

local function updateSiren(isOn)
	if isOn and not siren then
		siren = playSound3D("mansion/sounds/siren.wav", SIREN[1], SIREN[2], SIREN[3], true)
		if siren then
			setSoundMaxDistance(siren, SIREN[4])
			setSoundMinDistance(siren, 20)
			setSoundVolume(siren, 0.6)
		end
	elseif not isOn and siren then
		destroyElement(siren)
		siren = nil
	end
end

local function updateParty(isOn)
	if isOn and not beams[1] then
		for index, beam in ipairs(BEAMS) do
			beams[index] = createSearchLight(beam[1], beam[2], beam[3], beam[4], beam[5], beam[6], 0.3, 9, false)
		end
		for index, lamp in ipairs(LAMPS) do
			lamps[index] = createLight(0, lamp[1], lamp[2], lamp[3], lamp[4], 255, 255, 255)
		end
	elseif not isOn and beams[1] then
		destroyAll(beams)
		destroyAll(lamps)
	end
end

local function updateShade(isWanted)
	local shade = shaders.shade
	if not shade or isShaded == isWanted then
		return
	end
	isShaded = isWanted
	if isWanted then
		engineApplyShaderToWorldTexture(shade, "ma_*")
		for _, texture in ipairs({ "ma_led", "ma_pool", "ma_fall" }) do
			engineRemoveShaderFromWorldTexture(shade, texture)
		end
	else
		engineRemoveShaderFromWorldTexture(shade, "ma_*")
	end
end

local function update()
	if not isBuilt then
		return
	end
	local state, isNear = Mansion.getState(), Mansion.isNear()
	local isParty = isNear and state.party
	fall = setPlaced(fall, state.fountain, FALL)
	curtains = setPlaced(curtains, state.curtains, CURTAINS)
	if isNear and state.fountain and not waterEffects[1] then
		for index, effect in ipairs(FOUNTAIN) do
			waterEffects[index] = createEffect(effect[1], effect[2], effect[3], effect[4], 0, 0, 0, 150)
		end
	elseif waterEffects[1] and not (isNear and state.fountain) then
		destroyAll(waterEffects)
	end
	if isNear and state.lights and not fires[1] then
		for index, pit in ipairs(FIRE_PITS) do
			fires[index] = createEffect("fire", pit[1], pit[2], pit[3], 0, 0, 0, 120)
		end
	elseif fires[1] and not (isNear and state.lights) then
		destroyAll(fires)
	end
	updateMusic(isNear and (state.party and "party" or state.music and "lounge") or nil, state.party and PARTY_VOLUME or MUSIC_VOLUME)
	updateSiren(isNear and Mansion.getAlarm() and true or false)
	updateParty(isParty)
	updateShade(isNear and (not state.lights or state.party) and true or false)
end

function MansionEffects.start()
	-- 10: goes before the shader of the lighting resource, which wants to have every texture
	addShader("shade", nil, 10)
	addShader("led", "ma_led", 11)
	addShader("pool", "ma_pool", 11)
	addShader("fall", "ma_fall", 11)
	isBuilt = true
	update()
end

Mansion.onChange(update)

---- What moves

local function moveParty(now)
	for index, beam in ipairs(beams) do
		if isElement(beam) then
			local place = BEAMS[index]
			local angle = now / 1400 + index * 1.7
			setSearchLightEndPosition(beam, place[4] + math.cos(angle) * place[7], place[5] + math.sin(angle * 0.8) * place[7], place[6])
		end
	end
	for index, lamp in ipairs(lamps) do
		if isElement(lamp) then
			local place = LAMPS[index]
			local color, pulse = getBeatColor(index)
			local angle = now / 700 + index * 2
			setElementPosition(lamp, place[1] + math.cos(angle) * 4, place[2] + math.sin(angle) * 2.5, place[3])
			setLightColor(lamp, color[1] * (0.4 + pulse * 0.6), color[2] * (0.4 + pulse * 0.6), color[3] * (0.4 + pulse * 0.6))
		end
	end
	local cameraX, cameraY, cameraZ = getCameraMatrix()
	for number, laser in ipairs(LASERS) do
		local x, y, z, floor, reach = unpack(laser)
		if getDistanceBetweenPoints3D(cameraX, cameraY, cameraZ, x, y, z) < LASER_DISTANCE then
			for index = 1, LASER_COUNT do
				local color = getBeatColor(index + number)
				local angle = now / 900 * (index % 2 == 0 and 1 or -1) + index * math.pi * 2 / LASER_COUNT
				local swing = reach * (0.35 + 0.65 * math.abs(math.sin(now / 1300 + index)))
				dxDrawLine3D(x, y, z, x + math.cos(angle) * swing, y + math.sin(angle) * swing * 0.9, floor, tocolor(color[1], color[2], color[3], 120), 2.5)
			end
		end
	end
end

addEventHandler("onClientPreRender", root, function()
	if not isBuilt or not Mansion.isNear() then
		return
	end
	local state, now, night = Mansion.getState(), getTickCount(), MansionEffects.getNight()
	if Mansion.getAlarm() then
		setColor(shaders.led, { 255, 20, 20 }, now % 1000 < 500 and 1 or 0.15)
	elseif state.party then
		local color, pulse = getBeatColor()
		setColor(shaders.led, color, 0.45 + pulse * 0.55)
	else
		setColor(shaders.led, Mansion.COLORS[state.color], state.lights and 1 or 0.05)
	end
	if shaders.pool then
		local color = state.party and getBeatColor(1) or Mansion.COLORS[state.pool]
		setColor(shaders.pool, color, state.lights and 1 or 0.35)
		dxSetShaderValue(shaders.pool, "amount", state.lights and 0.15 + night * 0.7 or night * 0.7)
	end
	setColor(shaders.fall, { 255, 255, 255 }, state.lights and 1 or 1 - night * 0.55)
	if isShaded then
		if state.party then
			local color, pulse = getBeatColor(2)
			local amount = night * 0.45 * (0.5 + pulse * 0.5)
			local rest = (1 - amount) * 255
			setColor(shaders.shade, { color[1] * amount + rest, color[2] * amount + rest, color[3] * amount + rest }, 1 - night * 0.3)
		else
			setColor(shaders.shade, { 215, 225, 255 }, 1 - night * 0.68)
		end
	end
	if state.party then
		moveParty(now)
	end
end)
