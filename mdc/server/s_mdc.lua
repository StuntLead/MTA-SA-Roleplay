--[[
	The police computer (MDC): who can use it, and the questions of the clients.

	A client asks with "mdc:ask" and gets one "mdc:answer". Each kind of question is added with Mdc.on, with the rights of the
	faction (the columns of the table mdc_groups) that it needs. Questions run as a coroutine, so Mdc.query can wait for the
	database without stopping the server.
]]

Mdc = {}

local ADMIN = 2 -- the level of an account that can manage the other accounts

local requests = {} -- [name] = { needs, run }
local failed = {} -- [coroutine] = what to do when it has an error
local viewers = {} -- [player] = true while the computer is open

---- Questions

local function proceed(thread, ...)
	local isOk, message = coroutine.resume(thread, ...)
	if not isOk then
		outputDebugString("[MDC] " .. tostring(message), 1)
	end
	if coroutine.status(thread) == "dead" then
		local onError = failed[thread]
		failed[thread] = nil
		if not isOk and onError then
			onError()
		end
	end
end

-- Runs something that uses Mdc.query.
function Mdc.start(run, onError)
	local thread = coroutine.create(run)
	failed[thread] = onError
	proceed(thread)
end

-- Returns the rows, or for an INSERT an empty table and the new ID. Nothing when the database has an error.
function Mdc.query(text, ...)
	local thread = coroutine.running()
	local query = dbQuery(function(query)
		local rows, _, id = dbPoll(query, 0)
		proceed(thread, rows or nil, id)
	end, exports.mysql:getConn("mta"), text, ...)
	if query then
		return coroutine.yield()
	end
end

--[[
	needs: the right that the faction must have, a list of which one is enough, "admin", or nothing for everybody with an
	account. run(player, data, access) returns the answer, or nil and what went wrong.
]]
function Mdc.on(name, needs, run)
	requests[name] = { needs = needs, run = run }
end

-- The account that a player uses now: { faction, level, group }. The faction is the one they are on duty for.
function Mdc.getAccess(player)
	if getElementData(player, "loggedin") ~= 1 then
		return
	end
	local faction = tonumber(exports.factions:getCurrentFactionDuty(player) or nil)
	local levels, groups = getElementData(player, "mdc_account"), getElementData(resourceRoot, "mdc_groups")
	local level, group = faction and levels and tonumber(levels[faction]), faction and groups and groups[faction]
	if level and group then
		return { faction = faction, level = level, group = group }
	end
end

function Mdc.may(access, needs)
	if type(needs) == "table" then
		for _, need in ipairs(needs) do
			if Mdc.may(access, need) then
				return true
			end
		end
		return false
	elseif needs == "admin" then
		return access.level == ADMIN
	end
	return needs == nil or access.group[needs] == true
end

addEvent("mdc:ask", true)
addEventHandler("mdc:ask", resourceRoot, function(number, name, data)
	local player, request = client, requests[name]
	if not player or not request or type(number) ~= "number" then
		return
	end
	local function answer(result, problem)
		if isElement(player) then
			triggerClientEvent(player, "mdc:answer", resourceRoot, number, result or false, problem or false)
		end
	end
	local access = Mdc.getAccess(player)
	if not access then
		return answer(nil, "You are not on duty anymore.")
	elseif not Mdc.may(access, request.needs) then
		return answer(nil, "Your account is not allowed to do this.")
	end
	Mdc.start(function()
		answer(request.run(player, type(data) == "table" and data or {}, access))
	end, function()
		answer(nil, "The computer has an error. Tell it to a scripter.")
	end)
end)

---- Opening

local function setAccounts(player, rows)
	local levels = {}
	for _, row in ipairs(rows) do
		levels[tonumber(row.organization) or row.organization] = tonumber(row.level)
	end
	exports.anticheat:setEld(player, "mdc_account", levels, "one")
	return levels
end

-- After an account was changed. Call it only from something that Mdc.start runs.
function Mdc.reloadAccounts(character)
	local rows = Mdc.query("SELECT `organization`, `level` FROM `mdc_users` WHERE `charid` = ?", character)
	local player = exports.global:getPlayerFromCharacterID(character)
	if rows and player then
		setAccounts(player, rows)
	end
end

