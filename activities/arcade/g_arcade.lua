--[[
	The arcade machines in Strike & Cue. Every machine with one of these models can be played, also when a scripter puts one
	somewhere else with /mapeditor. In the hall a game costs money.
]]

Arcade = {}

Arcade.PRICE = 2
Arcade.MAX_RECORDS = 5
Arcade.REACH = 3 -- metres between a player and the machine

-- maxRate: nobody can make more points in a second, better scores aren't believed
Arcade.GAMES = {
	monkey = { name = "Go Go Space Monkey", maxRate = 1500 },
	bees = { name = "Bee Bee Gone!", maxRate = 400 },
	duality = { name = "Duality", maxRate = 900 },
}
Arcade.MODELS = { [2681] = "monkey", [2872] = "monkey", [2778] = "bees", [2779] = "duality" }
