-- Commands for staff. See s_list.lua for how a line works.
local add = Commands.add

-------------------------------------------------------------------------------- Staff: Reports & chat
add("report", "Staff: Reports & chat", {
	{ "reports", "", "Shows the open reports.", access = "trial supporter" },
	{ "ur", "", "Shows the reports that nobody answered yet.", access = "staff" },
	{ "ar acceptreport", "[report ID]", "Accepts a report.", access = "staff" },
	{ "cr closereport", "[report ID]", "Closes a report you handled.", access = "staff" },
	{ "dr dropreport", "[report ID]", "Gives back a report you accepted, so someone else can take it.", access = "staff" },
	{ "fr falsereport", "[report ID]", "Marks a report as false.", access = "staff" },
	{ "ri reportinfo", "[report ID]", "Shows the details of a report.", access = "staff" },
	{ "cp changereport", "[report ID] [type ID]", "Changes the type of a report. Without anything behind it, it shows the types.", access = "trial supporter scripter" },
	{ "car closeallreports", "", "Closes every report you accepted.", access = "staff" },
	{ "ara", "[report ID] [admin]", "Gives a report to an admin.", access = "lead" },
	{ "tr transferreport", "[report ID] [admin]", "Moves an accepted report to another admin.", access = "lead" },
	{ "showadminreports", "", "Lets supporters see the reports for admins too, use it again to stop.", access = "supporter" },
	{ "getsavedreports", "", "Shows how many reports you still need for your next reward.", access = "staff" },
	{ "cks", "", "Shows the players who asked for a character kill.", access = "trial" },
})
add("selfck-system", "Staff: Reports & chat", {
	{ "cka", "[player ID]", "Accepts that a player kills their own character for good.", access = "trial" },
	{ "ckd", "[player ID]", "Declines that request.", access = "trial" },
})
add("apps", "Staff: Reports & chat", { { "apps applications", "", "Opens the player applications.", key = "F7", access = "trial supporter" } })
add("chat-system", "Staff: Reports & chat", {
	{ "a", "[message]", "The admin chat.", access = "trial" },
	{ "g", "[message]", "The chat of admins and supporters.", access = "trial supporter" },
	{ "l uat", "[message]", "The chat of Lead Admins and higher.", access = "lead" },
	{ "st", "[message]", "The chat of the whole staff.", access = "staff" },
	{ "ss u", "[message]", "The chat of the scripters.", access = "scripter" },
	{ "v vct", "[message]", "The chat of the vehicle team.", access = "vct" },
	{ "mt", "[message]", "The chat of the mapping team.", access = "mapper" },
	{ "fmt", "[message]", "The chat of the faction team.", access = "fmt" },
	{ "toga togglea", "", "Hides or shows the admin chat for you.", access = "lead" },
	{ "togg toggleg", "", "Hides or shows the chat of admins and supporters for you.", access = "trial supporter" },
	{ "togst togglest togglestaff", "", "Hides or shows the staff chat for you.", access = "staff" },
	{ "togvct togglevct", "", "Turns the chat of the vehicle team off or on for everyone in it.", access = "vctleader" },
	{ "togooc", "", "Turns the global out of character chat on or off for the whole server.", access = "trial" },
	{ "stogooc", "", "The same, but without telling the players.", access = "trial" },
	{ "toggooc toggovooc", "", "Turns the government out of character chat (/gooc) off or on for everyone.", access = "trial" },
	{ "bigears", "[player]", "Lets you read everything around a player, use it again to stop.", access = "trial" },
	{ "bigearsf", "[faction ID]", "Lets you read the chat of a faction, use it again to stop.", access = "admin" },
	{ "freqs", "", "Shows the radio channels that belong to a faction.", access = "trial" },
	{ "rf restrictfreqs", "", "Opens a window with those radio channels.", access = "trial" },
	{ "addfreq", "[channel] [faction ID]", "Keeps a radio channel for one faction.", access = "trial" },
	{ "delfreq", "[ID]", "Opens a radio channel for everyone again. /freqs shows the ID.", access = "trial" },
})
add("announcement", "Staff: Reports & chat", {
	{ "ann", "[message]", "Sends an announcement to the whole server.", access = "trial supporter" },
	{ "motd", "", "Changes the message of the day.", access = "trial supporter scripter vctleader" },
})
add("global", "Staff: Reports & chat", { { "changewarnstyle", "", "Changes how you see the warnings for admins.", access = "trial" } })
add("admin-system", "Staff: Reports & chat", {
	{ "aduty adminduty", "", "Goes on or off admin duty.", access = "trial" },
	{ "sduty gduty", "", "Goes on or off supporter duty.", access = "supporter" },
	{ "staffs", "", "Opens the staff manager, with everyone's rank and reports.", access = "trial supporter vct leadscripter mapperleader" },
	{ "ho", "[message]", "Writes in the global chat as a hidden admin.", access = "lead" },
	{ "hw", "[player] [message]", "Sends a player a message as a hidden admin.", access = "lead" },
	{ "nudge", "[player]", "Plays a sound for a player to get their attention.", access = "trial supporter" },
	{ "info", "", "Shows the addresses of the server, website and forums to everyone.", access = "trial" },
	{ "911", "", "Sends a fake emergency call to the police or medics, to start roleplay.", access = "trial supporter" },
	{ "hideadmin", "", "Hides or shows that you are an admin.", access = "lead scripter" },
	{ "fakeme", "", "Gives you a fake name, use it again to remove it.", access = "lead" },
	{ "togmytag", "", "Hides or shows the name above your head.", access = "lead" },
	{ "clearwhois", "", "Removes your own IP address and serial from the records.", access = "lead" },
})
add("phone", "Staff: Reports & chat", { { "show911", "", "Shows the last emergency calls.", access = "trial supporter" } })

