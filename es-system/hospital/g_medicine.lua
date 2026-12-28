--[[
	The medicine of the pharmacy. A package is the item "Prescription Bottle", with the name and what is left as its value:
	"Painkillers (6)".
]]

Medicine = {
	ITEM = 132,
	LIST = {
		{ name = "Painkillers", price = 30, amount = 6, health = 5, max = 70, pause = 60, text = "A little health at once, up to 70 %" },
		{ name = "Burn cream", price = 40, amount = 3, health = 10, max = 80, pause = 60, wound = "burn", text = "Heals burns" },
		{ name = "Antibiotics", price = 90, amount = 6, health = 20, max = 100, pause = 90, seconds = 60, needsPrescription = true, text = "20 % health in one minute, up to 100 %" },
		{ name = "Morphine", price = 150, amount = 3, health = 25, max = 100, pause = 180, needsPrescription = true, isStrong = true, text = "25 % health at once, and you can walk and run with broken legs for two minutes" },
	},
}

function Medicine.find(name)
	for _, medicine in ipairs(Medicine.LIST) do
		if medicine.name == name then
			return medicine
		end
	end
end

function Medicine.getValue(medicine, amount)
	return ("%s (%d)"):format(medicine.name, amount)
end

-- The medicine in a package, and how much is left.
function Medicine.read(value)
	local name, amount = tostring(value):match("^(.-) %((%d+)%)$")
	local medicine = name and Medicine.find(name)
	if medicine then
		return medicine, tonumber(amount)
	end
end

-- Whether a text is the name of a medicine, or looks like one of its packages.
function Medicine.findInText(text)
	text = tostring(text):lower()
	for _, medicine in ipairs(Medicine.LIST) do
		if text:sub(1, #medicine.name) == medicine.name:lower() then
			return medicine
		end
	end
end
