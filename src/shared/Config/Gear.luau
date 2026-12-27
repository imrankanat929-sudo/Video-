--[[
	Снаряжение. defense — охрана базы: покупается один раз и остаётся после Rebirth.
	gadget — расходники вора: price — минимум, цена растёт вместе с доходом (Formulas.gadgetPrice).
]]
local list = {
	{ id = "Trap", kind = "defense", icon = "🪤", name = "Bear Traps", desc = "Two traps in your aisle. Snap on intruders for 3s", price = 20e3 },
	{ id = "Laser", kind = "defense", icon = "🚨", name = "Laser Door", desc = "Blinking lasers at the entrance stun intruders", price = 150e3 },
	{ id = "Dog", kind = "defense", icon = "🐕", name = "Guard Dog", desc = "Three heads! Chases and bites whoever carries your specimen", price = 1.5e6 },
	{ id = "Speed", kind = "gadget", icon = "⚡", name = "Speed Drink", desc = "+45% speed for 6s", price = 1500 },
	{ id = "Hook", kind = "gadget", icon = "🪝", name = "Grappling Hook", desc = "Pulls you 35m forward", price = 2500 },
	{ id = "Cloak", kind = "gadget", icon = "👻", name = "Ghost Cloak", desc = "Almost invisible for 7s. Traps and dogs can't see you", price = 4000 },
}

local byId = {}
for _, g in list do
	byId[g.id] = g
end

return {
	list = list, byId = byId,
	MAX_ITEMS = 9, COOLDOWN = 15,
	SPEED_TIME = 6, SPEED_MULT = 1.45, CLOAK_TIME = 7, HOOK_RANGE = 35,
	TRAP_STUN = 3, TRAP_REARM = 20,
	LASER_ON = 3, LASER_OFF = 2.5, LASER_STUN = 1.5, LASER_IMMUNITY = 6,
	DOG_SPEED = 21, DOG_STUN = 2, DOG_REST = 25,
}