-------------------------------------------------------------------------------- Staff: Players
add("admin-system", "Staff: Players", {
	{ "check", "[player]", "Opens everything about a player: money, health, vehicles, punishments, notes and more.", access = "trial supporter" },
	{ "history", "[player]", "Shows the punishments of a player.", access = "trial supporter" },
	{ "goto", "[player]", "Teleports you to a player.", access = "trial supporter scripter vct mapper" },
	{ "gethere", "[player]", "Teleports a player to you. An admin with a higher rank gets a request first.", access = "trial supporter scripter vct" },
	{ "sendto", "[player] [to player]", "Teleports a player to another player.", access = "trial supporter scripter vct" },
	{ "gotoplace", "[place] [player]", "Teleports you, or a player, to a saved place. /tps shows the places.", access = "trial supporter scripter vctleader" },
	{ "tps", "", "Opens the saved places. Lead Admins and scripters can add and delete them.", access = "trial supporter scripter vct" },
	{ "osendtols", "[character name]", "Moves a character who is offline to Los Santos.", access = "trial supporter scripter" },
	{ "adminlounge gmlounge", "", "Teleports you to the staff lounge.", access = "trial supporter" },
	{ "recon", "[player]", "Watches a player without them knowing. /recon without a name stops.", access = "trial" },
	{ "supervise", "", "Makes you half invisible to watch roleplay, use it again to stop. On duty only.", access = "trial supporter" },
	{ "disappear", "", "Makes you invisible, use it again to stop.", access = "trial scripter" },
	{ "mark", "[name]", "Saves the place where you are.", access = "trial supporter vctleader mapper scripter" },
	{ "gotomark", "[name]", "Teleports you to a place you saved with /mark.", access = "trial supporter vctleader mapper scripter" },
	{ "marks", "", "Shows the places you saved with /mark.", access = "trial supporter vct mapper scripter" },
	{ "delmark", "[name]", "Deletes a place you saved with /mark.", access = "trial supporter vct mapper scripter" },
	{ "freeze", "[player]", "Freezes a player, so they can't move.", access = "trial supporter" },
	{ "unfreeze", "[player]", "Lets a frozen player move again.", access = "trial supporter" },
	{ "slap", "[player]", "Throws a player a bit into the air.", access = "trial" },
	{ "pmute", "[player]", "Mutes a player, use it again to stop.", access = "trial" },
	{ "disarm", "[player]", "Takes all weapons of a player.", access = "trial" },
	{ "auncuff", "[player]", "Takes the handcuffs off a player.", access = "trial" },
	{ "aunmask", "[player]", "Takes the mask off a player.", access = "trial" },
	{ "aunblindfold", "[player]", "Takes the blindfold off a player.", access = "trial" },
	{ "pkick skick", "[player] [reason]", "Kicks a player. /skick does it without telling the others.", access = "trial" },
	{ "frec freconnect", "[player]", "Makes a player reconnect.", access = "trial" },
	{ "ping pingcheck", "", "Kicks players whose connection is stuck.", access = "admin" },
	{ "punish spunish", "[player] [points] [repeated: 0 or 1] [reason]", "Gives a player punishment points. /spunish does it without telling the others.", access = "trial" },
	{ "opunish sopunish", "[username] [points] [repeated: 0 or 1] [reason]", "The same, for a player who is offline.", access = "trial" },
	{ "unjail", "[player]", "Lets a player out of the admin jail.", access = "trial" },
	{ "jailed", "", "Shows who is in the admin jail or the prison.", access = "trial" },
	{ "monitor", "[player] [reason]", "Puts a player on the watch list. Without a player it shows the list.", access = "trial supporter" },
	{ "omonitor", "", "Puts an account on the watch list, for a player who is offline.", access = "trial supporter" },
	{ "omonitor2", "", "The same, with the name of a character.", access = "trial supporter" },
	{ "fa forceapp", "[player] [reason]", "Makes a player write a new application.", access = "trial supporter" },
	{ "ofa oforceapp", "[username] [reason]", "The same, for a player who is offline.", access = "trial supporter" },
	{ "unfa unforceapp", "[username]", "Lets a player in again without a new application.", access = "trial supporter" },
	{ "aheal", "[player]", "Heals a player completely. On duty only.", access = "trial supporter" },
	{ "sethp", "[player] [health]", "Changes the health of a player.", access = "trial scripter" },
	{ "setarmor", "[player] [type]", "Isn't used any more. Give armour with /giveitem and item 162, 219, 220 or 221.", access = "trial" },
	{ "setskin", "[player] [skin ID] [clothing ID]", "Changes the skin of a player.", access = "trial" },
	{ "changename", "[player] [new name]", "Changes the name of a character. With more than 5 hours played only an Admin can do it. On duty only.", access = "trial supporter" },
	{ "setage", "[player] [age]", "Changes the age of a character.", access = "trial" },
	{ "setdob setdateofbirth", "[player] [day] [month] [year]", "Changes the date of birth of a character.", access = "trial" },
	{ "setheight", "[player] [150-200]", "Changes the height of a character.", access = "trial" },
	{ "setrace", "[player] [0-2]", "Changes the race of a character: 0 = black, 1 = white, 2 = Asian.", access = "trial" },
	{ "setgender", "[player] [0 or 1]", "Changes the gender of a character: 0 = male, 1 = female.", access = "trial" },
	{ "setlang setlanguage", "[player] [language] [skill]", "Teaches a character a language.", access = "trial" },
	{ "dellanguage", "[player] [language]", "Makes a character forget a language.", access = "trial" },
	{ "agl agivelicense givelicense", "[player] [type]", "Gives a player a license. Without anything behind it, it shows the types.", access = "trial" },
	{ "atl atakelicense takelicense", "[player] [type] [hours]", "Takes a license from a player. Without hours it is until they do it again.", access = "trial" },
	{ "marry", "[player] [player]", "Marries two characters.", access = "admin" },
	{ "divorce", "[player]", "Ends the marriage of a character.", access = "admin" },
	{ "giveitem", "[player] [item ID] [value]", "Gives a player an item. Some items are only for Lead Admins. /itemlist shows the IDs.", access = "trial scripter" },
	{ "takeitem delplayeritem", "[player] [item ID] [value]", "Takes an item from a player.", access = "trial scripter" },
	{ "makegun", "[player] [weapon] [amount]", "Gives a player a weapon.", access = "admin" },
	{ "makeammo", "[player] [weapon ID] [rounds]", "Gives a player ammo for a weapon.", access = "admin" },
	{ "gunmaker", "", "Opens a window to make weapons and ammo.", access = "admin" },
	{ "gunids gunlist gunchart weaponchart", "", "Shows the IDs of all weapons.", access = "trial" },
	{ "setmoney", "[player] [money] [reason]", "Changes the money of a player.", access = "admin" },
	{ "givemoney", "[player] [money] [reason]", "Gives a player money.", access = "admin" },
	{ "takemoney", "[player] [money] [reason]", "Takes money from a player.", access = "admin" },
	{ "givegc givegamecoin givegamecoins", "[player] [GameCoins] [reason]", "Gives a player GameCoins. On duty only.", access = "lead" },
	{ "setvehlimit", "[player] [limit]", "Changes how many vehicles a character can own.", access = "lead" },
	{ "setintlimit", "[player] [limit]", "Changes how many properties a character can own.", access = "lead" },
	{ "extendmaxchar", "[player]", "Lets a player make more characters. On duty only.", access = "trial" },
	{ "givesuperman", "[player]", "Lets a player fly and use /freecam for a while, use it again to stop.", access = "trial" },
	{ "givemoveitem", "[player]", "Lets a player use /moveitem for a while, use it again to stop. On duty only.", access = "trial" },
	{ "ck", "[player] [cause of death]", "Kills a character for good.", access = "trial" },
	{ "unck", "[character name]", "Brings a killed character back.", access = "admin" },
	{ "bury", "[character name]", "Buries a killed character.", access = "trial type:4" },
	{ "moveck movebody", "[character name]", "Moves the body of a killed character to where you stand.", access = "trial type:4" },
	{ "resetcharacter", "[character name]", "Takes everything from a character, so it starts again.", access = "admin" },
	{ "resetaccount", "[username]", "Shows the characters of an account, to reset one or all of them.", access = "admin" },
	{ "rs", "[number]", "Resets the character with that number from /resetaccount. 0 is all of them.", access = "admin" },
	{ "resetpos", "[character name]", "Moves a character who is stuck to the start position.", access = "trial" },
	{ "charid", "[character name or ID]", "Shows the ID of a character, or the name of an ID.", access = "trial" },
	{ "getforumstwofactorkey", "[forum username]", "Shows the recovery key for the two-factor login of the forums.", access = "lead scripter" },
	{ "setint setinterior", "[player] [interior]", "Moves a player to another interior.", access = "trial scripter" },
	{ "setdim setdimension", "[player] [dimension]", "Moves a player to another dimension.", access = "trial scripter" },
})
add("bans", "Staff: Players", {
	{ "pban sban", "[player] [hours, 0 = forever] [reason]", "Bans a player. /sban does it without telling the others.", access = "trial" },
	{ "oban soban", "[username] [hours, 0 = forever] [reason]", "Bans a player who is offline. /soban does it without telling the others.", access = "trial" },
	{ "banserial serialban", "[serial] [reason]", "Bans a computer.", access = "trial" },
	{ "banip ipban", "[IP address] [reason]", "Bans an IP address.", access = "trial" },
	{ "banaccount accountban", "[username] [reason]", "Bans an account.", access = "trial" },
	{ "showban findban", "[serial, IP or username]", "Shows a ban and its ID.", access = "trial" },
	{ "unban", "[ban ID]", "Removes a ban. /showban shows the ID.", access = "trial" },
	{ "findalts", "[player]", "Shows the characters of a player.", access = "trial supporter", also = "findalts2" },
	{ "findip", "[player or IP]", "Shows other accounts that use the same IP address.", access = "trial" },
	{ "findserial", "[player or serial]", "Shows other accounts that use the same computer.", access = "trial" },
})
add("anticheat", "Staff: Players", { { "mods", "[player]", "Shows which game files a player changed.", access = "trial" } })
add("account", "Staff: Players", { { "loginto", "[character name]", "Plays with the character of someone else.", access = "lead" } })
add("es-system", "Staff: Players", {
	{ "revive", "[player]", "Revives a dead player.", access = "trial" },
	{ "showkills", "", "Shows who killed who lately.", access = "trial" },
	{ "fakeinjury", "[weapon ID] [body part 3-9] [health]", "Gives yourself an injury, to test. /fakeinjury 30 7 20 is a bullet in the left leg.", access = "trial" },
})
add("item-system", "Staff: Players", {
	{ "showinv", "[player]", "Shows the inventory of a player.", access = "trial" },
	{ "items itemlist", "", "Shows every item with its ID, and gives them.", access = "trial supporter scripter" },
})
add("payday", "Staff: Players", {
	{ "forcepayday", "[player]", "Gives a player their payday now.", access = "admin" },
	{ "forcepaydayall", "", "Gives everyone their payday now.", access = "lead" },
})
add("factions", "Staff: Players", {
	{ "setfaction", "[player] [faction ID]", "Puts a player in a faction.", access = "trial fmtleader" },
	{ "removefaction", "[player] [faction ID]", "Takes a player out of a faction.", access = "trial fmtleader" },
	{ "setfactionleader", "[player] [faction ID]", "Makes a player the leader of a faction.", access = "admin fmtleader" },
	{ "setfactionrank", "[player] [faction ID] [name of the rank]", "Changes the rank of a player in a faction, for example to Police Officer II.", access = "admin" },
})
add("job-system-trucker", "Staff: Players", {
	{ "setjob", "[player] [job ID]", "Gives a player a job. Without anything behind it, it shows the jobs.", access = "trial supporter" },
	{ "deljob", "[player]", "Takes the job of a player.", access = "trial supporter" },
	{ "delstar", "[name of the star]", "Takes the name of a star at the observatory away.", access = "trial scripter" },
	{ "setjoblevel", "[player] [level] [progress]", "Changes the job level of a player.", access = "lead" },
	{ "skiproute", "[player]", "Gives a trucker a new route.", access = "trial" },
})
add("ped-system", "Staff: Players", {
	{ "settrust", "[player] [stevie/hunter/rook] [deals]", "Changes how much a player is trusted by one of the illegal dealers.", access = "leadscripter" },
})
add("realism", "Staff: Players", {
	{ "sethunger", "[player] [0-100]", "Changes the hunger of a player, 100 is full. Without a player it is your own.", access = "leadscripter" },
	{ "setthirst", "[player] [0-100]", "Changes the thirst of a player, 100 is full. Without a player it is your own.", access = "leadscripter" },
})
add("superman", "Staff: Players", { { "superman", "", "Makes you fly, use it again to stop. On duty, or with /givesuperman.", access = "trial scripter" } })
add("freecam", "Staff: Players", { { "freecam", "", "Flies with the camera only, use it again to stop.", access = "trial scripter" } })
add("vehicle", "Staff: Players", { { "tempsell", "[player]", "Lets a player use /sell for their vehicles, use it again to stop.", access = "trial supporter" } })

