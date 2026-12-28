--[[
	Ready-made maps: files that come with the server, for places that would take long to furnish by hand.

	They are in the list of /mapeditor. Opening one starts a new map with everything in it, and like any new map it only
	exists on this player's screen until it's saved.
]]

EditorReady = { maps = {
	{ id = "LSPD", name = "LSPD interior (modern)", objects = 295, file = "editor/maps/lspd_interior.json" },
	{ id = "LSPD-OUT", name = "LSPD Station exterior", objects = 82, file = "editor/maps/lspd_exterior.json" },
	{ id = "HALL", name = "City Hall exterior", objects = 393, file = "editor/maps/city_hall.json" },
	{ id = "PRISON", name = "Federal Prison exterior", objects = 202, file = "editor/maps/prison_exterior.json" },
	{ id = "CELLS", name = "Federal Prison interior", objects = 805, file = "editor/maps/prison_interior.json" },
	{ id = "ASGH", name = "All Saints Hospital interior", objects = 148, file = "editor/maps/hospital_interior.json" },
	{ id = "ASGH-OUT", name = "All Saints Hospital exterior", objects = 36, file = "editor/maps/hospital_exterior.json" },
	{ id = "LSFD", name = "LSFD Fire Station", objects = 143, file = "editor/maps/fire_station.json" },
} }

local callbacks = {} -- by file, while it is being downloaded

-- Calls back with the entries of the map, or with nil if they couldn't be loaded.
function EditorReady.load(map, callback)
	callbacks[map.file] = callback
	downloadFile(map.file)
end

local function readEntries(name)
	local file = fileOpen(name, true)
	if not file then
		return nil
	end
	local content = fromJSON(fileRead(file, fileGetSize(file)))
	fileClose(file)
	return MapEditor.unpack(content)
end

addEventHandler("onClientFileDownloadComplete", resourceRoot, function(name, isDone)
	local callback = callbacks[name]
	if callback then
		callbacks[name] = nil
		callback(isDone and readEntries(name) or nil)
	end
end)
