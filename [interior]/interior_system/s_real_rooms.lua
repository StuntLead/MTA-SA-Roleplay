--[[
	Houses with real rooms (type 4): you walk into them through their doors. Their exit is the spawn point,
	see account/start/s_start_places.lua.
]]

-- For everything that brings somebody into a property without going through a marker
function markPropertyUsed(id)
	local house = exports.pool:getElement("interior", tonumber(id) or 0)
	if house then
		dbExec(exports.mysql:getConn("mta"), "UPDATE `interiors` SET `lastused` = NOW() WHERE `id` = ?", id)
		setElementData(house, "lastused", exports.datetime:now(), true)
	end
end
