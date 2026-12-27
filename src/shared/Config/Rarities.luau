local rgb = Color3.fromRGB

local Rarities = {
	Common = { order = 1, color = rgb(190, 200, 215) },
	Uncommon = { order = 2, color = rgb(92, 220, 110) },
	Rare = { order = 3, color = rgb(70, 160, 255) },
	Epic = { order = 4, color = rgb(190, 90, 255) },
	Legendary = { order = 5, color = rgb(255, 180, 40) },
	Mythical = { order = 6, color = rgb(255, 70, 130) },
	Secret = { order = 7, color = rgb(255, 60, 60) },
}

return Rarities
