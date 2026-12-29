-- Commands and keys for players. See s_list.lua for how a line works.
local add = Commands.add

-------------------------------------------------------------------------------- Controls
add("help", "Controls", {
	{ "", "", "Opens or closes this window.", key = "F1" },
	{ "", "", "Talks in character to the people near you.", key = "T" },
	{ "", "", "Shows the big map of San Andreas.", key = "F11" },
	{ "", "", "Opens the MTA console. You can also type commands there, without the slash.", key = "F8" },
	{ "", "", "Takes a screenshot. It is saved in the \"screenshots\" folder of MTA.", key = "F12" },
})
add("factions", "Controls", { { "", "", "Opens or closes the menu of your factions.", key = "F3", access = "faction" } })
add("modloader", "Controls", { { "", "", "Shows which vehicles are replaced by the server, to turn them off or on for yourself.", key = "F4" } })
add("language-system", "Controls", { { "", "", "Opens your languages. You choose the language you speak there.", key = "F6" } })
add("apps", "Controls", { { "", "", "Opens the player applications.", key = "F7", access = "trial supporter" } })
add("account", "Controls", {
	{ "", "", "Opens the main menu, with your settings, your characters and more.", key = "F10" },
	{ "", "", "After choosing a character: starts at the chosen place. The arrow keys change the place. The last location is only there for 30 minutes after you leave.", key = "Enter" },
})
add("scoreboard", "Controls", {
	{ "", "", "Shows who is online, with their ID and ping. Keep it pressed. The mouse wheel scrolls.", key = "Tab" },
})
add("chat-system", "Controls", {
	{ "", "", "Talks out of character to the people near you, the same as /b.", key = "B" },
	{ "", "", "Answers the last private message you got.", key = "U" },
	{ "", "", "Talks on your radio, the same as /r.", key = "Y" },
})
add("social", "Controls", {
	{ "", "", "Shows or hides the mouse cursor. Right-click a player, vehicle or object then for its options.", key = "M" },
	{ "", "", "Opens or closes your friends list.", key = "O" },
})
add("item-system", "Controls", {
	{ "", "", "Opens or closes your inventory.", key = "I" },
	{ "", "", "Splits an item into two, for items that can be split. /splits shows which.", key = "Shift + click" },
})
add("description", "Controls", {
	{ "", "", "Shows the descriptions of vehicles, notes and properties near you. Keep it pressed.", key = "Left Alt" },
	{ "", "", "Keeps those descriptions on your screen, press it again to stop.", key = "Right Alt" },
})
add("es-system", "Controls", {
	{ "", "", "In the hospital and the fire station: does what the hint on your screen says.", key = "E" },
	{ "", "", "Gets you out of a hospital bed.", key = "Space" },
	{ "", "", "Sprays water while you hold a fire hose. Keep it pressed.", key = "Left mouse", access = "f:2" },
	{ "", "", "Drops the fire hose.", key = "Backspace", access = "f:2" },
})
add("interior_system", "Controls", { { "", "", "Enters or leaves a property, shop or elevator at its marker.", key = "F or Enter" } })
add("vehicle", "Controls", {
	{ "", "", "Turns the engine of your vehicle on or off.", key = "J" },
	{ "", "", "Locks or unlocks your vehicle, or the nearest vehicle or property you have the key of.", key = "K" },
	{ "", "", "Turns the lights of your vehicle on or off.", key = "L" },
	{ "", "", "The horn of a train.", key = "H" },
})
add("hud", "Controls", {
	{ "", "", "Puts your seatbelt on or off. You can turn this key off in the F10 settings.", key = "Z" },
	{ "", "", "Rolls the windows of your vehicle up or down. You can turn this key off in the F10 settings.", key = "X" },
})
add("realism", "Controls", {
	{ "", "", "Turns cruise control on or off at the speed you drive. You can turn this key off in the F10 settings.", key = "C" },
	{ "", "", "Makes the cruise control slower or faster.", key = "- and =" },
	{ "", "", "Pulls or releases the handbrake.", key = "G" },
	{ "", "", "Turns the left indicators, the right indicators or the hazard lights on or off.", key = "[ and ] and =" },
	{ "", "", "Unjams your weapon. Press them one after the other until it works again.", key = "Num - and Num +" },
})
add("pd-system", "Controls", {
	{ "", "", "Turns the emergency lights of an emergency vehicle on or off.", key = "P" },
	{ "", "", "Short press: siren on or off. Keep it pressed: the horn. For the driver of an emergency vehicle.", key = "N" },
	{ "", "", "Changes the sound of the siren.", key = ", and ." },
	{ "", "", "Changes the mode of a multipurpose handgun or police shotgun.", key = "N" },
})
add("weapon", "Controls", {
	{ "", "", "Reloads your weapon.", key = "R" },
	{ "", "", "Switches an automatic weapon between its firing modes.", key = "N" },
})
add("driveby", "Controls", {
	{ "", "", "Leans out of the window with your weapon as a passenger, press it again to go back in.", key = "Right mouse button" },
	{ "", "", "Takes the next or previous weapon while you lean out.", key = "E and Q" },
})
add("animation-system", "Controls", { { "", "", "Stops your animation.", key = "Space" } })
add("dynamic_lighting_flash", "Controls", { { "", "", "Turns the flashlight in your hand on or off.", key = "L" } })
add("job-system", "Controls", { { "", "", "Reels in when a fish bites.", key = "[" } })
add("parachute", "Controls", {
	{ "", "", "Opens your parachute while you fall.", key = "Fire" },
	{ "", "", "Lets go of your parachute.", key = "F or Enter" },
})
add("activities", "Controls", {
	{ "", "", "In the casino: plays at the slot machine, blackjack table, roulette table or wheel of fortune in front of you.", key = "E" },
	{ "", "", "In the casino: places your bet or spins.", key = "Space" },
	{ "", "", "In the casino: leaves the game.", key = "Esc" },
	{ "", "", "At the Santa Maria Fun Pier: buys tickets, sits down on a ride or gets off again, runs a ride during a shift.", key = "E" },
	{ "", "", "On a ride of the Fun Pier: hands up while you hold it.", key = "Space" },
	{ "", "", "On a ride of the Fun Pier: changes the view.", key = "V" },
	{ "", "", "In a bumper car of the Fun Pier: drives it.", key = "W A S D" },
	{ "", "", "At a pool table: opens or joins a game, or takes your shot. The keys for playing are shown on the screen.", key = "E" },
	{ "", "", "In Strike & Cue: at the desk it opens or joins a bowling game, on your lane it takes a ball when it is your turn.", key = "E" },
	{ "", "", "At an arcade machine in Strike & Cue: starts a game. The keys for playing are shown on the screen.", key = "E" },
})
add("death", "Controls", { { "", "", "Shows the names on the graves at the graveyard. Keep it pressed.", key = "Left Alt" } })
add("roadblock-system", "Controls", {
	{ "", "", "While you place a roadblock: higher and lower.", key = "Page Up and Page Down", access = "type:2 type:3 type:4 f:4 f:47 f:83 f:74" },
	{ "", "", "While you place a roadblock: moves it to the sides.", key = "[ ] - =", access = "type:2 type:3 type:4 f:4 f:47 f:83 f:74" },
	{ "", "", "While you place a roadblock: puts it down.", key = "Space", access = "type:2 type:3 type:4 f:4 f:47 f:83 f:74" },
})

