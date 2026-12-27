-- The illegal NPCs: how well they know every character, the police, and the commands for staff.

local characters = {} -- [character id][dealer] = { deals, badLuck, lastDeal, nextOrder }. Somebody who has never met the NPC has no entry.
local isLoaded = false -- before that nobody can deal, they would lose the trust that they already have

local function getConnection()
	return exports.mysql:getConn("mta")
end

local function getCharacter(player)
	return tonumber(getElementData(player, "dbid")) or 0
end

function Dealers.getRecord(player, key)
	local records = characters[getCharacter(player)]
	return records and records[key]
end

function Dealers.save(player, key)
	local record = Dealers.getRecord(player, key)
	dbExec(getConnection(), [[
		INSERT INTO `illegal_npc_trust` (`character_id`, `npc`, `deals`, `bad_luck`, `last_deal`, `next_order`) VALUES (?, ?, ?, ?, ?, ?)
		ON DUPLICATE KEY UPDATE `deals` = VALUES(`deals`), `bad_luck` = VALUES(`bad_luck`), `last_deal` = VALUES(`last_deal`), `next_order` = VALUES(`next_order`)
	]], getCharacter(player), key, record.deals, record.badLuck, record.lastDeal, record.nextOrder)
end

-- The first talk with an NPC.
function Dealers.meet(player, key)
	local id = getCharacter(player)
	characters[id] = characters[id] or {}
	if not characters[id][key] then
		characters[id][key] = { deals = 0, badLuck = 0, lastDeal = 0, nextOrder = 0 }
		Dealers.save(player, key)
	end
	return characters[id][key]
end

function Dealers.getTime()
	return getRealTime().timestamp
end

function Dealers.isPolice(player)
	local faction = exports.factions:getCurrentFactionDuty(player)
	return faction and exports.factions:getFactionType(faction) == 2 or false
end

function Dealers.canDeal(player)
	return getElementData(player, "loggedin") == 1 and not isPedDead(player) and not isPedInVehicle(player)
		and not getElementData(player, "injuriedanimation") and (tonumber(getElementData(player, "restrain")) or 0) == 0
end

function Dealers.isReady()
	return isLoaded
end

-- What an NPC says to the people around it.
function Dealers.say(ped, text)
	local name = getElementData(ped, "rpp.npc.name") or getElementData(ped, "name") or "NPC"
	exports.global:sendLocalText(ped, "[English] " .. name .. " says: " .. text, 255, 255, 255, 8)
end

local function hasTurnedOnRadio(player)
	for _, item in ipairs(exports["item-system"]:getItems(player) or {}) do
		if item[1] == 6 and (tonumber(item[2]) or 0) > 0 then
			return true
		end
	end
	return false
end

-- Sometimes somebody has seen the deal and calls the police. They only hear the part of the city.
function Dealers.maybeTip(chance, what, area)
	if math.random(100) > chance then
		return false
	end
	setTimer(function()
		for _, faction in ipairs(Dealers.TIP_FACTIONS) do
			for _, player in ipairs(exports.factions:getPlayersInFaction(faction) or {}) do
				if hasTurnedOnRadio(player) then
					outputChatBox("[RADIO] This is dispatch, we've got an anonymous tip about " .. what .. ", over.", player, 0, 183, 239)
					outputChatBox("[RADIO] Location: somewhere in " .. area .. ". The caller didn't see who it was, over.", player, 0, 183, 239)
					triggerClientEvent(player, "phones:radioDispatchBeep", player)
				end
			end
		end
	end, math.random(unpack(Dealers.TIP_DELAY)) * 1000, 1)
	return true
end

addEventHandler("onResourceStart", resourceRoot, function()
	dbExec(getConnection(), [[
		CREATE TABLE IF NOT EXISTS `illegal_npc_trust` (
			`character_id` INT NOT NULL,
			`npc` VARCHAR(16) NOT NULL,
			`deals` INT NOT NULL DEFAULT 0,
			`bad_luck` INT NOT NULL DEFAULT 0,
			`last_deal` INT NOT NULL DEFAULT 0,
			`next_order` INT NOT NULL DEFAULT 0,
			PRIMARY KEY (`character_id`, `npc`)
		)
	]])
	dbQuery(function(query)
		local rows = dbPoll(query, 0)
		if not rows then
			outputDebugString("[Illegal NPCs] Could not load the trust, so nobody can deal with them.", 1)
			return
		end
		isLoaded = true
		for _, row in ipairs(rows) do
			local id = tonumber(row.character_id)
			characters[id] = characters[id] or {}
			characters[id][row.npc] = {
				deals = tonumber(row.deals), badLuck = tonumber(row.bad_luck), lastDeal = tonumber(row.last_deal), nextOrder = tonumber(row.next_order),
			}
		end
	end, getConnection(), "SELECT * FROM `illegal_npc_trust`")
end)

---- Commands

addCommandHandler("settrust", function(thePlayer, commandName, target, key, deals)
	if not exports.integration:isPlayerLeadScripter(thePlayer) then
		return
	end
	key, deals = key and key:lower(), tonumber(deals)
	if not Dealers.LIST[key] or not deals or deals < 0 or deals > 1000 or deals ~= math.floor(deals) then
		outputChatBox("SYNTAX: /" .. commandName .. " [Player Partial Nick / ID] [stevie / hunter / rook] [Deals]", thePlayer, 255, 194, 14)
		outputChatBox("This also ends the waiting time for the next package of Stevie.", thePlayer, 255, 194, 14)
		return
	end
	if not isLoaded then
		outputChatBox("The trust of the characters isn't loaded yet.", thePlayer, 255, 0, 0)
		return
	end
	local targetPlayer, targetName = exports.global:findPlayerByPartialNick(thePlayer, target)
	if not targetPlayer then
		return -- findPlayerByPartialNick already told them
	elseif getElementData(targetPlayer, "loggedin") ~= 1 then
		outputChatBox(targetName .. " isn't playing a character yet.", thePlayer, 255, 0, 0)
		return
	end
	local record = Dealers.meet(targetPlayer, key)
	record.deals, record.lastDeal, record.nextOrder = deals, 0, 0
	Dealers.save(targetPlayer, key)
	outputChatBox(targetName .. " now has " .. deals .. " deals with " .. Dealers.LIST[key].name .. ", and doesn't have to wait.", thePlayer, 0, 255, 0)
	exports.logs:dbLog(thePlayer, 4, targetPlayer, "SETTRUST " .. key .. " " .. deals)
end, false, false)

addCommandHandler("steviespot", function(thePlayer, commandName, number)
	if not exports.integration:isPlayerLeadScripter(thePlayer) then
		return
	end
	local spot = Dealers.SPOTS[tonumber(number)]
	if not spot then
		outputChatBox("SYNTAX: /" .. commandName .. " [1-" .. #Dealers.SPOTS .. "]", thePlayer, 255, 194, 14)
	elseif isPedInVehicle(thePlayer) then
		outputChatBox("Get out of the vehicle first.", thePlayer, 255, 0, 0)
	else
		setElementInterior(thePlayer, 0)
		setElementDimension(thePlayer, 0)
		setElementPosition(thePlayer, spot[1] + 1, spot[2], spot[3] + 1)
		outputChatBox("Hiding place " .. number .. " of Stevie: " .. getZoneName(spot[1], spot[2], spot[3]) .. ".", thePlayer, 0, 255, 0)
	end
end, false, false)
