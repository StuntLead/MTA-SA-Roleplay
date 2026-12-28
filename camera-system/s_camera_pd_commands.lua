-- /togglespeedcam: law enforcement turns the speedcam whose area they are in off or on.
addCommandHandler("togglespeedcam", function(player)
	if getElementType(player) ~= "player" or getElementData(player, "loggedin") ~= 1 or not exports.factions:isInFactionType(player, 2) then
		return
	end

	local found = getSpeedcamsAt(player)
	if #found == 0 then
		outputChatBox("The system returns an error: No nearby speedcam found.", player, 255, 0, 0)
		return
	elseif #found > 1 then
		outputChatBox("The system returns an error: Too many speedcams near.", player, 255, 0, 0)
		return
	end

	local pronoun = getElementData(player, "gender") == 1 and "her" or "his"
	exports.global:sendLocalText(player, " *" .. getPlayerName(player):gsub("_", " ") .. " taps a few keys on " .. pronoun .. " mobile data computer.", 255, 51, 102)

	local camera = found[1]
	if not setSpeedcamEnabled(camera, not camera.enabled) then
		outputChatBox("The system returns an error: The speedcam did not respond.", player, 255, 0, 0)
	elseif camera.enabled then
		outputChatBox("The speedcam has been turned on.", player, 0, 255, 0)
	else
		outputChatBox("The speedcam has been turned off.", player, 0, 255, 0)
	end
end)