-------------------------------------------------------------------------------- Staff: Vehicles
add("vehicle_manager", "Staff: Vehicles", {
	{ "vehs vehicles", "", "Opens the vehicle manager, with every vehicle of the server.", access = "trial vct scripter" },
	{ "vehlib vehiclelibrary", "", "Opens the vehicle library: all models with their price, name and handling. Admins can also make a vehicle there, the button Handling history shows who changed the handling, Dealerships gives the vehicles to the car dealers by dragging them, and the button Plates puts number plates on a vehicle that has none.", access = "trial supporter scripter vct" },
	{ "editveh editvehicle", "", "Changes the vehicle you are in: its name, price, handling (3D editor) and more.", access = "lead vct" },
	{ "", "", "Changes the engine, turbo, brakes and tires of a vehicle for free: go on duty, right-click the vehicle and choose ADM: Tuning.", key = "M", access = "trial scripter" },
	{ "checkveh checkvehicle", "[vehicle ID]", "Opens everything about a vehicle. Without an ID it is the one you are in.", access = "trial supporter vctleader" },
	{ "veh", "[ID from the library] [color] [color]", "Makes a temporary vehicle. /vehlib shows the IDs.", access = "trial scripter" },
	{ "gotoveh gotocar", "[vehicle ID]", "Teleports you to a vehicle.", access = "trial supporter scripter vctleader" },
	{ "getveh getcar", "[vehicle ID]", "Teleports a vehicle to you.", access = "trial supporter scripter vctleader" },
	{ "sendveh sendcar sendvehto", "[vehicle ID] [player]", "Teleports a vehicle to a player.", access = "trial supporter vctleader" },
	{ "sendtoveh", "[player] [vehicle ID]", "Teleports a player to a vehicle.", access = "trial supporter" },
	{ "enterveh entercar entervehicle", "[player] [vehicle ID] [seat]", "Puts a player in a vehicle.", access = "trial supporter" },
	{ "nearbyvehs nearbyvehicles", "", "Shows the IDs of the vehicles near you.", access = "trial" },
	{ "fixveh", "[player]", "Repairs the vehicle of a player.", access = "trial supporter scripter vctleader" },
	{ "fixvehvis", "[player]", "Repairs only how the vehicle of a player looks.", access = "trial supporter" },
	{ "fixvehs", "", "Repairs every vehicle.", access = "trial" },
	{ "fuelveh", "[player] [litres, 0 = full]", "Fills the tank of a player's vehicle.", access = "trial supporter vctleader" },
	{ "fuelvehs", "", "Fills the tank of every vehicle.", access = "trial" },
	{ "setcarhp", "[player] [health]", "Changes the health of a player's vehicle, 1000 is perfect.", access = "trial" },
	{ "blowveh", "[player]", "Blows up the vehicle of a player.", access = "trial" },
	{ "flip", "[player]", "Turns your vehicle on its roof. Admins can choose a player.", access = "trial supporter f:4" },
	{ "unflip", "[player]", "Puts your vehicle back on its wheels. Admins can choose a player.", access = "trial supporter f:4" },
	{ "respawnveh", "[vehicle ID]", "Brings a vehicle back to where it is parked.", access = "trial supporter scripter vctleader" },
	{ "respawnall", "[seconds]", "Brings all empty vehicles back to where they are parked, after a countdown (30 seconds without a number).", access = "trial" },
	{ "respawnstop", "", "Stops the countdown of /respawnall.", access = "trial" },
	{ "respawnciv", "", "Brings all job vehicles back.", access = "trial" },
	{ "respawndistrict", "", "Brings back the empty vehicles in your district.", access = "trial" },
	{ "respawnint", "[1 = repair them too]", "Brings back the vehicles in the property you are in.", access = "trial" },
	{ "reloadveh reloadvehicle", "[vehicle ID]", "Loads a vehicle again from the database.", access = "trial vctleader" },
	{ "delveh deletevehicle", "[vehicle ID]", "Deletes a vehicle. /restoreveh brings it back.", access = "trial scripter vctleader" },
	{ "delthisveh", "", "Deletes the vehicle you are in.", access = "trial" },
	{ "delnearbyvehs delnearbyvehicles", "", "Deletes the vehicles near you.", access = "admin" },
	{ "restoreveh restorevehicle", "[vehicle ID]", "Brings back a deleted vehicle.", access = "trial" },
	{ "removeveh removevehicle", "[vehicle ID]", "Removes a deleted vehicle for good.", access = "scripter" },
	{ "removevehs removevehicles", "", "Removes all deleted vehicles for good. Type it twice.", access = "scripter" },
	{ "clearvehinv clearvehicleinventory", "[vehicle ID]", "Empties the inventory of a vehicle.", access = "trial" },
	{ "setcolor", "[vehicle ID] [colors]", "Changes the colors of a vehicle.", access = "trial scripter" },
	{ "getcolor", "[vehicle ID]", "Shows the colors of a vehicle.", access = "trial scripter" },
	{ "setpaintjob", "[player] [paintjob ID]", "Changes the paintjob of a player's vehicle.", access = "trial" },
	{ "setvariant", "[vehicle ID] [variant] [variant]", "Changes the variant of a vehicle, for example what a truck carries.", access = "trial vctleader" },
	{ "addupgrade", "[player] [upgrade ID]", "Puts an upgrade on the vehicle of a player.", access = "trial" },
	{ "delupgrade deleteupgrade", "[player] [upgrade ID]", "Takes an upgrade off the vehicle of a player.", access = "trial" },
	{ "resetupgrades", "[player]", "Takes all upgrades off the vehicle of a player.", access = "trial" },
	{ "setwheelstate", "[vehicle ID] [wheel 1] [wheel 2] [wheel 3] [wheel 4]", "Changes the wheels of a vehicle: 0 = good, 1 = flat, 2 = gone.", access = "trial" },
	{ "setvehplate setvehicleplate", "[vehicle ID] [text]", "Changes the number plate of a vehicle.", access = "trial" },
	{ "togplate", "[vehicle ID] [0 or 1]", "Hides (0) or shows (1) the number plate of a vehicle.", access = "trial" },
	{ "togreg", "[vehicle ID] [0 or 1]", "Makes a vehicle not registered (0) or registered (1).", access = "trial" },
	{ "togvin", "[vehicle ID] [0 or 1]", "Hides (0) or shows (1) the VIN of a vehicle.", access = "trial" },
	{ "setvehfaction setvehiclefaction", "[vehicle ID] [faction ID, -1 = none]", "Gives a vehicle to a faction.", access = "trial vctleader" },
	{ "setodometer setmilage", "[vehicle ID] [distance]", "Changes how far a vehicle has driven.", access = "senior scripter vctleader" },
	{ "setdamageproof sdp setbulletproof sbp", "[player]", "Makes the vehicle of a player damage proof or bulletproof, use it again to stop.", access = "lead" },
	{ "sethotwired", "[vehicle ID]", "Changes if a vehicle can be hotwired.", access = "trial" },
	{ "getvehweight", "", "Shows the weight of the vehicle you are in.", access = "admin vct" },
	{ "unlockcivcars", "", "Unlocks all job vehicles.", access = "trial" },
	{ "givevctadmin", "[player]", "Gives a player the rights of the vehicle team for a while.", access = "lead vctleader" },
})
add("vehicle", "Staff: Vehicles", {
	{ "makeveh", "[library ID] [color] [color] [owner] [faction 0/1] [price] [tint]", "Makes a permanent vehicle for a player or a faction. The price is taken from the owner, -1 is the shop price. The button Make Vehicle in /vehlib does the same.", access = "admin leadscripter vctleader" },
	{ "dupveh", "[vehicle ID]", "Makes a copy of a vehicle next to you, for the same owner. Everything is the same, only the number plate is new.", access = "admin leadscripter vctleader" },
	{ "makecivveh", "[model] [color] [color] [job ID, -1 = none] [ID in /vehlib, optional]", "Makes a permanent job vehicle: 1 = delivery, 2 = taxi, 3 = bus. It has the name and handling of its entry in /vehlib.", access = "trial" },
	{ "apark avehpos", "[vehicle ID]", "Saves where a vehicle is parked. It comes back there.", access = "trial" },
	{ "settrainrailed", "[vehicle ID] [0 or 1]", "Puts a train on the rails (0) or takes it off (1).", access = "trial" },
	{ "settraindirection", "[vehicle ID] [0 or 1]", "Changes the direction of a train: 0 = clockwise, 1 = the other way.", access = "trial" },
})
add("tow-system", "Staff: Vehicles", { { "unimpound", "[vehicle ID]", "Takes a vehicle out of the impound lot.", access = "trial" } })
add("factions", "Staff: Vehicles", { { "respawnfaction", "[faction ID]", "Brings back the empty vehicles of a faction.", access = "trial" } })
add("job-system-trucker", "Staff: Vehicles", { { "respawntrucks", "", "Brings back all trucks.", access = "trial" } })
add("carshop-system", "Staff: Vehicles", { { "restartcarshops refreshcarshops", "", "Puts new vehicles in all car shops.", access = "lead" } })
add("carradio", "Staff: Vehicles", { { "srd", "", "Turns off the radios of all vehicles near you.", access = "trial" } })
add("pd-system", "Staff: Vehicles", { { "managestrobelights", "", "Opens the 3D editor for the emergency lights of the vehicle you are in.", access = "leadscripter" } })
add("realism", "Staff: Vehicles", { { "sacmaraces", "", "Opens the race editor of SACMA.", access = "admin scripter vctleader" } })
add("forums", "Staff: Players", {
	{ "resetdrunk", "[player]", "Makes a player sober.", access = "admin" },
	{ "setdrunklevel", "[player] [0-3]", "Changes how drunk a player is.", access = "admin" },
	{ "gmschool", "", "Opens the training post for supporters.", access = "admin supporter" },
})

