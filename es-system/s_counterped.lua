-- Everybody in the factions of the hospital.
function getMedics()
	local medics = {}
	for _, faction in ipairs(LSES.FACTIONS) do
		if exports.factions:getFactionFromID(faction) then
			for _, player in ipairs(exports.factions:getPlayersInFaction(faction)) do
				if faction == LSES.FACTIONS[1] or not exports.factions:isPlayerInFaction(player, LSES.FACTIONS[1]) then
					table.insert(medics, player)
				end
			end
		end
	end
	return medics
end

function tellMedics(message)
	for _, player in ipairs(getMedics()) do
		outputChatBox("[RADIO] " .. message, player, 245, 40, 135)
	end
end

addEvent("lses:ped:start", true)
function lsesPedStart(pedName)
	exports['global']:sendLocalText(client, pedName.." says: Hello, how can I help you today?", 255, 255, 255, 10)
end
addEventHandler("lses:ped:start", getRootElement(), lsesPedStart)

addEvent("lses:ped:help", true)
function lsesPedHelp(pedName)
	exports['global']:sendLocalText(client, pedName.." says: Really?! One moment!", 255, 255, 255, 10)
	exports['global']:sendLocalText(client, pedName.." [RADIO]: Someone needs assistance at the hospital reception!", 255, 255, 255, 10)
	for key, value in ipairs( getMedics() ) do
		outputChatBox("[RADIO] This is dispatch, we've got an incident, over.", value, 0, 183, 239)
		outputChatBox("[RADIO] Situation: Someone needs assistance!, over.  ((" .. getPlayerName(client):gsub("_"," ") .. "))", value, 0, 183, 239)
		outputChatBox("[RADIO] Location: All Saints General Hospital, at the reception desk, over.", value, 0, 183, 239)
	end
end
addEventHandler("lses:ped:help", getRootElement(), lsesPedHelp)

addEvent("lses:ped:appointment", true)
function lsesPedAppointment(pedName)
	exports['global']:sendLocalText(client, pedName.." says: I'll notify who I can, please take a seat while waiting.", 255, 255, 255, 10)
	for key, value in ipairs( getMedics() ) do
		outputChatBox("[RADIO] Reception here, we've got someone here for an appointment, over. ((" .. getPlayerName(client):gsub("_"," ") .. "))", value, 0, 183, 239)
		outputChatBox("[RADIO] Location: All Saints General, at the reception desk, over.", value, 0, 183, 239)
	end
end
addEventHandler("lses:ped:appointment", getRootElement(), lsesPedAppointment)

local lastCall

function pedOutputChat(ped, chat, text, theClient, language)
	if not ped then return end
	if not client then client = theClient end
	if not client then return end
	if not tonumber(language) then language = 1 end
	if chat == "me" then
		local name = getElementData(ped, "name") or exports.global:getPlayerName(ped)
		local message = tostring(text)
		exports.global:sendLocalText(client, " *"..string.gsub(name, "_", " ")..( message:sub(1, 1) == "'" and "" or " ")..message, 255, 51, 102)
	elseif chat == "hospitalpa" then
		local name = getElementData(ped, "name") or exports.global:getPlayerName(ped)
		local message = tostring(text)
		exports['chat-system']:radio(ped, -5, message, chat)
		-- the speakers only reach who is in the hospital
		if not lastCall or getTickCount() - lastCall > 30000 then
			lastCall = getTickCount()
			tellMedics("Somebody needs help at the reception of All Saints General Hospital.")
		end
	else
		exports['chat-system']:localIC(ped, tostring(text), language)
	end
end
addEvent("lses:ped:outputchat", true)
addEventHandler("lses:ped:outputchat", getResourceRootElement(), pedOutputChat)