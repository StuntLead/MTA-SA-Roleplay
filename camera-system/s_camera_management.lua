--[[
	Speedcams

	/addspeedcam [speed]	Admin or Scripter: place a new speedcam with the 3D editor.
	/showspeedcams			Admin or Scripter: edit speedcams, go to them, turn them on or off, or delete them.
	/delspeedcam			Admin or Scripter: delete the speedcam whose area they are in.
	/nearbyspeedcams		Trial Admin: the IDs of the speedcams nearby.

	The LSPD can watch the CCTV of a speedcam with /checkcctv, which is in pd-system. Speedcams from before the 3D editor
	have a round area and no pole, until someone edits them.
]]

local DEFAULT_LIMIT = 80
local NEARBY_DISTANCE = 30
local EDIT_DISTANCE = 100 -- further away, the ground isn't loaded for the player

local migrations = {
	[[ALTER TABLE `speedcams`
		ADD `name` VARCHAR(50) NOT NULL DEFAULT '',
		ADD `shape` VARCHAR(10) NOT NULL DEFAULT 'circle',
		ADD `length` DOUBLE NULL, ADD `width` DOUBLE NULL, ADD `rotation` DOUBLE NOT NULL DEFAULT 0,
		ADD `floor` DOUBLE NULL, ADD `ceiling` DOUBLE NULL,
		ADD `pole_x` DOUBLE NULL, ADD `pole_y` DOUBLE NULL, ADD `pole_z` DOUBLE NULL,
		ADD `pole_rotation` DOUBLE NULL, ADD `pole_height` DOUBLE NULL;]],
}

-- [id] = { id, name, limit, enabled, interior, dimension, area, pole, colshape, objects, caught }
speedcams = {}
local openWindows = {} -- [player] = true, while they have the list open

local function getConnection()
	return exports.mysql:getConn("mta")
end

local function canManage(player)
	return exports.integration:isPlayerAdmin(player) == true or exports.integration:isPlayerLeadScripter(player) == true
end

local function getZone(camera)
	if camera.interior == 0 and camera.dimension == 0 then
		return getZoneName(camera.area.x, camera.area.y, camera.area.z)
	end
	return "Interior " .. camera.interior .. ", dimension " .. camera.dimension
end

local function log(player, text)
	exports.logs:dbLog(player, 4, player, text)
end

-- THE LSPD

-- The CCTVs of all speedcams, for /checkcctv.
function getSpeedcamCctvs()
	local list = {}
	for _, camera in pairs(speedcams) do
		if camera.pole then
			local x, y, z, heading, pitch = Speedcam.getLens(camera.pole, camera.area)
			table.insert(list, {
				number = camera.id,
				name = camera.name ~= "" and camera.name or "Speedcam " .. camera.limit .. " km/h",
				area = getZone(camera), online = camera.enabled,
				x = x, y = y, z = z, rotation = heading, pitch = pitch,
				interior = camera.interior, dimension = camera.dimension,
			})
		end
	end
	table.sort(list, function(a, b) return a.number < b.number end)
	return list
end

local function sendToLSPD(list)
	local resource = getResourceFromName("pd-system")
	if resource and getResourceState(resource) == "running" then
		exports["pd-system"]:setSpeedcamCctvs(list)
	end
end

-- THE LIST OF THE STAFF

local function getList()
	local list = {}
	for _, camera in pairs(speedcams) do
		table.insert(list, {
			id = camera.id, name = camera.name, zone = getZone(camera), limit = camera.limit,
			enabled = camera.enabled, hasPole = camera.pole ~= nil,
		})
	end
	table.sort(list, function(a, b) return a.id < b.id end)
	return list
end

local function openWindow(player)
	openWindows[player] = true
	triggerClientEvent(player, "speedcam:openWindow", resourceRoot, getList())
end

local function closeWindow(player)
	if openWindows[player] then
		openWindows[player] = nil
		triggerClientEvent(player, "speedcam:closeWindow", resourceRoot)
	end
end

-- After any change
local function refresh()
	local list = getList()
	for player in pairs(openWindows) do
		if canManage(player) then
			triggerClientEvent(player, "speedcam:refresh", resourceRoot, list)
		else
			closeWindow(player)
		end
	end
	sendToLSPD(getSpeedcamCctvs())
end

-- THE SPEEDCAMS IN THE WORLD

local function despawn(camera)
	if isElement(camera.colshape) then
		destroyElement(camera.colshape)
	end
	for _, object in pairs(camera.objects or {}) do
		if isElement(object) then
			destroyElement(object)
		end
	end
	camera.colshape, camera.objects = nil, nil
end

