--[[
	Injuries and how medics treat them. Every injury needs its own treatment in the right room:

		gunshot   surgery in an operating room
		fracture  an X-ray first, then a cast
		cut       stitches
		burn      ointment
		bruise    a bandage, also outside of the hospital

	The server decides which actions a medic has, the window of c_medical.lua only shows them. Without a medic on duty the
	doctor in the emergency room does all of it at once, for a higher price.
]]

local REACH = 3 -- metres between a medic and the patient
local FIRST_AID_KIT = 70
local SERIOUS_LOSS = 15 -- a hit that takes this much health breaks something
local MIN_LOSS = 3
local TORSO = 3
local MAX_WOUNDS = 6
local TREATED_HEALTH = 60
local STABLE_HEALTH = 40

local BEDSIDE = { "emergency", "xray", "or1", "or2", "room1", "room2", "room3", "room4", "room5", "room6", "icu" }
local OPERATING = { "or1", "or2" }

local WOUNDS = {
	gunshot = { name = "Gunshot wound", action = "Operate", did = "removed the bullet in an operation", seconds = 20, rooms = OPERATING, where = "an operating room", isSerious = true },
	fracture = { name = "Broken bone", action = "Put on a cast", did = "put on a cast", seconds = 10, rooms = BEDSIDE, where = "the hospital", needsXray = true, isSerious = true },
	cut = { name = "Deep cut", action = "Stitch the cut", did = "stitched the cut", seconds = 8, rooms = BEDSIDE, where = "the hospital" },
	burn = { name = "Burn", action = "Treat the burn", did = "treated the burn with ointment", seconds = 8, rooms = BEDSIDE, where = "the hospital" },
	bruise = { name = "Bruises", action = "Put on a bandage", did = "put on a bandage", seconds = 5 },
}
local ORDER = { "gunshot", "fracture", "cut", "burn", "bruise" }

local PARTS = { [3] = "chest", [4] = "hip", [5] = "left arm", [6] = "right arm", [7] = "left leg", [8] = "right leg", [9] = "head" }

local WEAPONS = { -- what isn't here only bruises, or breaks something when it hits hard
	[4] = "cut", [8] = "cut", [9] = "cut", [16] = "burn", [18] = "burn", [19] = "burn", [35] = "burn", [36] = "burn",
	[37] = "burn", [39] = "burn", [51] = "burn", [59] = "burn", [63] = "burn",
}
local HARMLESS = { [17] = true, [41] = true, [42] = true, [43] = true, [53] = true } -- gas, sprays, drowning

local DOCTOR = { name = "Dr. Emily Hart", basePrice = 500, woundPrice = 500, seconds = 15, distance = 4, x = 1143.5, y = -1378.6, z = 1011 }

local wounds = {} -- [player] = { { kind = , part = }, ... }
local isExamined, isXrayed = {}, {} -- [player] = true
local treatments = {} -- [patient] = { medic = , timer = }
local isShocked = {} -- [player] = true, they keep their wounds when the defibrillator brings them back

local function getName(player)
	return (exports.global:getPlayerName(player):gsub("_", " "))
end

-- INJURIES

local function getKind(weapon, part, loss)
	if weapon and weapon >= 22 and weapon <= 38 and not WEAPONS[weapon] then
		return "gunshot"
	end
	if WEAPONS[weapon] then
		return WEAPONS[weapon]
	end
	return loss >= SERIOUS_LOSS and "fracture" or "bruise"
end

local function forget(player)
	wounds[player], isExamined[player], isXrayed[player] = nil, nil, nil
end

function addWound(player, kind, part)
	local list = wounds[player] or {}
	wounds[player] = list
	for _, wound in ipairs(list) do
		if wound.kind == kind and wound.part == part then
			return
		end
	end
	if #list < MAX_WOUNDS then
		table.insert(list, { kind = kind, part = part })
		isExamined[player] = nil
		if WOUNDS[kind].needsXray then
			isXrayed[player] = nil
		end
	end
end

function getWounds(player)
	return wounds[player] or {}
end

function hasSeriousWound(player)
	for _, wound in ipairs(getWounds(player)) do
		if WOUNDS[wound.kind].isSerious then
			return true
		end
	end
	return false
