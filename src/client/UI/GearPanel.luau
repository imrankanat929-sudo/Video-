-- Охрана базы и гаджеты вора (Config/Gear).
local Shared = game:GetService("ReplicatedStorage").Shared
local Gear = require(Shared.Config.Gear)
local Formulas = require(Shared.Formulas)
local Format = require(Shared.Format)
local State = require(script.Parent.Parent.State)
local Kit = require(script.Parent.Kit)

local C = Kit.C

return function()
	local panel = Kit.panel("Gear", "🪤 GEAR", C.teal, Vector2.new(820, 470))
	local rows, used = {}, { defense = 0, gadget = 0 }
	for column, text in { "🛡 BASE DEFENSE (forever, even after Rebirth)", "🦹 THIEF GADGETS (one use each)" } do
		Kit.text({ Text = text, TextSize = 18, TextColor3 = C.yellow, Size = UDim2.fromOffset(388, 24), Position = UDim2.fromOffset((column - 1) * 398, 0), Parent = panel.content })
	end
	for _, g in Gear.list do
		local column = if g.kind == "defense" then 0 else 1
		local f = Kit.card({ Name = g.id, Size = UDim2.fromOffset(388, 112), Position = UDim2.fromOffset(column * 398, 30 + used[g.kind] * 120), Parent = panel.content })
		used[g.kind] += 1
		Kit.text({ Text = g.icon, TextSize = 46, Stroke = 0, Size = UDim2.fromOffset(62, 62), Position = UDim2.fromOffset(8, 24), Parent = f })
		Kit.text({ Text = g.name, TextSize = 22, TextXAlignment = Enum.TextXAlignment.Left, Size = UDim2.fromOffset(176, 28), Position = UDim2.fromOffset(78, 10), Parent = f })
		Kit.text({ Text = g.desc, TextSize = 16, Stroke = 1, TextWrapped = true, TextColor3 = C.dim, TextXAlignment = Enum.TextXAlignment.Left, Size = UDim2.fromOffset(176, 62), Position = UDim2.fromOffset(78, 42), Parent = f })
		local count = Kit.text({ Text = "", TextSize = 18, TextColor3 = C.yellow, Size = UDim2.fromOffset(116, 24), Position = UDim2.new(1, -126, 0, 14), Parent = f })
		local buy = Kit.button({ Name = "Buy", Text = "", TextSize = 20, Size = UDim2.fromOffset(116, 48), Position = UDim2.new(1, -126, 0, 44), Parent = f, OnClick = function()
			Kit.call("BuyGear", g.id)
		end })
		table.insert(rows, { g = g, count = count, buy = buy })
	end

	local function refresh()
		local income, money = State.player:GetAttribute("Income") or 0, State.money()
		for _, r in rows do
			local g = r.g
			local own = g.kind == "defense" and State.data.gear[g.id]
			local n = State.data.items[g.id] or 0
			local price = if g.kind == "defense" then g.price else Formulas.gadgetPrice(g, income)
			r.count.Text = if g.kind == "gadget" then `{n} / {Gear.MAX_ITEMS}` else ""
			local full = own or n >= Gear.MAX_ITEMS
			r.buy.Label.Text = if own then "OWNED ✔" elseif full then "FULL" else Format.money(price)
			r.buy.BackgroundColor3 = if not full and money >= price then C.green else C.gray
		end
	end
	panel.onOpen = refresh
	local function live()
		if Kit.isOpen("Gear") then
			refresh()
		end
	end
	State.onChange(live)
	State.onMoney(live)
end