-- person: the ID of a character whose file is shown at once. Otherwise it's the start page.
function Mdc.open(player, person)
	Mdc.start(function()
		local rows = Mdc.query("SELECT `organization`, `level` FROM `mdc_users` WHERE `charid` = ?", tonumber(getElementData(player, "dbid")) or 0)
		if not isElement(player) then
			return
		elseif not rows or #rows == 0 then
			return outputChatBox("You do not have an account with sufficient access to use the MDC.", player, 255, 155, 155)
		end
		setAccounts(player, rows)
		local access = Mdc.getAccess(player)
		if not access then
			return outputChatBox("You must be on duty for a faction in which you have an account of the MDC.", player, 255, 155, 155)
		end
		viewers[player] = true
		triggerClientEvent(player, "mdc:open", resourceRoot, {
			faction = access.faction, level = access.level, group = access.group, person = person,
			name = Mdc.getName(getPlayerName(player)), hasCameras = Mdc.hasCameras(player), isAdmin = access.level == ADMIN,
		})
	end)
end

addEvent("mdc:start", true)
addEventHandler("mdc:start", resourceRoot, function()
	if client and getElementData(client, "loggedin") == 1 then
		Mdc.open(client)
	end
end)

addEvent("mdc:closed", true)
addEventHandler("mdc:closed", resourceRoot, function()
	if client then
		viewers[client] = nil
		Mdc.stopCamera(client)
	end
end)

addEventHandler("onPlayerQuit", root, function()
	viewers[source] = nil
end)

addEventHandler("onResourceStop", resourceRoot, function()
	for player in pairs(viewers) do
		Mdc.stopCamera(player)
	end
end)

-- Tells the open computers to load something again: "calls", "wanted", "gates" or "photo" with the ID of the character
function Mdc.changed(topic, id)
	for player in pairs(viewers) do
		triggerClientEvent(player, "mdc:changed", resourceRoot, topic, id)
	end
end

---- Small tools

function Mdc.getName(name)
	return name and (tostring(name):gsub("_", " ")) or nil
end

-- The name of an officer. Some factions only use the first letter of the first name.
function Mdc.getOfficer(name, access)
	name = Mdc.getName(name)
	if name and tonumber(access.group.settingUsernameFormat) == 2 then
		return (name:gsub("^(%S)%S* ", "%1. "))
	end
	return name or "Unknown"
end

-- What a client typed: without spaces around it, and not longer than allowed
function Mdc.clean(text, length)
	text = tostring(text or ""):gsub("^%s+", ""):gsub("%s+$", "")
	return utf8.sub(text, 1, length)
end

function Mdc.getTime()
	return getRealTime().timestamp
end

function Mdc.log(player, text)
	exports.logs:dbLog(player, 4, player, "MDC: " .. text)
end

-- The dimension of the room in a vehicle is its ID plus this, see the vehicle-interiors resource.
local VEHICLE_ROOMS = 20000

-- Where somebody is, seen from outside: the entrance of the building they are in. Nothing if there is none.
function Mdc.getOutside(element)
	local x, y = getElementPosition(element)
	local dimension = getElementDimension(element)
	for _ = 1, 5 do -- buildings can be in other buildings
		if dimension == 0 then
			return x, y
		end
		local vehicle = dimension > VEHICLE_ROOMS and exports.pool:getElement("vehicle", dimension - VEHICLE_ROOMS)
		if isElement(vehicle) then -- in the back of a vehicle, or in the command truck of the LSPD
			x, y = getElementPosition(vehicle)
			return x, y
		end
		local _, entrance = exports.interior_system:findProperty(nil, dimension)
		if type(entrance) ~= "table" then
			return
		end
		x, y = tonumber(entrance.x or entrance[1]), tonumber(entrance.y or entrance[2])
		dimension = tonumber(entrance.dim or entrance.dimension or entrance[5]) or 0
	end
end

---- For the other resources

--[[
	Loads the accounts of a character into the element data "mdc_account": { [faction] = level }. Returns them, or nothing if
	there are none. With isSilent it doesn't open the computer.
]]
function login(character, isSilent)
	character = tonumber(character) or source and tonumber(getElementData(source, "dbid"))
	local player = character and exports.global:getPlayerFromCharacterID(character) or source
	if not character or not isElement(player) then
		return
	elseif not isSilent then
		return Mdc.open(player)
	end
	local query = dbQuery(exports.mysql:getConn("mta"), "SELECT `organization`, `level` FROM `mdc_users` WHERE `charid` = ?", character)
	local rows = dbPoll(query, 10000)
	if not rows then
		dbFree(query)
	elseif #rows > 0 then
		return setAccounts(player, rows)
	end
end
