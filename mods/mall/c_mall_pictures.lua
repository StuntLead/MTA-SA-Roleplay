--[[
	Gets the pictures of the mall from the server and keeps them in mall/cache, so they are only sent once. Mall.pictures
	says where a picture is. When a new one is here, the event "mall:picturesChanged" says so.
]]

local FOLDER = "mall/cache/"

Mall.pictures = {} -- by name: the path of the file

local list = {} -- by name: { file, hash }

local function getHash(path)
	local file = fileExists(path) and fileOpen(path, true)
	if not file then
		return
	end
	local size = fileGetSize(file)
	local data = size > 0 and fileRead(file, size)
	fileClose(file)
	return data and md5(data)
end

-- name: which picture is new, or nothing
local function tellOthers(name)
	triggerEvent("mall:picturesChanged", resourceRoot, name)
end

addEvent("mall:pictureList", true)
addEventHandler("mall:pictureList", resourceRoot, function(newList)
	list = newList
	Mall.pictures = {}
	local missing = {}
	for name, picture in pairs(list) do
		local path = FOLDER .. picture[1]
		if getHash(path) == picture[2] then
			Mall.pictures[name] = path
		else
			table.insert(missing, name)
		end
	end
	tellOthers()
	if #missing > 0 then
		triggerServerEvent("mall:getPictures", resourceRoot, missing)
	end
end)

addEvent("mall:picture", true)
addEventHandler("mall:picture", resourceRoot, function(name, fileName, data)
	if not list[name] or list[name][1] ~= fileName or md5(data) ~= list[name][2] then
		return -- there is a newer one by now
	end
	local path = FOLDER .. fileName
	if fileExists(path) then
		fileDelete(path)
	end
	local smallPath = FOLDER .. name .. "-small.png" -- c_mall_tools.lua makes these
	if fileExists(smallPath) then
		fileDelete(smallPath)
	end
	local file = fileCreate(path)
	if file then
		fileWrite(file, data)
		fileClose(file)
		Mall.pictures[name] = path
		tellOthers(name)
	end
end)

addEventHandler("onClientResourceStart", resourceRoot, function()
	triggerServerEvent("mall:pictures", resourceRoot)
end)
