-- The photos of the interiors. Each one is only downloaded when somebody looks at it.

InteriorPictures = {}

local textures = {} -- by the number of the interior: the photo, or false while there is none

local function getPath(id)
	return "library/pictures/" .. id .. ".jpg"
end

-- Returns nothing while the photo is on its way, or if there is none.
function InteriorPictures.get(id)
	id = tonumber(id)
	if not InteriorList.hasPicture(id) then
		return
	end
	if textures[id] == nil then
		textures[id] = false
		downloadFile(getPath(id))
	end
	return textures[id] or nil
end

function InteriorPictures.release()
	for id, texture in pairs(textures) do
		if texture then
			destroyElement(texture)
		end
		textures[id] = nil
	end
end

addEventHandler("onClientFileDownloadComplete", resourceRoot, function(path, isDone)
	local id = tonumber(path:match("^library/pictures/(%d+)%.jpg$"))
	if isDone and id and textures[id] == false then
		textures[id] = dxCreateTexture(path, "dxt1", true, "clamp") or false
	end
end)