-------------------------------------------------------------------------------- Staff: Properties
add("interior_system", "Staff: Properties", {
	{ "addint addinterior", "[interior ID] [type] [price] [name]", "Makes a property where you stand. Without the details it opens the window with the photos of all interiors. Types: 0 = house, 1 = business, 2 = government, 3 = for rent, 4 = house (real rooms), which you walk into without a marker.", access = "trial mapper" },
	{ "intlib interiorlibrary", "[interior ID]", "Shows the photos of all interiors. Choose one, type a price and a name, and the property is made where you stand.", access = "trial mapper" },
	{ "dupeint dupint", "[property ID]", "Makes a copy of a property where you stand. It asks for the new name.", access = "trial mapper" },
	{ "addnewint", "", "Makes a small garage for $8,000 where you stand.", access = "trial mapper" },
	{ "nearbyints nearbyinteriors", "", "Shows the IDs of the properties near you.", access = "trial mapper" },
	{ "gotoint gotohouse", "[property ID] [player]", "Teleports you, or a player, to the entrance of a property.", access = "trial supporter mapper" },
	{ "gotointi", "[property ID] [player]", "Teleports you, or a player, inside a property.", access = "trial mapper" },
	{ "setintname setinteriorname", "[name]", "Changes the name of the property you are in.", access = "trial mapper" },
	{ "setintaddress setinterioraddress", "[property ID] [address or reset]", "Changes the address of a property.", access = "trial mapper" },
	{ "setintprice setinteriorprice", "[price]", "Changes the price of the property you are in.", access = "trial mapper" },
	{ "getintprice getinteriorprice", "", "Shows the price of the property you are in.", access = "trial mapper" },
	{ "setinttype setinteriortype", "[0-4]", "Changes the type of the property you are in: 0 = house, 1 = business, 2 = government, 3 = for rent, 4 = house (real rooms).", access = "trial mapper" },
	{ "getinttype getinteriortype", "", "Shows the type of the property you are in.", access = "trial mapper" },
	{ "setintid setinteriorid", "[interior ID]", "Changes how the property you are in looks inside.", access = "admin mapper" },
	{ "setintentrance setinteriorentrance", "[property ID]", "Moves the entrance of a property to where you stand.", access = "trial mapper" },
	{ "setintexit setinteriorexit", "[property ID]", "Moves the exit of the property you are in to where you stand. For a house with real rooms: sets its spawn point, with the ID.", access = "trial mapper" },
	{ "togint toggleinterior", "[property ID]", "Closes or opens a property for everyone.", access = "trial mapper" },
	{ "reloadint reloadinterior", "[property ID]", "Loads a property again from the database.", access = "trial mapper" },
	{ "fsell forcesell", "[property ID]", "Takes a property from its owner and puts it up for sale.", access = "trial" },
	{ "delint delinterior", "[property ID]", "Deletes a property. /restoreint brings it back.", access = "trial mapper" },
	{ "delthisint delthisinterior", "", "Deletes the property you are in.", access = "admin" },
	{ "delnearbyints delnearbyinteriors", "", "Deletes the properties near you.", access = "admin" },
	{ "restoreint restoreinterior", "[property ID]", "Brings back a deleted property.", access = "trial mapper" },
	{ "removeint removeinterior", "[property ID]", "Removes a deleted property for good.", access = "lead" },
	{ "removedeletedints removedeletedinteriors", "", "Removes all deleted properties for good.", access = "lead" },
	{ "cancelremovedeletedints", "", "Stops that before it starts.", access = "lead" },
	{ "removeforsaleints removeforsaleinteriors", "", "Removes all properties that are for sale, for good.", access = "lead" },
	{ "cancelremoveforsaleints", "", "Stops that before it starts.", access = "lead" },
})
add("interior-manager", "Staff: Properties", {
	{ "ints interiors", "", "Opens the property manager, with every property of the server.", access = "admin" },
	{ "checkint checkinterior", "[property ID]", "Opens everything about a property. Without an ID it is the one you are in.", access = "trial supporter" },
	{ "setintfaction", "[faction ID or name]", "Gives the property you are in to a faction.", access = "admin" },
})
add("elevator-system", "Staff: Properties", {
	{ "adde addelevator", "[1 or abort]", "Makes an elevator for people on foot. Type it at the first point and again at the second. With 1 at the second point it is one-way.", access = "trial supporter scripter" },
	{ "addev", "[1 or abort]", "The same, but for vehicles only.", access = "trial supporter scripter" },
	{ "adde2 aelevator", "[player]", "Makes an elevator between you and another player.", access = "trial supporter" },
	{ "nearbye nearbyelevators", "", "Shows the IDs of the elevators near you.", access = "trial supporter scripter" },
	{ "dele delelevator", "[elevator ID]", "Deletes an elevator.", access = "trial supporter scripter" },
	{ "delnearbye delnearbyelevators", "", "Deletes the elevators near you.", access = "trial supporter" },
	{ "delefromint delelevatorsfrominterior", "[property ID]", "Deletes all elevators of a property.", access = "trial" },
	{ "togglee toggleelevator", "[elevator ID]", "Turns an elevator off or on.", access = "trial supporter" },
	{ "addlift", "[lift ID] [floor] [name]", "Makes a floor of a lift where you stand. Lifts have a panel to choose the floor.", access = "trial scripter" },
	{ "nearbylifts", "", "Shows the IDs of the lifts near you.", access = "trial" },
	{ "dellift", "[floor ID]", "Deletes a floor of a lift.", access = "trial" },
	{ "togglelift", "[floor ID]", "Turns a floor of a lift off or on.", access = "trial" },
})
add("item-system", "Staff: Properties", {
	{ "changelock", "", "Changes the locks of the property or vehicle you are in and gives you the new key.", access = "trial" },
	{ "delitemsfromint", "[property ID] [days old]", "Deletes the items on the ground of a property.", access = "trial" },
})
add("admin-system", "Staff: Properties", { { "getkey", "", "Gives you the key of the property or vehicle you are in.", access = "trial" } })
add("npc", "Staff: Properties", {
	{ "makeshop", "[type] [skin, -1 = random] [name, -1 = random]", "Makes a shop worker where you stand. Without anything behind it, it shows the types.", access = "trial" },
	{ "gotoshop", "[shop ID]", "Teleports you to a shop worker.", access = "trial" },
	{ "delshop deleteshop", "[shop ID]", "Deletes a shop worker.", access = "trial" },
	{ "delnearbyshops delnearbynpcs", "", "Deletes the shop workers near you.", access = "trial" },
	{ "reloadshop reloadnpc reloadped", "[shop ID]", "Loads a shop worker again from the database.", access = "trial" },
	{ "renameshop renamenpc renameped", "[shop ID] [first name] [last name]", "Changes the name of a shop worker.", access = "trial supporter" },
	{ "resetshopwage", "", "Puts the wages that all shops still have to pay back to $0.", access = "trial" },
	{ "showallcustomshops", "", "Shows the shops of players that were hidden.", access = "trial" },
	{ "forceupdateshopwage", "", "Lets all shops pay their workers now.", access = "scripter" },
	{ "saveshopconfigs", "", "Saves the changes to the faction shops.", access = "admin scripter" },
})
add("job-system-trucker", "Staff: Properties", { { "aordersupplies", "[money]", "Orders supplies for the business you are in, without paying.", access = "admin" } })
add("object-system", "Staff: Properties", { { "reloadinterior", "[property ID]", "Loads the custom objects of a property again.", access = "trial" } })