-------------------------------------------------------------------------------- Chat
add("chat-system", "Chat", {
	{ "me", "[action]", "Shows an action of your character, for example /me opens the door.", also = "ME Me" },
	{ "do", "[event]", "Describes what happens around you, for example /do The engine breaks down." },
	{ "ame", "[action]", "The same as /me, but only as text above your head." },
	{ "ado", "[event]", "The same as /do, but only as text above your head." },
	{ "status", "[text]", "Keeps a text above your head. /status without a text removes it." },
	{ "b", "[message]", "Out of character chat with the people near you.", key = "B", also = "LocalOOC" },
	{ "s", "[message]", "Shouts, so people further away hear you. In a property it can be heard outside too. /s1 to /s3 shout in your first, second or third language.", also = "s1 s2 s3" },
	{ "c", "[message]", "Talks quietly, only people very close hear you. /c1 to /c3 use your first, second or third language.", also = "c1 c2 c3" },
	{ "w", "[player] [message]", "Whispers to one player next to you. /w1 to /w3 use your first, second or third language.", also = "w1 w2 w3" },
	{ "1", "[message]", "Speaks in your first language without switching to it. /2 and /3 are your second and third language.", also = "2 3" },
	{ "m", "[message]", "Talks through a megaphone. For the police, the government, medics, and everyone with a megaphone." },
	{ "pm", "[player] [message]", "Sends a private out of character message to a player." },
	{ "quickreply", "[message]", "Answers the last private message you got.", key = "U" },
	{ "togpm togglepm", "", "Turns your private messages off or on.", access = "perk:1 trial fmtleader" },
	{ "ignore", "[player]", "Stops the private messages of a player, use it again to get them back. Doesn't work on staff." },
	{ "ignorelist", "", "Shows the players you ignore." },
	{ "ooc", "[message]", "Out of character chat with the whole server. It only works when staff turned it on.", also = "GlobalOOC" },
	{ "toggleooc", "", "Hides or shows the global out of character chat for you." },
	{ "district", "[message]", "Tells everyone in the same district what can be noticed there, for example loud gunshots." },
	{ "focus highlight", "[player] [red] [green] [blue]", "Gives the chat of a player its own colour for you. Use it again on the player to stop." },
	{ "r radio", "[message]", "Talks on the first radio you have.", key = "Y" },
	{ "rlow", "[message]", "Talks on your radio quietly, so fewer people around you hear it." },
	{ "r1", "[message]", "Talks on one radio when you have several: /r1 is the first one, /r2 the second, up to /r20.",
		also = "r2 r3 r4 r5 r6 r7 r8 r9 r10 r11 r12 r13 r14 r15 r16 r17 r18 r19 r20" },
	{ "tuneradio", "[radio slot] [channel]", "Tunes your radio to a channel. Everyone on that channel hears you. Without a slot it takes your first radio." },
	{ "toggleradio", "[radio slot]", "Turns your radio on or off. Without a slot it is for all your radios." },
	{ "pa", "[message]", "Talks through the speakers of the vehicle or property you are in, if you drive it or have its key." },
	{ "don donator dchat", "[message]", "The donator chat.", access = "perk:10 trial scripter" },
	{ "toggledon toggledchat toggledonatorchat", "", "Hides or shows the donator chat for you.", access = "perk:9" },
	{ "togad togglead", "", "Hides or shows advertisements for you.", access = "perk:2" },
	{ "tognews togglenews", "", "Hides or shows the news for you." },
	{ "i", "[message]", "Talks on the news, while you are being interviewed." },
	{ "bu", "[business] [message]", "The out of character chat of your business. The business is only needed when you have more than one." },
	{ "togbusiness togglebusiness togglebusinesschat", "", "Hides or shows the business chat for you." },
	{ "d", "", "This moved to /dep, it only tells you that.", access = "f:1 f:2 f:3 f:4 f:20 f:47 f:50 f:69 f:81 f:134 f:142 f:164" },
})
add("language-system", "Chat", {
	{ "en", "[message]", "Speaks English without switching to it. Every language has its own command: its name (/spanish) or its short code (/es).", also = "fre ws" },
})
add("chance-system", "Chat", {
	{ "luck", "[highest number]", "Rolls a random number from 1 to 100, or to the number you give, and shows it to the people near you." },
	{ "chance", "[0-100]", "Shows the people near you if you succeed, with this chance in percent." },
	{ "flipcoin", "", "Flips a coin and shows heads or tails to the people near you." },
})
add("announcement", "Chat", {
	{ "opm", "[username] [message]", "Sends a private message to a player who is offline. Without anything behind it, it opens a window. Costs GameCoins, except for staff." },
})
add("social", "Chat", {
	{ "friends", "", "Opens or closes your friends list.", key = "O" },
	{ "addfriend", "[player ID]", "Asks a player to be your friend." },
})

