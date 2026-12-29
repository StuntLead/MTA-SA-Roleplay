--[[
	The simple models that take over when a building is far away.

	The game also shows such a model when the building it belongs to is behind the player. One simple model stands for a whole
	area, so it then covered the other buildings there, such as the windows of the guest house. That's why it is invisible
	here as long as the player is close enough to see the real buildings.
]]

FarModels = {}

local REAL_DISTANCE = 290 -- a little less than the view distance of the buildings
local CHECK_INTERVAL = 250

local list = {} -- { near =, far =, isHidden = }
local timer

local function check()
	local x, y, z = getCameraMatrix()
	for _, entry in ipairs(list) do
		if isElement(entry.near) and isElement(entry.far) then
			local isHidden = getDistanceBetweenPoints3D(x, y, z, getElementPosition(entry.near)) < REAL_DISTANCE
			if entry.isHidden ~= isHidden then
				entry.isHidden = isHidden
				setElementAlpha(entry.far, isHidden and 0 or 255)
			end
		end
	end
end

-- near: a building of the area, far: the simple model of the whole area
function FarModels.link(near, far)
	setElementCollisionsEnabled(far, false)
	setLowLODElement(near, far)
	table.insert(list, { near = near, far = far })
	check()
	timer = timer or setTimer(check, CHECK_INTERVAL, 0)
end
