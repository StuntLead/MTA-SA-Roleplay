function getVehicleName(veh)
	return exports.global:getVehicleName(veh)
end

local CHECK_INTERVAL = 100

-- The camera flashes for everyone in the vehicle, so they know they have just been caught.
local function catchVehicle(vehicle, driver, speed)
	for seat = 0, getVehicleMaxPassengers(vehicle) do
		local occupant = getVehicleOccupant(vehicle, seat)
		if occupant then
			triggerClientEvent(occupant, "speedcam:cameraEffect", occupant)
		end
	end
	local x, y, z = getElementPosition(driver)
	setTimer(sendWarningToCops, 500, 1, vehicle, driver, speed, x, y, z)
end

-- Every vehicle is caught once, until it leaves the area.
local function checkSpeedcam(camera)
	local caught = {}
	for _, vehicle in ipairs(getElementsWithinColShape(camera.colshape, "vehicle")) do
		if getElementDimension(vehicle) == camera.dimension and getElementInterior(vehicle) == camera.interior then
			local driver = getVehicleOccupant(vehicle)
			caught[vehicle] = camera.caught[vehicle]
			if driver and not caught[vehicle] then
				local speed = math.floor(exports.global:getVehicleVelocity(vehicle))
				if speed > camera.limit then
					caught[vehicle] = true
					catchVehicle(vehicle, driver, speed)
				end
			end
		end
	end
	camera.caught = caught
end

setTimer(function()
	for _, camera in pairs(speedcams) do
		if camera.enabled and isElement(camera.colshape) then
			checkSpeedcam(camera)
		end
	end
end, CHECK_INTERVAL, 0)


--Color Names
local colors = {
	"white", "blue", "red", "dark green", "purple",
	"yellow", "blue", "gray", "blue", "silver",
	"gray", "blue", "dark gray", "silver", "gray",
	"green", "red", "red", "gray", "blue",
	"red", "red", "gray", "dark gray", "dark gray",
	"silver", "brown", "blue", "silver", "brown",
	"red", "blue", "gray", "gray", "dark gray",
	"black", "green", "light green", "blue", "black",
	"brown", "red", "red", "green", "red",
	"pale", "brown", "gray", "silver", "gray",
	"green", "blue", "dark blue", "dark blue", "brown",
	"silver", "pale", "red", "blue", "gray",
	"brown", "red", "silver", "silver", "green",
	"dark red", "blue", "pale", "light pink", "red",
	"blue", "brown", "light green", "red", "black",
	"silver", "pale", "red", "blue", "dark red",
	"purple", "dark red", "dark green", "dark brown", "purple",
	"green", "blue", "red", "pale", "silver",
	"dark blue", "gray", "blue", "blue", "blue",
	"silver", "light blue", "gray", "pale", "blue",
	"black", "pale", "blue", "pale", "gray",
	"blue", "pale", "blue", "dark gray", "brown",
	"silver", "blue", "dark brown", "dark green", "red",
	"dark blue", "red", "silver", "dark brown", "brown",
	"red", "gray", "brown", "red", "blue",
	"pink", [0] = "black" }

local function vehicleColor( c1, c2 )
	local color1 = colors[ c1 ] or "Unknown"
	local color2 = colors[ c2 ] or "Unknown"

	if color1 ~= color2 then
		return color1 .. " & " .. color2
	else
		return color1
	end
end

local function canCameraSee(theVehicle, thePlayer)
	if getElementData(thePlayer, "fullfacehelmet") then 
		return false
	elseif getElementData(theVehicle, "tinted") and getElementData(theVehicle, "vehicle:windowstat") ~= 1 then
		return false
	end

	return true
end

-- Speeding vehicles going faster than this (in KM/H) are treated as a pursuit.
local PURSUIT_SPEED_THRESHOLD = 120

-- Sends a speeding notification to every online member of faction 1 (LSPD), regardless of
-- whether they are currently on duty or off duty.
local function sendSpeedingNotification(theVehicle, speed, area)
	local plate = getVehiclePlateText(theVehicle)
	if not plate or plate == "" then
		plate = "Unknown"
	end

	local pursuit = speed > PURSUIT_SPEED_THRESHOLD
	local message = "[NOTIFICATION]: Vehicle with plate number " .. plate .. " Speeding at " .. area .. " with the speed of " .. tostring(math.ceil(speed)) .. "."

	for _, member in ipairs(exports.factions:getPlayersInFaction(1)) do
		outputChatBox(message, member, 255, 194, 14)
		if pursuit then
			outputChatBox("[NOTIFICATION]: Arrange a pursuit immediately.", member, 255, 194, 14)
		end
	end
