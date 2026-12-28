-- MAXIME / 2015.1.31

function getPlayerNameFirstLast(player)
	local name = exports.global:getPlayerName(player)
	local parts = exports.global:explode(" ", name)
	return parts[1], parts[#parts]
end

-- The impound of the LSPD after /setupstation (pd-system).
STATION_LOT = {
	IMPOUNDER = { 1576.75, -1616.15, 13.4, 270 }, -- Justin Borunda: x, y, z, rotation
	RELEASER = { 1542.05, -1619.8, 13.62, 90 }, -- Sergeant K. Johnson, behind the window of the office
	DROP_OFF = { 1578.2, -1616.9, 11.5, 11.2, 13.7, 7 }, -- x, y, z, width, depth, height
}
