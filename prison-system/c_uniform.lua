--[[
	The orange clothes of the prisoners.

	They are clothes like any others (clothing:id), but their pictures come from here, because the prison needs them on every
	server. If the clothes resource has a picture for the same ID, that one is on top.
]]

local UNIFORMS = {
	[bMaleID] = { "uniform_male_dark.png", "jethro" },
	[wMaleID] = { "uniform_male.png", "jethro" },
	[bFemaleID] = { "uniform_female_dark.png", "sbfyst" },
	[wFemaleID] = { "uniform_female.png", "sbfyst" },
}
local PRIORITY = -1 -- below the clothes resource

local shaders = {} -- by the clothing ID
local worn = {} -- the clothing ID a player or ped wears

local function getShader(id)
	if not shaders[id] then
		local shader = dxCreateShader("texture.fx", PRIORITY, 0, true, "ped")
		local texture = shader and dxCreateTexture(UNIFORMS[id][1])
		if not texture then
			return nil
		end
		dxSetShaderValue(shader, "tex", texture)
		shaders[id] = shader
	end
	return shaders[id]
end

local function takeOff(ped)
	local id = worn[ped]
	if id then
		worn[ped] = nil
		engineRemoveShaderFromWorldTexture(shaders[id], UNIFORMS[id][2], ped)
	end
end

local function update(ped)
	local kind = getElementType(ped)
	if kind ~= "player" and kind ~= "ped" then
		return
	end
	local id = tonumber(getElementData(ped, "clothing:id"))
	id = isElementStreamedIn(ped) and UNIFORMS[id] and id or nil
	if worn[ped] ~= id then
		takeOff(ped)
		local shader = id and getShader(id)
		if shader then
			engineApplyShaderToWorldTexture(shader, UNIFORMS[id][2], ped)
			worn[ped] = id
		end
	end
end

addEventHandler("onClientElementStreamIn", root, function()
	update(source)
end)
addEventHandler("onClientElementStreamOut", root, function()
	takeOff(source)
end)
addEventHandler("onClientElementDestroy", root, function()
	worn[source] = nil
end)
addEventHandler("onClientPlayerQuit", root, function()
	worn[source] = nil
end)
addEventHandler("onClientElementDataChange", root, function(name)
	if name == "clothing:id" then
		update(source)
	end
end)
addEventHandler("onClientResourceStart", resourceRoot, function()
	for _, kind in ipairs({ "player", "ped" }) do
		for _, ped in ipairs(getElementsByType(kind, root, true)) do
			update(ped)
		end
	end
end)
