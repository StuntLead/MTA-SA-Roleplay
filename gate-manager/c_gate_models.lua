-- The list to choose the model of a gate from. A click shows the model in the editor right away.

local WINDOW_WIDTH, WINDOW_HEIGHT = 300, 484

local MODELS = {
	{ "Gate", {
		{ 980, "Airport gate" }, { 971, "Subway gate" }, { 969, "Electric gate" }, { 975, "Columbian gate" },
		{ 976, "Phil's compound gate" }, { 985, "Automatic gate, right" }, { 986, "Automatic gate, left" },
		{ 988, "Airport gate, small" }, { 989, "Airport gate, sliding" }, { 991, "Barrier gate" },
		{ 1553, "Mesh fence gate" }, { 2909, "Front gate" }, { 2930, "Chinatown gate" }, { 2933, "Police compound gate" },
		{ 2988, "Wooden compound gate" }, { 2990, "Wong's gate" }, { 3036, "Chinatown gate, large" }, { 3049, "Quarry gate, left" },
		{ 3050, "Quarry gate, right" }, { 3749, "Country club gate" }, { 7033, "Vegas house gate 1" }, { 7522, "Vegas house gate 2" },
		{ 7423, "Golf course gate 1" }, { 7504, "Golf course gate 2" }, { 7505, "Golf course gate 3" }, { 7657, "Plastics factory gate" },
		{ 7665, "Golf course gate 4" }, { 7664, "Golf course gate 5" }, { 7939, "Golf course gate 6" }, { 8041, "Airport barrier gate 1" },
		{ 8042, "Airport barrier gate 2" }, { 8167, "Vegas airport gate" }, { 8556, "Vegas house gate 3" }, { 9482, "Chinatown arch" },
		{ 10252, "Chinatown arch gate" }, { 11396, "Stadium gates" }, { 12858, "Country gate" }, { 14883, "Prison gates" },
	} },
	{ "Barrier", {
		{ 968, "Barrier arm" }, { 966, "Barrier arm stand" }, { 973, "Road barrier" }, { 981, "Large road barrier" },
		{ 990, "Metal barrier 1" }, { 992, "Metal barrier 2" }, { 993, "Metal barrier 3" }, { 995, "Metal barrier 4" },
		{ 998, "Metal barrier 5" }, { 1214, "Bollard" }, { 1215, "Bollard with light" }, { 1319, "Bollard, striped" },
		{ 1228, "Roadworks barrier" }, { 1237, "Street barrier" }, { 1282, "Barrier with light" }, { 1422, "Small road barrier 1" },
		{ 1423, "Small road barrier 2" }, { 1424, "Small road barrier 3" }, { 1425, "Small road barrier 4" }, { 1427, "Small road barrier 5" },
		{ 1434, "Small road barrier 6" }, { 1435, "Small road barrier 7" }, { 1459, "Small road barrier 8" }, { 2920, "Police barrier" },
		{ 3091, "Track barrier" },
	} },
	{ "Garage", {
		{ 1508, "Garage door" }, { 2885, "Garage door, wide" }, { 2938, "Shutter, Vegas" }, { 2957, "Chinatown garage door" },
		{ 3037, "Warehouse door" }, { 3055, "Shutter" }, { 3075, "Import/export door" }, { 3084, "Trade centre garage door" },
		{ 3294, "Spray shop door 1" }, { 5043, "Bomb shop door 1" }, { 5302, "Lock-up door, LS" }, { 5422, "Spray shop door 2" },
		{ 5779, "Garage door, LS" }, { 5856, "Spray shop door 3" }, { 6400, "Spray shop door 4" }, { 7891, "Spray shop door 5" },
		{ 8378, "Hangar door, large" }, { 8948, "Lock-up door, LV" }, { 8957, "Spray shop door 6" }, { 9093, "Garage door, LV" },
		{ 9625, "Spray shop door 7" }, { 10149, "Bomb shop door 2" }, { 10154, "Pier 69 garage door" }, { 10182, "Michelle's garage door" },
		{ 10184, "SF police garage door" }, { 10575, "Mod shop door 1" }, { 10671, "Safehouse garage door" }, { 11102, "Lock-up door, SF" },
		{ 11313, "Mod shop door 2" }, { 11319, "Spray shop door 8" }, { 11327, "Hub garage door" }, { 11359, "Old garage door 1" },
		{ 11360, "Old garage door 2" }, { 11416, "Hashbury garage door" }, { 13028, "Spray shop door 9" }, { 16500, "Country garage door 1" },
		{ 16501, "Country garage door 2" }, { 16637, "Ghost town garage door" }, { 16773, "Hangar door 1" }, { 16775, "Hangar door 2" },
		{ 17566, "Sweet's garage door" }, { 17951, "CJ's garage door" },
	} },
	{ "Door", {
		{ 1491, "Interior door 1" }, { 1492, "Interior door 2" }, { 1494, "Interior door 3" }, { 1502, "Interior door 4" },
		{ 1499, "Interior door 5" }, { 1493, "Shop door 1" }, { 1496, "Shop door 2" }, { 1522, "Shop door 3" },
		{ 1495, "Exterior door 1" }, { 1497, "Exterior door 2" }, { 1498, "Exterior door 3" }, { 1501, "Exterior door 4" },
		{ 1500, "Exterior door 5" }, { 1504, "Exterior door 6" }, { 1505, "Exterior door 7" }, { 1506, "Exterior door 8" },
		{ 1507, "Exterior door 9" }, { 1523, "Exterior door 10" }, { 1532, "Exterior door 11" }, { 1533, "Exterior door 12" },
		{ 1535, "Exterior door 14" }, { 1536, "Exterior door 15" }, { 1537, "Exterior door 16" }, { 1555, "Exterior door 17" },
		{ 1556, "Exterior door 18" }, { 1557, "Exterior door 19" }, { 1560, "24/7 door, left" }, { 1561, "24/7 door, right" },
		{ 1566, "Warehouse double door" }, { 1569, "Hotel double door" }, { 977, "Tower door" }, { 2004, "Safe door" },
		{ 2634, "Vault door" }, { 14576, "Vault door, large" }, { 2664, "Suburban door 1" }, { 2873, "Suburban door 2" },
		{ 2927, "Blast door, right" }, { 2929, "Blast door, left" }, { 2928, "Area 51 interior door" }, { 2951, "Lab door" },
		{ 3095, "Area 51 jet door" }, { 2944, "Freight door" }, { 2963, "Freezer door" }, { 2924, "Crash door" },
		{ 2947, "Crack den door 1" }, { 2948, "Crack den door 2" }, { 2946, "Crack den door 3" }, { 2949, "Locked door" },
		{ 2959, "Ryder's door" }, { 3029, "Crack palace door" }, { 3033, "Madd Dogg's door" }, { 3061, "Flat door" },
		{ 3062, "Container door" }, { 3089, "Casino door" }, { 3109, "LA door" },
	} },
	{ "Fence", {
		{ 970, "Small fence" }, { 974, "Tall fence" }, { 982, "Mesh fence, long" }, { 983, "Mesh fence, short" },
		{ 984, "Mesh fence, medium" }, { 987, "Electric fence" }, { 994, "Lighthouse fence 1" }, { 996, "Lighthouse fence 2" },
		{ 997, "Lighthouse fence 3" }, { 1411, "Mesh panel 1" }, { 1412, "Mesh panel 2" }, { 1413, "Mesh panel 3" },
		{ 1447, "Mesh panel 4" }, { 1468, "Mesh panel 5" }, { 1408, "Wooden fence 1" }, { 1418, "Wooden fence 2" },
		{ 1419, "Iron fence" }, { 1414, "Corrugated sheet" }, { 1552, "Mesh fence, Vegas" },
	} },
}

