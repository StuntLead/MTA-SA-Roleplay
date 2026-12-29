--[[
	The screen of the cinema: three own films that never end, or a page or video from the internet.
]]

local SCREEN = { x = 1399.36, y = -733.6, top = 96.3, bottom = 92.65, width = 8.7 }
local DISTANCE = 32
local BROWSER_WIDTH, BROWSER_HEIGHT = 1280, 540
local VOLUME_DISTANCE = 26

local film = 0
local link = ""
local material
local browser

local function stop()
	if isElement(material) then
		destroyElement(material)
	end
	if isElement(browser) then
		destroyElement(browser)
	end
	material, browser = nil, nil
end

local function openLink(url)
	local domain = url:match("^https?://([^/:]+)")
	browser = createBrowser(BROWSER_WIDTH, BROWSER_HEIGHT, false, false)
	if not browser or not domain then
		return
	end
	addEventHandler("onClientBrowserCreated", browser, function()
		local own = source
		local function load()
			if isElement(own) then
				loadBrowserURL(own, url)
			end
		end
		if isBrowserDomainBlocked(domain) then
			requestBrowserDomains({ domain }, false, function(isAccepted)
				if isAccepted then
					load()
				end
			end)
		else
			load()
		end
	end)
end

local function getDistance()
	local x, y, z = getCameraMatrix()
	return getDistanceBetweenPoints3D(x, y, z, SCREEN.x, SCREEN.y, SCREEN.bottom)
end

local function update()
	local state = Mansion.getState()
	local wanted = Mansion.isNear() and getDistance() < DISTANCE and state.film or 0
	if wanted == film and (wanted ~= Mansion.LINK or state.link == link) then
		return
	end
	stop()
	film, link = wanted, state.link
	if film == Mansion.LINK then
		if link ~= "" then
			openLink(link)
		end
	elseif film > 0 then
		material = dxCreateShader("mansion/shaders/film" .. film .. ".fx")
	end
end
setTimer(update, 700, 0)

addEventHandler("onClientPreRender", root, function()
	local picture = isElement(material) and material or isElement(browser) and browser
	if not picture then
		return
	end
	if picture == browser then
		setBrowserVolume(browser, math.max(0, math.min(1 - getDistance() / VOLUME_DISTANCE, 1)))
	end
	dxDrawMaterialLine3D(SCREEN.x, SCREEN.y, SCREEN.top, SCREEN.x, SCREEN.y, SCREEN.bottom, picture, SCREEN.width, tocolor(255, 255, 255), false,
		SCREEN.x - 5, SCREEN.y, (SCREEN.top + SCREEN.bottom) / 2)
end)
