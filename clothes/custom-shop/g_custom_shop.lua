-- Melina Dupont's shop for custom skins: what the server and the clients both need.

CustomShop = {
	PUBLIC_PRICE = 500,
	PRIVATE_PRICE = 1,

	-- A new picture
	MAX_FILE_SIZE = 2 * 1024 * 1024,
	MAX_PICTURE_SIDE = 2048,
	MAX_NAME_LENGTH = 50,
	MAX_URL_LENGTH = 500,

	-- Where Melina stands
	MELINA = {
		model = 12,
		x = 205.8369140625, y = -5.5126953125, z = 1001.2109375, rotation = 271.68780517578,
		interior = 5, dimension = 2,
	},
	MAX_DISTANCE = 15,
}

function CustomShop.isNearMelina(player)
	local melina = CustomShop.MELINA
	if getElementInterior(player) ~= melina.interior or getElementDimension(player) ~= melina.dimension then
		return false
	end
	local x, y, z = getElementPosition(player)
	return getDistanceBetweenPoints3D(x, y, z, melina.x, melina.y, melina.z) <= CustomShop.MAX_DISTANCE
end