-------------------------------------------------------------------------------- Phone
add("phone", "Phone", {
	{ "call", "[number or contact]", "Calls a phone number, or the name of one of your contacts. You need a cellphone or a phone booth." },
	{ "fcall", "[your number] [number]", "Calls with one of your phones, when you have more than one." },
	{ "pickup", "", "Answers the call when your phone rings." },
	{ "hangup", "", "Hangs up, or declines the call." },
	{ "p", "[message]", "Talks into the phone. /plow does it quietly, so fewer people around you hear it.", also = "plow" },
	{ "loudspeaker", "", "Turns the loudspeaker on or off, so people around you hear the other side." },
	{ "sms", "[number] [message]", "Sends a text message. /sms2 to /sms20 send it from your second, third... phone.",
		also = "sms2 sms3 sms4 sms5 sms6 sms7 sms8 sms9 sms10 sms11 sms12 sms13 sms14 sms15 sms16 sms17 sms18 sms19 sms20" },
	{ "togglephone", "[number]", "Turns your phone off or on. Without a number it takes your first phone." },
	{ "phonebook", "[name or number]", "Looks someone up in the phonebook. You need a phonebook." },
	{ "setphonebook setphonebookname setpbname", "[your number] [text]", "Changes under which name people find your number in the phonebook. Without a text it is removed." },
})
add("advertisements", "Phone", { { "ads", "", "Opens or closes the advertisements." } })

-------------------------------------------------------------------------------- Vehicles
add("vehicle", "Vehicles", {
	{ "lock", "", "Locks or unlocks your vehicle, or the nearest vehicle or property you have the key of.", key = "K" },
	{ "lights", "", "Turns the lights of your vehicle on or off.", key = "L" },
	{ "park vehpos", "", "Saves where your vehicle is parked. It comes back there." },
	{ "sell", "[player]", "Sells the aircraft you are in to a player. For other vehicles you need permission from staff (/tempsell)." },
	{ "detach", "", "Takes the trailer off your vehicle." },
	{ "togwindow", "", "Rolls the windows of your vehicle up or down.", key = "X" },
	{ "doors", "", "Opens a window to open and close the doors, the bonnet and the boot of your vehicle." },
	{ "toggleautopark", "", "Doesn't do anything at the moment." },
})
add("realism", "Vehicles", {
	{ "seatbelt belt", "", "Puts your seatbelt on or off.", key = "Z" },
	{ "cc cruisecontrol", "", "Turns cruise control on or off at the speed you drive. Keys - and = change the speed.", key = "C" },
	{ "handbrake kickstand anchor", "", "Pulls or releases the handbrake of a car, the kickstand of a bike or the anchor of a boat.", key = "G" },
	{ "indicator_left", "", "Turns your left indicators on or off.", key = "[" },
	{ "indicator_right", "", "Turns your right indicators on or off.", key = "]" },
	{ "indicator_both", "", "Turns your hazard lights on or off.", key = "=" },
	{ "unhook", "", "Takes the trailer off your vehicle.", also = "detach" },
	{ "fp cockpit", "", "Switches between first person view and the normal camera." },
	{ "togglecradar", "", "Turns your radar detector on or off, when your vehicle has one." },
})
add("vehicle_manager", "Vehicles", {
	{ "thiscar", "", "Shows the ID of the vehicle you are in." },
	{ "oldcar", "", "Shows the ID of the last vehicle you were in. Trial Admins and higher can add a player to see theirs." },
	{ "switchseat", "[seat]", "Moves you to another seat of the vehicle. 0 is the driver." },
	{ "findvehid", "[part of the name]", "Shows the model ID of a vehicle, for example /findvehid infernus." },
	{ "setvehtint", "[player] [0 or 1]", "Puts tinted windows on the vehicle of a player (1), or takes them off (0). Mechanics need the tint in their inventory.", access = "trial job:5" },
})
add("admin-system", "Vehicles", { { "eject", "[player]", "Throws a player out of the vehicle you are driving." } })
add("description", "Vehicles", { { "ed editdescription", "", "Changes the description of the vehicle you are in. You need its key." } })
add("carradio", "Vehicles", {
	{ "setvol", "[0-100]", "Changes how loud the radio of your vehicle is." },
	{ "radios", "", "Opens the radio stations. You can buy your own station there with GameCoins." },
})
add("glue-system", "Vehicles", { { "glue", "", "Fixes you, or the vehicle you drive, to the vehicle you stand on. Use it again to come loose." } })
add("modloader", "Vehicles", { { "vehmods vmods", "", "Shows which vehicles are replaced by the server, to turn them off or on for yourself.", key = "F4" } })
add("gps", "Vehicles", { { "gps", "[zip code]", "Shows the way to a zip code. Without one it clears the route. You need a GPS." } })
add("heligrab", "Vehicles", {
	{ "grab", "", "Hangs on to the skids of a helicopter you stand next to." },
	{ "drop", "", "Lets go of the helicopter." },
})
add("pd-system", "Vehicles", { { "fastrope", "", "Slides down a rope from a Maverick or Raindance helicopter." } })
add("tow-system", "Vehicles", { { "towtruck", "", "Shows the towing company where you are, use it again to stop." } })
add("vehicle-interiors", "Vehicles", { { "windows", "", "The windows of vehicle interiors. A scripter turned this off for now." } })