end

-- A hit that leaves a wound for the medics, or nothing at all when it was too light.
function addWoundOfHit(player, weapon, part, loss)
	if not LSES.isBuilt() or not weapon or not loss or loss < MIN_LOSS or HARMLESS[weapon] then
		return
	end
	if part == TORSO and getPedArmor(player) > 0 then
		return -- the armor took it
	end
	addWound(player, getKind(weapon, part, loss), PARTS[part] and part or TORSO)
end

addEventHandler("onPlayerDamage", root, function(attacker, weapon, part, loss)
	if getElementData(source, "paintball") == 2 then
		return
	end
	if weapon == 24 and attacker and getElementData(attacker, "deaglemode") == 0 then
		return -- a taser
	end
	addWoundOfHit(source, weapon, part, loss)
end)

addEventHandler("onPlayerSpawn", root, function()
	if isShocked[source] then
		isShocked[source] = nil
	else
		forget(source)
	end
end)

-- /heal, the end of a treatment, and whatever the staff uses.
addEventHandler("onPlayerHeal", root, function()
	forget(source)
end)

addEventHandler("onPlayerQuit", root, function()
	forget(source)
	isShocked[source] = nil
	stopTreatment(source)
	for patient, treatment in pairs(treatments) do
		if treatment.medic == source then
			stopTreatment(patient)
		end
	end
end)

-- WHAT A MEDIC CAN DO

local function isInRoom(player, rooms)
	if not rooms then
		return true
	end
	local id = Hospital.getRoom(player)
	for _, room in ipairs(rooms) do
		if room == id then
			return true
		end
	end
	return false
end

local function findWound(player, kind)
	for index, wound in ipairs(getWounds(player)) do
		if wound.kind == kind then
			return index, wound
		end
	end
end

local function getActions(patient)
	local actions = {}
	local function add(id, label, problem)
		table.insert(actions, { id = id, label = label, problem = problem or false })
	end

	if isPedDead(patient) then
		add("defibrillator", "Use the defibrillator")
		return actions
	end
	local bed = getBedOf(patient)
	local room = Hospital.getRoom(patient)
	if not isExamined[patient] then
		add("examine", "Examine")
	else
		if findWound(patient, "fracture") and not isXrayed[patient] then
			add("xray", "Take an X-ray", (room ~= "xray" or not bed) and "The patient has to lie in the X-ray room." or nil)
		end
		for _, kind in ipairs(ORDER) do
			if findWound(patient, kind) then
				local wound = WOUNDS[kind]
				local problem
				if wound.needsXray and not isXrayed[patient] then
					problem = "Take an X-ray first."
				elseif not isInRoom(patient, wound.rooms) or (wound.rooms and not bed) then
					problem = "The patient has to lie on a bed in " .. wound.where .. "."
				end
				add("treat:" .. kind, wound.action, problem)
			end
		end
	end
	if not Hospital.isInside(patient) and (hasSeriousWound(patient) or getElementHealth(patient) < STABLE_HEALTH) then
		add("stabilize", "Stabilize (first aid kit)")
	end
	if bed then
		if room ~= "xray" and findWound(patient, "fracture") and not isXrayed[patient] then
			add("move:xray", "Take to the X-ray room")
		end
		if not Hospital.isOperatingRoom(room) and findWound(patient, "gunshot") then
			add("move:or", "Take to an operating room")
		end
		if not Hospital.isPatientRoom(room) then
			add("move:room", "Take to a patient room")
		end
	end
	for _, medicine in ipairs(Medicine.LIST) do
		if medicine.needsPrescription then
			add("prescribe:" .. medicine.name, "Prescribe " .. medicine.name:lower())
		end
	end
	add("file", "Open the patient file")
	return actions
end

function describeWounds(patient)
	local lines = {}
	for _, wound in ipairs(getWounds(patient)) do
		table.insert(lines, WOUNDS[wound.kind].name .. ", " .. PARTS[wound.part])
	end
	return lines
end