-------------------------------------------------------------------------------- Staff: World
add("admin-system", "Staff: World", {
	{ "x setx", "[distance]", "Moves you east (or west with a minus).", access = "trial scripter" },
	{ "y sety", "[distance]", "Moves you north (or south with a minus).", access = "trial scripter" },
	{ "z setz", "[distance]", "Moves you up (or down with a minus).", access = "trial scripter" },
	{ "xyz setxyz", "[x] [y] [z]", "Teleports you to a position. /getpos shows where you are.", access = "trial scripter" },
	{ "setxy", "[x] [y]", "Teleports you to a position, at the same height.", access = "trial scripter" },
	{ "setxz", "[x] [z]", "Teleports you, without changing the y.", access = "trial scripter" },
	{ "setyz", "[y] [z]", "Teleports you, without changing the x.", access = "trial scripter" },
	{ "rot", "[0-360]", "Turns you, or your vehicle, in a direction.", access = "trial scripter" },
	{ "earthquake", "[strength]", "Shakes the screen of everyone.", access = "lead" },
	{ "givepeditem", "[ped ID] [item ID] [value]", "Gives a ped an item.", access = "head scripter" },
	{ "makegeneric", "", "Opens a window to make your own item, with a name and a model.", access = "trial scripter" },
	{ "setserverpassword setserverpw", "[password]", "Puts a password on the server. Without one it is open again.", access = "lead leadscripter" },
})
add("gate-manager", "Staff: World", {
	{ "gates", "", "Opens the list of all gates, nearest first.", access = "trial scripter mapper" },
	{ "newgate", "", "Opens the 3D editor with a new gate in front of you.", access = "trial scripter mapper" },
	{ "editgate", "[gate ID]", "Opens the 3D editor for a gate. Without an ID it is the nearest one.", access = "trial scripter mapper" },
	{ "gotogate", "[gate ID]", "Teleports you to a gate.", access = "trial scripter mapper" },
	{ "nearbygates", "", "Shows the IDs of the gates near you.", access = "trial scripter mapper" },
	{ "delgate", "[gate ID]", "Deletes a gate for good.", access = "trial scripter mapper" },
})
add("map_manager", "Staff: World", {
	{ "maps", "", "Opens the map manager, to upload, test and approve maps.", access = "trial supporter scripter mapper" },
	{ "mapeditor", "", "Opens the map editor, to build with objects in the game.", access = "scripter" },
	{ "exportinteriormap", "[property ID]", "Saves the objects of a property as a map file. On duty only.", access = "senior scripter" },
	{ "exportexteriormap", "[map ID]", "Saves a map from /maps as a map file. On duty only.", access = "senior scripter mapperleader" },
})
add("es-system", "Staff: World", {
	{ "housefire", "[small, medium or large]", "Sets the building you look at on fire. Works outside and inside. The LSES gets the alarm. On its own it goes out after 40 minutes.", access = "trial" },
	{ "stophousefire", "[fire number or all]", "Puts out a house fire. Without a number it lists the fires.", access = "trial" },
})
add("pd-system", "Staff: World", {
	{ "addcctvlspd", "[name]", "Opens the 3D editor to place a CCTV camera for the LSPD.", access = "leadscripter" },
	{ "showcctvlspd", "", "Shows all CCTV cameras of the LSPD, to edit, rename or delete them.", access = "leadscripter" },
	{ "dogs", "", "Shows who can use a police dog.", access = "lead scripter" },
	{ "dogadd", "[character name] [attack: 0 or 1]", "Lets a player use a police dog. With 1 it can attack.", access = "lead scripter" },
})
add("ped-system", "Staff: World", {
	{ "makeped", "[type]", "Makes a person (NPC) where you stand, who is still there after a restart. The type is what they do, for example mission.pullman.", access = "trial" },
	{ "ped", "[behaviour] [male or female] [skin] [name]", "Makes a person (NPC) where you stand, who is gone after a restart. You can leave everything out.", access = "trial" },
	{ "steviespot", "[spot]", "Moves Stevie to one of his meeting points. Without a number it shows where he is.", access = "leadscripter" },
})
add("factions", "Staff: World", {
	{ "factions showfactions", "", "Opens the faction manager, to make, change and delete factions. You can type the ID of a new faction.", access = "trial supporter scripter fmt", also = "makefaction renamefaction delfaction" },
	{ "showfactionplayers", "[faction ID]", "Shows the members of a faction.", access = "trial supporter scripter fmt" },
	{ "setfactionmoney", "[faction ID] [money]", "Changes the money of a faction.", access = "lead" },
	{ "gotoduty", "[location ID]", "Teleports you to a duty point.", access = "trial" },
	{ "dutyadmin", "", "Changes which items and weapons factions can use on duty.", access = "lead scripter fmtleader" },
})
add("item-system", "Staff: World", {
	{ "nearbyitems", "", "Shows the IDs of the items on the ground near you.", access = "trial supporter scripter" },
	{ "gotoitem", "[item ID]", "Teleports you to an item on the ground. On duty only.", access = "trial" },
	{ "moveitem", "[item ID]", "Moves an item on the ground.", access = "trial supporter scripter" },
	{ "delitem", "[item ID]", "Deletes an item on the ground.", access = "trial" },
	{ "delnearbyitems", "", "Deletes the items on the ground near you.", access = "trial" },
	{ "delallitems", "[item ID] [value]", "Deletes every copy of an item, also from players.", access = "lead" },
	{ "itemprotect", "[faction ID]", "Chooses for which faction the items are that you protect. Without an ID only admins can move them.", access = "trial" },
})
add("vehicle_fuel", "Staff: World", {
	{ "makefuel makefuelped makefuelnpc", "[skin, -1 = random] [name, -1 = random]", "Makes a gas station worker where you stand.", access = "trial" },
	{ "nearbyfuels", "", "Shows the IDs of the gas station workers near you.", access = "trial supporter", also = "nearbynpcs" },
	{ "gotofuel gotofuelped gotofuelnpc", "[ID]", "Teleports you to a gas station worker.", access = "trial supporter" },
	{ "delfuel deletefuel delfuelped deletefuelped", "[ID]", "Deletes a gas station worker.", access = "trial" },
	{ "setfuelpedlink", "[ID] [property ID]", "Connects a gas station worker to a business.", access = "admin" },
})
add("weather-system", "Staff: World", {
	{ "sw", "[weather ID]", "Changes the weather right away.", access = "trial" },
	{ "swb", "[weather ID]", "Changes the weather slowly.", access = "admin" },
	{ "swh", "[height]", "Changes how high the waves are.", access = "admin" },
	{ "srl", "[0-40]", "Changes how much it rains.", access = "senior" },
	{ "getweather", "", "Shows the ID of the weather.", access = "trial" },
	{ "eta", "", "Shows when the weather changes.", access = "trial" },
	{ "etanow", "", "Changes the weather now. A Trial Admin who uses it gets suspended!", access = "admin" },
	{ "setfw", "", "Chooses where you stand as the place for fireworks.", access = "admin" },
	{ "fw", "", "Fires one firework there, only you see it.", access = "admin" },
	{ "resetfw", "", "Forgets that place.", access = "admin" },
})
add("realtime-system", "Staff: World", { { "setgametime", "[hour] [minute]", "Changes the time in the game.", access = "admin" } })
add("bank", "Staff: World", {
	{ "atmfast", "", "Makes a normal ATM where you stand.", access = "trial" },
	{ "addatm", "[withdraw limit, 0 = none] [deposit: 0 or 1]", "Makes an ATM with your own settings.", access = "trial" },
	{ "nearbyatms", "", "Shows the IDs of the ATMs near you.", access = "trial" },
	{ "delatm", "[ID]", "Deletes an ATM.", access = "admin" },
})
add("phone", "Staff: World", {
	{ "addphone", "", "Makes a phone booth where you stand.", access = "trial" },
	{ "nearbyphones", "", "Shows the IDs of the phone booths near you.", access = "trial" },
	{ "delphone", "[ID]", "Deletes a phone booth.", access = "trial" },
})
add("camera-system", "Staff: World", {
	{ "addspeedcam", "[speed limit in km/h]", "Opens the 3D editor to place a new speed camera: a pole with a CCTV, and the area on the road where speed is recorded.", access = "admin leadscripter" },
	{ "showspeedcams", "", "Shows all speed cameras, to edit them in 3D, go to them, turn them on or off, or delete them.", access = "admin leadscripter" },
	{ "nearbyspeedcams", "", "Shows the IDs of the speed cameras near you, with their speed limits.", access = "trial leadscripter" },
	{ "delspeedcam", "", "Deletes the speed camera whose area you are in.", access = "admin leadscripter" },
})
add("ramp-system", "Staff: World", {
	{ "addramp", "", "Makes a vehicle ramp where you stand.", access = "trial" },
	{ "moveramp", "[ID]", "Moves a ramp to where you stand.", access = "trial" },
	{ "nearbyramps", "", "Shows the IDs of the ramps near you.", access = "trial" },
	{ "gotoramp", "[ID]", "Teleports you to a ramp.", access = "trial" },
	{ "delramp", "[ID]", "Deletes a ramp.", access = "trial" },
})
add("paynspray-system", "Staff: World", {
	{ "makepaynspray", "", "Makes a Pay 'n' Spray where you stand.", access = "admin" },
	{ "nearbypaynsprays", "", "Shows the IDs of the ones near you.", access = "trial" },
	{ "delpaynspray", "[ID]", "Deletes one.", access = "admin" },
})
add("dancer-system", "Staff: World", {
	{ "adddancer", "[1 = dancer, 2 = stripper] [skin] [0-3]", "Makes a dancer where you stand.", access = "admin" },
	{ "nearbydancers", "", "Shows the IDs of the dancers near you.", access = "trial" },
	{ "deldancer", "[ID]", "Deletes a dancer.", access = "admin" },
	{ "updatedancers", "", "Lets all dancers start a new dance.", access = "trial" },
})
add("tag-system", "Staff: World", {
	{ "nearbytags", "", "Shows the spray tags near you.", access = "trial" },
	{ "delnearbytag", "", "Removes the spray tag near you.", access = "trial" },
})
add("roadblock-system", "Staff: World", { { "delallrbs delallroadblocks", "", "Removes every roadblock.", access = "trial" } })
add("spike-system", "Staff: World", { { "aremovespikes", "", "Removes every spike strip.", access = "trial" } })
add("realism", "Staff: World", {
	{ "createemitter", "[1-3]", "Makes an effect where you stand: 1 = small fire, 2 = big fire, 3 = water.", access = "trial" },
	{ "nearbyemitters", "", "Shows the IDs of the effects near you.", access = "trial" },
	{ "delemitter", "[ID]", "Deletes an effect.", access = "trial" },
	{ "delemitters", "", "Deletes all effects.", access = "trial" },
})
add("LSFD", "Staff: World", {
	{ "randomfire", "", "Starts a fire somewhere for the fire department.", access = "trial" },
	{ "cancelfire", "", "Ends that fire.", access = "trial" },
})
add("event-system", "Staff: World", {
	{ "resetlobby", "[lobby ID]", "Resets a paintball lobby.", access = "scripter lead" },
	{ "resetleaderboard", "", "Empties the paintball scores.", access = "scripter lead" },
})
add("elections", "Staff: World", {
	{ "electionmanager", "", "Opens the elections, to start one and choose who takes part.", access = "head" },
	{ "electionvotes", "", "Shows the votes.", access = "head" },
})
add("xmas", "Staff: World", {
	{ "fixsanta", "", "Repairs Santa when he is stuck.", access = "scripter admin" },
	{ "howlongsanta", "", "Shows when Santa comes.", access = "scripter lead" },
	{ "forcesanta", "", "Lets Santa come now.", access = "scripter" },
	{ "debugxmas", "", "Shows information about Santa, to find mistakes.", access = "scripter" },
})

