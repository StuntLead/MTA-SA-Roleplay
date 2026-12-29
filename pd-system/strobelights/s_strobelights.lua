--[[
	Strobe lights: the blinking lights that a tap on the horn turns on and off.

	/managestrobelights		Scripter: edit the lights of the vehicle you are driving. Saved for every vehicle of that model.

	Each vehicle model has up to three sets of lights. Which one a vehicle uses depends on the strobe item inside it:
		factory		no strobe item. Only police, fire, medical and similar vehicles can have this one.
		emergency	Emergency Light Strobes (item 61)
		orange		Orange Light Strobes (item 140)

	The original lights are in g_sirens.lua. Sets saved in the editor are in the database and replace those.

	The game only allows 8 lights per vehicle, so the clients draw ours themselves. The game's own siren stays
	on the vehicle, but without visible lights: it still handles the horn tap and syncs whether the lights are on.
]]

local EMERGENCY_ITEM = 61
local ORANGE_ITEM = 140

local SET_KINDS = { "factory", "emergency", "orange" }
local ITEM_NAMES = { emergency = "Emergency Light Strobes", orange = "Orange Light Strobes" }

-- Vehicles with built-in lights, besides the models that have a factory set in g_sirens.lua.
local FACTORY_MODELS = {
	[523] = true, -- HPV1000
	[528] = true, -- FBI Truck
	[544] = true, -- Fire Truck with ladder
	[601] = true, -- S.W.A.T.
}

local originalSets = {} -- [model][kind] = lights, from g_sirens.lua
local sets = {} -- [model][kind] = lights, what is used now
local loaded = false

local readyPlayers = {} -- [player] = true once their client can receive the lights
local editors = {} -- [player] = { vehicle, frozen }

local function isScripter(player)
	return exports.integration:isPlayerLeadScripter(player) == true
end

local function getSet(source, model, kind)
	return source[model] and source[model][kind]
end

local function putSet(target, model, kind, lights)
	target[model] = target[model] or {}
	target[model][kind] = lights
end

local function isKindAllowed(model, kind)
	if kind == "factory" then
		return FACTORY_MODELS[model] == true
	end
	return kind == "emergency" or kind == "orange"
end

-- g_sirens.lua holds { x, y, z, r, g, b, alpha, minimum alpha } for each light.
local function readOriginalSets(kind, setsByName)
	for name, data in pairs(setsByName) do
		local model = getVehicleModelFromName(name)
		if model then
			local lights = {}
			for index = 1, data.total do
				local old = data[index]
				-- Lights that were made invisible only hid the game's own siren, which now always happens.
				local visible = old and old[7] > 0 and not (old[1] == 0 and old[2] == 0 and old[3] == 0)
				if visible then
					table.insert(lights, {
						x = old[1], y = old[2], z = old[3],
						r = old[4], g = old[5], b = old[6],
						brightness = old[7] / 255,
						size = 0.5,
						period = 500,
						delay = #lights % 2 == 0 and 0 or 0.5,
						pattern = "blink",
					})
				end
			end
			putSet(originalSets, model, kind, lights)
			putSet(sets, model, kind, lights)
			if kind == "factory" then
				FACTORY_MODELS[model] = true
			end
		end
	end
end

-- LIGHTS ON VEHICLES

local function getKindInUse(vehicle)
	local hasEmergency = exports.global:hasItem(vehicle, EMERGENCY_ITEM)
	local hasOrange = exports.global:hasItem(vehicle, ORANGE_ITEM)
	if hasEmergency and hasOrange then
		return FACTORY_MODELS[getElementModel(vehicle)] and "factory" or "emergency"
	end
	return hasEmergency and "emergency" or hasOrange and "orange" or "factory"
end

local function updateVehicle(vehicle)
	local kind = getKindInUse(vehicle)
	if getSet(sets, getElementModel(vehicle), kind) then
		-- One black light: the siren works as usual, but shows nothing.
		addVehicleSirens(vehicle, 1, 2, false, true, true, true)
		setVehicleSirens(vehicle, 1, 0, 0, 0, 0, 0, 0, 0, 0)
		exports.anticheat:changeProtectedElementDataEx(vehicle, "strobelights", kind, true)
	elseif getElementData(vehicle, "strobelights") then
		removeVehicleSirens(vehicle)
		exports.anticheat:changeProtectedElementDataEx(vehicle, "strobelights", nil, true)
	end
