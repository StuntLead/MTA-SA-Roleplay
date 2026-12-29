--[[
	Quiet music in the Verona Mall. It plays the same everywhere in it and gets quieter outside. Each boutique has its own
	music, which one hears in the room. /mallmusic turns all of it off and on.
]]

local FOLDER = "mall/files/"
local VOLUME = 0.22
local FADE_DISTANCE = 35 -- metres outside the mall until it can't be heard
local STEP = 0.02 -- how much the volume changes in one go
local MALL = "music.wav"
local BOUTIQUES = {
	[1] = "music-prada.wav", [2] = "music-kate-spade.wav", [7] = "music-premium-cars.wav", [10] = "music-ysl.wav",
	[11] = "music-louis-vuitton.wav", [12] = "music-gucci.wav", [13] = "music-chanel.wav", [14] = "music-hermes.wav",
}

local isOn = true
local tracks = {} -- by file: { sound, volume }, only what can be heard now

-- Returns which music should be heard here, and how loud
local function getWanted()
	if not isOn or getElementDimension(localPlayer) ~= 0 or getElementInterior(localPlayer) ~= 0 or getElementData(localPlayer, "loggedin") ~= 1 then
		return MALL, 0
	end
	local x, y, z = getElementPosition(localPlayer)
	local store = Mall.getStoreAt(x, y, z)
	if BOUTIQUES[store] then
		return BOUTIQUES[store], VOLUME
	end
	return MALL, VOLUME * math.max(0, 1 - Mall.getDistance(x, y, z) / FADE_DISTANCE)
end

setTimer(function()
	local file, wanted = getWanted()
	if wanted > 0 and not tracks[file] then
		local sound = playSound(FOLDER .. file, true)
		if sound then
			setSoundVolume(sound, 0)
			tracks[file] = { sound = sound, volume = 0 }
		end
	end
	for name, track in pairs(tracks) do
		local target = name == file and wanted or 0
		track.volume = track.volume < target and math.min(target, track.volume + STEP) or math.max(target, track.volume - STEP)
		setSoundVolume(track.sound, track.volume)
		if track.volume == 0 and target == 0 then
			stopSound(track.sound)
			tracks[name] = nil
		end
	end
end, 200, 0)

addCommandHandler("mallmusic", function()
	isOn = not isOn
	outputChatBox("The music in the Verona Mall is " .. (isOn and "on" or "off") .. ".", 255, 194, 14)
end)
