-- Finds out what a downloaded file is. The server can't open pictures, so this reads their first bytes.

Picture = {}

local PNG_START = "\137PNG\r\n\26\n"

local function readNumber(content, position, length)
	local number = 0
	for index = position, position + length - 1 do
		local byte = content:byte(index)
		if not byte then
			return nil
		end
		number = number * 256 + byte
	end
	return number
end

-- A JPG is a row of blocks. The one with the size of the picture is a "start of frame" (C0 to CF, without C4, C8 and CC).
local function readJpgSize(content)
	local position = 3
	while position < #content do
		if content:byte(position) ~= 0xFF then
			return nil
		end
		local marker = content:byte(position + 1)
		if marker == 0xFF then -- only there to fill space
			position = position + 1
		else
			if marker and marker >= 0xC0 and marker <= 0xCF and marker ~= 0xC4 and marker ~= 0xC8 and marker ~= 0xCC then
				return readNumber(content, position + 7, 2), readNumber(content, position + 5, 2)
			end
			local length = readNumber(content, position + 2, 2)
			if not length or length < 2 then
				return nil
			end
			position = position + 2 + length
		end
	end
end

-- Returns the width and the height of a PNG or JPG, or nil and what is wrong with the file.
function Picture.read(content)
	local width, height
	if content:sub(1, 8) == PNG_START then
		width, height = readNumber(content, 17, 4), readNumber(content, 21, 4)
	elseif content:sub(1, 2) == "\255\216" then
		width, height = readJpgSize(content)
	elseif content:find("^%s*<") then
		return nil, "This link opens a web page, not a picture. Use the direct link to the picture, it often ends with .png or .jpg."
	else
		return nil, "The file behind this link isn't a PNG or JPG picture."
	end

	if not width or not height or width == 0 or height == 0 then
		return nil, "This picture is damaged."
	end
	return width, height
end
