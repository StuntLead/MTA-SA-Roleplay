--[[
	The interiors of official-interiors in groups, with names that everybody understands.

	A new interior goes into one of these groups: { number, "name" }. Its photo is pictures/[number].jpg, which also needs a
	line in meta.xml. An interior that isn't here is shown at the end of the last group, with its name from official-interiors
	and without a photo.
]]

InteriorList = {}

InteriorList.GROUPS = {
	{ name = "Houses and flats", interiors = {
		{ 38, "Horse betting back room" }, { 66, "Medium house, luxury" }, { 67, "Small house, blue" }, { 68, "Luxury house, two floors" },
		{ 69, "Medium house, light blue" }, { 71, "Motel room, bright" }, { 72, "Medium house, long hall" }, { 73, "Medium house, grey" },
		{ 74, "Medium house, light" }, { 75, "Big house" }, { 76, "Medium house, dark blue" }, { 77, "Medium house, dark wood" },
		{ 78, "Luxury house, green" }, { 79, "Hotel room, bright" }, { 80, "Luxury house, chandelier" }, { 81, "Run-down bedroom" },
		{ 82, "Desert airport house" }, { 83, "Dressing room" }, { 84, "Madd Dogg's mansion" }, { 85, "Small bright bedroom" },
		{ 86, "CJ's house" }, { 87, "Ryder's house" }, { 88, "Medium house, turquoise" }, { 89, "Hotel room, two beds" },
		{ 90, "Brothel" }, { 91, "Medium house, stairs" }, { 92, "Luxury mansion" }, { 93, "Luxury house, green hall" },
		{ 94, "Simple luxury house" }, { 95, "Ultra luxury house, big stairs" }, { 96, "Luxury house, gallery" }, { 97, "Medium house, bright stairs" },
		{ 98, "Medium house, dark hall" }, { 99, "Red bedroom" }, { 100, "Medium house, brown" }, { 106, "Safehouse, high class" },
		{ 107, "Safehouse, medium class" }, { 108, "Safehouse, low class" }, { 109, "Safehouse, simple kitchen" }, { 110, "Ballas crack den" },
		{ 112, "Trailer" }, { 114, "High class house, green" }, { 116, "Small hotel room" }, { 117, "Flat" },
		{ 121, "Beach hut" }, { 124, "Medium class house" }, { 131, "Realistic house" }, { 132, "Two bedrooms and kitchen" },
		{ 133, "One bedroom and kitchen" }, { 134, "Two bedrooms, bright kitchen" }, { 136, "Small modern house" }, { 139, "Bedroom" },
		{ 140, "Crack house" }, { 146, "Small apartment" }, { 162, "Low class house with garage" },
	} },
	{ name = "Garages and warehouses", interiors = {
		{ 9, "Warehouse with pillars" }, { 10, "Empty warehouse" }, { 24, "Old garage" }, { 70, "Tuning garage" },
		{ 111, "Small garage, full" }, { 113, "Warehouse with office" }, { 119, "Neat small garage" }, { 123, "Medium warehouse" },
		{ 126, "Big warehouse" }, { 137, "Empty garage" }, { 142, "Garage with storage" }, { 147, "Underground parking" },
		{ 149, "Garage with workshop" }, { 156, "Huge underground parking" }, { 157, "Medium underground parking" }, { 158, "RS Haul warehouse" },
		{ 161, "Small tuning garage" }, { 163, "Small garage for 2 cars" },
	} },
	{ name = "Stores and restaurants", interiors = {
		{ 6, "Betting shop" }, { 11, "Ganton barber" }, { 13, "ProLaps store" }, { 14, "Adult store" },
		{ 15, "Tattoo parlour" }, { 16, "Tattoo parlour 2", noPicture = true }, { 17, "24/7, large" }, { 18, "Pizza restaurant" },
		{ 19, "Donut shop" }, { 20, "Ammu-Nation, large" }, { 21, "Victim clothes store" }, { 22, "24/7, long shelves" },
		{ 25, "Ammu-Nation" }, { 26, "SubUrban clothes store" }, { 31, "Burger Shot" }, { 33, "Barber, old style" },
		{ 34, "24/7", noPicture = true }, { 35, "Zip clothes store" }, { 39, "Didier Sachs boutique" }, { 44, "Tattoo parlour, bright" },
		{ 45, "24/7, small" }, { 48, "Binco clothes store" }, { 52, "Ammu-Nation, medium" }, { 53, "Diner" },
		{ 54, "24/7, white" }, { 56, "Hair salon" }, { 59, "Zero's RC shop" }, { 60, "Ammu-Nation, small" },
		{ 61, "Ammu-Nation, small hall" }, { 62, "24/7, bright" }, { 63, "Cluckin' Bell" }, { 105, "Marco's Bistro" },
		{ 125, "Pawnshop" }, { 148, "Bakery" }, { 159, "Auto showroom" }, { 166, "General store" },
	} },
	{ name = "Bars, clubs and casinos", interiors = {
		{ 1, "Strip club, red" }, { 2, "Ten Green Bottles bar" }, { 5, "Strip club, VIP area" }, { 8, "Small strip club" },
		{ 28, "Strip club, purple" }, { 29, "Four Dragons Casino" }, { 32, "Caligula's Casino" }, { 36, "Jizzy's Pleasure Domes" },
		{ 40, "Casino" }, { 42, "Alhambra night club" }, { 47, "Welcome Pump bar", noPicture = true }, { 51, "Lil' Probe Inn" },
		{ 127, "British pub" }, { 128, "Wooden bar" }, { 145, "Small bar with office and basement", noPicture = true }, { 160, "Small casino with back room" },
		{ 164, "Illegal casino" }, { 167, "Garden casino" },
	} },
	{ name = "Offices, lobbies and halls", interiors = {
		{ 4, "Luxurious lobby", noPicture = true }, { 7, "Luxurious hallway", noPicture = true }, { 175, "City Hall, new" }, { 176, "San Interglobal" }, { 177, "Observatory" }, { 12, "City Hall, old" }, { 43, "Atrium" },
		{ 46, "Jefferson Motel" }, { 50, "Old bank, Palomino Creek" }, { 58, "Office" }, { 64, "Huge hotel" },
		{ 65, "Driving school (DMV)" }, { 101, "Police station and bank" }, { 102, "Police station, corridors" }, { 103, "Police station, Fort Carson" },
		{ 104, "Police station, Los Santos" }, { 120, "Library" }, { 122, "Office, two floors" }, { 138, "Police station by Alberto" },
		{ 143, "Medium offices with hallway" }, { 151, "Conference room" }, { 152, "High command offices" }, { 154, "Hallway" },
		{ 155, "Open offices" }, { 165, "Asian style office" }, { 169, "Apartment lobby" }, { 170, "Small back room with office", noPicture = true },
		{ 171, "Fire station", noPicture = true },
	} },
	{ name = "Sports and everything else", interiors = {
		{ 3, "Ganton gym" }, { 23, "Gym with boxing ring" }, { 27, "Los Santos Forum stadium" }, { 30, "Zero's RC battlefield" },
		{ 37, "Big Smoke's crack palace" }, { 41, "Motocross stadium" }, { 49, "Arena" }, { 55, "Sindacco meat factory" },
		{ 57, "Martial arts gym" }, { 115, "Restroom" }, { 118, "Church" }, { 129, "ProLaps gym" },
		{ 130, "Workout complex with pool" }, { 135, "Staircase" }, { 141, "Recording studio" }, { 144, "Dirt bike track" },
		{ 150, "Shamal private jet" }, { 153, "Staircase with doors" }, { 168, "Enforcer truck" }, { 172, "Fitness gym" },
		{ 173, "Airport jetbridge", noPicture = true }, { 174, "Tent" },
	} },
}

local interiors = {} -- by number
for group, content in ipairs(InteriorList.GROUPS) do
	for _, interior in ipairs(content.interiors) do
		interiors[interior[1]] = { id = interior[1], name = interior[2], group = group, hasPicture = not interior.noPicture }
	end
end

function InteriorList.get(id)
	return interiors[tonumber(id)]
end

function InteriorList.hasPicture(id)
	local interior = InteriorList.get(id)
	return interior and interior.hasPicture or false
end

-- The interiors that the server has, in the order of the groups. names: { { number, its name in official-interiors }, ... }
function InteriorList.fill(names)
	local list = {}
	for _, entry in ipairs(names) do
		local id, original = entry[1], entry[2]
		local known = interiors[id] or { id = id, name = original ~= "" and original or "Interior " .. id, group = #InteriorList.GROUPS }
		local text = (known.name .. " " .. original):lower()
		table.insert(list, { id = id, name = known.name, group = known.group, hasPicture = known.hasPicture, text = text })
	end
	table.sort(list, function(a, b)
		if a.group ~= b.group then
			return a.group < b.group
		end
		return a.id < b.id
	end)
	return list
end
