-- The categories in the "Commands & Controls Help" tab of the F1 window.

Commands = {}

-- Commands that staff add in the game are saved with the number of their category, so only add new ones at the end.
Commands.CATEGORIES = {
	"Chat", "Factions", "Vehicles", "Properties", "Items", "Jobs", "Misc",
	"Controls", "Phone", "Animations",
	"Staff: Reports & chat", "Staff: Players", "Staff: Vehicles", "Staff: Properties", "Staff: World", "Scripter tools",
}

-- The order in the window
Commands.ORDER = {
	"Controls", "Chat", "Phone", "Factions", "Vehicles", "Properties", "Items", "Jobs", "Animations", "Misc",
	"Staff: Reports & chat", "Staff: Players", "Staff: Vehicles", "Staff: Properties", "Staff: World", "Scripter tools",
}

Commands.CONTROLS = 8

function Commands.getCategoryID(name)
	for id, categoryName in ipairs(Commands.CATEGORIES) do
		if categoryName == name then
			return id
		end
	end
	return false
end