local names = {}
for _, group in ipairs(MODELS) do
	for _, model in ipairs(group[2]) do
		names[model[1]] = model[2]
	end
end

local gui = nil

function getGateModelName(model)
	return names[model] or engineGetModelNameFromID(model) or "Unknown"
end

function getGateModelWindow()
	return gui and gui.window
end

local function addRow(model, name, kind)
	local row = guiGridListAddRow(gui.grid)
	guiGridListSetItemText(gui.grid, row, 1, tostring(model), false, false)
	guiGridListSetItemText(gui.grid, row, 2, name, false, false)
	guiGridListSetItemText(gui.grid, row, 3, kind, false, false)
	if model == getEditedGateModel() then
		guiGridListSetSelectedItem(gui.grid, row, 1)
	end
end

local function refreshList()
	local search = guiGetText(gui.search):lower()
	guiGridListClear(gui.grid)
	for _, group in ipairs(MODELS) do
		for _, model in ipairs(group[2]) do
			if ("%d %s %s"):format(model[1], model[2], group[1]):lower():find(search, 1, true) then
				addRow(model[1], model[2], group[1])
			end
		end
	end

	-- Any other object can be used by typing its ID.
	local other = tonumber(search)
	if other and other > 0 and other % 1 == 0 and not names[other] then
		addRow(other, engineGetModelNameFromID(other) or "Unknown", "Other")
	end
end

local function onListClick(button)
	if button ~= "left" then
		return
	elseif source == gui.close then
		closeGateModelList()
	elseif source == gui.grid then
		local row = guiGridListGetSelectedItem(gui.grid)
		local model = row >= 0 and tonumber(guiGridListGetItemText(gui.grid, row, 1))
		if model and not setEditedGateModel(model) then
			outputChatBox("Model " .. model .. " does not exist.", 255, 0, 0)
		end
	end
end

function closeGateModelList()
	if gui then
		destroyElement(gui.window)
		gui = nil
	end
end

function toggleGateModelList()
	if gui then
		closeGateModelList()
		return
	end

	local _, screenHeight = guiGetScreenSize()
	local window = guiCreateWindow(20, math.max(0, (screenHeight - WINDOW_HEIGHT) / 2), WINDOW_WIDTH, WINDOW_HEIGHT, "Gate model", false)
	guiWindowSetSizable(window, false)
	gui = { window = window }

	guiCreateLabel(10, 28, 280, 20, "Search by name or kind, or type any object ID:", false, window)
	gui.search = guiCreateEdit(10, 48, 280, 24, "", false, window)
	gui.grid = guiCreateGridList(10, 78, 280, 360, false, window)
	guiGridListSetSortingEnabled(gui.grid, false)
	guiGridListAddColumn(gui.grid, "ID", 0.17)
	guiGridListAddColumn(gui.grid, "Name", 0.5)
	guiGridListAddColumn(gui.grid, "Kind", 0.2)
	gui.close = guiCreateButton(10, 446, 280, 28, "Close list", false, window)
	refreshList()

	addEventHandler("onClientGUIClick", window, onListClick)
	addEventHandler("onClientGUIChanged", gui.search, refreshList)
end
