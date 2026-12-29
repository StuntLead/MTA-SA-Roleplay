--[[
	The server side of the map editor: the list of maps, and opening, saving, deleting and turning them on and off.

	The maps are the same ones as in /maps, and map_load shows them to the players. While a scripter has a map open, all
	changes stay on their own screen. Only saving a map that is on, or turning it on, shows them to everyone.
]]

local ROWS_PER_QUERY = 50
local SEND_SPEED = 1000000 -- bytes per second

local COLUMNS = "(map_id, id, interior, dimension, collisions, breakable, radius, model, lodModel, posX, posY, posZ, rotX, rotY, rotZ, doublesided, scale, alpha)"
local OBJECT_ROW = "(?, ?, ?, ?, ?, ?, NULL, ?, NULL, ?, ?, ?, ?, ?, ?, ?, ?, ?)"
local REMOVAL_ROW = "(?, ?, ?, 0, NULL, NULL, ?, ?, 0, ?, ?, ?, ?, ?, ?, NULL, NULL, NULL)"

local editors = {} -- the player who has a map open, by the ID of the map
local saving = {} -- the players whose map is being saved

-- Calls back with the rows, or with false if it failed, and with the ID of an added row.
local function query(callback, text, ...)
	local function finish(result, _, idOrError)
		if not result then
			outputDebugString("[MAP EDITOR] A query failed: " .. tostring(idOrError), 1)
		end
		callback(result, result and idOrError)
	end
	local isSent = dbQuery(function(handle)
		finish(dbPoll(handle, 0))
	end, exports.mysql:getConn("mta"), text, ...)
	if not isSent then
		finish(false, 0, "not sent")
	end
end

local function answer(player, isDone, message)
	if isElement(player) then
		outputChatBox(message, player, isDone and 0 or 255, isDone and 255 or 0, 0)
	end
end

local function getNote(player, text)
	return getCurrentTimeString() .. " " .. exports.global:getPlayerFullIdentity(player, 1) .. ": " .. text .. "\n"
end

local function sendList(player)
	query(function(maps)
		if not isElement(player) then
			return
		end
		for _, map in ipairs(maps or {}) do
			map.maker = exports.cache:getUsernameFromId(map.uploader) or "-"
			map.editor = isElement(editors[map.id]) and editors[map.id] ~= player and getPlayerName(editors[map.id]):gsub("_", " ") or false
		end
		triggerLatentClientEvent(player, "mapEditor:list", SEND_SPEED, false, resourceRoot, maps)
	end, "SELECT m.id, m.name, m.enabled, m.approved, m.uploader, IFNULL(o.objects, 0) AS objects FROM maps m "
		.. "LEFT JOIN (SELECT map_id, COUNT(*) AS objects FROM maps_objects GROUP BY map_id) o ON o.map_id = m.id ORDER BY m.id DESC")
end

local function findMap(player, mapId, callback)
	query(function(maps)
		if maps and maps[1] then
			callback(maps[1])
		else
			answer(player, false, maps and "This map doesn't exist anymore." or "The database didn't answer. Try it again.")
		end
	end, "SELECT id, name, enabled FROM maps WHERE id = ?", tonumber(mapId) or 0)
end

local function isOpenElsewhere(player, mapId)
	local editor = editors[mapId]
	if isElement(editor) and editor ~= player then
		answer(player, false, getPlayerName(editor):gsub("_", " ") .. " has this map open in the map editor right now.")
		return true
	end
	return false
end

local function closeMaps(player)
	for mapId, editor in pairs(editors) do
		if editor == player then
			editors[mapId] = nil
		end
	end
end

-- Shows the saved version of a map to everyone, or takes it away.
local function showMap(mapId, isOn)
	if isOn then
		exports.map_load:reloadMap(mapId)
	else
		exports.map_load:unloadMap(mapId)
	end
end

