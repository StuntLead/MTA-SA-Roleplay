--[[
* ***********************************************************************************************************************
* Copyright (c) 2015 OwlGaming Community - All Rights Reserved
* All rights reserved. This program and the accompanying materials are private property belongs to OwlGaming Community
* Unauthorized copying of this file, via any medium is strictly prohibited
* Proprietary and confidential
* ***********************************************************************************************************************
]]

-- The commands of the server are in the "list" folder. On top of that, staff can add commands in the F1 window, those are in the database.

local SEND_SPEED = 200000 -- bytes per second, the list of a Lead Admin is around 100 kB
local MIN_REQUEST_INTERVAL = 500 -- ms

local staffCommands = {} -- the rows of the database, sorted by command
local staffCommandsVersion = 0
local lastRequest = {}

local function loadStaffCommands()
	dbQuery(function(query)
		staffCommands = dbPoll(query, 0) or {}
		staffCommandsVersion = staffCommandsVersion + 1
	end, exports.mysql:getConn("mta"), "SELECT * FROM `commands` ORDER BY `command`")
end
addEventHandler("onResourceStart", resourceRoot, loadStaffCommands)

-- The ranks in the "Create a new command" window
local function getStaffCommandAccess(permission)
	permission = tonumber(permission) or -1
	if permission == 0 then
		return nil
	elseif permission >= 1 and permission <= 10 then
		return ({ "trial", "admin", "senior", "lead", "head" })[permission] or "level:" .. permission
	elseif permission >= 11 and permission <= 20 then
		return "supporter trial"
	elseif permission >= 21 and permission <= 30 then
		return "vct admin"
	elseif permission >= 31 and permission <= 40 then
		return "mapper trial"
	elseif permission >= 41 and permission <= 50 then
		return "scripter"
	end
	return "" -- nobody
end

-- The list in the files is made from the commands themselves, so it wins from what staff once wrote about the same command.
local function isInList(command)
	command = " " .. tostring(command or ""):lower()
	local found = false
	for name in command:gmatch("%s/([^%s/,]+)") do
		found = true
		if Commands.names[name] then
			return true
		end
	end
	return not found and Commands.names[command:match("[^%s/,]+") or ""] == true
end

local function isRunning(resourceName, answers)
	if answers[resourceName] == nil then
		local theResource = getResourceFromName(resourceName)
		answers[resourceName] = theResource and getResourceState(theResource) == "running" or false
	end
	return answers[resourceName]
end

-- Only what this player can use. Also returns a version, it stays the same as long as the list does.
local function getCommandsFor(player)
	local canUse, running = Commands.getChecker(player), {}
	local commands, version = {}, { staffCommandsVersion }

	for index, command in ipairs(Commands.list) do
		if isRunning(command.resource, running) and canUse(command.access) then
			commands[#commands + 1] = command
			version[#version + 1] = index
		end
	end

	local rows = {}
	for _, command in ipairs(commands) do
		rows[#rows + 1] = {
			category = command.category,
			command = #command.names > 0 and "/" .. table.concat(command.names, ", /") or "",
			usage = command.usage,
			also = command.also,
			text = command.text,
			key = command.key,
			who = Commands.describeAccess(command.access),
		}
	end

	for _, row in ipairs(staffCommands) do
		local access = getStaffCommandAccess(row.permission)
		if canUse(access) and not isInList(row.command) then
			local category = tonumber(row.category)
			rows[#rows + 1] = {
				id = tonumber(row.id),
				permission = tonumber(row.permission),
				category = Commands.CATEGORIES[category] and category or Commands.getCategoryID("Misc"),
				command = row.command or "",
				usage = "",
				text = row.explanation or "",
				key = row.hotkey ~= "" and row.hotkey or nil,
				who = Commands.describeAccess(access),
			}
			version[#version + 1] = "s" .. row.id
		end
	end

	return rows, md5(table.concat(version, ","))
end

local function sendCommands(player, knownVersion)
	if getElementData(player, "loggedin") ~= 1 then
		return
	end
	local rows, version = getCommandsFor(player)
	if version == knownVersion then
		triggerClientEvent(player, "help:commands", resourceRoot, version)
	else
		triggerLatentClientEvent(player, "help:commands", SEND_SPEED, false, resourceRoot, version, rows)
	end
end

addEvent("help:requestCommands", true)
addEventHandler("help:requestCommands", resourceRoot, function(knownVersion)
	local now = getTickCount()
	if lastRequest[client] and now - lastRequest[client] < MIN_REQUEST_INTERVAL then
		return
	end
	lastRequest[client] = now
	sendCommands(client, knownVersion)
end)

addEventHandler("onPlayerQuit", root, function()
	lastRequest[source] = nil
end)

local function updateStaffCommand(id, command)
	for index, row in ipairs(staffCommands) do
		if tonumber(row.id) == tonumber(id) then
			if command then
				command.id = row.id
				staffCommands[index] = command
			else
				table.remove(staffCommands, index)
			end
			break
		end
	end
	staffCommandsVersion = staffCommandsVersion + 1
end

-- Others get the change the next time they open the window.
function saveCommand(cmd)
	if not exports.integration:isPlayerTrialAdmin(client) then
		return
	end

	local command = { category = cmd[2], permission = cmd[3], command = cmd[4], hotkey = cmd[5], explanation = cmd[6] }
	if cmd[1] then
		dbExec(exports.mysql:getConn("mta"), "UPDATE commands SET category=?, permission=?, command=?, hotkey=?, explanation=? WHERE id=? ", cmd[2], cmd[3], cmd[4], cmd[5], cmd[6], cmd[1])
		updateStaffCommand(cmd[1], command)
		sendCommands(client)
	else
		local qh = dbQuery(exports.mysql:getConn("mta"), "INSERT INTO commands SET category=?, permission=?, command=?, hotkey=?, explanation=? ", cmd[2], cmd[3], cmd[4], cmd[5], cmd[6])
		local res, nums, id = dbPoll(qh, 10000)
		if res and nums > 0 then
			command.id = id
			table.insert(staffCommands, command)
			staffCommandsVersion = staffCommandsVersion + 1
			sendCommands(client)
		end
	end

	if isInList(cmd[4]) then
		outputChatBox("This command is already in the list of the server, so the F1 window keeps showing that one.", client, 255, 194, 14)
	end
end
addEvent("saveCommand", true)
addEventHandler("saveCommand", root, saveCommand)

function deleteCommand(id)
	if not exports.integration:isPlayerTrialAdmin(client) then
		return
	end

	dbExec(exports.mysql:getConn("mta"), "DELETE FROM commands WHERE id=? ", id)
	updateStaffCommand(id)
	sendCommands(client)
end
addEvent("deleteCommand", true)
addEventHandler("deleteCommand", root, deleteCommand)