-------------------------------------------------------------------------------- Properties
add("interior_system", "Properties", {
	{ "sell", "[player]", "Sells the property you are in to a player next to you. Let them pay you with /pay." },
	{ "sellproperty", "", "Sells the property you are in back to the government." },
	{ "unrent", "", "Stops renting the property you are in." },
	{ "intset intsettings interiorsettings", "", "Opens the settings of the property you are in. You need its key." },
	{ "movesafe", "", "Moves the safe to where you stand. You need the key of the property." },
	{ "getintid getinteriorid", "", "Shows the ID of the interior you are in." },
	{ "goup antifall falling lifealert", "", "Brings you back to the entrance when you fell through the floor of a property." },
})
add("interior-manager", "Properties", {
	{ "setinttomyfaction", "[faction ID]", "Gives the property you are in to your faction.", access = "can:any:manage_interiors" },
})
add("elevator-system", "Properties", { { "fixnearbye fixnearbyelevators", "", "Repairs the elevators near you, when they don't take you to the right place." } })
add("business-system", "Properties", { { "setbiznote", "[message]", "Changes the text people see when they enter your business. Use it inside, you need the key." } })
add("npc", "Properties", {
	{ "checksupplies", "", "Shows how many supplies your business has." },
	{ "checksupply", "[itemID:itemValue]", "Shows how many of one item the business you are in has." },
	{ "nearbyshops nearbynpcs", "", "Shows the IDs of the shop workers near you. In your own business, or anywhere for staff." },
	{ "moveshop movenpc", "[shop ID]", "Moves a shop worker to where you stand. In your own business, or anywhere for staff." },
})
add("job-system-trucker", "Properties", { { "ordersupplies", "[money]", "Orders supplies for the business you are in, a trucker brings them." } })
add("texture-system", "Properties", { { "texlist", "", "Opens the textures of the property you are in, to change its walls, floors and more. You need the key. Lead Admins and scripters on duty don't." } })
add("gate-manager", "Properties", { { "gate", "[code]", "Opens or closes the gates close to you. The code is only for gates with a password. Clicking the gate works too. At the mansion above the Vinewood Sign it opens the gate and the doors, from the outside only for the owner." } })
add("realtime-system", "Properties", { { "settime", "[day or night]", "Makes the inside of a property lighter or darker for you." } })
add("bank", "Items", {
	{ "", "", "On an ATM: puts in your bank card. Type your PIN to take money out, pay it in or send it.", key = "Right click" },
	{ "", "", "At the bank in Rodeo: goes in and out, talks to the people of the bank (money, cards, loans, deposit boxes), opens doors, and opens your deposit box at the table in the vault.", key = "E" },
	{ "", "", "At the stock exchange near Pershing Square: goes in and out, trades shares at a broker or a desk, rings the opening bell, and touches the golden bull. The phone has the app 'Stocks'.", key = "E" },
})
add("computers-system", "Properties", { { "ctl+alt+del", "", "Closes the window of a computer when it got stuck." } })
add("sittablechairs", "Properties", { { "stand", "", "Stands up from your chair." } })
add("freecam-tv", "Properties", { { "tv", "", "Watches the television broadcast, when there is one and you are in a property or have a portable TV." } })
add("official-interiors", "Properties", { { "listints listinteriors", "[from ID] [to ID]", "Lists the interiors that can be used for properties." } })

-------------------------------------------------------------------------------- Items
add("item-system", "Items", {
	{ "useitem", "[item ID] [value]", "Uses an item from your inventory, without opening it. Handy for key binds." },
	{ "carried", "[detailed]", "Shows how much you carry and how much you can carry. /carried detailed shows it for every item." },
	{ "splits", "", "Shows the items that can be split." },
	{ "sortmoney", "[money in one stack] [amount]", "Splits a stack of money in your inventory into two." },
	{ "combinemoney", "", "Puts all your money together in one stack." },
	{ "writenote", "[text]", "Writes a note that you can give away or put down." },
	{ "breathtest", "[player]", "Checks if a player drank alcohol. You need a breathalyser." },
})
add("realism", "Items", {
	{ "throwaway", "", "Throws away your cigarette or joint." },
	{ "switchhand", "", "Takes your cigarette or joint in the other hand." },
	{ "passjoint", "[player]", "Passes your joint to a player." },
})
add("artifacts", "Items", {
	{ "myartifacts", "", "Shows the items your character wears, like a mask or a helmet." },
	{ "removeartifacts", "", "Takes off everything your character wears. Use it when something got stuck." },
})
add("weapon", "Items", {
	{ "togattach toggleattach", "", "Chooses which of your weapons people see on your body, and where." },
	{ "getmode", "", "Shows the firing mode of your weapon.", key = "N to change it" },
})
add("pd-system", "Items", {
	{ "toglaser togglelaser", "", "Turns the laser of your weapon on or off." },
	{ "switchmode", "", "Changes the mode of a multipurpose handgun. The radar and tazer mode are for the police and the government.", key = "N" },
})
add("tag-system", "Items", { { "settag", "[1-8]", "Chooses which tag you spray with a spray can." } })
add("license-system", "Items", { { "showlicenses", "[player]", "Shows your licenses to a player." } })
add("lottery-system", "Items", {
	{ "checkjackpot", "", "Shows how much you can win in the lottery." },
	{ "checknumber", "", "Shows the number of the lottery." },
})
add("clothes", "Items", {
	{ "getskin gskin skininfo", "", "Shows the ID of your skin and of your clothing." },
	{ "flushskins", "", "Loads the clothing of everyone again. Use it when skins look wrong." },
})
add("item-texture", "Items", { { "cancelpreview", "", "Stops the preview of a texture." } })

