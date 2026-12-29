--[[
	Cameras on the screen of the police computer. The mdc resource draws the picture in its own window, and this resource
	moves the camera of the game. Only LSPD members on duty can use it, the same as /checkcctv.
]]

-- The CCTVs, and then the drones, helicopters, body cams and dash cams. Nothing for somebody who can't use them.
function getPoliceCameras(player)
	if Cctv.canWatch(player) then
		return Cctv.getScreenList(), Cams.getPoliceList()
	end
end

function stopPoliceCamera(player)
	if Watching.isScreen(player) then
		Watching.stop(player)
	end
end

-- The camera is the ID of a CCTV or the element of another camera. Returns nothing, or why it isn't possible.
function watchPoliceCamera(player, camera)
	if not Cctv.canWatch(player) then
		return "Only on-duty LSPD members can use the cameras."
	end
	stopPoliceCamera(player)
	if isElement(camera) then
		return Cams.watch(player, camera, false, true)
	end
	return Cctv.watchOnScreen(player, camera)
end
