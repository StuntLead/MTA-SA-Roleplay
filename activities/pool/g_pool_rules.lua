--[[
	The rules of 8-ball and 9-ball. Pool.judge looks at how a shot ended and says what happens next.

	game: { kind, isBreak, groups = { "solids" or "stripes" for team 1 and 2, or nothing yet }, team = whose turn it is }
	before: the balls before the shot, result: from Pool.simulate
	Returns { isFoul, reason, isNextTeam, hasBallInHand, winner, groups, back = balls that come back on the table }
]]

local function countLeft(balls, group)
	local count = 0
	for number in pairs(balls) do
		if Pool.getGroup(number) == group then
			count = count + 1
		end
	end
	return count
end

local function getLowest(balls)
	for number = 1, 9 do
		if balls[number] then
			return number
		end
	end
end

local function getFoul(result, isCuePotted)
	if isCuePotted then
		return "The cue ball was potted."
	elseif not result.first then
		return "The cue ball didn't hit any ball."
	elseif not result.hasCushion and #result.potted == 0 then
		return "No ball touched a cushion after the hit."
	end
end

local function judgeEight(game, before, result, isCuePotted, isPotted)
	local own, other = game.team, 3 - game.team
	local group = game.groups[own]
	local verdict = { groups = { game.groups[1], game.groups[2] }, back = {} }
	local isOnBlack = group and countLeft(before, group) == 0

	verdict.reason = getFoul(result, isCuePotted)
	if not verdict.reason and not game.isBreak then
		if group and not isOnBlack and Pool.getGroup(result.first) ~= group then
			verdict.reason = "You have to hit your " .. group .. " first."
		elseif isOnBlack and result.first ~= 8 then
			verdict.reason = "You have to hit the black 8 first."
		elseif not group and result.first == 8 then
			verdict.reason = "You can't hit the black 8 first yet."
		end
	end
	verdict.isFoul = verdict.reason ~= nil

	if isPotted[8] then
		if game.isBreak then
			table.insert(verdict.back, 8)
		else
			verdict.winner = isOnBlack and not verdict.isFoul and own or other
			if verdict.winner == other then
				verdict.reason = isOnBlack and "The black 8 was potted with a foul." or "The black 8 was potted too early."
			end
			return verdict
		end
	end

	local hasPottedOwn = false
	for _, potted in ipairs(result.potted) do
		local pottedGroup = Pool.getGroup(potted[1])
		if pottedGroup and (not group or pottedGroup == group) then
			hasPottedOwn = true
			if not group and not game.isBreak and not verdict.isFoul and not verdict.groups[own] then
				verdict.groups[own] = pottedGroup
				verdict.groups[other] = pottedGroup == "solids" and "stripes" or "solids"
			end
		end
	end
	verdict.isNextTeam = verdict.isFoul or not hasPottedOwn
	return verdict
end

local function judgeNine(game, before, result, isCuePotted, isPotted)
	local verdict = { groups = {}, back = {} }
	local lowest = getLowest(before)
	verdict.reason = getFoul(result, isCuePotted)
	if not verdict.reason and result.first ~= lowest then
		verdict.reason = "You have to hit the " .. lowest .. " first."
	end
	verdict.isFoul = verdict.reason ~= nil
	if isPotted[9] then
		if not verdict.isFoul then
			verdict.winner = game.team
			return verdict
		end
		table.insert(verdict.back, 9)
	end
	verdict.isNextTeam = verdict.isFoul or #result.potted == 0
	return verdict
end

function Pool.judge(game, before, result)
	local isPotted = {}
	for _, potted in ipairs(result.potted) do
		isPotted[potted[1]] = true
	end
	local verdict
	if game.kind == "eight" then
		verdict = judgeEight(game, before, result, isPotted[0], isPotted)
	elseif game.kind == "nine" then
		verdict = judgeNine(game, before, result, isPotted[0], isPotted)
	else
		verdict = { groups = {}, back = {}, isFoul = isPotted[0], reason = isPotted[0] and "The cue ball was potted." or nil }
	end
	verdict.hasBallInHand = verdict.isFoul and not verdict.winner
	return verdict
end
