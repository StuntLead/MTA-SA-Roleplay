--[[
	Cameras on the screen of the police computer. The mdc resource gets the event "mdc:camera" with what is shown, or false
	when it stopped. It draws the picture, and tells with these functions what the player does.
]]

Screen = {}

function Screen.tell(info)
	if TruckWall.isSeated() then
		return TruckWall.onCamera(info) -- the big screen in the command truck
	end
	triggerEvent("mdc:camera", localPlayer, info)
end

-- x and y: how far to turn, 1 is the width of the picture. Only a CCTV can turn.
function turnPoliceCamera(x, y)
	if Cctv.isOnScreen() then
		Cctv.turn(x, y)
	end
end

-- direction: 1 to zoom in, -1 to zoom out
function zoomPoliceCamera(direction)
	if Cctv.isOnScreen() then
		Cctv.zoom(direction)
	elseif CamView.isOnScreen() then
		CamView.zoom(direction)
	end
end

-- Whether there is a picture already, and the zoom
function getPoliceCameraState()
	if Cctv.isOnScreen() then
		return true, Cctv.getZoom()
	elseif CamView.isOnScreen() then
		return CamView.isConnected(), 1 / CamView.getZoom()
	end
	return false, 1
end

-- When this resource stops, the picture is gone too.
addEventHandler("onClientResourceStop", resourceRoot, function()
	if CamView.isOnScreen() then
		Screen.tell(false)
	end
end)
