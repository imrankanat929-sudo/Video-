local Shared = game:GetService("ReplicatedStorage").Shared
local Formulas = require(Shared.Formulas)
local Format = require(Shared.Format)
local State = require(script.Parent.Parent.State)
local Kit = require(script.Parent.Kit)

local C = Kit.C
local make = Kit.make

return function()
	local panel = Kit.panel("Rebirth", "🌀 REBIRTH", C.pink, Vector2.new(600, 440))
	local c = panel.content
	local count = Kit.text({ Text = "", TextSize = 22, TextColor3 = C.dim, Size = UDim2.new(1, 0, 0, 26), Parent = c })
	local mult = Kit.text({ Text = "", TextSize = 46, Stroke = 4, TextColor3 = C.yellow, Size = UDim2.new(1, 0, 0, 60), Position = UDim2.fromOffset(0, 30), Parent = c })
	local bar = make("Frame", { Size = UDim2.new(1, -40, 0, 32), Position = UDim2.fromOffset(20, 104), BackgroundColor3 = C.stroke, Parent = c }, { Kit.corner(16) })
	local fill = make("Frame", { Size = UDim2.fromScale(0, 1), BackgroundColor3 = C.green, Parent = bar }, { Kit.corner(16) })
	local progress = Kit.text({ Text = "", TextSize = 20, Size = UDim2.fromScale(1, 1), ZIndex = 2, Parent = bar })
	Kit.text({ Text = "❌ Resets: money, specimens, upgrades", TextSize = 20, TextColor3 = C.red, Size = UDim2.new(1, 0, 0, 28), Position = UDim2.fromOffset(0, 152), Parent = c })
	Kit.text({ Text = "✅ Keeps: platforms, gear, collection, exclusive specimens", TextSize = 20, TextColor3 = C.green, Size = UDim2.new(1, 0, 0, 28), Position = UDim2.fromOffset(0, 184), Parent = c })
	local armed = 0
	local refresh
	local button = Kit.button({ Text = "REBIRTH", TextSize = 30, Color = C.pink, Size = UDim2.fromOffset(320, 64), AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -6), Parent = c, OnClick = function()
		if State.money() < Formulas.rebirthCost(State.data.rebirths) then
			Kit.call("Rebirth") -- сервер ответит, чего не хватает
		elseif os.clock() - armed < 3 then
			armed = 0
			if Kit.call("Rebirth") then
				Kit.close()
			end
		else
			armed = os.clock()
			task.delay(3, function()
				refresh()
			end)
		end
		refresh()
	end })

	function refresh()
		local n = State.data.rebirths
		local cost, money = Formulas.rebirthCost(n), State.money()
		count.Text = "Rebirths: " .. n
		mult.Text = `x{Formulas.rebirthMult(n)}  →  x{Formulas.rebirthMult(n + 1)} income`
		fill.Size = UDim2.fromScale(math.clamp(money / cost, 0, 1), 1)
		progress.Text = `{Format.money(money)} / {Format.money(cost)}`
		button.BackgroundColor3 = if money >= cost then C.pink else C.gray
		button.Label.Text = if os.clock() - armed < 3 then "ARE YOU SURE?" else "REBIRTH"
	end
	panel.onOpen = refresh
	local function live()
		if Kit.isOpen("Rebirth") then
			refresh()
		end
	end
	State.onChange(live)
	State.onMoney(live)
end