local function sendState(medic, patient, isUpdate)
	local _, room = Hospital.getRoom(patient)
	triggerClientEvent(medic, "medical:state", resourceRoot, patient, {
		name = getName(patient),
		health = isPedDead(patient) and 0 or math.ceil(getElementHealth(patient)),
		isDead = isPedDead(patient),
		room = room or false,
		isExamined = isExamined[patient] == true or isPedDead(patient),
		wounds = isExamined[patient] and describeWounds(patient) or {},
		actions = getActions(patient),
	}, isUpdate == true)
end

local function isNear(medic, patient)
	local x, y, z = getElementPosition(patient)
	return LSES.isWithin(medic, x, y, z, REACH, getElementInterior(patient), getElementDimension(patient))
end

local function canTreat(medic, patient)
	return isElement(patient) and getElementType(patient) == "player" and patient ~= medic and getElementData(patient, "loggedin") == 1
		and getElementData(medic, "loggedin") == 1 and not isPedDead(medic) and LSES.isMedic(medic) and isNear(medic, patient)
end

-- DOING IT

function stopTreatment(patient)
	local treatment = treatments[patient]
	if not treatment then
		return
	end
	treatments[patient] = nil
	if isTimer(treatment.timer) then
		killTimer(treatment.timer)
	end
	for _, player in ipairs({ patient, treatment.medic }) do
		if isElement(player) then
			triggerClientEvent(player, "medical:progress", resourceRoot, false)
		end
	end
	if isElement(treatment.medic) then
		exports.global:removeAnimation(treatment.medic)
	end
end

-- Who paid the doctor can't walk away before the treatment is done.
function isTreatedByDoctor(player)
	return treatments[player] ~= nil and not treatments[player].medic
end

-- medic can be missing, for the doctor of the server.
local function startTreatment(medic, patient, text, seconds, sound, onDone)
	stopTreatment(patient)
	local treatment = { medic = medic }
	treatments[patient] = treatment
	treatment.timer = setTimer(function()
		if treatments[patient] ~= treatment then
			return
		end
		local isPossible = isElement(patient) and (not medic or (isElement(medic) and canTreat(medic, patient)))
		stopTreatment(patient)
		if isPossible then
			onDone()
		end
	end, seconds * 1000, 1)
	for _, player in ipairs({ patient, medic }) do
		triggerClientEvent(player, "medical:progress", resourceRoot, text, seconds, sound)
	end
	if medic then
		exports.global:applyAnimation(medic, "CASINO", "Roulette_loop", -1, true, false, false)
	end
end

local function finishPatient(patient)
	if #getWounds(patient) > 0 then
		return
	end
	triggerEvent("onPlayerHeal", patient, true)
	setElementHealth(patient, math.max(TREATED_HEALTH, getElementHealth(patient)))
	startRecovery(patient)
	local isResting = Hospital.isPatientRoom(Hospital.getRoom(patient))
	outputChatBox(isResting and "All your injuries are treated. Rest here until you are healthy."
		or "All your injuries are treated. Rest in a patient room on the first floor to get healthy.", patient, 0, 255, 0)
end

local function removeWounds(patient, kind)
	for index = #getWounds(patient), 1, -1 do
		if wounds[patient][index].kind == kind then
			table.remove(wounds[patient], index)
		end
	end
end

-- Medicine can heal small injuries too.
function healWound(patient, kind)
	if findWound(patient, kind) then
		removeWounds(patient, kind)
		if #getWounds(patient) == 0 then
			forget(patient)
		end
	end
end

local actions = {}

