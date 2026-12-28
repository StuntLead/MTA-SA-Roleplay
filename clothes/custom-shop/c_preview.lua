-- Melina puts on the skins of her shop. She only exists on this client, so nobody else sees it.

Preview = {}

local MELINA = CustomShop.MELINA
local VIEWS = {
	body = { distance = 2.9, height = 0.05, shift = 0.55 },
	face = { distance = 0.8, height = 0.7, shift = 0.2 },
}
local WALL_GAP, MIN_DISTANCE = 0.2, 0.6

local isActive = false
local view = "body"
local turn = 0
local playerAlpha

local function turnMelina()
	setElementRotation(dupont_ped, 0, 0, (MELINA.rotation + turn) % 360, "default", true)
end

-- The camera stands in front of Melina. It looks a bit past her, so the window doesn't cover her.
local function moveCamera()
	local settings = VIEWS[view]
	local angle = math.rad(MELINA.rotation)
	local frontX, frontY = -math.sin(angle), math.cos(angle)
	local z = MELINA.z + settings.height
	local distance = settings.distance

	local isBlocked, hitX, hitY = processLineOfSight(MELINA.x, MELINA.y, z, MELINA.x + frontX * distance, MELINA.y + frontY * distance, z, true, false, false, true, false)
	if isBlocked then
		local free = getDistanceBetweenPoints2D(MELINA.x, MELINA.y, hitX, hitY) - WALL_GAP
		distance = math.max(MIN_DISTANCE, math.min(distance, free))
	end

	local shiftX, shiftY = -frontY * settings.shift, frontX * settings.shift
	local lookX, lookY = MELINA.x + shiftX, MELINA.y + shiftY
	setCameraMatrix(lookX + frontX * distance, lookY + frontY * distance, z, lookX, lookY, z)
end

local function dressAsMelina()
	setElementModel(dupont_ped, MELINA.model)
	setElementData(dupont_ped, "clothing:id", false, false)
	setPedAnimation(dupont_ped, "COP_AMBIENT", "Coplook_loop", -1, true, false, false)
end

function Preview.start()
	if isActive then
		return
	end
	isActive, view, turn = true, "body", 0
	-- the player mostly stands right in front of her
	playerAlpha = getElementAlpha(localPlayer)
	setElementAlpha(localPlayer, 0)
	moveCamera()
end

function Preview.stop()
	if not isActive then
		return
	end
	isActive = false
	setElementAlpha(localPlayer, playerAlpha)
	setCameraTarget(localPlayer)
	if isElement(dupont_ped) then
		turn = 0
		turnMelina()
		dressAsMelina()
	end
end

-- Without a skin she gets her own clothes back.
function Preview.show(skin)
	if not skin then
		return dressAsMelina()
	end
	setElementModel(dupont_ped, skin.model)
	setElementData(dupont_ped, "clothing:id", skin.id, false)
	setPedAnimation(dupont_ped)
end

function Preview.setTurn(degrees)
	turn = degrees
	turnMelina()
end

function Preview.toggleFace()
	view = view == "face" and "body" or "face"
	moveCamera()
	return view == "face"
end
