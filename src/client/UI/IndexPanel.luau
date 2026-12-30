local Shared = game:GetService("ReplicatedStorage").Shared
local Specimens = require(Shared.Config.Specimens)
local Eggs = require(Shared.Config.Eggs)
local Formulas = require(Shared.Formulas)
local Format = require(Shared.Format)
local State = require(script.Parent.Parent.State)
local Kit = require(script.Parent.Kit)
local SpecimenCard = require(script.Parent.SpecimenCard)

local C = Kit.C

return function()
	local panel = Kit.panel("Index", "📖 COLLECTION INDEX", C.teal, Vector2.new(800, 540))
	local info = Kit.text({ Text = "", TextSize = 20, TextColor3 = C.yellow, Size = UDim2.new(1, 0, 0, 28), Parent = panel.content })
	local grid = Kit.grid({ Size = UDim2.new(1, 0, 1, -36), Position = UDim2.fromOffset(0, 36), Parent = panel.content }, UDim2.fromOffset(142, 156), 9)
	local cards = {}

	local function refresh()
		local index = State.data.index
		for i, s in Specimens.list do
			local card = cards[s.id]
			if not card then
				card = SpecimenCard(s.id, nil, grid)
				card.frame.LayoutOrder = i
				cards[s.id] = card
			end
			local found = index[s.id] == true
			card.icon.ImageColor3 = if found then C.white else Color3.new(0, 0, 0)
			card.title.Text = if found then s.name else "???"
			card.income.Text = if found then "+" .. Format.money(s.income) .. "/s" elseif s.egg then `🥚 {Eggs.byId[s.egg].name}` elseif s.exclusive then "💎 Store" elseif s.hybrid then "Mutation only" elseif s.shop then "In the Shop" else "Very rare"
			card.income.TextColor3 = if found then C.green else C.dim
		end
		local n = Formulas.countIndex(index)
		info.Text = `Discovered {n}/{#Specimens.list}  •  Bonus: +{n}% income`
	end
	panel.onOpen = refresh
	State.onChange(function()
		if Kit.isOpen("Index") then
			refresh()
		end
	end)
end