-------------------------------------------------------------------------------- Jobs
add("job-system", "Jobs", {
	{ "myjob", "", "Shows your job, your level and your progress." },
	{ "endjob quitjob", "", "Quits your job." },
	{ "fish", "", "Casts your fishing line. You need a fishing rod and have to stand on a boat." },
	{ "stopfishing", "", "Stops fishing." },
	{ "startbus", "", "Starts a bus route. Get in a bus or coach first.", access = "job:3" },
	{ "copykey", "[1 = house, 2 = business, 3 = vehicle] [key ID]", "Copies one of your keys for $25.", access = "job:6" },
	{ "taxilight", "", "Turns the light on the roof of your taxi on or off." },
	{ "photoheli", "", "Turns the camera of a news helicopter on or off.", access = "type:6" },
})
add("job-system", "Controls", { { "", "", "Casts your line again, while you are fishing.", key = "[" } })
add("cargo", "Jobs", { { "shipping", "", "Opens the import orders of your company.", access = "can:74:add_member can:104:add_member" } })

-------------------------------------------------------------------------------- Misc
add("chat-system", "Misc", {
	{ "pay", "[player] [amount]", "Gives money to a player next to you." },
	{ "charity", "[amount]", "Gives money away to charity. You don't get it back." },
})
add("admin-system", "Misc", {
	{ "id getid", "[player]", "Shows the ID and name of a player, from a part of the name or the ID." },
	{ "atp", "", "Accepts that a staff member teleports you." },
	{ "dtp", "", "Refuses that a staff member teleports you." },
	{ "seefar", "[250-20000]", "Changes how far you can see. /seefar -1 is normal again." },
	{ "checkskin", "", "Shows the ID of your skin." },
	{ "charitygc", "[amount]", "Gives GameCoins away to charity. You don't get them back." },
	{ "oldpilot", "[your name]", "Shows your old pilot license, from before LSIA gave them out." },
	{ "getpos", "", "Shows your position and copies it, for example for a report." },
})
add("hud", "Misc", {
	{ "stats", "", "Shows your hours, money, vehicles, properties and more. Trial Admins and higher can add a player to see theirs." },
	{ "admins gms staff", "", "Shows the staff who are online and who is on duty." },
	{ "limitfps", "[25-60]", "Limits your FPS." },
	{ "togOverlay toggleOverlay", "", "Turns the information boxes on the side of your screen off or on." },
})
add("help", "Misc", {
	{ "report", "", "Opens this window at the Report Center, to ask staff for help or to report a player.", key = "F1" },
	{ "helpme", "", "Opens a small window with quick help." },
})
add("report", "Misc", {
	{ "er endreport", "", "Closes your own report, when it is solved." },
	{ "reportlazyfix", "", "Repairs your report settings. Use it when staff don't get your reports or you don't see them." },
})
add("account", "Misc", {
	{ "home", "", "Opens the main menu, with your settings, your characters and more.", key = "F10" },
	{ "clearchat", "", "Empties your chat." },
	{ "togglechatbubbles", "", "Turns the chat bubbles above heads off or on." },
	{ "togglehud", "", "Hides or shows the HUD." },
	{ "showc", "", "Hides the mouse cursor when it got stuck." },
})
add("social", "Misc", {
	{ "look", "[player]", "Shows how a character looks: age, race and description." },
	{ "editlook", "", "Changes the description of your own character." },
	{ "togglecursor", "", "Shows or hides the mouse cursor.", key = "M" },
})
add("mods", "Misc", {
	{ "showfps", "", "Shows or hides your FPS." },
	{ "mall", "", "Shows all stores of the Verona Mall and the way to them. Owners and mall leaders change their stores there." },
	{ "shutter", "", "Closes or opens the shutter of a store in the Verona Mall. Stand next to it, you need a key." },
	{ "mallmusic", "", "Turns the music of the Verona Mall off or on, only for you." },
	{ "bags", "", "Shows your luxury bags. Carry one, put it away, sell or give it." },
	{ "mallbags", "", "For the leaders of the Verona Mall: prices of the bags, limited editions and sales." },
	{ "mallcars", "", "For the leaders of the Verona Mall: the cars of Premium Cars, their price, stock and place in the showroom." },
})
add("payday", "Misc", { { "timesaved", "", "Shows how many minutes you still need for your next payday." } })
add("saveplayer-system", "Misc", { { "saveme", "", "Saves your character right now. It also happens by itself." } })
add("prison-system", "Misc", { { "jailtime", "", "Shows your cell and how long you still have to stay in jail. The time runs twice as fast while you are online." } })
add("es-system", "Misc", { { "recoverytime", "", "Shows how long you still have to recover." } })
add("health-addon", "Misc", {
	{ "diagnose", "[player]", "Looks at the injuries of a player next to you. They have to agree. Without a player it shows your own." },
	{ "irespond", "[y or n]", "Answers when someone wants to look at your injuries." },
	{ "treataccept", "[y or n]", "Answers when a medic wants to treat you." },
	{ "injure", "[player] [sharp/blunt] [high/mid/low or bodypart] [light/heavy]", "Gives a player next to you an injury. Only use it when it fits your roleplay." },
})
add("selfck-system", "Misc", {
	{ "selfck", "", "Asks staff to kill your own character for good (character kill)." },
	{ "cancelck", "", "Takes back your request for a character kill." },
})
add("factions", "Misc", { { "gettax", "", "Shows the taxes and the welfare for unemployed people." } })
add("event-system", "Misc", {
	{ "pickball", "", "Picks up a basketball next to you, or starts dribbling." },
	{ "shootball", "", "Throws the ball at the nearest basket." },
	{ "passball", "", "Passes the ball in the direction you look." },
	{ "dropball", "", "Drops the ball." },
	{ "baskethelp", "", "Explains basketball, on the court." },
	{ "golf", "", "During a round of golf: shows or hides the scorecard. Otherwise: shows the way to the golf island." },
	{ "observatory", "", "Shows the way to the Los Santos Observatory with its telescopes." },
	{ "starbook", "", "Opens your star book: everything that you have found in the night sky." },
	{ "mansion", "[open or alarm]", "For who has a key of the mansion above the Vinewood Sign: open lets guests in for a moment (only the owner), alarm turns the alarm on or off." },
	{ "podium", "[text]", "At the microphone in the press room of the VIP airport: everybody in the building hears you." },
})
add("realism", "Misc", {
	{ "setwalk setwalkingstyle", "[style ID]", "Changes how your character walks. /walklist shows the IDs." },
	{ "walklist", "", "Shows the IDs of the walking styles." },
})