-------------------------------------------------------------------------------- Scripter tools
add("admin-system", "Scripter tools", {
	{ "restartres", "[resource] [seconds]", "Restarts a resource, after a countdown if you like.", access = "scripter admin" },
	{ "startres", "[resource]", "Starts a resource.", access = "scripter head" },
	{ "stopres", "[resource]", "Stops a resource.", access = "scripter head" },
	{ "resstate", "[resource]", "Shows if a resource is running.", access = "scripter head" },
	{ "restartgatekeepers", "", "Restarts the gatekeepers.", access = "trial" },
	{ "reloadacl", "", "Loads the rights (ACL) of the server again.", access = "scripter trial" },
	{ "devmode", "", "Gives you the developer rights of MTA, use it again to stop.", access = "leadscripter head" },
	{ "cleardebugscript", "", "Empties the debug screen.", access = "scripter" },
	{ "playthenoise", "", "Plays the sound of /nudge for yourself.", access = "scripter" },
})
add("ped-system", "Scripter tools", {
	{ "hidemyid", "", "Hides or shows your player ID.", access = "scripter" },
	{ "givemefakename", "", "Gives you a random name, use it again to remove it.", access = "scripter" },
})
add("item-system", "Scripter tools", {
	{ "togpick", "", "Turns dropping and picking up items off or on for everyone.", access = "scripter" },
	{ "convertitem convertworld", "", "Changes old custom items to the new kind.", access = "scripter" },
	{ "detaileditemdebug", "", "Shows more information about items on the server, to find mistakes.", access = "scripter" },
	{ "detaileditemdebugclient", "", "The same for your own game.", access = "scripter" },
})
add("npc", "Scripter tools", { { "convertshopgenerics", "", "Changes old custom items in shops to the new kind.", access = "scripter" } })
add("weapon", "Scripter tools", {
	{ "gunserial", "[serial]", "Shows who made a weapon and for whom.", access = "trial supporter scripter" },
	{ "updatelocalguns", "", "Gives you your weapons again from your inventory.", access = "scripter" },
})
add("vehicle_manager", "Scripter tools", {
	{ "getenginetype", "", "Shows the engine type of the vehicle you are in.", access = "scripter" },
	{ "setenginetype", "[petrol, diesel or electric]", "Changes the engine type of the vehicle you are in, until it respawns.", access = "scripter" },
})
add("factions", "Scripter tools", {
	{ "convertFactions", "", "Moves the factions of all characters to the new system.", access = "scripter" },
	{ "cleanupDuty", "", "Cleans up old duty settings.", access = "scripter" },
	{ "setuplspd", "[duty, reset or undo]", "Sets up the LSPD: ranks from Chief of Police to Cadet, duty packages, allowed duty items, duty locations and uniforms. With duty only the duty packages are renewed. With undo the old ranks and packages come back. With reset it does everything again, and your own changes to them are lost.", access = "scripter" },
})
add("mods", "Staff: World", {
	{ "setmallfaction", "[faction ID, 0 = none]", "Chooses the faction that runs the Verona Mall and gets the money for its stores.", access = "lead scripter" },
	{ "mallpictures", "", "Loads new logos and adverts of the Verona Mall from the folder mods/mall/pictures. Leaders of the mall can use it too.", access = "senior scripter" },
})
add("pd-system", "Scripter tools", { { "setupstation", "[reset]", "Builds the outside of the LSPD station: turns on its map, places two gates, and moves the impound with its people to the new yard. With reset it does that again, and your own changes to the map and these two gates are lost.", access = "scripter" } })
add("mdc", "Scripter tools", {
	{ "makemdcaccount", "[player] [faction ID] [0 = delete, 1 = normal, 2 = admin]", "Makes an account for the police computer. Level 2 can also manage the accounts of the faction.", access = "scripter lead" },
	{ "convertmdcaccounts", "", "Old tool, not needed any more. Changes faction names in the accounts of the police computer into faction IDs.", access = "scripter" },
	{ "removeduplicatedaccounts", "", "Old tool, not needed any more. Careful: whoever has accounts in several factions loses all their level 1 accounts.", access = "scripter" },
})
add("tow-system", "Scripter tools", {
	{ "scripterCreateLot", "[interior] [dimension] [faction ID]", "Makes a place in the impound lot where you stand.", access = "scripter" },
	{ "rtMoveImpoundsToNewLot", "", "Moves all impounded vehicles to free places in the new lot.", access = "scripter" },
	{ "fixlanes", "", "Repairs the places in the impound lot.", access = "scripter" },
})
add("job-system-trucker", "Scripter tools", {
	{ "checkactiveroutes", "", "Shows the routes of the truckers.", access = "scripter" },
	{ "showActualOrders", "", "Shows the orders of businesses.", access = "scripter" },
	{ "fetchActualOrders", "", "Loads the orders of businesses again.", access = "scripter" },
	{ "showAllTruckMarkers", "", "Shows every place where truckers deliver.", access = "scripter" },
	{ "addtruckerjobmarker", "[name]", "Makes a delivery place where you stand.", access = "scripter" },
	{ "deltruckmarker", "", "Deletes the delivery place you stand at.", access = "scripter" },
	{ "clearallmarkers", "", "Hides those places again.", access = "trial" },
})
add("map_manager", "Scripter tools", { { "convert_all_map_files", "", "Changes old map files to the new system. On duty only.", access = "scripter" } })
add("prison-system", "Scripter tools", { { "setupprison", "[reset]", "Builds the Federal Prison: turns on its two maps, places its gates and moves the front door. With reset it does that again, and your own changes to them are lost.", access = "scripter" } })
add("gatekeepers-system", "Scripter tools", { { "setupcityhall", "[property ID]", "Gives City Hall its inside: makes the property at the front door. If there is one already, it tells its ID, and with that ID it gets the new inside.", access = "scripter" } })
add("es-system", "Scripter tools", { { "setuplses", "[reset]", "Builds the All Saints Hospital and the fire station: turns on their maps, places gates, elevators and vehicles, and moves the front door. With reset it does that again, and your own changes to them are lost.", access = "scripter" } })
add("activities", "Scripter tools", { { "setupobservatory", "[property ID]", "Opens the front door of the Los Santos Observatory: makes the government property with the rooms. If there is one already, it tells its ID, and with that ID it gets the rooms.", access = "scripter" } })
add("san", "Scripter tools", { { "setupsan", "[property ID, reset or lift]", "Builds the tower of San Interglobal: turns on its maps, places the gates and the lift, and makes the property with the nine floors. If the old office is still there, it tells its ID, and with that ID the office moves into the tower. With reset it builds everything again, and your own changes to its maps and gates are lost.", access = "scripter" } })
add("pd-system", "Scripter tools", { { "makecommandtruck", "", "Makes the command truck of the LSPD in front of you: a Linerunner and a trailer with the camera wall. Stand outside on a flat and empty place, 25 metres long.", access = "leadscripter" } })
add("activities", "Scripter tools", { { "setuphall", "[move or furniture]", "Builds Strike & Cue, the hall for pool and bowling, with its door where you stand. Look away from the wall. With move the door comes to you, with furniture the furniture is put back.", access = "scripter" } })
add("map_load", "Scripter tools", { { "loadmaps", "", "Loads the maps again in your game.", access = "scripter" } })
add("interior_load", "Scripter tools", {
	{ "forcepickupspawn", "", "Loads the markers of properties near you.", access = "scripter" },
	{ "stopfakerot", "", "Stops a test with turning objects.", access = "scripter" },
})
add("interior_system", "Scripter tools", {
	{ "getcamint", "", "Shows the interior of your camera.", access = "scripter" },
	{ "setcamint", "[interior]", "Changes the interior of your camera.", access = "scripter" },
})
add("pool", "Scripter tools", {
	{ "poolsize", "[type]", "Shows how many elements the server and your game know.", access = "scripter" },
	{ "reallocatePlayerElementPools", "", "Makes the list of players again.", access = "scripter" },
})
add("mysql", "Scripter tools", {
	{ "testdb", "", "Shows if the database is online.", access = "scripter" },
	{ "mysqlleaky", "", "Shows database results that were never closed.", access = "scripter" },
})
add("saveplayer-system", "Scripter tools", { { "saveall", "", "Saves all players right now.", access = "lead" } })
add("report", "Scripter tools", { { "setsavedreports", "[number]", "Changes your number of reports, to test. Only for the first account of the server.", access = "leadscripter" } })
add("advertisements", "Scripter tools", { { "expireauctions", "", "Ends all vehicle auctions.", access = "leadscripter" } })
add("cargo", "Scripter tools", { { "sailship", "", "Lets the cargo ship leave now.", access = "scripter" } })
add("clubtec", "Scripter tools", { { "tempvsspawn", "", "Gives you a video system.", access = "scripter" } })
add("event-system", "Scripter tools", { { "paintballmarkers", "", "Shows the start points of paintball.", access = "scripter" } })
add("gate-manager", "Scripter tools", { { "showgatedistance", "", "Shows from how far a gate opens, when you click it.", access = "scripter" } })
add("gps", "Scripter tools", { { "speednode", "", "Shows the ID of the nearest road point.", access = "scripter" } })
add("global", "Scripter tools", { { "debugeqs", "", "Turns information about equipment off or on.", access = "scripter" } })
add("fakevideo", "Scripter tools", {
	{ "setdxtestmode", "[mode]", "Tests what happens when a graphics card is low on memory.", access = "scripter" },
	{ "debugfakevideo", "", "Turns information about video screens off or on.", access = "scripter" },
})
add("item-texture", "Scripter tools", { { "debugitemtexture", "", "Turns information about textures off or on.", access = "scripter" } })
add("object-interaction", "Scripter tools", {
	{ "debugmodeloutput", "", "Shows the model of the objects you right-click.", access = "scripter" },
	{ "deletelastdebugmodel", "", "Hides the last object you right-clicked with that, only for you.", access = "trial" },
})
add("dynamic_lighting", "Scripter tools", { { "debugDynamicLights", "", "Shows where the lights are, while the debug screen is open.", access = "scripter" } })
add("clothes", "Scripter tools", { { "getclothingtexture", "[skin ID]", "Shows the name of the texture of a skin.", access = "scripter" } })
add("carradio", "Scripter tools", { { "getstations", "", "Loads the radio stations again.", access = "scripter" } })
add("phone", "Scripter tools", { { "writephonelogs", "", "Saves your phone log on your computer.", access = "scripter" } })
add("datetime", "Scripter tools", { { "now", "", "Shows the time of the server, the database and your game.", access = "scripter" } })
add("vehicle", "Scripter tools", { { "yearday", "", "Shows which day of the year it is.", access = "scripter" } })
add("chat-system", "Scripter tools", { { "showdata", "", "Shows which data your game got the most.", access = "scripter" } })
add("heligrab", "Scripter tools", { { "forcedrop", "", "Lets go of a helicopter when it got stuck.", access = "scripter" } })

