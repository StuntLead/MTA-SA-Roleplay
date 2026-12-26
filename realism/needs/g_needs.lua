-- Hunger and thirst: the numbers behind them. Both go from 100 (full) to 0 (empty).
Needs = {
	HUNGER_HOURS = 3, -- how long a full bar lasts while playing
	THIRST_HOURS = 2,
	SPRINT_THIRST = 1 / 8, -- thirst used by every second of sprinting, on top of that

	LOW = 20, -- from here on the vision fades because of hunger
	AFTER_DEATH = 50, -- someone who died gets at least this much back

	SPRINT_SECONDS_FULL = 120, -- how long someone can sprint with full thirst
	SPRINT_SECONDS_EMPTY = 5, -- and with none
	REST_SECONDS = 10, -- how long someone is tired after that
}

function Needs.getSprintSeconds(thirst)
	return Needs.SPRINT_SECONDS_EMPTY + (Needs.SPRINT_SECONDS_FULL - Needs.SPRINT_SECONDS_EMPTY) * thirst / 100
end
