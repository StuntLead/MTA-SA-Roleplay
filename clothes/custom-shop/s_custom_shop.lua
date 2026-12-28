--[[
	Melina Dupont's shop for custom skins.

	A skin of the shop is a normal row in the table `clothing`, so its clothes work like all others. The table
	`clothing_shop` says that Melina sells it. In `clothing` it is hidden, so no other shop sells it.

	Public skins are for everyone, private skins only for one character. A skin that is taken out of the shop
	stays in both tables, because players may already have it.
]]

-- g_util.lua replaces getPlayerName with one that gives the name of a mask, so this file has to load before it.
local getCharacterName = getPlayerName

local PICTURE_FOLDER = "custom-shop/pictures/"
local ADDED_FOLDER = "custom-shop/added/"
local HIDDEN = 0 -- the distribution in `clothing`
local CASH_LOG = 25
local DOWNLOAD_OPTIONS = { queueName = "clothes-shop", connectionAttempts = 2, connectTimeout = 10000 }

-- The skins that come with the shop. They are added once. The key must stay the same.
local READY_MADE = {
	{ key = "turn-back-crime", name = "Turn Back Crime", model = 308, owner = "Jizzy_dev", picture = "308_turnbackcrime.jpg" },
	{ key = "vinewood-holiday", name = "Vinewood Holiday", model = 308, picture = "308_aloha.jpg" },
	{ key = "los-santos-racing", name = "Los Santos Racing 99", model = 299, picture = "299_racer.jpg" },
	{ key = "san-andreas-rider", name = "San Andreas Rider", model = 299, picture = "299_rider.jpg" },
}

local skins = {} -- [clothing ID] = { id, name, model, owner (nil for everyone), url, picture, removed }
local downloading = {} -- [player] = true

local function getConnection()
	return exports.mysql:getConn("mta")
end

local function getReadyMade(key)
	for _, skin in ipairs(READY_MADE) do
		if skin.key == key then
			return skin
		end
	end
end

-- "Jizzy_dev", "Jizzy dev" and "jizzy dev" are the same character.
local function tidyName(name)
	return (tostring(name):gsub("[%s_]+", "_"):gsub("^_", ""):gsub("_$", ""))
end

local function isSameName(a, b)
	return tidyName(a):lower() == tidyName(b):lower()
end

local function isLoggedIn(player)
	return getElementData(player, "loggedin") == 1
end

local function canBuy(player, skin)
	return not skin.removed and (not skin.owner or isSameName(skin.owner, getCharacterName(player)))
end

local function getPrice(skin)
	return skin.owner and CustomShop.PRIVATE_PRICE or CustomShop.PUBLIC_PRICE
end

-- Scripters also see the private skins of others, to be able to remove them.
local function getListFor(player)
	local isScripter = isModerator(player)
	local list = {}
	for id, skin in pairs(skins) do
		local isForPlayer = canBuy(player, skin)
		if isForPlayer or isScripter and not skin.removed then
			table.insert(list, {
				id = id,
				name = skin.name,
				model = skin.model,
				price = getPrice(skin),
				owner = skin.owner and skin.owner:gsub("_", " ") or false,
				canBuy = isForPlayer,
			})
		end
	end

	-- The player's own skins first, then the ones for everyone, then those of others.
	local function getRank(skin)
		return skin.canBuy and (skin.owner and 1 or 2) or 3
	end
	table.sort(list, function(a, b)
		if getRank(a) ~= getRank(b) then
			return getRank(a) < getRank(b)
		end
		return a.id < b.id
	end)
	return list, isScripter
end

local function sendList(player, selected)
	local list, isScripter = getListFor(player)
	triggerClientEvent(player, "clothes:shop:list", resourceRoot, list, isScripter, selected)
end

function CustomShop.has(id)
	return skins[id] ~= nil
end

-- Where the picture of a skin of this shop is, nil for other clothes.
function CustomShop.getPicture(id)
	return skins[id] and skins[id].picture
end

function CustomShop.getURL(id)
	return skins[id] and skins[id].url
end

-- Everything else only knows `savedClothing`. That list may be loaded after this one, it then has the same values.
local function register(skin)
	skins[skin.id] = skin
	if not savedClothing[skin.id] then
		savedClothing[skin.id] = {
			id = skin.id, skin = skin.model, url = "", description = skin.name, price = getPrice(skin),
			creator_char = 0, creator_charname = "Melina Dupont", distribution = HIDDEN,
			for_sale_until = 0, date = exports.datetime:now(), mdate = 0, sold = 0,
		}
	end
end

-- Writes a new skin into both tables. Calls back with the skin, or with false.
local function insertSkin(skin, readyMadeKey, addedBy, callback)
	dbQuery(function(query)
		local result, _, id = dbPoll(query, 0)
		if not result or not tonumber(id) then
			return callback(false)
		end

		skin.id = tonumber(id)
		skin.picture = skin.picture or ADDED_FOLDER .. skin.id .. ".pic"
		dbExec(getConnection(), "INSERT INTO `clothing_shop` SET `clothing` = ?, `ready_made` = ?, `private_for` = ?, `url` = ?, `added_by` = ?",
			skin.id, readyMadeKey, skin.owner or "", skin.url or "", addedBy)
		register(skin)
		callback(skin)
	end, getConnection(), "INSERT INTO `clothing` SET `skin` = ?, `url` = '', `description` = ?, `price` = ?, `creator_char` = 0, `distribution` = ?, `for_sale_until` = NULL",
		skin.model, skin.name, getPrice(skin), HIDDEN)
