--[[
	The riot barricade of the S.W.A.T.: a wall of three sections in front of the vehicle, which folds in and out.
	The state is in the element data "riotBarricade" of the vehicle. Every player makes the sections of the vehicles near them.
]]

Barricade = {
	MODEL = 601, -- the vehicle that has one
	DATA = "riotBarricade", -- true while it is up, or on its way up
	DURATION = 4000, -- how long it takes to fold in or out
	MAX_SPEED = 25, -- km/h while it is up
	START_SPEED = 5, -- km/h, above this it can't be folded out
}