end

local function updateVehiclesOfModel(model)
	for _, vehicle in ipairs(getElementsByType("vehicle")) do
		local inUse = getElementData(vehicle, "strobelights") or getVehicleOccupant(vehicle)
		if inUse and (not model or getElementModel(vehicle) == model) then
			updateVehicle(vehicle)
		end
	end
end

addEventHandler("onVehicleEnter", root, function(player, seat)
	if seat == 0 and loaded then
		updateVehicle(source)
	end
end)

-- item-system tells when a strobe item is put in a vehicle or taken out. An empty vehicle waits for its driver.
addEvent("strobelights:installed", false)
addEventHandler("strobelights:installed", root, function()
	if loaded and (getVehicleOccupant(source) or getElementData(source, "strobelights")) then
		updateVehicle(source)
	end
end)

-- SENDING THE LIGHTS TO PLAYERS

local function sendAllSets(player)
	-- A list, because numbers as keys do not survive every way of sending a table.
	local list = {}
	for model, kinds in pairs(sets) do
		for kind, lights in pairs(kinds) do
			table.insert(list, { model = model, kind = kind, lights = lights })
		end
	end
	triggerClientEvent(player, "strobelights:allSets", resourceRoot, list)
end

addEvent("strobelights:ready", true)
addEventHandler("strobelights:ready", resourceRoot, function()
	if client then
		readyPlayers[client] = true
		if loaded then
			sendAllSets(client)
		end
	end
end)

-- Uses a set from now on, or none if lights is nil.
local function changeSet(model, kind, lights)
	putSet(sets, model, kind, lights)
	for player in pairs(readyPlayers) do
		triggerClientEvent(player, "strobelights:set", resourceRoot, model, kind, lights or false)
	end
	updateVehiclesOfModel(model)
end

-- EDITOR

local function endEditing(player)
	local editor = editors[player]
	if not editor then
		return
	end
	editors[player] = nil
	if isElement(editor.vehicle) then
		setElementFrozen(editor.vehicle, editor.frozen)
	end
end

local function closeEditor(player)
	if editors[player] then
		endEditing(player)
		triggerClientEvent(player, "strobelights:closeEditor", resourceRoot)
	end
end

-- The vehicle this player may change right now, or nil.
local function getEditedVehicle(player)
	local editor = player and editors[player]
	if editor and isElement(editor.vehicle) and getPedOccupiedVehicle(player) == editor.vehicle and isScripter(player) then
		return editor.vehicle
	end
end

addCommandHandler("managestrobelights", function(player)
	if getElementType(player) ~= "player" or not isScripter(player) then
		return
	end

	if not loaded then
		outputChatBox("The strobe lights are still loading, try again in a moment.", player, 255, 0, 0)
		return
	end

	local vehicle = getPedOccupiedVehicle(player)
	if not vehicle or getPedOccupiedVehicleSeat(player) ~= 0 then
		outputChatBox("You must be in the driver's seat of the vehicle you want to edit.", player, 255, 0, 0)
		return
	end

	if editors[player] then
		outputChatBox("The strobe light editor is already open.", player, 255, 0, 0)
		return
	end

	local model = getElementModel(vehicle)
	local kinds = {}
	for _, kind in ipairs(SET_KINDS) do
		if isKindAllowed(model, kind) then
			table.insert(kinds, { kind = kind, lights = getSet(sets, model, kind) or {} })
		end
	end

	local inUse = getKindInUse(vehicle)
	if not isKindAllowed(model, inUse) then
		inUse = "emergency"
	end

	editors[player] = { vehicle = vehicle, frozen = isElementFrozen(vehicle) }
	setElementFrozen(vehicle, true)
	triggerClientEvent(player, "strobelights:openEditor", resourceRoot, vehicle, kinds, inUse)
end, false, false)

addEvent("strobelights:editorClosed", true)
addEventHandler("strobelights:editorClosed", resourceRoot, function()
	if client then
		endEditing(client)
	end
end)