end

local function addReadyMade(known)
	for _, readyMade in ipairs(READY_MADE) do
		if not known[readyMade.key] then
			local skin = {
				name = readyMade.name, model = readyMade.model, owner = readyMade.owner,
				picture = PICTURE_FOLDER .. readyMade.picture,
			}
			insertSkin(skin, readyMade.key, "", function(added)
				if not added then
					outputDebugString("[CLOTHES] Could not add the custom skin '" .. readyMade.name .. "' to Melina's shop.", 2)
				end
			end)
		end
	end
end

addEventHandler("onResourceStart", resourceRoot, function()
	dbExec(getConnection(), [[
		CREATE TABLE IF NOT EXISTS `clothing_shop` (
			`clothing` INT NOT NULL PRIMARY KEY,
			`ready_made` VARCHAR(50) NOT NULL DEFAULT '',
			`private_for` VARCHAR(50) NOT NULL DEFAULT '',
			`url` VARCHAR(500) NOT NULL DEFAULT '',
			`removed` TINYINT(1) NOT NULL DEFAULT 0,
			`added_by` VARCHAR(50) NOT NULL DEFAULT '',
			`added_at` TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP
		)
	]])
	dbQuery(function(query)
		local rows = dbPoll(query, 0)
		if not rows then
			return outputDebugString("[CLOTHES] Could not load Melina's custom skins.", 1)
		end

		local known = {}
		for _, row in ipairs(rows) do
			known[row.ready_made] = true
			local readyMade = getReadyMade(row.ready_made)
			local id = tonumber(row.clothing)
			if tonumber(row.skin) then -- otherwise somebody deleted it from `clothing`
				register({
					id = id,
					name = row.description,
					model = tonumber(row.skin),
					owner = row.private_for ~= "" and row.private_for or nil,
					url = row.url ~= "" and row.url or nil,
					picture = readyMade and PICTURE_FOLDER .. readyMade.picture or ADDED_FOLDER .. id .. ".pic",
					removed = tonumber(row.removed) == 1,
				})
			end
		end
		addReadyMade(known)
	end, getConnection(), "SELECT s.`clothing`, s.`ready_made`, s.`private_for`, s.`url`, s.`removed`, c.`skin`, c.`description` FROM `clothing_shop` s LEFT JOIN `clothing` c ON c.`id` = s.`clothing`")
end)

addEvent("clothes:shop:open", true)
addEventHandler("clothes:shop:open", resourceRoot, function()
	if isLoggedIn(client) then
		sendList(client)
	end
end)

addEvent("clothes:shop:buy", true)
addEventHandler("clothes:shop:buy", resourceRoot, function(id)
	local player = client
	if not isLoggedIn(player) or isPedDead(player) then
		return
	end
	if not CustomShop.isNearMelina(player) then
		return outputChatBox("You have to be near Melina Dupont to buy a skin.", player, 255, 0, 0)
	end

	local skin = skins[tonumber(id)]
	if not skin or not canBuy(player, skin) then
		outputChatBox("Melina doesn't sell this skin to you.", player, 255, 0, 0)
		return sendList(player)
	end

	local price = getPrice(skin)
	if not exports.global:hasMoney(player, price) then
		return outputChatBox("You need $" .. exports.global:formatMoney(price) .. " in cash for this skin.", player, 255, 0, 0)
	end

	local value = skin.model .. ":" .. skin.id
	if not exports.global:giveItem(player, 16, value) then
		return outputChatBox("You do not have enough space in your inventory.", player, 255, 0, 0)
	end
	if not exports.global:takeMoney(player, price) then
		exports.global:takeItem(player, 16, value)
		return outputChatBox("The payment didn't work, so you didn't get the skin.", player, 255, 0, 0)
	end

	savedClothing[skin.id].sold = (savedClothing[skin.id].sold or 0) + 1
	dbExec(getConnection(), "UPDATE `clothing` SET `sold` = `sold` + 1 WHERE `id` = ?", skin.id)
	exports.logs:dbLog(player, CASH_LOG, player, ("Bought the custom skin '%s' (%s) from Melina Dupont for $%d"):format(skin.name, value, price))
	outputChatBox(("You bought '%s' for $%s. Use the clothes in your inventory to put it on."):format(skin.name, exports.global:formatMoney(price)), player, 0, 255, 0)
	triggerClientEvent(player, "clothes:shop:bought", resourceRoot, skin.id)
end)

-- Adding and removing, only for scripters

local function answer(player, isDone, text, id)
	downloading[player] = nil
	if isElement(player) then
		triggerClientEvent(player, "clothes:shop:added", resourceRoot, isDone, text)
		if isDone then
			sendList(player, id)
		end
	end
