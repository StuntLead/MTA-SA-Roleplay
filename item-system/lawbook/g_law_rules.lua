--[[
	What officers may do with the laws of g_laws.lua. The windows of /ticket (pd-system) and /arrest (prison-system) use the
	exported functions here, and so do their servers when they check a ticket or a sentence.
	The articles are always a list of their numbers. A number that is in it twice counts twice.
]]

local LONGEST_MISDEMEANOR = 60 -- minutes of jail
local LOWEST_FINE = 100 -- in dollars, for articles without a lowest punishment
LawBook.MAX_ARTICLES = 10 -- in one ticket or arrest

local byNumber = {}
for _, chapter in ipairs(LawBook.CHAPTERS) do
	for _, law in ipairs(chapter.laws) do
		byNumber[law[1]] = law
	end
end

function LawBook.getLaw(number)
	return byNumber[number]
end

function LawBook.getKind(law)
	if not law.fine and not law.jail then
		return "Rule"
	elseif not law.jail then
		return "Infraction"
	end
	return law.jail[2] <= LONGEST_MISDEMEANOR and "Misdemeanor" or "Felony"
end

-- Whether an officer can choose this law. A ticket is only a fine, and that isn't enough for a felony.
function LawBook.isUsable(command, law)
	local kind = LawBook.getKind(law)
	if kind == "Rule" then
		return law.isAddition or false
	end
	return kind ~= "Felony" or command == "arrest"
end

function LawBook.formatTime(minutes)
	local hours, rest = math.floor(minutes / 60), minutes % 60
	local parts = {}
	if hours > 0 then
		table.insert(parts, hours .. (hours == 1 and " hour" or " hours"))
	end
	if rest > 0 or hours == 0 then
		table.insert(parts, rest .. (rest == 1 and " minute" or " minutes"))
	end
	return table.concat(parts, " ")
end

--Exported
-- The lowest and highest punishment for these articles together: { fine = { from, to }, jail = { from, to }, license }, with
-- the jail in minutes and only for "arrest". Or nil and the reason why it isn't possible.
function getLawLimits(command, numbers)
	if type(numbers) ~= "table" or #numbers == 0 then
		return nil, "Choose the articles of the law book first."
	elseif #numbers > LawBook.MAX_ARTICLES then
		return nil, "You can choose at most " .. LawBook.MAX_ARTICLES .. " articles."
	end
	local limits = { fine = { 0, 0 }, jail = { 0, 0 }, license = false }
	local isLowered = false
	for _, number in ipairs(numbers) do
		local law = byNumber[number]
		if not law or not LawBook.isUsable(command, law) then
			return nil, "Article " .. tostring(number) .. " can't be used for this."
		end
		for side = 1, 2 do
			limits.fine[side] = limits.fine[side] + (law.fine and law.fine[side] or 0)
			limits.jail[side] = limits.jail[side] + (law.jail and law.jail[side] or 0)
		end
		limits.license = limits.license or law.license or false
		isLowered = isLowered or law.isLowered or false
	end
	if limits.fine[2] == 0 then
		return nil, "These articles have no punishment. Choose the crime too."
	elseif command == "arrest" and limits.jail[2] == 0 then
		return nil, "These articles have no jail time. Write a ticket with /ticket."
	end
	if isLowered then
		limits.fine[1], limits.jail[1] = LOWEST_FINE, 1
	end
	if command ~= "arrest" then
		limits.jail = nil
	end
	return limits
end

--Exported
function getLawLimitsText(limits)
	local lines = { ("Fine: $%s to $%s"):format(exports.global:formatMoney(limits.fine[1]), exports.global:formatMoney(limits.fine[2])) }
	if limits.jail then
		table.insert(lines, ("Jail: %s to %s"):format(LawBook.formatTime(limits.jail[1]), LawBook.formatTime(limits.jail[2])))
	end
	if limits.license then
		table.insert(lines, "The license can be taken away.")
	end
	return table.concat(lines, "\n")
end

--Exported
-- The text for a ticket or a sentence, for example "304 Robbery x2, 502 Fleeing from the police. Note: in a red car"
function getCharges(numbers, note)
	local names, counts = {}, {}
	for _, number in ipairs(numbers) do
		if counts[number] then
			counts[number] = counts[number] + 1
		elseif byNumber[number] then
			counts[number] = 1
			table.insert(names, number)
		end
	end
	for index, number in ipairs(names) do
		names[index] = number .. " " .. byNumber[number][2] .. (counts[number] > 1 and " x" .. counts[number] or "")
	end
	if #names == 0 then
		return note
	end
	return table.concat(names, ", ") .. (note ~= "" and ". Note: " .. note or "")
end

--Exported
-- The other way round: the numbers and the note of such a text. A text without articles, as before the law book, is only a note.
function readCharges(charges)
	local articles, note = charges:match("^(.-)%. Note: (.*)$")
	local numbers = {}
	for article in ((articles or charges) .. ", "):gmatch("(.-), ") do
		local name, count = article:match("^(.+) x(%d+)$")
		local number = tonumber(article:match("^(%d+) "))
		local law = number and byNumber[number]
		if not law or (name or article) ~= number .. " " .. law[2] then
			return {}, charges
		end
		for _ = 1, math.min(tonumber(count) or 1, LawBook.MAX_ARTICLES) do
			table.insert(numbers, number)
		end
	end
	return numbers, note or ""
end