-- These resources aren't started at the moment. Their commands show up by themselves when they are.
add("ipb", "Scripter tools", { { "ipb perfbrowse", "", "Opens the performance browser of the server.", access = "scripter" } })
add("runcode", "Scripter tools", { { "runcode", "", "Opens a window to run Lua code in the game.", access = "leadscripter" } })
add("hardwaresurvey", "Scripter tools", { { "hws", "", "Shows what computers the players have.", access = "admin" } })
add("guied", "Scripter tools", { { "guied", "", "Opens an editor to design windows.", access = "scripter" } })
add("sfxbrowser", "Scripter tools", { { "sfxbrowser", "", "Opens a list with the sounds of the game.", access = "scripter" } })
add("object-browser", "Scripter tools", { { "obj objbrowser", "", "Opens a list with the objects of the game.", access = "scripter" } })
add("modloader", "Scripter tools", {
	{ "mdel", "[folder] [name]", "Deletes the files of one mod.", access = "scripter" },
	{ "mclear", "[folder]", "Deletes the files of all mods in a folder.", access = "scripter" },
})
add("snow", "Misc", {
	{ "snow", "", "Turns the snow off or on for you." },
	{ "snowsettings", "", "Changes how the snow looks for you." },
})
add("shader_snow_ground", "Misc", { { "groundsnow", "", "Turns the snow on the ground off or on for you." } })