-------------------------------------------------------------------------------- Factions
local EMERGENCY = "type:2 type:3 type:4"
local ROADBLOCKS = "type:2 type:3 type:4 f:4 f:47 f:83 f:74"
add("factions", "Factions", {
	{ "faction", "", "Opens or closes the menu of your factions.", key = "F3", access = "faction" },
	{ "setbudget", "[faction ID] [money]", "Pays money from the government to a faction.", access = "gov" },
	{ "settax", "[0-30]", "Changes the tax on what people buy.", access = "gov" },
	{ "setincometax", "[0-25]", "Changes the tax on wages.", access = "gov" },
	{ "setwelfare", "[money]", "Changes how much people without a job get.", access = "gov" },
	{ "govlicense", "[type] [business name]", "Makes a business license. Without anything behind it, it shows the types.", access = "gov" },
})
add("activities", "Misc", { { "parkmusic", "", "Turns the music of the Santa Maria Fun Pier off or on, only for you." } })
add("activities", "Factions", {
	{ "funpier", "[open or close]", "Shows how much the Santa Maria Fun Pier earned, and opens or closes it.", access = "gov lead leadscripter" },
	{ "vipairport", "", "Shows the members, the hangars and how much the VIP airport earned.", access = "gov lead leadscripter" },
	{ "vipairport", "[give or remove] [player] [weeks]", "Gives or takes away the membership of the VIP airport for free.", access = "lead leadscripter" },
	{ "casino", "[open or close]", "Shows how much the casino earned, and opens or closes it.", access = "gov lead leadscripter" },
})
add("duty", "Factions", { { "duty", "", "Goes on or off duty, at a duty point of your faction.", access = "faction" } })
add("chat-system", "Factions", {
	{ "f", "[message]", "The out of character chat of your first faction. /f2 to /f5 are your other factions.", access = "faction", also = "f1 f2 f3 f4 f5" },
	{ "togfaction togglefaction", "", "Hides or shows the faction chat for you. Add a number for your other factions, for example /togfaction2.", access = "faction",
		also = "togfaction1 togfaction2 togfaction3 togfaction4 togfaction5 togglefaction1 togglefaction2 togglefaction3 togglefaction4 togglefaction5" },
	{ "fl", "[message]", "The chat for the leaders of your first faction. /fl2 to /fl5 are your other factions.", access = "can:any:use_fl", also = "fl1 fl2 fl3 fl4 fl5" },
	{ "togf togglef", "", "Turns the faction chat off or on for the whole faction. Add a number for your other factions, for example /togf2.", access = "can:any:toggle_chat",
		also = "togf1 togf2 togf3 togf4 togf5 togglef1 togglef2 togglef3 togglef4 togglef5" },
	{ "hq", "[message]", "Talks as headquarters to everyone in your faction. On duty only.", access = "can:any:use_hq" },
	{ "gov", "[message]", "Sends an announcement to the whole city. For leaders who are on duty.", access = "can:1:add_member can:2:add_member can:3:add_member can:47:add_member can:59:add_member" },
	{ "gooc", "[message]", "The out of character chat of the police, the government and the medics together.", access = EMERGENCY },
	{ "toggov", "", "Hides or shows that chat (/gooc) for you.", access = EMERGENCY },
	{ "dep department", "[message]", "The department radio, all city departments hear it.", access = "f:1 f:2 f:3 f:4 f:20 f:47 f:50 f:69 f:81 f:134 f:142 f:164" },
	{ "med medical", "[message]", "The radio of the medical departments.", access = "f:2 f:164" },
	{ "air airradio", "[message]", "The radio for aircraft and the tower.", access = "f:47" },
	{ "airportpa", "[message]", "Talks through the speakers of an airport.", access = "f:47" },
	{ "hospitalpa", "[message]", "Talks through the speakers of the hospital.", access = "f:2 f:164" },
	{ "mir", "", "Reads a suspect their rights.", access = "f:1 f:50" },
	{ "interview", "[player]", "Invites a player for an interview. They answer with /i.", access = "type:6" },
	{ "endinterview", "[player]", "Ends the interview with a player.", access = "type:6" },
})
add("item-system", "Factions", {
	{ "issuebadge", "[player]", "Gives a member of your faction a badge or ID card with their rank, a random number and their last name. Use it again after a promotion: the number stays the same.", access = "can:any:set_member_duty" },
})
add("vehicle", "Factions", {
	{ "fpark fvehpos", "", "Saves where a faction vehicle is parked. It comes back there.", access = "can:any:respawn_vehs" },
})
add("mdc", "Factions", {
	{ "mdc", "", "Opens the police computer: files with photos, 911 calls, live map and cameras. Use it in a vehicle of your faction. You need an account and must be on duty.", access = "faction" },
	{ "apblist", "", "Shows or hides the list of wanted people and vehicles on your screen.", access = "type:2 type:3" },
	{ "refreshpilotlicenses", "", "Loads the pilot licenses in the computer again.", access = "can:47:add_member trial scripter" },
})
add("pd-system", "Factions", {
	{ "backup", "", "Shows your colleagues where you are so they can help you, use it again to stop. On duty only.", access = EMERGENCY },
	{ "checkcctv", "", "Opens the cameras of the LSPD: the CCTVs of the city and the speed cameras, drones, helicopters, body cams, the dash cams of patrol cars, and recordings. The mouse wheel zooms, the arrow keys go to the next camera. On duty only.", access = "f:1" },
	{ "bodycam", "", "Turns your body cam on or off. Officers on duty can watch it live with /checkcctv, and save its last 3 minutes. On duty only.", access = "f:1" },
	{ "", "", "Flies the police drone: use the item in your inventory, outside and on foot. The keys are shown on the screen, and Backspace sends it home. Officers on duty can watch it live with /checkcctv. On duty only.", key = "I", access = "f:1" },
	{ "truck", "", "Folds the command truck of the LSPD out or in: mast, dish, steps, awning and the wider room. Stand next to it or sit in its Linerunner. On duty only, and it has to stand still. Inside, the E key opens each work place.", access = "f:1" },
	{ "helicam", "", "Opens or closes the camera of an LSPD helicopter you sit in. It has a searchlight, reads plates and locks on a car or a person, which officers then see on their map. The keys are shown on the screen. A pilot who uses it flies with the autopilot. On duty only.", key = "H", access = "f:1" },
	{ "", "", "Folds the riot barricade of the S.W.A.T. in or out: right-click the vehicle and choose it in the menu.", key = "M", access = "f:1" },
	{ "", "", "Turns the microphone in front of the station on or off, while you stand behind it. Everybody on the plaza hears what you say.", key = "E", access = "f:1" },
	{ "pdcodes", "", "Shows the radio codes of the police.", access = "f:1" },
	{ "dispatch", "", "Opens the dispatch computer. You need a dispatch device.", access = "f:1 f:50" },
	{ "ticket", "[vehicle ID]", "Writes a ticket for a player or a vehicle. You choose the articles of the law book, which set the lowest and highest fine.", access = "f:1 f:2 f:50" },
	{ "fingerprint", "[player]", "Takes the fingerprint of a player next to you.", access = "type:2" },
	{ "emp", "[player]", "Stops the vehicle of a player, when it has an anti-theft system. For leaders who are on duty.", access = "type:2" },
	{ "apb", "", "Shows who and what the police are looking for.", access = "type:2 type:3" },
	{ "newapb", "[description]", "Adds a person or vehicle that the police are looking for. On duty only.", access = "type:2 type:3" },
	{ "delapb", "[ID]", "Removes one of those. On duty only.", access = "type:2 type:3" },
	{ "snakecam", "", "Looks under the door of a property with a small camera. The mouse wheel zooms.", access = "admin f:1 f:59" },
	{ "togglecarflashers", "", "Turns the emergency lights of your vehicle on or off.", key = "P", access = EMERGENCY .. " f:4" },
	{ "togglesirens", "", "Turns the siren of your vehicle on or off.", key = "N", access = EMERGENCY .. " f:4" },
	{ "togspeedcam togglespeedcam togspeed", "[speed, 30 or more]", "Turns the speed camera in your police vehicle on or off. It warns for everyone who drives faster.", access = "f:1 f:50",
		also = "togspeedcamera togglespeedcamera togglespeed" },
	{ "resetspeedcam resetspeed", "", "Clears the last vehicle on your speed camera.", access = "f:1 f:50", also = "resetspeedcamera" },
	{ "speedmode", "", "Shows your speed camera in a window or in the chat.", access = "f:1 f:50" },
	{ "toganpr toggleanpr", "", "Turns the number plate reader of your police vehicle on or off. The vehicle needs one.", access = "f:1 f:50", also = "toganprcamera toganprcam" },
	{ "resetanpr", "", "Clears the last number plate on your reader.", access = "f:1 f:50", also = "resetanprcam resetanprcamera" },
	{ "k9", "[name]", "Calls your police dog, or sends it away.", access = "dog" },
	{ "k9status", "", "Lets your police dog wait or follow you.", access = "dog" },
	{ "k9attack", "[player]", "Lets your police dog attack a player, use it again to stop.", access = "dog:attack" },
})
add("camera-system", "Factions", { { "togglespeedcam", "", "Turns the fixed speed camera whose area you are in off or on.", access = "type:2" } })
add("prison-system", "Factions", {
	{ "arrest", "", "Opens the list of prisoners. At the cells of the LSPD or in the intake of the prison you can jail a player, for days, hours and minutes, or bring back someone who escaped.", access = "type:2 f:81 trial" },
	{ "prisongates", "", "Opens the window with all gates of the Federal Prison. You have to be there.", access = "f:1 f:81 trial" },
	{ "prisonalarm", "", "Turns the alarm of the Federal Prison on or off. While it is on, all gates are closed and stay closed. You have to be there.", access = "f:1 f:81 trial" },
	{ "intercom", "[message]", "Talks through the speakers of the prison. You have to be there.", access = "f:1" },
})
add("spike-system", "Factions", {
	{ "throwspikes", "", "Puts a spike strip on the road.", access = "type:2" },
	{ "removespikes", "[ID]", "Takes a spike strip off the road again.", access = "type:2" },
})
add("roadblock-system", "Factions", {
	{ "rbs", "", "Opens the roadblocks. Choose one and put it down.", access = ROADBLOCKS },
	{ "nearbyrb nearbyrbs", "", "Shows the IDs of the roadblocks near you.", access = ROADBLOCKS },
	{ "delrb delroadblock", "[ID]", "Removes a roadblock.", access = ROADBLOCKS },
})
add("toll", "Factions", {
	{ "toll", "", "Opens the toll booth near you. On duty only.", access = "faction" },
	{ "tolllock", "[ID]", "Closes or opens a toll booth for everyone.", access = "f:1 f:87 f:59 trial" },
})
add("license-system", "Factions", { { "weaponlicenses", "", "Opens the weapon licenses. The police need the right key card.", access = "lead f:1 f:50 f:59" } })
add("es-system", "Factions", {
	{ "heal", "[player] [price]", "Heals a player next to you. You need a first aid kit. Bullets and broken bones are only stabilized, they need the hospital.", access = "type:4" },
	{ "examine", "[player]", "Shows the injuries of a player next to you.", access = "type:4" },
	{ "recovery", "[player] [hours]", "Keeps a player in the hospital to recover. It costs them money.", access = "type:4 trial" },
	{ "prescribe", "[prescription]", "Makes a bottle of medicine for roleplay. Real prescriptions: right-click a patient, then Medical care.", access = "type:4" },
	{ "bill", "[player] [amount]", "Sends a player a medical bill. Their insurance pays a part. On duty only.", access = "f:2 f:164" },
	{ "assist", "", "Shows the LSES where you are so they can help you, use it again to stop. On duty only.", access = "type:4" },
	{ "resetassist", "", "Removes that call for help. For leaders.", access = "can:2:add_member trial" },
})
add("health-addon", "Factions", { { "treat", "[player] [bodypart or all]", "Treats the injuries of a player in the hospital. Staff can do it everywhere.", access = "f:2 trial supporter" } })
add("admin-system", "Factions", {
	{ "unrecovery", "[player]", "Ends the recovery of a player.", access = "type:4 trial" },
	{ "issuepilot issuepc", "", "Isn't used any more. Pilot licenses are given in the police computer (/mdc).", access = "can:47:add_member lead", also = "issuepilotcert issuepilotcertificate" },
})
add("realism", "Factions", {
	{ "nearbycks", "", "Shows the bodies of killed characters near you.", access = "type:4 trial" },
	{ "lc", "", "Opens the controls of the ladder. Sit in the ladder truck.", access = "f:2" },
	{ "fixladder", "", "Brings the ladder back when it stayed behind. Sit in the ladder truck.", access = "f:2" },
})
add("LSFD", "Factions", { { "alarm", "", "Sounds the alarm at the station: siren, red lights and voice, and the garage opens.", access = "f:2" } })
add("tow-system", "Factions", {
	{ "impoundbike", "", "Impounds the bike you sit on, in the impound lot.", access = "f:4" },
	{ "resettowbackup", "", "Removes the call for a tow truck. For leaders.", access = "can:4:add_member trial" },
})
add("insurance", "Factions", { { "insurance", "", "Opens the insurance company. On duty only.", access = "faction" } })
add("freecam-tv", "Factions", {
	{ "starttv", "", "Starts a television broadcast.", access = "f:20" },
	{ "movetv", "", "Moves the television camera to where you are. Do it before you start the broadcast.", access = "f:20" },
	{ "endtv", "", "Ends the television broadcast.", access = "f:20" },
	{ "watchers", "", "Shows how many people watch the broadcast.", access = "f:20" },
})
add("sfia", "Factions", {
	{ "atcvision", "", "Shows the names and heights of aircraft, in the control tower.", access = "f:47" },
	{ "setcallsign", "[vehicle ID] [callsign]", "Gives an aircraft a callsign.", access = "can:47:respawn_vehs admin" },
	{ "clearcallsign", "[vehicle ID]", "Removes the callsign of an aircraft.", access = "can:47:respawn_vehs admin" },
	{ "refreshvmat", "", "Loads the aircraft on the radar again.", access = "can:74:respawn_vehs trial supporter scripter" },
})
add("sapt-system", "Factions", {
	{ "busann", "", "Announces the next stop in your bus.", access = "f:64" },
	{ "ibisadmin", "", "Changes the bus lines and stops. For leaders.", access = "f:64" },
})
