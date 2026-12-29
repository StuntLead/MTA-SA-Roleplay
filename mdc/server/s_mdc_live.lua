-- What changes all the time: the start page, 911 calls, the map with the units, the toll gates and the cameras.

local OPEN_HOURS = 3 -- older calls are not open anymore, also when nobody closed them
local EMERGENCY_TYPES = { [2] = true, [3] = true, [4] = true } -- the types of factions that see each other on the map, as with /backup
local NEW, TAKEN, CLOSED = 0, 1, 2

-- Each one can have a gate for each direction
local GATES = {
	{ name = "Gant Bridge", tolls = { 1, 2 }, x = -2676, y = 1277 }, { name = "Garver Bridge", tolls = { 3, 4 }, x = -1140, y = 1092 },
	{ name = "Martin Bridge", tolls = { 5 }, x = -168, y = 384 }, { name = "Fallow Bridge", tolls = { 6 }, x = 492, y = 516 },
	{ name = "The Mako Span", tolls = { 7, 8 }, x = 1740, y = 564 }, { name = "Easter Tunnel", tolls = { 9 }, x = -1518, y = -818 },
	{ name = "Mount Chiliad", tolls = { 10 }, x = -2542, y = -2162 }, { name = "LS Tunnel", tolls = { 11 }, x = 82, y = -1260 },
	{ name = "West Los Santos", tolls = { 12 }, x = 72, y = -1535 },
}

local function getPolice()
	local resource = getResourceFromName("pd-system")
	return resource and getResourceState(resource) == "running" and exports["pd-system"] or nil
end

---- 911 calls

local function getCalls(access, limit)
	local calls = {}
	for _, row in ipairs(Mdc.query([[
		SELECT m.*, c.`charactername`, o.`charactername` AS `officer_name`, TIMESTAMPDIFF(MINUTE, m.`timestamp`, NOW()) AS `age`
		FROM `mdc_calls` m LEFT JOIN `characters` c ON c.`id` = (SELECT t.`character` FROM `mdc_criminals` t WHERE t.`phone` = m.`number` AND t.`phone` <> '' LIMIT 1)
		LEFT JOIN `characters` o ON o.`id` = m.`officer`
		ORDER BY m.`id` DESC LIMIT ?
	]], limit) or {}) do
		local age, status = tonumber(row.age) or 0, tonumber(row.status) or NEW
		table.insert(calls, {
			id = row.id, name = Mdc.getName(row.charactername), number = row.number, text = row.description, time = row.timestamp, age = age,
			isOpen = status ~= CLOSED and age < OPEN_HOURS * 60, officer = status ~= NEW and row.officer_name and Mdc.getOfficer(row.officer_name, access),
			x = tonumber(row.x), y = tonumber(row.y),
		})
	end
	return calls
end

Mdc.on("calls", "canSeeCalls", function(_, _, access)
	return getCalls(access, 50)
end)

local function setStatus(player, data, status)
	if not Mdc.query("UPDATE `mdc_calls` SET `status` = ?, `officer` = ? WHERE `id` = ?", status, tonumber(getElementData(player, "dbid")) or 0, tonumber(data.id) or 0) then
		return nil, "The database did not accept it."
	end
	Mdc.changed("calls")
	return true
end

Mdc.on("takeCall", "canSeeCalls", function(player, data)
	return setStatus(player, data, TAKEN)
end)

Mdc.on("closeCall", "canSeeCalls", function(player, data)
	return setStatus(player, data, CLOSED)
end)

-- The phone tells about each new call. The source is who called.
addEvent("mdc:called", false)
addEventHandler("mdc:called", root, function(id)
	local x, y
	if isElement(source) and getElementType(source) == "player" then
		x, y = Mdc.getOutside(source)
	end
	if x and tonumber(id) then
		dbExec(exports.mysql:getConn("mta"), "UPDATE `mdc_calls` SET `x` = ?, `y` = ? WHERE `id` = ?", x, y, tonumber(id))
	end
	Mdc.changed("calls")
end)

---- The start page

local function getUnits(access)
	local units, police = {}, getPolice()
	local backups = police and police:getBackupUnits() or {}
	for _, player in ipairs(getElementsByType("player")) do
		local faction = getElementData(player, "loggedin") == 1 and tonumber(exports.factions:getCurrentFactionDuty(player) or nil)
		local team = faction and exports.factions:getFactionFromID(faction)
		if faction and (faction == access.faction or team and EMERGENCY_TYPES[tonumber(getElementData(team, "type"))]) then
			local x, y = Mdc.getOutside(player)
			if x then
				local vehicle = getPedOccupiedVehicle(player)
				table.insert(units, {
					player = player, name = Mdc.getOfficer(getPlayerName(player), access), faction = faction, factionName = team and getTeamName(team), x = x, y = y,
					callsign = getElementData(player, "dispatch:callsign") or nil, vehicle = vehicle and exports.global:getVehicleName(vehicle) or nil,
					isInside = getElementDimension(player) ~= 0, hasSiren = vehicle and getElementData(vehicle, "lspd:siren") and true or false,
					hasBackup = backups[player] == true, isFlying = vehicle and getVehicleType(vehicle) == "Helicopter" or false,
				})
			end
		end
	end
	return units
