--[[
	The showroom of Premium Cars and the VIP garage: the rooms, the sign on the wall, the cars on display and the lift.

	The cars on display only exist on this screen, so they cost the server nothing. The first one stands on the turning
	platform. While a customer designs a car (c_mall_designer.lua) they are gone, because it stands there instead.
]]

MallShowroom = {}

local ROOM = { "mall_premium_cars", 1169.32, -1440.08, 14.796 }
local GARAGE_MODEL, GARAGE_MIDDLE = "mall_garage", { 11, 13 }
local STORE, PLACES, GARAGE = Mall.CAR_STORE, Mall.SHOWROOM.places, Mall.GARAGE
local VIEW_DISTANCE, CAR_DISTANCE, SIGN_DISTANCE = 150, 45, 120
local SPIN = 10 -- degrees per second
local CAR_REACH, SELLER_REACH, LIFT_REACH = 4, 3, 2.2
local LIGHT_RADIUS, LIGHT_COLOR = 9, { 255, 244, 225 }

local textures, garageModel
local shown = {} -- by place: { vehicle, id }
local lights = {}
local sign -- { shader, picture, brightness }
local garage -- while one is in it: { room, lights, dimension, placed }
local isHidden = false

---- A car that only exists here

function MallShowroom.createCar(model, x, y, z, rotation)
	local vehicle = createVehicle(model, x, y, z + 0.8, 0, 0, rotation)
	if vehicle then
		setElementData(vehicle, "dbid", -1, false) -- other scripts expect one
		setElementFrozen(vehicle, true)
		setVehicleDamageProof(vehicle, true)
		setVehicleLocked(vehicle, true)
	end
	return vehicle
end

-- Puts it on its wheels, as soon as the model is there. Returns whether that is done.
function MallShowroom.settle(vehicle, x, y, z)
	local height = isElementStreamedIn(vehicle) and getElementDistanceFromCentreOfMassToBaseOfModel(vehicle)
	if not height or height <= 0 then
		return false
	end
	setElementPosition(vehicle, x, y, z + height)
	return true
end

---- The cars on display

local function removeCar(place)
	if shown[place] then
		destroyElement(shown[place].vehicle)
		shown[place] = nil
	end
end

local function updateCars(isClose)
	local wanted = {}
	if isClose and not isHidden then
		for _, car in ipairs(Mall.getCars()) do
			wanted[car.place] = car
		end
	end
	for number, place in ipairs(PLACES) do
		local car, old = wanted[number], shown[number]
		if old and (not car or car.id ~= old.id or car.model ~= old.model) then
			removeCar(number)
		end
		if car and not shown[number] then
			local vehicle = MallShowroom.createCar(car.model, place[1], place[2], place[3], place[4])
			if vehicle then
				local color = Mall.CAR_COLORS[place[5]]
				setVehicleColor(vehicle, color[1], color[2], color[3], color[1], color[2], color[3])
				shown[number] = { vehicle = vehicle, id = car.id, model = car.model }
			end
		end
		local entry = shown[number]
		if entry and not entry.isSettled then
			entry.isSettled = MallShowroom.settle(entry.vehicle, place[1], place[2], place[3])
		end
	end
end

function MallShowroom.setHidden(hide)
	isHidden = hide
	updateCars(not hide)
end

addEventHandler("onClientPreRender", root, function()
	if shown[1] then
		setElementRotation(shown[1].vehicle, 0, 0, (PLACES[1][4] + getTickCount() / 1000 * SPIN) % 360)
	end
end)

---- The logo on the wall, in both rooms

local function drawSign()
	MallTools.getLogo(STORE) -- before drawing starts, because loading a big one draws too
	local picture = MallTools.drawTexture(512, 256, function()
		dxDrawRectangle(0, 0, 512, 256, tocolor(14, 14, 16))
		if not MallTools.drawLogo(STORE, 46, 23, 420, 210, MallPanel.WHITE) then
			MallTools.drawText(MallTools.toUpper(Mall.STORES[STORE].boutique), 46, 23, 420, 210, tocolor(245, 245, 245), 40)
		end
	end)
	sign = sign or { shader = MallTools.createPictureShader("bag-picture.fx", "vb_logo" .. STORE) }
	if picture and sign.shader then
		dxSetShaderValue(sign.shader, "gPicture", picture)
		if isElement(sign.picture) then
			destroyElement(sign.picture)
		end
		sign.picture = picture
	end
	sign.isDrawn, sign.brightness = true, nil
end

local function updateSign()
	if not sign or not sign.isDrawn then
		drawSign()
	end
	local brightness = garage and 1 or MallBags.getShopBrightness()
	if sign.shader and sign.brightness ~= brightness then
		sign.brightness = brightness
		dxSetShaderValue(sign.shader, "brightness", brightness)
	end
end

addEventHandler("mall:picturesChanged", resourceRoot, function(name)
	if sign and name == Mall.getPictureName(STORE) then
		sign.isDrawn = false
	end
end)

---- Light at night

local function setLights(list, positions, isOn, dimension, interior)
	for index, position in ipairs(positions) do
		if isOn and not list[index] then
			local light = createLight(0, position[1], position[2], position[3], LIGHT_RADIUS, unpack(LIGHT_COLOR))
			setElementDimension(light, dimension or 0)
			setElementInterior(light, interior or 0)
			list[index] = light
		elseif not isOn and list[index] then
			destroyElement(list[index])
			list[index] = nil
		end
	end
