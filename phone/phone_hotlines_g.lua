-- Numbers that work like a hotline, but that are not in the Hotlines app because they are secret.
-- They must be lower than the numbers of new phones, those start at 311111.
local secretLines = { stevie = 201483 }
local secretNames = { [secretLines.stevie] = "Stevie" }

function getSecretLine(key)
	return secretLines[key]
end

function getHotlines()
	return getElementData(resourceRoot, "hotlines:names") or {}
end

function getHotlineName(number)
	for _, v in ipairs(getHotlines()) do
		if v[2] == tonumber(number) then
			return v[1]
		end
	end
	return secretNames[tonumber(number)]
end

function isNumberAHotline(number)
	return getHotlineName(number) ~= nil
end
