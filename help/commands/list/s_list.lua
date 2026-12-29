-- The list behind the "Commands & Controls Help" tab of the F1 window.
-- The commands themselves are in the other files of this folder. This file is server-side on purpose: every player
-- only gets the commands they can use, so nobody can read the staff commands out of their client.
--
-- When you make a new command, add a line for it with Commands.add:
--   Commands.add("name of the resource", "category", {
--       { "name otherName", "[player] [amount]", "What it does.", access = "admin scripter", key = "F5", also = "oldname" },
--   })
-- Names are written without the slash. "also" are names that work too but aren't shown. Without "access" it is for everyone.
--
-- "access" is a list of words, the player needs at least ONE of them. Copy it from the check in the command itself:
--   trial admin senior lead head      this admin rank or higher
--   supporter supportmanager          supporter ranks
--   tester scripter leadscripter      Script Tester, Trial Scripter, Scripter (or higher)
--   vct vctleader mapper mapperleader fmt fmtleader
--   staff                             any staff rank
--   faction                           member of any faction
--   f:1                               member of faction 1
--   type:2                            member of a faction of this type (2 = police, see TYPE_NAMES in s_access.lua)
--   can:47:add_member                 has this permission in faction 47, "can:any:..." is in any of their factions
--   rank:3:15                         has at least rank 15 in faction 3
--   gov                               decides about the money of the Government (leaders and "Manage Faction Finances")
--   job:3                             has this job
--   perk:10                           bought this donator perk
--   dog, dog:attack                   can use a police dog (/dogs), can let it attack

Commands.list = {}
Commands.names = {}

local categoryIDs = {}
for id, name in ipairs(Commands.CATEGORIES) do
	categoryIDs[name] = id
end

function Commands.add(resourceName, category, entries)
	local categoryID = categoryIDs[category]
	assert(categoryID, "unknown category " .. tostring(category))
	for _, entry in ipairs(entries) do
		local names = {}
		for name in entry[1]:gmatch("%S+") do
			names[#names + 1] = name
			Commands.names[name:lower()] = true
		end
		for name in (entry.also or ""):gmatch("%S+") do
			Commands.names[name:lower()] = true
		end
		Commands.list[#Commands.list + 1] = {
			resource = resourceName,
			category = categoryID,
			names = names,
			also = entry.also,
			usage = entry[2] or "",
			text = entry[3],
			access = entry.access,
			key = entry.key,
		}
	end
end
