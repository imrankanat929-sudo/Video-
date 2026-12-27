-- Карточка существа, общая для магазина, инвентаря, мутаций и коллекции.
local Shared = game:GetService("ReplicatedStorage").Shared
local Specimens = require(Shared.Config.Specimens)
local Rarities = require(Shared.Config.Rarities)
local Mutations = require(Shared.Config.Mutations)
local SpecimenModels = require(Shared.SpecimenModels)
local Format = require(Shared.Format)
local Kit = require(script.Parent.Kit)

local C = Kit.C

return function(id: string, trait: string?, parent: Instance, clickable: boolean?)
	local info = Specimens.byId[id]
	local rarity = Rarities[info.rarity]
	local frame = Kit.make(if clickable then "TextButton" else "Frame", { Name = id, BackgroundColor3 = C.card }, { Kit.corner(12) })
	if clickable then
		frame.Text = ""
		frame.AutoButtonColor = true
	end
	local border = Kit.stroke(3, if trait then Mutations.traits[trait].color else rarity.color)
	border.Parent = frame
	Kit.make("Frame", { Name = "Glow", Size = UDim2.new(1, 0, 0, 92), BackgroundColor3 = rarity.color, BackgroundTransparency = 0.72, Parent = frame }, { Kit.corner(12) })
	local icon = Kit.specimenIcon(id, trait, { Name = "Icon", Size = UDim2.new(1, 0, 0, 92), ZIndex = 2, Parent = frame })
	local title = Kit.text({ Name = "Title", Text = SpecimenModels.displayName(id, trait), TextSize = 18, Size = UDim2.new(1, -10, 0, 22), Position = UDim2.fromOffset(5, 92), ZIndex = 3, Parent = frame })
	local rare = Kit.text({ Name = "Rarity", Text = info.rarity:upper(), TextColor3 = rarity.color, TextSize = 14, Stroke = 1.5, Size = UDim2.new(1, -10, 0, 16), Position = UDim2.fromOffset(5, 113), ZIndex = 3, Parent = frame })
	local income = Kit.text({ Name = "Income", TextColor3 = C.green, Text = "", TextSize = 16, Size = UDim2.new(1, -10, 0, 18), Position = UDim2.fromOffset(5, 129), ZIndex = 3, Parent = frame })
	frame.Parent = parent
	return {
		frame = frame, border = border, icon = icon, title = title, rarity = rare, income = income,
		setIncome = function(perSec: number)
			income.Text = "+" .. Format.money(perSec) .. "/s"
		end,
	}
end
