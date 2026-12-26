--[[
	The map that is open in the editor: its entries, the objects that show them, and the steps to undo.

	All of it exists on this player's screen only. Every change goes through EditorMap.change, as a list of
	{ key, new entry }, where false instead of an entry takes it away. The entries themselves never change.
]]

EditorMap = {}

local LOWEST_ALPHA = 40 -- an object that is meant to be invisible can still be found in the editor
local DEFAULT_BOX = { -0.5, -0.5, -0.5, 0.5, 0.5, 0.5 } -- while the size of a model is not known
local MAX_STEPS = 200
local BACKUP_FILE = "@map_editor_backup.json" -- the @ keeps it private to this server

local entries, elements, keys = {}, {}, {} -- the entries and objects by key, and the keys by object
local count, lastKey = 0, 0
local steps, position, savedPosition = {}, 0, 0
local boxes = {} -- by model

function EditorMap.place(element, entry)
	setElementPosition(element, entry.x, entry.y, entry.z)
	setElementRotation(element, entry.rx, entry.ry, entry.rz)
	setObjectScale(element, entry.scale or 1)
	setElementAlpha(element, math.max(LOWEST_ALPHA, entry.alpha or 255))
	setElementDoubleSided(element, entry.doublesided == true)
end

-- An object for the editor only. It can always be touched, so that it can be clicked. Nil if the model doesn't exist.
function EditorMap.createElement(entry)
	local element = createObject(entry.model, entry.x, entry.y, entry.z)
	if not element then
		return nil
	end
	setElementInterior(element, Editor.interior)
	setElementDimension(element, Editor.dimension)
	setObjectBreakable(element, false)
	setElementFrozen(element, true)
	EditorMap.place(element, entry)
	return element
end

-- The size of a model. It is only known for sure once the game has loaded it.
function EditorMap.getBox(element, model)
	if not boxes[model] then
		local minX, minY, minZ, maxX, maxY, maxZ = getElementBoundingBox(element)
		if not minX or maxX <= minX then
			return DEFAULT_BOX, false
		end
		boxes[model] = { minX, minY, minZ, maxX, maxY, maxZ }
	end
	return boxes[model], true
end

local function getRemovals(entry)
	local removals = { { entry.model, entry.radius, entry.x, entry.y, entry.z, entry.interior } }
	if entry.lodModel > 0 then
		table.insert(removals, { entry.lodModel, entry.lodRadius, entry.x, entry.y, entry.z, entry.interior })
	end
	return removals
end

local function set(key, entry)
	local before = entries[key]
	if before and before.kind == "removal" then
		exports.map_load:setEditedRemovals(key, false)
	end
	if elements[key] and not (entry and entry.kind == "object" and entry.model == before.model) then
		keys[elements[key]] = nil
		destroyElement(elements[key])
		elements[key] = nil
	end

	count = count + (entry and 1 or 0) - (before and 1 or 0)
	entries[key] = entry or nil
	if not entry then
		return
	end
	if entry.kind == "removal" then
		exports.map_load:setEditedRemovals(key, getRemovals(entry))
	elseif elements[key] then
		EditorMap.place(elements[key], entry)
	else
		elements[key] = EditorMap.createElement(entry)
		if elements[key] then
			keys[elements[key]] = key
		end
	end
end

function EditorMap.clear()
	for key in pairs(EditorMap.getAll()) do
		set(key, false)
	end
	steps, position, savedPosition = {}, 0, 0
end

-- Shows a whole map. That is not a step to undo.
function EditorMap.load(list)
	EditorMap.clear()
	for _, entry in ipairs(list) do
		set(EditorMap.getNewKey(), entry)
	end
end

function EditorMap.getNewKey()
	lastKey = lastKey + 1
	return lastKey
end

-- A copy of the list, so that it can be changed while going through it.
function EditorMap.getAll()
	local all = {}
	for key, entry in pairs(entries) do
		all[key] = entry
	end
	return all
end

function EditorMap.get(key)
	return entries[key]
end

function EditorMap.getElement(key)
	return elements[key]
end

function EditorMap.getKey(element)
	return keys[element]
end

function EditorMap.getCount()
	return count
end

function EditorMap.getContent()
	local list = {}
	for _, entry in pairs(entries) do
		table.insert(list, entry)
	end
	return MapEditor.pack(list)
end

-- STEPS

function EditorMap.change(changes)
	if #changes == 0 then
		return
	end
	local step = {}
	for index, change in ipairs(changes) do
		step[index] = { key = change[1], before = entries[change[1]] or false, after = change[2] }
	end
	for index = #steps, position + 1, -1 do
		steps[index] = nil
	end
	if savedPosition and savedPosition > position then
		savedPosition = nil -- undoing can't lead back to the saved map anymore
	end
	table.insert(steps, step)
	position = position + 1
	if #steps > MAX_STEPS then
		table.remove(steps, 1)
		position = position - 1
		savedPosition = savedPosition and savedPosition > 0 and savedPosition - 1 or nil
	end
	for _, change in ipairs(step) do
		set(change.key, change.after)
	end
end

local function getChangedKeys(step)
	local changed = {}
	for _, change in ipairs(step) do
		if entries[change.key] then
			table.insert(changed, change.key)
		end
	end
	return changed
end

-- Both return the entries that are different now, or nil if there was nothing to do.
function EditorMap.undo()
	local step = steps[position]
	if not step then
		return nil
	end
	position = position - 1
	for index = #step, 1, -1 do
		set(step[index].key, step[index].before)
	end
	return getChangedKeys(step)
end

function EditorMap.redo()
	local step = steps[position + 1]
	if not step then
		return nil
	end
	position = position + 1
	for _, change in ipairs(step) do
		set(change.key, change.after)
	end
	return getChangedKeys(step)
end

function EditorMap.canUndo()
	return steps[position] ~= nil
end

function EditorMap.canRedo()
	return steps[position + 1] ~= nil
end

-- Which state of the map this is, to compare it later.
function EditorMap.getState()
	return steps[position] or steps
end

function EditorMap.hasChanged()
	return position ~= savedPosition
end

-- Saving takes a moment, in which more can change. So this takes the state that was sent.
function EditorMap.markSaved(state)
	savedPosition = nil
	if state == steps then
		savedPosition = 0
	end
	for index, step in ipairs(steps) do
		if step == state then
			savedPosition = index
		end
	end
end

function EditorMap.markChanged()
	savedPosition = nil
end

-- THE BACKUP: unsaved changes survive a crash, a lost connection or a restart of the server.

function EditorMap.writeBackup()
	local file = fileCreate(BACKUP_FILE)
	if file then
		fileWrite(file, toJSON({
			mapId = Editor.mapId or false, name = Editor.name, time = getRealTime().timestamp, content = EditorMap.getContent(),
		}, true))
		fileClose(file)
	end
end

function EditorMap.readBackup()
	local file = fileExists(BACKUP_FILE) and fileOpen(BACKUP_FILE, true)
	if not file then
		return nil
	end
	local backup = fromJSON(fileRead(file, fileGetSize(file)))
	fileClose(file)
	if type(backup) ~= "table" or type(backup.name) ~= "string" or not MapEditor.unpack(backup.content) then
		return nil
	end
	return backup
end

function EditorMap.deleteBackup()
	if fileExists(BACKUP_FILE) then
		fileDelete(BACKUP_FILE)
	end
end