local function getRows(mapId, entries)
	local rows = {}
	local objects, removals = 0, 0
	for _, entry in ipairs(entries) do
		if entry.kind == "object" then
			objects = objects + 1
			table.insert(rows, { OBJECT_ROW, mapId, "object (" .. objects .. ")", entry.interior, entry.dimension,
				entry.solid and 1 or 0, entry.breakable and 1 or 0, entry.model, entry.x, entry.y, entry.z,
				entry.rx, entry.ry, entry.rz, entry.doublesided and 1 or 0, entry.scale, entry.alpha })
		else
			removals = removals + 1
			local id = "removeWorldObject (" .. removals .. ")"
			table.insert(rows, { REMOVAL_ROW, mapId, id, entry.interior, entry.radius, entry.model,
				entry.x, entry.y, entry.z, entry.rx, entry.ry, entry.rz })
			if entry.lodModel > 0 then
				table.insert(rows, { REMOVAL_ROW, mapId, id .. " LOD", entry.interior, entry.lodRadius, entry.lodModel,
					entry.x, entry.y, entry.z, entry.rx, entry.ry, entry.rz })
			end
		end
	end
	return rows
end

local function addRows(rows, callback, from)
	from = from or 1
	if from > #rows then
		callback(true)
		return
	end
	local texts, values = {}, {}
	for index = from, math.min(#rows, from + ROWS_PER_QUERY - 1) do
		table.insert(texts, rows[index][1])
		for column = 2, #rows[index] do
			table.insert(values, rows[index][column])
		end
	end
	query(function(result)
		if result then
			addRows(rows, callback, from + ROWS_PER_QUERY)
		else
			callback(false)
		end
	end, "INSERT INTO maps_objects " .. COLUMNS .. " VALUES " .. table.concat(texts, ", "), unpack(values))
end

-- Replaces the contents of a map. The old rows go last, so that nothing is lost when something fails on the way.
local function replaceRows(mapId, entries, callback)
	query(function(result)
		if not result then
			callback(false)
			return
		end
		local last = tonumber(result[1] and result[1].last) or 0
		addRows(getRows(mapId, entries), function(isDone)
			if isDone then
				query(callback, "DELETE FROM maps_objects WHERE map_id = ? AND `index` <= ?", mapId, last)
			else
				query(function()
					callback(false)
				end, "DELETE FROM maps_objects WHERE map_id = ? AND `index` > ?", mapId, last)
			end
		end)
	end, "SELECT MAX(`index`) AS last FROM maps_objects WHERE map_id = ?", mapId)
end

local function finishSaving(player, mapId, isSaved, isOn, message)
	saving[player] = nil
	if isElement(player) then
		triggerClientEvent(player, "mapEditor:saved", resourceRoot, isSaved, mapId, isOn)
		if message then
			answer(player, isSaved, message)
		end
	end
end

local function saveContents(player, mapId, name, entries, isOn, wasOn)
	replaceRows(mapId, entries, function(isDone)
		if not isDone then
			finishSaving(player, mapId, false, wasOn, "The map couldn't be saved. The version from before is still there.")
			return
		end

		local text = isOn and not wasOn and "Saved and turned on" or not isOn and wasOn and "Saved and turned off" or "Saved"
		local note = isElement(player) and isOn ~= wasOn and getNote(player, text .. " in the map editor.") or ""
		query(function(result)
			if not result then
				finishSaving(player, mapId, false, wasOn, "The objects are saved, but not the name and whether the map is on. Save it again.")
				return
			end
			if isOn or wasOn then
				showMap(mapId, isOn)
			end
			if isElement(player) then
				exports.logs:dbLog(player, 4, player, "MAP EDITOR: " .. text .. " map #" .. mapId .. " (" .. name .. "), " .. #entries .. " entries")
			end
			finishSaving(player, mapId, true, isOn, text .. ": map #" .. mapId .. " (" .. name .. ")."
				.. (isOn and " Everyone can see it now." or " Only you can see it, because it's off."))
		end, "UPDATE maps SET name = ?, enabled = ?, approved = IF(?, 1, approved), note = CONCAT(note, ?) WHERE id = ?",
			name, isOn and 1 or 0, isOn and 1 or 0, note, mapId)
	end)
end

local function addEditorEvent(name, handler)
	addEvent("mapEditor:" .. name, true)
	addEventHandler("mapEditor:" .. name, resourceRoot, function(...)
		if canUseMapEditor(client) then
			handler(client, ...)
		end
	end)
end

addEditorEvent("requestList", sendList)

addEditorEvent("open", function(player, mapId)
	findMap(player, mapId, function(map)
		if not isElement(player) or isOpenElsewhere(player, map.id) then
			return
		end
		query(function(rows)
			if not isElement(player) or isOpenElsewhere(player, map.id) then
				return
			end
			if not rows then
				answer(player, false, "The database didn't answer. Try it again.")
				return
			end
			closeMaps(player)
			editors[map.id] = player
			local content = MapEditor.pack(MapEditor.readRows(rows))
			triggerLatentClientEvent(player, "mapEditor:opened", SEND_SPEED, false, resourceRoot, map.id, map.name, map.enabled == 1, content)
		end, "SELECT * FROM maps_objects WHERE map_id = ? ORDER BY `index`", map.id)
	end)
end)

-- Without a check, because the editor also closes when the player has just logged out.
addEvent("mapEditor:close", true)
addEventHandler("mapEditor:close", resourceRoot, function()
	closeMaps(client)
end)

-- Without an ID it is a new map.
addEditorEvent("save", function(player, mapId, name, content, shouldBeOn)
	if saving[player] then
		return
	end
	local entries = MapEditor.unpack(content)
	name = type(name) == "string" and name:gsub("^%s+", ""):gsub("%s+$", "") or ""
	if not entries or #entries > MapEditor.MAX_ENTRIES or name == "" or #name > MapEditor.MAX_NAME_LENGTH then
		finishSaving(player, mapId, false, false, "The map couldn't be saved, because its name or an object in it isn't valid.")
		return
	end
	mapId = tonumber(mapId)
	if mapId and isOpenElsewhere(player, mapId) then
		finishSaving(player, mapId, false, false)
		return
	end

	saving[player] = true
	local function addMap()
		query(function(result, newId)
			if not result or not newId then
				finishSaving(player, false, false, false, "The map couldn't be saved.")
				return
			end
			editors[newId] = isElement(player) and player or nil
			saveContents(player, newId, name, entries, shouldBeOn == true, false)
		end, "INSERT INTO maps SET name = ?, preview = '', purposes = ?, used_by = '', reasons = '', uploader = ?, approved = 1, enabled = 0, note = ''",
			name, "Made with the map editor", getElementData(player, "account:id"))
	end
	if not mapId then
		addMap()
		return
	end

	query(function(maps)
		if not maps then
			finishSaving(player, mapId, false, false, "The database didn't answer. Try it again.")
		elseif not maps[1] then
			editors[mapId] = nil -- somebody deleted it in the meantime, so it is saved as a new map
			addMap()
		else
			editors[mapId] = isElement(player) and player or nil
			local wasOn = maps[1].enabled == 1
			local isOn = wasOn
			if type(shouldBeOn) == "boolean" then
				isOn = shouldBeOn
			end
			saveContents(player, mapId, name, entries, isOn, wasOn)
		end
	end, "SELECT id, enabled FROM maps WHERE id = ?", mapId)
end)

local function readReadyMap(path)
	local file = fileExists(path) and fileOpen(path, true)
	if not file then
		return nil
	end
	local content = fromJSON(fileRead(file, fileGetSize(file)))
	fileClose(file)
	return MapEditor.unpack(content)
end

--Exported
-- Puts a ready-made map (a file of this resource) on for everyone. A map that has this name already gets its contents.
-- dimension: for what is in an interior, or nothing to keep the one of the file. It is the ID of the property.
function placeReadyMap(player, name, path, dimension)
	local entries = readReadyMap(path)
	if not entries then
		answer(player, false, "The file of the map " .. name .. " couldn't be read.")
		return false
	end
	if dimension then
		for _, entry in ipairs(entries) do
			if entry.kind == "object" and entry.interior ~= 0 then
				entry.dimension = dimension
			end
		end
	end

	local function place(mapId, wasOn)
		if isOpenElsewhere(player, mapId) then
			return
		end
		replaceRows(mapId, entries, function(isDone)
			if not isDone then
				answer(player, false, "The map " .. name .. " couldn't be saved.")
				return
			end
			query(function(result)
				if not result then
					answer(player, false, "The map " .. name .. " is saved, but it couldn't be turned on.")
					return
				end
				showMap(mapId, true)
				answer(player, true, "Map #" .. mapId .. " (" .. name .. ") is on, with " .. #entries .. " entries.")
				if isElement(player) then
					exports.logs:dbLog(player, 4, player, "MAP EDITOR: Placed the ready-made map #" .. mapId .. " (" .. name .. ")")
				end
			end, "UPDATE maps SET enabled = 1, approved = 1, note = CONCAT(note, ?) WHERE id = ?",
				not wasOn and isElement(player) and getNote(player, "Placed and turned on.") or "", mapId)
		end)
	end

	query(function(maps)
		if not maps then
			answer(player, false, "The database didn't answer. Try it again.")
		elseif maps[1] then
			place(maps[1].id, maps[1].enabled == 1)
		else
			query(function(result, newId)
				if result and newId then
					place(newId, false)
				else
					answer(player, false, "The map " .. name .. " couldn't be saved.")
				end
			end, "INSERT INTO maps SET name = ?, preview = '', purposes = ?, used_by = '', reasons = '', uploader = ?, approved = 1, enabled = 0, note = ''",
				name, "Made with the map editor", isElement(player) and getElementData(player, "account:id") or 0)
		end
	end, "SELECT id, enabled FROM maps WHERE name = ? ORDER BY id LIMIT 1", name)
	return true
end

addEditorEvent("turn", function(player, mapId, isOn)
	findMap(player, mapId, function(map)
		if not isElement(player) or isOpenElsewhere(player, map.id) then
			return
		end
		local text = isOn and "Turned on" or "Turned off"
		query(function(result)
			if not result then
				answer(player, false, "The database didn't answer. Try it again.")
				return
			end
			showMap(map.id, isOn)
			if isElement(player) then
				exports.logs:dbLog(player, 4, player, "MAP EDITOR: " .. text .. " map #" .. map.id .. " (" .. map.name .. ")")
				answer(player, true, text .. ": map #" .. map.id .. " (" .. map.name .. ").")
				sendList(player)
			end
		end, "UPDATE maps SET enabled = ?, approved = IF(?, 1, approved), note = CONCAT(note, ?) WHERE id = ?",
			isOn and 1 or 0, isOn and 1 or 0, getNote(player, text .. " in the map editor."), map.id)
	end)
end)

addEditorEvent("delete", function(player, mapId)
	findMap(player, mapId, function(map)
		if not isElement(player) or isOpenElsewhere(player, map.id) then
			return
		end
		query(function(result)
			if not result then
				answer(player, false, "The map couldn't be deleted.")
				return
			end
			showMap(map.id, false)
			query(function()
				if isElement(player) then
					sendList(player)
				end
			end, "DELETE FROM maps_objects WHERE map_id = ?", map.id)
			if isElement(player) then
				exports.logs:dbLog(player, 4, player, "MAP EDITOR: Deleted map #" .. map.id .. " (" .. map.name .. ")")
				answer(player, true, "Deleted: map #" .. map.id .. " (" .. map.name .. ").")
			end
		end, "DELETE FROM maps WHERE id = ?", map.id)
	end)
end)

--Exported
-- Makes a map for a property with the same objects that the maps have in another property. Used when a property is duplicated.
function copyInteriorMap(player, from, to, name)
	local FOUND = " FROM maps_objects o JOIN maps m ON m.id = o.map_id WHERE m.enabled = 1 AND m.approved = 1 AND o.dimension = ?"
	local accountId = getElementData(player, "account:id")
	query(function(rows)
		if not rows or tonumber(rows[1].amount) == 0 then
			return
		end
		query(function(result, mapId)
			if not result or not mapId then
				answer(player, false, "The own mapping of property #" .. from .. " couldn't be copied.")
				return
			end
			query(function(isCopied)
				if isCopied then
					showMap(mapId, true)
				end
				answer(player, isCopied, isCopied and "The own mapping of property #" .. from .. " is copied too. It is map #" .. mapId .. " in the map editor."
					or "The own mapping of property #" .. from .. " couldn't be copied.")
			end, "INSERT INTO maps_objects " .. COLUMNS .. " SELECT ?, o.id, o.interior, ?, o.collisions, o.breakable, o.radius, o.model, o.lodModel, "
				.. "o.posX, o.posY, o.posZ, o.rotX, o.rotY, o.rotZ, o.doublesided, o.scale, o.alpha" .. FOUND .. " ORDER BY o.`index`", mapId, to, from)
		end, "INSERT INTO maps SET name = ?, preview = '', purposes = ?, used_by = '', reasons = '', uploader = ?, approved = 1, enabled = 1, note = ''",
			("Property #%d %s"):format(to, name):sub(1, MapEditor.MAX_NAME_LENGTH), "Copy of the mapping in property #" .. from, accountId)
	end, "SELECT COUNT(*) AS amount" .. FOUND, from)
end

addEventHandler("onPlayerQuit", root, function()
	closeMaps(source)
	saving[source] = nil
end)
