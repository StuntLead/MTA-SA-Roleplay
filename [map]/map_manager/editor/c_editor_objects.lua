--[[
	The list of all objects of the game, sorted by category. It is only downloaded when somebody opens the map editor.
	Every category starts with a line like "#Nature: Trees", and every object is a line with its model and name.
]]

EditorObjects = { categories = {} }

local FILE = "editor/objects.txt"
local ANY_MODEL = { 321, 20000 } -- the models that can be placed without being in the list

local objects, names = {}, {}
local onLoaded

local function readList()
	local file = fileOpen(FILE, true)
	if not file then
		return
	end
	local text = fileRead(file, fileGetSize(file))
	fileClose(file)

	local category
	for line in text:gmatch("[^\r\n]+") do
		if line:sub(1, 1) == "#" then
			category = line:sub(2)
			table.insert(EditorObjects.categories, category)
		else
			local model, name = line:match("^(%d+) (.+)$")
			model = tonumber(model)
			if model then
				names[model] = name
				table.insert(objects, { model = model, name = name, category = category, text = (model .. " " .. name):lower(), categoryText = category:lower() })
			end
		end
	end
end

function EditorObjects.load(callback)
	if #objects > 0 then
		callback()
		return
	end
	onLoaded = callback
	downloadFile(FILE)
end

addEventHandler("onClientFileDownloadComplete", resourceRoot, function(name, isDone)
	if name ~= FILE or not onLoaded then
		return
	end
	if isDone and #objects == 0 then
		readList()
	elseif not isDone then
		outputChatBox("The list of objects couldn't be downloaded. Open the map editor again to try it once more.", 255, 0, 0)
	end
	onLoaded()
	onLoaded = nil
end)

function EditorObjects.getName(model)
	return names[model] or "object"
end

-- The objects that have all the words in their name or ID, and after them the ones that only have them in their
-- category. Returns the first of them and how many there are.
function EditorObjects.find(search, category, limit)
	local words = {}
	for word in search:lower():gmatch("%S+") do
		table.insert(words, word)
	end
	local function hasWords(text)
		for _, word in ipairs(words) do
			if not text:find(word, 1, true) then
				return false
			end
		end
		return true
	end

	local byName, byCategory, isListed = {}, {}, {}
	for _, object in ipairs(objects) do
		if (not category or object.category == category) and not isListed[object.model] then
			if hasWords(object.text) then
				isListed[object.model] = true
				table.insert(byName, object)
			elseif hasWords(object.categoryText .. " " .. object.text) then
				isListed[object.model] = true
				table.insert(byCategory, object)
			end
		end
	end
	local count = #byName + #byCategory

	local found = {}
	local model = tonumber(search)
	if model and not names[model] and model % 1 == 0 and model >= ANY_MODEL[1] and model < ANY_MODEL[2] then
		table.insert(found, { model = model, name = "Not in the list" })
		count = count + 1
	end
	for _, list in ipairs({ byName, byCategory }) do
		for _, object in ipairs(list) do
			if #found >= limit then
				return found, count
			end
			table.insert(found, object)
		end
	end
	return found, count
end