end

function sendWarningToCops(theVehicle, thePlayer, speed, x, y, z)
	if not isElement(theVehicle) or not isElement(thePlayer) then
		return
	end

	local direction = "in an unknown direction"
	local areaName = getZoneName(x, y, z)
	local nx, ny, nz = getElementPosition(thePlayer)
	local vehicleName = getVehicleName(theVehicle)
	local vehicleID = tonumber(getElementData(theVehicle, "dbid")) or 0
	local color1, color2 = getVehicleColor(theVehicle)

	local dx = nx - x
	local dy = ny - y

	if dy > math.abs(dx) then
		direction = "Northbound"
	elseif dy < -math.abs(dx) then
		direction = "Southbound"
	elseif dx > math.abs(dy) then
		direction = "Eastbound"
	elseif dx < -math.abs(dy) then
		direction = "Westbound"
	end

	--if not (vehicleName == "Police LS") and not (vehicleName == "Police LV") and not (vehicleName == "Police SF") and not (vehicleName == "Police Ranger")  then
	if tonumber(getElementData(theVehicle, "faction")) == 1 or tonumber(getElementData(theVehicle, "faction") == 45) or tonumber(getElementData(theVehicle, "dbid") == 331) or tonumber(getElementData(theVehicle, "faction")) == 2 or getElementModel(theVehicle) == 481 or getElementModel(theVehicle) == 509 or getElementModel(theVehicle) == 510 then
		return
	else
		sendSpeedingNotification(theVehicle, speed, areaName .. " " .. direction)

		local teamPlayers = { }
		for a, b in ipairs(exports.factions:getPlayersInFaction(1)) do
			for _, itemRow in ipairs(exports['item-system']:getItems(b)) do
				local setIn = false
				if (not setIn) and (itemRow[1] == 6 and itemRow[2] > 0) then
					table.insert(teamPlayers, b)
					setIn = true
					break
				end
			end
		end
		for a, b in ipairs(exports.factions:getPlayersInFaction(59)) do
			for _, itemRow in ipairs(exports['item-system']:getItems(b)) do
				local setIn = false
				if (not setIn) and (itemRow[1] == 6 and itemRow[2] > 0) then
					table.insert(teamPlayers, b)
					setIn = true
					break
				end
			end
		end

		for key, value in ipairs(teamPlayers) do
			-- Any duty of the LSPD (1) or the sheriff's department (59)
			local dutyFaction = exports.factions:getCurrentFactionDuty(value)
			if dutyFaction == 1 or dutyFaction == 59 then
			local vehicleOfficerIsIn = getPedOccupiedVehicle(value)
			if vehicleOfficerIsIn then
					--local vehicleFaction = tonumber(getElementData(vehicleOfficerIsIn, "faction"))
					--if vehicleFaction and vehicleFaction == 1 or vehicleFaction == 2 then
							triggerClientEvent(value, "beep", value)
							outputChatBox("[RADIO] All units, we've got a traffic violation at the " .. areaName .. " speedcam.", value, 0, 210, 255)
							outputChatBox("[RADIO] The vehicle was a " .. vehicleColor(color1, color2) .. " " .. vehicleName .. " travelling at " .. tostring(math.ceil(speed)) .. " KM/H.", value, 0, 210, 255)
						if getElementData(theVehicle, "registered") == 1 and getElementData(theVehicle, "show_plate") == 1 and exports.vehicle:hasVehiclePlates( theVehicle ) then
							outputChatBox("[RADIO] The plates are '"..  getVehiclePlateText ( theVehicle ) .."' and the vehicle was heading " .. direction .. ".", value, 0, 210, 255)
						elseif getElementData(theVehicle, "registered") == 0 and getElementData(theVehicle, "show_plate") == 1 and exports.vehicle:hasVehiclePlates( theVehicle ) then
							outputChatBox("[RADIO] The vehicle is not registered and was heading " .. direction .. ".", value, 0, 210, 255)
						else
							outputChatBox("[RADIO] The vehicle has no plates and was heading " .. direction .. ".", value, 0, 210, 255)
						end
					--end
				end
			end
		end

		if vehicleID > 0 then
			local playerseen = -1
			if canCameraSee(theVehicle, thePlayer) then
				playerseen = getElementData(thePlayer, "dbid") or -1
			end
			
			dbExec(exports.mysql:getConn("mta"), "INSERT INTO `speedingviolations` (`carID`, `time`, `speed`, `area`, `personVisible`) VALUES (?, NOW(), ?, ?, ?)", vehicleID, tostring(math.ceil(speed)), areaName .. " " ..direction, playerseen)
		end
	end
end
