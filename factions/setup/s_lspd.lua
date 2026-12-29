--[[
	/setuplspd [duty | reset | undo]: the ranks, duty packages and duty locations of the LSPD.

	How to read an item of a package:
	{ item = 45 }                a normal item, `value` is 1 when it isn't there
	{ weapon = 22, ammo = 85 }   a weapon
	{ armor = 50 }               body armor
	The window of /duty has space for 16 items and 16 skins in one package.
]]

local FACTION = 1

local LOCATIONS = {
	{ name = "LSPD Locker Room", x = 255.8, y = 76.8, z = 1003.64, radius = 4, interior = 6, dimension = 6 },
	{ name = "LSPD Armory", x = 216.5, y = 75.8, z = 1005.04, radius = 3.5, interior = 6, dimension = 6 },
}

local BELT, EARPIECE, HANDCUFFS, FLASHLIGHT = { item = 126 }, { item = 88 }, { item = 45 }, { item = 145, value = 100 }
local NOTEBOOK, MANUAL, BREATHALYZER, GLOVES = { item = 71, value = 50 }, { item = 52 }, { item = 53 }, { item = 270 }
local FIRST_AID, MEGAPHONE, GPS, SIREN = { item = 70, value = 3 }, { item = 141 }, { item = 111 }, { item = 85 }
local GAS_MASK, FLASHBANG, SNAKE_CAM = { item = 26 }, { item = 27 }, { item = 137 }
local DOOR_RAM, RIOT_SHIELD, ROPE, GLOWSTICKS = { item = 29 }, { item = 76 }, { item = 46 }, { item = 113, value = 5 }
local TRACKER, BAIT_SYSTEM = { item = 139 }, { item = 138 }
local DRONE = { item = 278, value = 100 } -- the battery

local NIGHTSTICK, PEPPER_SPRAY, CAMERA = { weapon = 3, ammo = 1 }, { weapon = 41, ammo = 500 }, { weapon = 43, ammo = 1 }
local TASER = { weapon = 24, ammo = 70 } -- press N: taser, lethal or radar gun
local PISTOL, SILENCED_PISTOL = { weapon = 22, ammo = 85 }, { weapon = 23, ammo = 85 }
local SHOTGUN, COMBAT_SHOTGUN = { weapon = 25, ammo = 40 }, { weapon = 27, ammo = 42 } -- the first one also has beanbags
local MP5, M4, SNIPER, TEAR_GAS = { weapon = 29, ammo = 180 }, { weapon = 31, ammo = 200 }, { weapon = 34, ammo = 20 }, { weapon = 17, ammo = 3 }

local function armor(value)
	return { armor = value }
end

-- The eight officers: every race, a man and a woman
local OFFICERS = {
	"lspd_officer_white_m", "lspd_officer_f", "lspd_officer_black_m", "lspd_officer_black_f",
	"lspd_officer_hispanic_m", "lspd_officer_hispanic_f", "lspd_officer_asian_m", "lspd_officer_asian_f",
}

-- Every member has an own radio and an own badge (/issuebadge), so they are in no package.
local NOT_FROM_DUTY = { 6, 64 }

local function getPackages()
	return {
		{
			name = "Cadet",
			items = { BELT, EARPIECE, HANDCUFFS, FLASHLIGHT, NOTEBOOK, MANUAL, NIGHTSTICK, PEPPER_SPRAY },
			skins = { "lspd_cadet_m", "lspd_cadet_f" },
		},
		{
			name = "Patrol",
			items = { BELT, EARPIECE, HANDCUFFS, FLASHLIGHT, NOTEBOOK, BREATHALYZER, GLOVES, FIRST_AID,
				NIGHTSTICK, PEPPER_SPRAY, TASER, PISTOL, MP5, SHOTGUN, armor(50) },
			skins = OFFICERS,
		},
		{
			name = "Traffic",
			items = { BELT, EARPIECE, HANDCUFFS, FLASHLIGHT, NOTEBOOK, BREATHALYZER, MEGAPHONE, GPS, FIRST_AID,
				NIGHTSTICK, PEPPER_SPRAY, TASER, PISTOL, MP5, SHOTGUN, armor(50) },
			skins = { 284, unpack(OFFICERS) },
		},
		{
			name = "Detective",
			items = { BELT, EARPIECE, HANDCUFFS, FLASHLIGHT, NOTEBOOK, GLOVES, SIREN,
				DRONE, CAMERA, TASER, PISTOL, SILENCED_PISTOL, armor(50) },
			skins = { "lspd_detective_m", "lspd_detective_f", 163, 164, 165, 166, 141, 148, 150 },
		},
		{
			name = "Supervisor",
			items = { BELT, EARPIECE, HANDCUFFS, FLASHLIGHT, NOTEBOOK, MEGAPHONE, FIRST_AID,
				NIGHTSTICK, PEPPER_SPRAY, TASER, PISTOL, MP5, M4, armor(75) },
			skins = OFFICERS,
		},
		{
			name = "S.W.A.T.",
			items = { BELT, EARPIECE, GAS_MASK, HANDCUFFS, FLASHBANG, SNAKE_CAM,
				TEAR_GAS, TASER, MP5, M4, SHOTGUN, SNIPER, armor(100), DOOR_RAM, RIOT_SHIELD },
			skins = { "lspd_swat_black", "lspd_swat_green", "lspd_swat_f" },
		},
		{
			name = "Command Staff",
			items = { BELT, EARPIECE, HANDCUFFS, FLASHLIGHT, NOTEBOOK, MEGAPHONE, DRONE, TASER, PISTOL, SHOTGUN, armor(50) },
			skins = { "lspd_command_m", "lspd_command_f", 165, 166, 141, 150 },
		},
	}