addEvent("strobelights:save", true)
addEventHandler("strobelights:save", resourceRoot, function(kind, lights)
	local player = client
	local vehicle = getEditedVehicle(player)
	if not vehicle then
		return
	end

	local model = getElementModel(vehicle)
	lights = StrobeLights.cleanLights(lights)
	if not isKindAllowed(model, kind) or not lights then
		outputChatBox("Those strobe lights are not valid and were not saved.", player, 255, 0, 0)
		return
	end

	local saved = dbExec(exports.mysql:getConn("mta"),
		"INSERT INTO `strobe_lights` (`model`, `kind`, `lights`, `updated_by`) VALUES (?, ?, ?, ?) ON DUPLICATE KEY UPDATE `lights` = VALUES(`lights`), `updated_by` = VALUES(`updated_by`)",
		model, kind, toJSON(lights, true), tonumber(getElementData(player, "account:id")) or 0)
	if not saved then
		outputChatBox("The strobe lights could not be saved to the database.", player, 255, 0, 0)
		return
	end

	changeSet(model, kind, lights)
	triggerClientEvent(player, "strobelights:saved", resourceRoot, kind)
	outputChatBox("Strobe lights saved for every " .. getVehicleNameFromModel(model) .. ".", player, 0, 255, 0)
	if getKindInUse(vehicle) ~= kind then
		local need = ITEM_NAMES[kind] and "They need the item " .. ITEM_NAMES[kind] .. " inside the vehicle." or "They work without a strobe item inside the vehicle."
		outputChatBox("The vehicle you are in doesn't use these lights now. " .. need, player, 255, 194, 14)
	end
	exports.logs:dbLog(player, 4, player, "STROBE LIGHTS SAVED FOR MODEL " .. model .. " (" .. kind .. ", " .. #lights .. " lights)")
end)

addEvent("strobelights:reset", true)
addEventHandler("strobelights:reset", resourceRoot, function(kind)
	local player = client
	local vehicle = getEditedVehicle(player)
	if not vehicle then
		return
	end

	local model = getElementModel(vehicle)
	if not isKindAllowed(model, kind) then
		return
	end

	if not dbExec(exports.mysql:getConn("mta"), "DELETE FROM `strobe_lights` WHERE `model` = ? AND `kind` = ?", model, kind) then
		outputChatBox("The strobe lights could not be reset in the database.", player, 255, 0, 0)
		return
	end

	local original = getSet(originalSets, model, kind)
	changeSet(model, kind, original)
	triggerClientEvent(player, "strobelights:wasReset", resourceRoot, kind, original or {})
	outputChatBox("Strobe lights reset to the original ones for every " .. getVehicleNameFromModel(model) .. ".", player, 0, 255, 0)
	exports.logs:dbLog(player, 4, player, "STROBE LIGHTS RESET FOR MODEL " .. model .. " (" .. kind .. ")")
end)

addEventHandler("onPlayerVehicleExit", root, function()
	closeEditor(source)
end)

addEventHandler("onPlayerWasted", root, function()
	closeEditor(source)
end)

addEventHandler("onPlayerQuit", root, function()
	endEditing(source)
	readyPlayers[source] = nil
end)

addEventHandler("onResourceStop", resourceRoot, function()
	for player in pairs(editors) do
		endEditing(player)
	end
end)

-- LOADING

addEventHandler("onResourceStart", resourceRoot, function()
	readOriginalSets("factory", getPreInstalledStrobes())
	readOriginalSets("emergency", getEmergencyStrobes())
	readOriginalSets("orange", getOrangeStrobes())

	local connection = exports.mysql:getConn("mta")
	dbExec(connection, [[
		CREATE TABLE IF NOT EXISTS `strobe_lights` (
			`model` INT NOT NULL,
			`kind` VARCHAR(10) NOT NULL,
			`lights` TEXT NOT NULL,
			`updated_by` INT NOT NULL DEFAULT 0,
			`updated_at` TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
			PRIMARY KEY (`model`, `kind`)
		)
	]])

	dbQuery(function(query)
		local result = dbPoll(query, 0)
		if not result then
			outputDebugString("[Strobe lights] Could not load the saved lights, using the original ones.", 1)
		end
		for _, row in ipairs(result or {}) do
			local lights = StrobeLights.cleanLights(fromJSON(row.lights))
			if lights then
				putSet(sets, tonumber(row.model), row.kind, lights)
			else
				outputDebugString("[Strobe lights] Skipped unreadable lights of model " .. tostring(row.model) .. " (" .. tostring(row.kind) .. ").", 2)
			end
		end

		loaded = true
		for player in pairs(readyPlayers) do
			sendAllSets(player)
		end
		updateVehiclesOfModel(nil)
	end, connection, "SELECT `model`, `kind`, `lights` FROM `strobe_lights`")
end)
