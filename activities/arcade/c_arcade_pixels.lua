--[[
	Drawing for the arcade games: 256 x 256 pixels, pictures from sprites.png and our own letters. Nothing is smoothed as long
	as the places are whole numbers.
]]

Pixel = { SIZE = 256 }

local LETTERS_FILE, SPRITES_FILE = "arcade/letters.png", "arcade/sprites.png"
local LETTER_WIDTH, LETTER_HEIGHT = 6, 8
local LETTERS_IN_ROW = 16
local LETTER_ROWS = { 0, 32, 96 } -- where the letters of each size start in the picture

local letters, sprites
local floor = math.floor

local function load()
	letters = letters or dxCreateTexture(LETTERS_FILE, "argb", false, "clamp") or LETTERS_FILE
	sprites = sprites or dxCreateTexture(SPRITES_FILE, "argb", false, "clamp") or SPRITES_FILE
end

function Pixel.color(red, green, blue, alpha)
	return tocolor(red, green, blue, alpha or 255)
end

Pixel.WHITE = tocolor(255, 255, 255)
Pixel.BLACK = tocolor(0, 0, 0)
Pixel.GRAY = tocolor(150, 150, 170)
Pixel.YELLOW = tocolor(255, 214, 80)
Pixel.PINK = tocolor(255, 95, 208)
Pixel.BLUE = tocolor(95, 215, 255)
Pixel.RED = tocolor(255, 90, 80)
Pixel.GREEN = tocolor(120, 230, 145)

function Pixel.rect(x, y, width, height, color)
	dxDrawRectangle(floor(x), floor(y), floor(width), floor(height), color)
end

-- x, y: the middle of the picture. scale: 1 without it
function Pixel.sprite(name, x, y, scale, color)
	local place = Pixel.SPRITES[name]
	if not place then
		return
	end
	if not sprites then
		load()
	end
	local width, height = place[3], place[4]
	if scale and scale ~= 1 then
		width, height = width * scale, height * scale
	end
	dxDrawImageSection(floor(x - width / 2 + 0.5), floor(y - height / 2 + 0.5), floor(width + 0.5), floor(height + 0.5), place[1], place[2], place[3], place[4],
		sprites, 0, 0, 0, color or Pixel.WHITE)
end

-- x, y: the bottom middle of the picture
function Pixel.stand(name, x, y, scale, color)
	local place = Pixel.SPRITES[name]
	Pixel.sprite(name, x, y - place[4] * (scale or 1) / 2, scale, color)
end

function Pixel.getTextWidth(text, size)
	return (#text * LETTER_WIDTH - 1) * (size or 1)
end

-- size: 1, 2 or 3. align: "left", "center" or "right" of x
function Pixel.text(text, x, y, color, size, align)
	text, size = tostring(text):upper(), size or 1
	if not letters then
		load()
	end
	if align == "center" then
		x = x - Pixel.getTextWidth(text, size) / 2
	elseif align == "right" then
		x = x - Pixel.getTextWidth(text, size)
	end
	x, y = floor(x), floor(y)
	local width, height = LETTER_WIDTH * size, LETTER_HEIGHT * size
	for index = 1, #text do
		local code = text:byte(index) - 32
		if code > 0 and code < 59 then
			dxDrawImageSection(x + (index - 1) * width, y, width, height, code % LETTERS_IN_ROW * width, LETTER_ROWS[size] + floor(code / LETTERS_IN_ROW) * height,
				width, height, letters, 0, 0, 0, color or Pixel.WHITE)
		end
	end
end

-- With a dark edge, for titles
function Pixel.title(text, x, y, color, size, edge)
	for _, move in ipairs({ { size, 0 }, { -size, 0 }, { 0, size }, { 0, -size }, { size, size } }) do
		Pixel.text(text, x + move[1], y + move[2], edge or Pixel.BLACK, size, "center")
	end
	Pixel.text(text, x, y, color, size, "center")
end

function Pixel.formatScore(score)
	local text = tostring(floor(score))
	local result = text:reverse():gsub("(%d%d%d)", "%1,"):reverse()
	return (result:gsub("^,", ""))
end