function actions.examine(medic, patient)
	startTreatment(medic, patient, "Examining the patient", 5, false, function()
		isExamined[patient] = true
		local lines = describeWounds(patient)
		triggerEvent("sendAme", medic, "examines " .. getName(patient) .. ".")
		addRecord(patient, "examination", #lines > 0 and table.concat(lines, "; ") or "No injuries found", medic)
		sendState(medic, patient, true)
	end)
end

function actions.xray(medic, patient)
	startTreatment(medic, patient, "Taking an X-ray", 7, "xray", function()
		isXrayed[patient] = true
		local _, wound = findWound(patient, "fracture")
		local part = wound and PARTS[wound.part] or "chest"
		addRecord(patient, "x-ray", "Broken bone, " .. part, medic)
		for _, player in ipairs({ patient, medic }) do
			triggerClientEvent(player, "medical:xray", resourceRoot, getName(patient), part)
		end
		sendState(medic, patient, true)
	end)
end

function actions.treat(medic, patient, kind)
	local wound = WOUNDS[kind]
	startTreatment(medic, patient, wound.action, wound.seconds, kind == "gunshot" and "surgery" or false, function()
		local lines = {}
		for _, one in ipairs(getWounds(patient)) do
			if one.kind == kind then
				table.insert(lines, PARTS[one.part])
			end
		end
		removeWounds(patient, kind)
		triggerEvent("sendAme", medic, wound.did .. ".")
		addRecord(patient, "treatment", wound.name .. " (" .. table.concat(lines, ", ") .. "): " .. wound.did, medic)
		outputChatBox(getName(medic) .. " " .. wound.did .. ".", patient, 0, 255, 0)
		finishPatient(patient)
		sendState(medic, patient, true)
	end)
end

function actions.stabilize(medic, patient)
	local hasKit, slot, uses = exports.global:hasItem(medic, FIRST_AID_KIT)
	if not hasKit then
		outputChatBox("You need a first aid kit for that.", medic, 255, 0, 0)
		return
	end
	startTreatment(medic, patient, "Stopping the bleeding", 6, false, function()
		if (tonumber(uses) or 1) > 1 then
			exports["item-system"]:updateItemValue(medic, slot, uses - 1)
		else
			exports.global:takeItem(medic, FIRST_AID_KIT, uses)
		end
		stabilizePatient(patient)
		triggerEvent("sendAme", medic, "stabilizes " .. getName(patient) .. ".")
		addRecord(patient, "first aid", "Stabilized on the spot", medic)
		sendState(medic, patient, true)
	end)
end

function actions.move(medic, patient, target)
	local rooms = target == "xray" and { "xray" } or target == "or" and OPERATING
		or { "room1", "room2", "room3", "room4", "room5", "room6", "icu" }
	local bed = findFreeBed(rooms)
	if not bed then
		outputChatBox("There is no free bed.", medic, 255, 0, 0)
		return
	end
	stopTreatment(patient)
	triggerEvent("sendAme", medic, "takes " .. getName(patient) .. " to another room.")
	for _, player in ipairs({ patient, medic }) do
		fadeCamera(player, false, 0.5)
	end
	setTimer(function()
		local place = Hospital.BEDS[bed]
		if isElement(patient) and isElement(medic) and canTreat(medic, patient) and getBedOf(patient) and layInBed(patient, bed) then
			-- beside the bed, in front of its foot
			setElementPosition(medic, place.x + place.footX * 1.6, place.y + place.footY * 1.6, place.z - 0.5)
			setTimer(sendState, 200, 1, medic, patient, true)
		end
		for _, player in ipairs({ patient, medic }) do
			if isElement(player) then
				fadeCamera(player, true, 1)
			end
		end
	end, 700, 1)
end

function actions.prescribe(medic, patient, name)
	local medicine = Medicine.find(name)
	if not medicine or not medicine.needsPrescription then
		return
	end
	addPrescription(patient, medicine.name, medic)
	triggerEvent("sendAme", medic, "writes a prescription for " .. getName(patient) .. ".")
	outputChatBox("You prescribed " .. medicine.name:lower() .. ".", medic, 0, 255, 0)
	outputChatBox(getName(medic) .. " prescribed " .. medicine.name:lower() .. " for you. You can buy it at the pharmacy of the hospital.", patient, 0, 255, 0)
end

function actions.file(medic, patient)
	sendPatientFile(medic, getElementData(patient, "dbid"))
end

function actions.defibrillator(medic, patient)
	defibrillate(medic, patient)
end

-- What first aid on the street can do: the patient stays alive, but still has to go to the hospital.
function stabilizePatient(patient)
	setElementHealth(patient, math.max(STABLE_HEALTH, getElementHealth(patient)))
	triggerEvent("onPlayerStabilize", patient)
	outputChatBox("You are stable now, but your injuries have to be treated in the hospital.", patient, 255, 194, 14)
end

addEvent("medical:open", true)
addEventHandler("medical:open", resourceRoot, function(patient)
	if canTreat(client, patient) then
		sendState(client, patient)
	end
end)

addEvent("medical:do", true)
addEventHandler("medical:do", resourceRoot, function(patient, id)
	if type(id) ~= "string" then
		return
	end
	if not canTreat(client, patient) then
		outputChatBox("The patient is too far away.", client, 255, 0, 0)
		return
	end
	if treatments[patient] then
		outputChatBox("Somebody treats this patient already.", client, 255, 0, 0)
		return
	end
	for _, action in ipairs(getActions(patient)) do
		if action.id == id then
			if action.problem then
				outputChatBox(action.problem, client, 255, 0, 0)
			else
				local name, value = id:match("^([^:]+):?(.*)$")
				actions[name](client, patient, value)
			end
			return
		end
	end
end)

-- Used by the defibrillator, right before the player spawns again.
function keepWounds(player)
	isShocked[player] = true
end

-- THE DOCTOR OF THE SERVER

local function isMedicOnDuty()
	for _, player in ipairs(getElementsByType("player")) do
		if getElementData(player, "loggedin") == 1 then
			local duty = exports.factions:getCurrentFactionDuty(player)
			for _, faction in ipairs(LSES.FACTIONS) do
				if duty == faction then
					return true
				end
			end
		end
	end
	return false
end

local function getDoctorPrice(player)
	return DOCTOR.basePrice + DOCTOR.woundPrice * #getWounds(player)
end

local function isAtDoctor(player)
	return LSES.isWithin(player, DOCTOR.x, DOCTOR.y, DOCTOR.z, DOCTOR.distance, Hospital.INTERIOR, Hospital.DIMENSION) and not isPedDead(player)
end

local function doctorSays(player, text)
	exports.global:sendLocalText(player, DOCTOR.name .. " says: " .. text, 255, 255, 255, 10)
end

addEvent("hospital:doctor:talk", true)
addEventHandler("hospital:doctor:talk", resourceRoot, function()
	if not isAtDoctor(client) then
		return
	end
	if #getWounds(client) == 0 and getElementHealth(client) >= 95 then
		doctorSays(client, "You look healthy to me. Take care of yourself!")
	elseif isMedicOnDuty() then
		doctorSays(client, "One of our medics is on duty and will treat you. Please lie down on a free bed.")
		tellMedics(getName(client) .. " needs treatment in the emergency room of the hospital.")
	else
		triggerClientEvent(client, "hospital:doctor:offer", resourceRoot, getDoctorPrice(client), describeWounds(client))
	end
end)

addEvent("hospital:doctor:accept", true)
addEventHandler("hospital:doctor:accept", resourceRoot, function()
	local player = client
	if not isAtDoctor(player) or treatments[player] or isMedicOnDuty() then
		return
	end
	if #getWounds(player) == 0 and getElementHealth(player) >= 95 then
		return
	end
	local bed = findFreeBed(findWound(player, "gunshot") and { "or1", "or2", "emergency" } or { "emergency", "or1", "or2" })
	if not bed then
		doctorSays(player, "All beds are taken right now. Please wait a moment.")
		return
	end
	local price = getDoctorPrice(player)
	if not exports.global:takeMoney(player, price) then
		doctorSays(player, "That costs $" .. exports.global:formatMoney(price) .. ". You don't have that much with you.")
		return
	end
	exports.global:giveMoney(exports.factions:getFactionFromID(LSES.FIRE_FACTION), price)
	exports.logs:dbLog(player, 35, player, "TREATED BY THE DOCTOR FOR $" .. price)

	layInBed(player, bed)
	startTreatment(nil, player, DOCTOR.name .. " treats you", DOCTOR.seconds, "surgery", function()
		local lines = describeWounds(player)
		addRecord(player, "treatment", (#lines > 0 and table.concat(lines, "; ") or "General treatment") .. " ($" .. price .. ")", DOCTOR.name)
		triggerEvent("onPlayerHeal", player, true)
		setElementHealth(player, 100)
		leaveBed(player)
		outputChatBox(DOCTOR.name .. " treated all your injuries for $" .. exports.global:formatMoney(price) .. ".", player, 0, 255, 0)
	end)
end)