local function createColshape(area)
	if area.shape == "circle" then
		return createColTube(area.x, area.y, area.floor, area.length / 2, area.ceiling - area.floor)
	end
	local points = {}
	for _, corner in ipairs(Speedcam.getCorners(area)) do
		table.insert(points, corner[1])
		table.insert(points, corner[2])
	end
	local colshape = createColPolygon(area.x, area.y, unpack(points))
	if colshape then
		setColPolygonHeight(colshape, area.floor, area.ceiling)
	end
	return colshape
end

local function spawn(camera)
	despawn(camera)
	camera.caught = {} -- [vehicle] = true, once it has been caught until it leaves the area
	camera.colshape = createColshape(camera.area)
	camera.objects = {}
	if camera.pole then
		local x, y, z, scale = Speedcam.getPolePlace(camera.pole)
		camera.objects.pole = createObject(Speedcam.POLE_MODEL, x, y, z, 0, 0, camera.pole.rz)
		if camera.objects.pole then
			setObjectScale(camera.objects.pole, 1, 1, scale)
		end
		x, y, z = Speedcam.getCctvPlace(camera.pole)
		camera.objects.cctv = createObject(Speedcam.CCTV_MODEL, x, y, z, 0, 0, camera.pole.rz)
	end

	for _, element in pairs({ camera.colshape, camera.objects.pole, camera.objects.cctv }) do
		if element then
			setElementInterior(element, camera.interior)
			setElementDimension(element, camera.dimension)
		end
	end
	for _, object in pairs(camera.objects) do
		if object then
			setElementFrozen(object, true)
		end
	end
end

local function loadRow(row)
	local x, y, z, length = tonumber(row.x), tonumber(row.y), tonumber(row.z), tonumber(row.length)
	local camera = {
		id = tonumber(row.id), name = tostring(row.name or ""), limit = tonumber(row.maxspeed), enabled = tonumber(row.enabled) == 1,
		interior = tonumber(row.interior), dimension = tonumber(row.dimension),
	}
	if length then
		camera.area = {
			shape = row.shape, x = x, y = y, z = z, length = length, width = tonumber(row.width), rz = tonumber(row.rotation),
			floor = tonumber(row.floor), ceiling = tonumber(row.ceiling),
		}
	else
		-- From before the 3D editor. The position was that of the admin who made it.
		local diameter = 2 * tonumber(row.radius)
		camera.area = { shape = "circle", x = x, y = y, z = z - 1, length = diameter, width = diameter, rz = 0, floor = z - 4, ceiling = z + 11 }
	end
	if tonumber(row.pole_x) then
		camera.pole = { x = tonumber(row.pole_x), y = tonumber(row.pole_y), z = tonumber(row.pole_z), rz = tonumber(row.pole_rotation), height = tonumber(row.pole_height) }
	end
	speedcams[camera.id] = camera
	spawn(camera)
end

-- For /togglespeedcam too. Returns if it worked.
function setSpeedcamEnabled(camera, enabled)
	if not dbExec(getConnection(), "UPDATE `speedcams` SET `enabled` = ? WHERE `id` = ?", enabled and 1 or 0, camera.id) then
		return false
	end
	camera.enabled = enabled
	camera.caught = {}
	refresh()
	return true
end

local function deleteSpeedcam(player, camera)
	if not dbExec(getConnection(), "DELETE FROM `speedcams` WHERE `id` = ?", camera.id) then
		outputChatBox("The speedcam could not be deleted from the database.", player, 255, 0, 0)
		return
	end
	despawn(camera)
	speedcams[camera.id] = nil
	outputChatBox("Speedcam #" .. camera.id .. " deleted.", player, 0, 255, 0)
	log(player, "SPEEDCAM DELETED #" .. camera.id .. " AT " .. getZone(camera))
	refresh()
end

-- The speedcams whose area a player is in.
function getSpeedcamsAt(player)
	local list = {}
	for _, camera in pairs(speedcams) do
		if camera.interior == getElementInterior(player) and camera.dimension == getElementDimension(player)
			and isElement(camera.colshape) and isElementWithinColShape(player, camera.colshape) then
			table.insert(list, camera)
		end
	end
	return list
end

-- Not from the middle of the area, but from the closest of the area's middle and the pole.
local function getDistance(player, camera)
	if camera.interior ~= getElementInterior(player) or camera.dimension ~= getElementDimension(player) then
		return math.huge
	end
	local x, y = getElementPosition(player)
	local distance = getDistanceBetweenPoints2D(x, y, camera.area.x, camera.area.y)
	if camera.pole then
		distance = math.min(distance, getDistanceBetweenPoints2D(x, y, camera.pole.x, camera.pole.y))
	end
	return distance
end

-- COMMANDS