end

---- The garage

local function leaveGarage()
	setLights(garage.lights, garage.lamps, false)
	destroyElement(garage.room)
	garage = nil
end

local function enterGarage(dimension)
	local x, y, z = Mall.getGaragePosition(unpack(GARAGE_MIDDLE))
	local room = garageModel and MallTools.placeModel(garageModel, x, y, z)
	if not room then
		return
	end
	setElementInterior(room, GARAGE.interior)
	setElementDimension(room, dimension)
	garage = { room = room, dimension = dimension, lights = {}, lamps = {}, placed = {} }
	for index, lamp in ipairs(GARAGE.lamps) do
		garage.lamps[index] = { Mall.getGaragePosition(unpack(lamp)) }
	end
	setLights(garage.lights, garage.lamps, true, dimension, GARAGE.interior)
end

-- A car stands there with the handbrake on, so it doesn't fall onto its wheels by itself.
local function settleCars()
	for _, vehicle in ipairs(getElementsByType("vehicle", root, true)) do
		if getElementDimension(vehicle) == garage.dimension and Mall.isInGarage(vehicle) and not garage.placed[vehicle] and not getVehicleController(vehicle) then
			local x, y = getElementPosition(vehicle)
			garage.placed[vehicle] = MallShowroom.settle(vehicle, x, y, GARAGE.z + 0.05) or nil
		end
	end
end

local function updateGarage()
	local isInside = Mall.isInGarage(localPlayer)
	if garage and (not isInside or garage.dimension ~= getElementDimension(localPlayer)) then
		leaveGarage()
	end
	if isInside and not garage then
		enterGarage(getElementDimension(localPlayer))
	end
	if not garage then
		return
	end
	settleCars()
	local x, y, z = getElementPosition(localPlayer)
	local vehicle = getPedOccupiedVehicle(localPlayer)
	if z < GARAGE.z - 1 and not vehicle then -- the room wasn't there yet when they came in
		setElementPosition(localPlayer, Mall.getGaragePosition(unpack(GARAGE.lift)))
	elseif vehicle and getVehicleController(vehicle) == localPlayer and y - GARAGE.y < GARAGE.door[2] and math.abs(x - GARAGE.x - GARAGE.door[1]) < 4 then
		if getTickCount() > (garage.nextTry or 0) then
			garage.nextTry = getTickCount() + 4000
			triggerServerEvent("mall:garage:leave", resourceRoot)
		end
	end
end

---- E

MallPrompt.add(function(x, y, z, store)
	if garage then
		local liftX, liftY, liftZ = Mall.getGaragePosition(unpack(GARAGE.lift))
		if getDistanceBetweenPoints2D(x, y, liftX, liftY) < LIFT_REACH then
			return { liftX, liftY + 1, liftZ + 0.6, text = "Lift to the showroom", action = function() triggerServerEvent("mall:lift", resourceRoot) end }
		end
		return
	elseif store ~= STORE then
		return
	end
	local liftX, liftY, liftZ = unpack(Mall.SHOWROOM.lift)
	if getDistanceBetweenPoints2D(x, y, liftX, liftY) < LIFT_REACH then
		return { liftX + 1, liftY, liftZ + 0.6, text = "Lift to the VIP garage", action = function() triggerServerEvent("mall:lift", resourceRoot) end }
	end
	local name, _, sellerX, sellerY, sellerZ = unpack(Mall.SHOWROOM.seller)
	if getDistanceBetweenPoints2D(x, y, sellerX, sellerY) < SELLER_REACH then
		return { sellerX, sellerY, sellerZ + 0.4, text = "Talk to " .. name, action = function() MallDesigner.open() end }
	end
	local best, found = CAR_REACH
	for number, entry in pairs(shown) do
		local place, car = PLACES[number], Mall.getCar(entry.id)
		local distance = getDistanceBetweenPoints2D(x, y, place[1], place[2])
		if car and distance < best then
			best = distance
			local price = car.stock > 0 and MallTools.formatMoney(car.price) or "sold out"
			found = { place[1], place[2], place[3] + 1.5, text = car.name .. ", " .. price, action = function() MallDesigner.open(car.id) end }
		end
	end
	return found
end)

---- Start

local function update()
	updateGarage()
	local x, y, z = getCameraMatrix()
	local isOutside = getElementDimension(localPlayer) == 0 and getElementInterior(localPlayer) == 0
	local distance = isOutside and getDistanceBetweenPoints3D(x, y, z, ROOM[2], ROOM[3], ROOM[4]) or math.huge
	updateCars(distance < CAR_DISTANCE)
	setLights(lights, Mall.SHOWROOM.lamps, distance < CAR_DISTANCE and MallBags.getNight() > 0)
	if garage or distance < SIGN_DISTANCE then
		updateSign()
	end
end

addEventHandler("onClientResourceStart", resourceRoot, function()
	textures = engineLoadTXD("mall/models/premium.txd")
	local model = MallTools.loadModel(ROOM[1], textures, { distance = VIEW_DISTANCE })
	if model then
		MallTools.placeModel(model, ROOM[2], ROOM[3], ROOM[4])
	end
	garageModel = MallTools.loadModel(GARAGE_MODEL, textures, { distance = VIEW_DISTANCE })
	setTimer(update, 250, 0)
end)