end

Mdc.on("home", nil, function(_, _, access)
	local group, home = access.group, { apbs = Mdc.countAPBs(), units = #getUnits(access) }
	if group.canSeeCalls then
		home.calls, home.openCalls = {}, 0
		for index, call in ipairs(getCalls(access, 40)) do
			home.openCalls = home.openCalls + (call.isOpen and 1 or 0)
			home.calls[#home.calls + 1] = index <= 7 and call or nil
		end
	end
	if group.canSeeWarrants then
		home.warrants = Mdc.getWarrants(access, 4)
		local rows = Mdc.query("SELECT COUNT(*) AS `count` FROM `mdc_criminals` m JOIN `characters` c ON c.`id` = m.`character` WHERE m.`wanted` = 1")
		home.warrantCount = rows and rows[1] and tonumber(rows[1].count) or 0
	end
	return home
end)

---- For the command truck of the LSPD, see pd-system/truck

local LSPD = 1

local function getLSPDAccess()
	local groups = getElementData(resourceRoot, "mdc_groups")
	return { faction = LSPD, level = 1, group = groups and groups[LSPD] or {} }
end

function getOutsidePosition(element)
	return Mdc.getOutside(element)
end

-- The same units as on the map, with the element of the player
function getPoliceUnits()
	return getUnits(getLSPDAccess())
end

-- Answers with the event "mdc:openCalls", because the database needs a moment.
function sendOpenCalls()
	Mdc.start(function()
		local open = {}
		for _, call in ipairs(getCalls(getLSPDAccess(), 40)) do
			table.insert(open, call.isOpen and call or nil)
		end
		triggerEvent("mdc:openCalls", resourceRoot, open)
	end)
end

function assignCall(id, officer)
	Mdc.start(function()
		setStatus(officer, { id = id }, TAKEN)
	end)
end

function closeCall(id, officer)
	Mdc.start(function()
		setStatus(officer, { id = id }, CLOSED)
	end)
end

---- Toll gates

local function getGates()
	local gates = {}
	for index, gate in ipairs(GATES) do
		gates[index] = { id = index, name = gate.name, x = gate.x, y = gate.y, isLocked = exports.toll:isTollLocked(gate.tolls[1]) == true }
	end
	return gates
end

local function setGate(gate, isLocked)
	for _, toll in ipairs(gate.tolls) do
		if (exports.toll:isTollLocked(toll) == true) ~= isLocked then
			exports.toll:toggleToll(toll)
		end
	end
end

-- Without an ID it's for all of them.
Mdc.on("setGate", "canSeeWarrants", function(player, data)
	local isLocked, chosen = data.isLocked == true, GATES[tonumber(data.id) or 0]
	for _, gate in ipairs(chosen and { chosen } or GATES) do
		setGate(gate, isLocked)
	end
	Mdc.log(player, (isLocked and "locked " or "opened ") .. (chosen and chosen.name or "all toll gates"))
	Mdc.changed("gates")
	return getGates()
end)

---- The map

Mdc.on("map", nil, function(_, _, access)
	local group, map = access.group, { units = {} }
	if group.canSeeCalls then
		map.units, map.calls = getUnits(access), {}
		for _, call in ipairs(getCalls(access, 40)) do
			if call.isOpen and call.x and call.y then
				table.insert(map.calls, call)
			end
		end
	end
	if group.canSeeWarrants then
		map.gates = getGates()
	end
	return map
end)

---- Cameras. pd-system moves the camera, and only lets LSPD members on duty use it.

function Mdc.hasCameras(player)
	local police = getPolice()
	return police ~= nil and police:getPoliceCameras(player) ~= nil
end

function Mdc.stopCamera(player)
	local police = getPolice()
	if police then
		police:stopPoliceCamera(player)
	end
end

Mdc.on("cameras", nil, function(player)
	local police = getPolice()
	local cctvs, others = nil, nil
	if police then
		cctvs, others = police:getPoliceCameras(player)
	end
	if not cctvs then
		return nil, "Only on-duty LSPD members can use the cameras."
	end
	return { cctvs = cctvs, others = others }
end)

-- id: of a CCTV, camera: the element of another one, or neither to stop watching
Mdc.on("watch", nil, function(player, data)
	local police = getPolice()
	if not police then
		return nil, "The cameras don't work at the moment."
	elseif data.id == nil and data.camera == nil then
		police:stopPoliceCamera(player)
		return true
	end
	local problem = police:watchPoliceCamera(player, data.camera or data.id)
	return not problem, problem
end)