local function openEditorForNew(player, limit)
	closeWindow(player)
	triggerClientEvent(player, "speedcam:openEditor", resourceRoot, { name = "", limit = limit })
end

addCommandHandler("addspeedcam", function(player, commandName, limit)
	if getElementType(player) ~= "player" or not canManage(player) then
		return
	end
	if limit then
		limit = tonumber(limit)
		if not limit or not (limit >= Speedcam.MIN_LIMIT and limit <= Speedcam.MAX_LIMIT) then
			outputChatBox("SYNTAX: /" .. commandName .. " [speed limit in km/h, " .. Speedcam.MIN_LIMIT .. " to " .. Speedcam.MAX_LIMIT .. "]", player, 255, 194, 14)
			return
		end
	end
	openEditorForNew(player, limit and math.floor(limit) or DEFAULT_LIMIT)
end, false, false)

addCommandHandler("showspeedcams", function(player)
	if getElementType(player) == "player" and canManage(player) then
		openWindow(player)
	end
end, false, false)

addCommandHandler("delspeedcam", function(player)
	if getElementType(player) ~= "player" or not canManage(player) then
		return
	end
	local camera = getSpeedcamsAt(player)[1]
	if camera then
		deleteSpeedcam(player, camera)
	else
		outputChatBox("You are not in the area of a speedcam. You can also delete one with /showspeedcams.", player, 255, 0, 0)
	end
end, false, false)

addCommandHandler("nearbyspeedcams", function(player)
	if getElementType(player) ~= "player" or not (exports.integration:isPlayerTrialAdmin(player) or canManage(player)) then
		return
	end
	outputChatBox("Nearby speedcams:", player, 255, 126, 0)
	local found = false
	for _, entry in ipairs(getList()) do
		local camera = speedcams[entry.id]
		if getDistance(player, camera) <= NEARBY_DISTANCE then
			found = true
			outputChatBox(("   ID %d - %s%d km/h - %s"):format(camera.id, camera.name ~= "" and camera.name .. " - " or "", camera.limit, camera.enabled and "On" or "Off"), player, 255, 126, 0)
		end
	end
	if not found then
		outputChatBox("   None.", player, 255, 126, 0)
	end
end, false, false)

-- THE BUTTONS OF THE LIST

-- Only for staff, and with a speedcam that still exists.
local function addListEvent(name, handler)
	addEvent(name, true)
	addEventHandler(name, resourceRoot, function(id, ...)
		local camera = speedcams[tonumber(id)]
		if client and camera and canManage(client) then
			handler(client, camera, ...)
		end
	end)
end

addListEvent("speedcam:edit", function(player, camera)
	if getDistance(player, camera) > EDIT_DISTANCE then
		outputChatBox("That speedcam is too far away. Click \"Go to\" first.", player, 255, 0, 0)
		return
	end
	closeWindow(player)
	triggerClientEvent(player, "speedcam:openEditor", resourceRoot,
		{ id = camera.id, name = camera.name, limit = camera.limit, pole = camera.pole, area = camera.area }, camera.objects)
end)

addListEvent("speedcam:goTo", function(player, camera)
	if getPedOccupiedVehicle(player) then
		outputChatBox("Leave the vehicle first.", player, 255, 0, 0)
		return
	elseif isPedDead(player) then
		return
	end
	setElementInterior(player, camera.interior)
	setElementDimension(player, camera.dimension)
	if camera.pole then
		-- Next to the pole, on the side that the CCTV looks at.
		local heading = math.rad(select(4, Speedcam.getLens(camera.pole)))
		setElementPosition(player, camera.pole.x - math.sin(heading) * 1.5, camera.pole.y + math.cos(heading) * 1.5, camera.pole.z + 1.1)
	else
		setElementPosition(player, camera.area.x, camera.area.y, camera.area.z + 1.1)
	end
end)

addListEvent("speedcam:setEnabled", function(player, camera, enabled)
	enabled = enabled == true
	if camera.enabled == enabled then
		return
	elseif setSpeedcamEnabled(camera, enabled) then
		log(player, "SPEEDCAM #" .. camera.id .. " TURNED " .. (enabled and "ON" or "OFF"))
	else
		outputChatBox("The speedcam could not be updated in the database.", player, 255, 0, 0)
	end
end)

addListEvent("speedcam:delete", deleteSpeedcam)

addEvent("speedcam:new", true)
addEventHandler("speedcam:new", resourceRoot, function()
	if client and canManage(client) then
		openEditorForNew(client, DEFAULT_LIMIT)
	end
end)

addEvent("speedcam:windowClosed", true)
addEventHandler("speedcam:windowClosed", resourceRoot, function()
	if client then
		openWindows[client] = nil
	end
end)