end

local function isGameSkin(model)
	for _, valid in ipairs(getValidPedModels()) do
		if valid == model then
			return model ~= 0 -- CJ is made of many pictures
		end
	end
	return false
end

local function savePicture(path, content)
	if fileExists(path) then
		fileDelete(path)
	end
	local file = fileCreate(path)
	if not file then
		return false
	end
	local written = fileWrite(file, content)
	fileClose(file)
	return written == #content
end

local function describeDownloadError(code)
	if code == 404 or code == 403 or code == 410 then
		return "There is no picture behind this link any more."
	end
	return ("Could not download the picture (error %s). Check the link."):format(tostring(code))
end

local function download(player, skin)
	fetchRemote(skin.url, DOWNLOAD_OPTIONS, function(content, info)
		if not isElement(player) then
			downloading[player] = nil
			return
		end
		if not info.success then
			return answer(player, false, describeDownloadError(info.statusCode))
		end
		if #content > CustomShop.MAX_FILE_SIZE then
			return answer(player, false, ("The picture is bigger than %d MB."):format(CustomShop.MAX_FILE_SIZE / 1024 / 1024))
		end

		local width, height = Picture.read(content)
		if not width then
			return answer(player, false, height)
		end
		if width > CustomShop.MAX_PICTURE_SIDE or height > CustomShop.MAX_PICTURE_SIDE then
			return answer(player, false, ("The picture is too large: %d x %d. The limit is %d x %d."):format(width, height, CustomShop.MAX_PICTURE_SIDE, CustomShop.MAX_PICTURE_SIDE))
		end

		local addedBy = getCharacterName(player)
		insertSkin(skin, "", addedBy, function(added)
			if not added then
				return answer(player, false, "The database didn't accept the skin. Try again later.")
			end
			if not savePicture(added.picture, content) then
				outputDebugString("[CLOTHES] Could not save " .. added.picture .. ", it will be downloaded again when somebody needs it.", 2)
			end
			outputServerLog(("[CLOTHES] %s added the custom skin '%s' (%d:%d) to Melina's shop"):format(addedBy, added.name, added.model, added.id))
			answer(player, true, "Melina now sells '" .. added.name .. "'.", added.id)
		end)
	end)
end

addEvent("clothes:shop:add", true)
addEventHandler("clothes:shop:add", resourceRoot, function(name, model, url, owner)
	local player = client
	if not isLoggedIn(player) or not isModerator(player) then
		return
	end
	if downloading[player] then
		return triggerClientEvent(player, "clothes:shop:added", resourceRoot, false, "Your last picture is still downloading.")
	end

	name = tostring(name or ""):gsub("%c", ""):gsub("^%s+", ""):gsub("%s+$", "")
	model = tonumber(model)
	url = tostring(url or ""):gsub("%s", "")
	owner = owner and tidyName(owner)

	-- The page of a picture on imgur isn't the picture
	local imgurPicture = url:match("^https?://w*%.?imgur%.com/(%w+)$")
	if imgurPicture then
		url = "https://i.imgur.com/" .. imgurPicture .. ".png"
	end

	if name == "" or #name > CustomShop.MAX_NAME_LENGTH then
		return answer(player, false, ("The name needs 1 to %d letters."):format(CustomShop.MAX_NAME_LENGTH))
	elseif not model or not isGameSkin(model) then
		return answer(player, false, "There is no skin with this ID.")
	elseif not url:find("^https?://.") or #url > CustomShop.MAX_URL_LENGTH then
		return answer(player, false, ("The link has to start with http:// or https:// and can have up to %d letters."):format(CustomShop.MAX_URL_LENGTH))
	elseif owner == "" then
		return answer(player, false, "Type the name of the character who can buy it.")
	end

	downloading[player] = true
	local skin = { name = name, model = model, url = url }
	if not owner then
		return download(player, skin)
	end

	dbQuery(function(query)
		local rows = dbPoll(query, 0)
		if not rows or not rows[1] then
			return answer(player, false, "There is no character with the name " .. owner:gsub("_", " ") .. ".")
		end
		skin.owner = rows[1].charactername
		download(player, skin)
	end, getConnection(), "SELECT `charactername` FROM `characters` WHERE `charactername` = ? LIMIT 1", owner)
end)

addEvent("clothes:shop:remove", true)
addEventHandler("clothes:shop:remove", resourceRoot, function(id)
	local skin = skins[tonumber(id)]
	if not isLoggedIn(client) or not isModerator(client) or not skin or skin.removed then
		return
	end

	skin.removed = true
	dbExec(getConnection(), "UPDATE `clothing_shop` SET `removed` = 1 WHERE `clothing` = ?", skin.id)
	outputServerLog(("[CLOTHES] %s removed the custom skin '%s' (%d:%d) from Melina's shop"):format(getCharacterName(client), skin.name, skin.model, skin.id))
	outputChatBox("Melina no longer sells '" .. skin.name .. "'. Players who already have it keep it.", client, 0, 255, 0)
	sendList(client)
end)

addEventHandler("onPlayerQuit", root, function()
	downloading[source] = nil
end)
