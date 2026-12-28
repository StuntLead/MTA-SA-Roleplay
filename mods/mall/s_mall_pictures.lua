--[[
	The logos of the boutiques and the adverts on the screens are pictures in the folder mall/pictures. They aren't part of
	the project (.gitignore), so they aren't in meta.xml either: this file reads the folder and sends the pictures to every
	client once. The clients keep them. After new pictures were put there, /mallpictures loads them without a restart.
]]

local FOLDER = "mall/pictures/"
local MAX_SIZE = 2 * 1024 * 1024
local SPEED = 400000 -- bytes per second and player
local MAX_NAMES = 60
local TYPES = { { "png", "\137PNG" }, { "jpg", "\255\216\255" } } -- the file ending and how such a file begins

local pictures = {} -- by name: { file, hash }
local sent = {} -- by player and name: the hash of what they got

local function readFile(path)
	local file = fileOpen(path, true)
	if not file then
		return
	end
	local size = fileGetSize(file)
	local data = size > 0 and size <= MAX_SIZE and fileRead(file, size) or nil
	fileClose(file)
	return data, size
end

-- Returns how many pictures there are and a list of problems.
local function loadPictures()
	local count, problems = 0, {}
	pictures = {}
	for _, name in ipairs(Mall.getPictureNames()) do
		for _, kind in ipairs(TYPES) do
			local file = name .. "." .. kind[1]
			if not pictures[name] and fileExists(FOLDER .. file) then
				local data, size = readFile(FOLDER .. file)
				if not data then
					table.insert(problems, file .. (size and size > MAX_SIZE and " is bigger than 2 MB." or " can't be read."))
				elseif data:sub(1, #kind[2]) ~= kind[2] then
					table.insert(problems, file .. " isn't a real " .. kind[1]:upper() .. " picture. Save it again as " .. kind[1]:upper() .. ".")
				else
					pictures[name] = { file = file, hash = md5(data) }
					count = count + 1
				end
			end
		end
	end
	return count, problems
end

local function getList()
	local list = {}
	for name, picture in pairs(pictures) do
		list[name] = { picture.file, picture.hash }
	end
	return list
end

addEventHandler("onResourceStart", resourceRoot, function()
	local _, problems = loadPictures()
	for _, problem in ipairs(problems) do
		outputDebugString("[Verona Mall] " .. FOLDER .. problem, 2)
	end
end)

addEvent("mall:pictures", true)
addEventHandler("mall:pictures", resourceRoot, function()
	if client then
		triggerClientEvent(client, "mall:pictureList", resourceRoot, getList())
	end
end)

-- The client says which ones it doesn't have. Everybody gets a picture only once.
addEvent("mall:getPictures", true)
addEventHandler("mall:getPictures", resourceRoot, function(names)
	if not client or type(names) ~= "table" then
		return
	end
	sent[client] = sent[client] or {}
	for index = 1, MAX_NAMES do
		local name = names[index]
		local picture = type(name) == "string" and pictures[name]
		if picture and sent[client][name] ~= picture.hash then
			sent[client][name] = picture.hash
			local data = readFile(FOLDER .. picture.file)
			if data then
				triggerLatentClientEvent(client, "mall:picture", SPEED, false, resourceRoot, name, picture.file, data)
			end
		end
	end
end)

addEventHandler("onPlayerQuit", root, function()
	sent[source] = nil
end)

addCommandHandler("mallpictures", function(player)
	if getElementData(player, "loggedin") ~= 1 or not Mall.isManager(player) then
		return
	end
	local count, problems = loadPictures()
	triggerClientEvent("mall:pictureList", resourceRoot, getList())
	outputChatBox("The mall now uses " .. count .. (count == 1 and " picture" or " pictures") .. " from the folder mods/" .. FOLDER, player, 0, 255, 0)
	for _, problem in ipairs(problems) do
		outputChatBox(problem, player, 255, 0, 0)
	end
end)