-- SAVING

local function finishSaving(player, problem)
	if isElement(player) then
		if problem then
			outputChatBox("The speedcam was not saved: " .. problem .. ".", player, 255, 0, 0)
		end
		triggerClientEvent(player, "speedcam:saveResult", resourceRoot, not problem)
	end
end

local COLUMNS = { "name", "maxspeed", "x", "y", "z", "radius", "shape", "length", "width", "rotation", "floor", "ceiling",
	"pole_x", "pole_y", "pole_z", "pole_rotation", "pole_height" }

local function getValues(data)
	local pole, area = data.pole, data.area
	return data.name, data.limit, area.x, area.y, area.z, math.ceil(math.max(area.length, area.width) / 2), area.shape, area.length, area.width, area.rz, area.floor, area.ceiling,
		pole.x, pole.y, pole.z, pole.rz, pole.height
end

local function addSpeedcam(player, data)
	local camera = {
		name = data.name, limit = data.limit, enabled = true, pole = data.pole, area = data.area,
		interior = getElementInterior(player), dimension = getElementDimension(player),
	}
	return dbQuery(function(query)
		local result, _, id = dbPoll(query, 0)
		if not result or not tonumber(id) then
			finishSaving(player, "the database did not accept it")
			return
		end
		camera.id = tonumber(id)
		speedcams[camera.id] = camera
		spawn(camera)
		refresh()
		finishSaving(player)
		if isElement(player) then
			outputChatBox("Speedcam #" .. camera.id .. " added. It is on, and catches everyone above " .. camera.limit .. " km/h.", player, 0, 255, 0)
			log(player, "SPEEDCAM ADDED #" .. camera.id .. " AT " .. getZone(camera))
		end
	end, getConnection(),
		"INSERT INTO `speedcams` SET `enabled` = 1, `interior` = ?, `dimension` = ?, `" .. table.concat(COLUMNS, "` = ?, `") .. "` = ?",
		camera.interior, camera.dimension, getValues(data))
end

local function changeSpeedcam(player, camera, data)
	local values = { getValues(data) }
	table.insert(values, camera.id)
	return dbQuery(function(query)
		if not dbPoll(query, 0) then
			finishSaving(player, "the database did not accept it")
			return
		elseif speedcams[camera.id] ~= camera then
			finishSaving(player, "it has been deleted")
			return
		end
		camera.name, camera.limit, camera.pole, camera.area = data.name, data.limit, data.pole, data.area
		spawn(camera)
		refresh()
		finishSaving(player)
		if isElement(player) then
			outputChatBox("Speedcam #" .. camera.id .. " saved.", player, 0, 255, 0)
			log(player, "SPEEDCAM CHANGED #" .. camera.id .. " AT " .. getZone(camera))
		end
	end, getConnection(), "UPDATE `speedcams` SET `" .. table.concat(COLUMNS, "` = ?, `") .. "` = ? WHERE `id` = ?", unpack(values))
end

addEvent("speedcam:save", true)
addEventHandler("speedcam:save", resourceRoot, function(sent)
	local player = client
	if not player or not canManage(player) then
		return
	end

	local data, problem = Speedcam.clean(sent)
	local camera = data and data.id and speedcams[data.id]
	if data then
		local x, y, z = getElementPosition(player)
		if data.id and not camera then
			problem = "it has been deleted"
		elseif camera and (camera.interior ~= getElementInterior(player) or camera.dimension ~= getElementDimension(player)) then
			problem = "it is in another interior or dimension"
		elseif getDistanceBetweenPoints3D(x, y, z, data.area.x, data.area.y, data.area.z) > Speedcam.MAX_DISTANCE then
			problem = "you are too far away from it"
		end
	end
	if problem then
		finishSaving(player, problem)
		return
	end

	local isSent
	if camera then
		isSent = changeSpeedcam(player, camera, data)
	else
		isSent = addSpeedcam(player, data)
	end
	if not isSent then
		finishSaving(player, "the database did not accept it")
	end
end)

-- STARTING AND STOPPING

addEventHandler("onPlayerQuit", root, function()
	openWindows[source] = nil
end)

addEventHandler("onResourceStart", resourceRoot, function(resource)
	exports.mysql:createMigrations(getResourceName(resource), migrations)
	dbQuery(function(query)
		local result = dbPoll(query, 0)
		if not result then
			outputDebugString("[Speedcams] Could not load the speedcams from the database.", 1)
			return
		end
		for _, row in ipairs(result) do
			loadRow(row)
		end
		refresh()
	end, getConnection(), "SELECT * FROM `speedcams`")
end)

addEventHandler("onResourceStop", resourceRoot, function()
	sendToLSPD({})
end)
