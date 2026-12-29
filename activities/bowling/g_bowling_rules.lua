--[[
	The scoring of ten-pin bowling. throws is the list of all throws of a player: how many pins fell with each one.
]]

Bowling.FRAMES = 10

-- Returns { frame, ball = the next throw, isFresh = true if all ten pins stand for it }. After the last throw the frame is 11
function Bowling.getNext(throws)
	local index = 1
	for frame = 1, Bowling.FRAMES - 1 do
		local first = throws[index]
		if not first then
			return { frame = frame, ball = 1, isFresh = true }
		elseif first == 10 then
			index = index + 1
		elseif not throws[index + 1] then
			return { frame = frame, ball = 2, isFresh = false }
		else
			index = index + 2
		end
	end
	local first, second, third = throws[index], throws[index + 1], throws[index + 2]
	if not first then
		return { frame = 10, ball = 1, isFresh = true }
	elseif not second then
		return { frame = 10, ball = 2, isFresh = first == 10 }
	elseif not third and (first == 10 or first + second == 10) then
		return { frame = 10, ball = 3, isFresh = first < 10 or second == 10 }
	end
	return { frame = Bowling.FRAMES + 1, ball = 1, isFresh = true }
end

local function getMark(count)
	return count == 0 and "-" or tostring(count)
end

-- Returns the ten frames as { marks = { "X" } or { "7", "/" }, total = the points up to here, nil while they aren't known yet }
-- and the points so far, with only the pins that have already fallen
function Bowling.getCard(throws)
	local frames, index, sum = {}, 1, 0
	local isKnown, total = true, 0
	for frame = 1, Bowling.FRAMES do
		local marks, points = {}, nil
		local first, second, third = throws[index], throws[index + 1], throws[index + 2]
		if first == 10 then
			marks[1] = "X"
			points = second and third and 10 + second + third
		elseif first then
			marks[1] = getMark(first)
			if second then
				marks[2] = first + second == 10 and "/" or getMark(second)
				points = first + second < 10 and first + second or third and 10 + third
			end
		end
		if frame == Bowling.FRAMES then
			if first == 10 and second then
				marks[2] = second == 10 and "X" or getMark(second)
				if third then
					marks[3] = third == 10 and "X" or second < 10 and second + third == 10 and "/" or getMark(third)
				end
			elseif first and second and first + second == 10 and third then
				marks[3] = third == 10 and "X" or getMark(third)
			end
		end
		isKnown = isKnown and points ~= nil and points ~= false
		if isKnown then
			total = total + points
		end
		local pins = (first or 0) + (second or 0)
		sum = sum + (pins >= 10 and pins + (third or 0) or pins)
		frames[frame] = { marks = marks, total = isKnown and total or nil }
		index = index + (first == 10 and 1 or 2)
	end
	return frames, sum
end

-- What the last throw was: a text, and if it was a good one
function Bowling.describe(throws)
	local before = {}
	for index = 1, #throws - 1 do
		before[index] = throws[index]
	end
	local down, place = throws[#throws], Bowling.getNext(before)
	if down == 10 and place.isFresh then
		local row = 0
		for index = #throws, 1, -1 do
			if throws[index] ~= 10 then
				break
			end
			row = row + 1
		end
		return row == 1 and "Strike!" or row == 2 and "Two strikes in a row!" or row == 3 and "Turkey: three strikes in a row!" or row .. " strikes in a row!", true
	elseif not place.isFresh and before[#before] + down == 10 then
		return "Spare!", true
	elseif down == 0 then
		return "No pins", false
	end
	return down .. (down == 1 and " pin" or " pins"), false
end