end

-- What the leaders can use for their own packages, besides everything from the packages above.
local EXTRA_ITEMS = { ROPE, GLOWSTICKS, TRACKER, BAIT_SYSTEM, COMBAT_SHOTGUN }

-- The numbers of `mem_permissions` in ranks/s_permissions.lua
local INVITE, BOOT, EDIT_RANKS, NOTE, LEADER_NOTE, RESPAWN, PROMOTE, INTERIORS, FINANCES = 1, 2, 3, 4, 5, 6, 7, 8, 9
local TOGGLE_CHAT, LEADER_NOTE_2, MOTD, LEADER_CHAT, HQ, ADVERTISE, EDIT_DUTY, MEMBER_DUTY = 10, 11, 12, 13, 14, 15, 16, 17

local EVERYTHING = { INVITE, BOOT, EDIT_RANKS, NOTE, LEADER_NOTE, RESPAWN, PROMOTE, INTERIORS, FINANCES,
	TOGGLE_CHAT, LEADER_NOTE_2, MOTD, LEADER_CHAT, HQ, ADVERTISE, EDIT_DUTY, MEMBER_DUTY }
local ALL_PACKAGES = { "Patrol", "Traffic", "Detective", "Supervisor", "S.W.A.T.", "Command Staff" }

-- From the leader down to the rank that new members get. Who may promote can give every rank, so only the top can do that.
local RANKS = {
	{ name = "Chief of Police", wage = 2500, packages = ALL_PACKAGES, permissions = EVERYTHING },
	{ name = "Assistant Chief", wage = 2300, packages = ALL_PACKAGES, permissions = EVERYTHING },
	{ name = "Deputy Chief", wage = 2100, packages = ALL_PACKAGES, permissions = { INVITE, BOOT, NOTE, LEADER_NOTE, RESPAWN, PROMOTE, INTERIORS,
		TOGGLE_CHAT, LEADER_NOTE_2, MOTD, LEADER_CHAT, HQ, ADVERTISE, EDIT_DUTY, MEMBER_DUTY } },
	{ name = "Commander", wage = 1900, packages = ALL_PACKAGES, permissions = { INVITE, BOOT, NOTE, LEADER_NOTE, RESPAWN, INTERIORS,
		TOGGLE_CHAT, MOTD, LEADER_CHAT, HQ, ADVERTISE, MEMBER_DUTY } },
	{ name = "Captain", wage = 1700, packages = ALL_PACKAGES, permissions = { INVITE, NOTE, RESPAWN, TOGGLE_CHAT, MOTD, LEADER_CHAT, HQ, ADVERTISE, MEMBER_DUTY } },
	{ name = "Lieutenant", wage = 1500, packages = { "Patrol", "Traffic", "Supervisor", "S.W.A.T." }, permissions = { INVITE, RESPAWN, TOGGLE_CHAT, LEADER_CHAT, HQ } },
	{ name = "Sergeant", wage = 1300, packages = { "Patrol", "Traffic", "Supervisor" }, permissions = { RESPAWN, HQ } },
	{ name = "Detective", wage = 1200, packages = { "Patrol", "Detective" }, permissions = {} },
	{ name = "Police Officer III", wage = 1050, packages = { "Patrol", "Traffic" }, permissions = {} },
	{ name = "Police Officer II", wage = 900, packages = { "Patrol" }, permissions = {} },
	{ name = "Police Officer I", wage = 750, packages = { "Patrol" }, permissions = {} },
	{ name = "Cadet", wage = 500, packages = { "Cadet" }, permissions = {} },
}

addCommandHandler("setuplspd", function(player, commandName, option)
	if getElementData(player, "loggedin") ~= 1 or not exports.integration:isPlayerScripter(player) then
		return
	end
	local packages, allowed = getPackages(), {}
	for _, package in ipairs(packages) do
		for _, entry in ipairs(package.items) do
			table.insert(allowed, entry.armor and armor(100) or entry)
		end
	end
	for _, entry in ipairs(EXTRA_ITEMS) do
		table.insert(allowed, entry)
	end

	FactionSetup.run(player, commandName, {
		name = "The LSPD",
		faction = FACTION,
		backup = "setup/lspd_before.json",
		ranks = RANKS,
		packages = packages,
		allowed = allowed,
		locations = LOCATIONS,
		notFromDuty = NOT_FROM_DUTY,
	}, option and option:lower())
end, false, false)
