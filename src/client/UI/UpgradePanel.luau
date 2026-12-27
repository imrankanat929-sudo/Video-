local Shared = game:GetService("ReplicatedStorage").Shared
local Upgrades = require(Shared.Config.Upgrades)
local Formulas = require(Shared.Formulas)
local Format = require(Shared.Format)
local State = require(script.Parent.Parent.State)
local Kit = require(script.Parent.Kit)

local C = Kit.C
local make = Kit.make

return function()
	local panel = Kit.panel("Upgrades", "⬆ UPGRADES", C.green, Vector2.new(800, 520))
	local grid = Kit.grid({ Size = UDim2.fromScale(1, 1), Parent = panel.content }, UDim2.fromOffset(368, 130), 10)
	local rows = {}
	for i, u in Upgrades.list do
		local f = make("Frame", { LayoutOrder = i, BackgroundColor3 = C.card, Parent = grid }, { Kit.corner(12), Kit.stroke(3) })
		Kit.text({ Text = u.icon, TextSize = 44, Stroke = 0, Size = UDim2.fromOffset(60, 60), Position = UDim2.fromOffset(8, 8), Parent = f })
		Kit.text({ Text = u.name, TextSize = 22, TextXAlignment = Enum.TextXAlignment.Left, Size = UDim2.new(1, -84, 0, 26), Position = UDim2.fromOffset(74, 8), Parent = f })
		Kit.text({ Text = u.desc, TextSize = 16, Stroke = 1, TextColor3 = C.dim, TextXAlignment = Enum.TextXAlignment.Left, Size = UDim2.new(1, -84, 0, 20), Position = UDim2.fromOffset(74, 35), Parent = f })
		local bar = make("Frame", { Size = UDim2.new(1, -200, 0, 20), Position = UDim2.new(0, 12, 1, -38), BackgroundColor3 = C.stroke, Parent = f }, { Kit.corner(10) })
		local fill = make("Frame", { Size = UDim2.fromScale(0, 1), BackgroundColor3 = C.green, Parent = bar }, { Kit.corner(10) })
		local level = Kit.text({ Text = "", TextSize = 15, Size = UDim2.fromScale(1, 1), ZIndex = 2, Parent = bar })
		local buy = Kit.button({ Text = "", TextSize = 20, Size = UDim2.fromOffset(164, 44), Position = UDim2.new(1, -174, 1, -52), Parent = f, OnClick = function()
			Kit.call("BuyUpgrade", u.id)
		end })
		rows[i] = { u = u, fill = fill, level = level, buy = buy }
	end

	local function refresh()
		local money = State.money()
		for _, r in rows do
			local level = State.data.upgrades[r.u.id] or 0
			r.fill.Size = UDim2.fromScale(level / r.u.max, 1)
			r.level.Text = `{level}/{r.u.max}`
			if level >= r.u.max then
				r.buy.Label.Text = "MAX"
				r.buy.BackgroundColor3 = C.yellow
			else
				local cost = Formulas.upgradeCost(r.u.id, level)
				r.buy.Label.Text = Format.money(cost)
				r.buy.BackgroundColor3 = if money >= cost then C.green else C.gray
			end
		end
	end
	panel.onOpen = refresh
	local function live()
		if Kit.isOpen("Upgrades") then
			refresh()
		end
	end
	State.onChange(live)
	State.onMoney(live)
end
