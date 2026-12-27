local Shared = game:GetService("ReplicatedStorage").Shared
local Eggs = require(Shared.Config.Eggs)
local Specimens = require(Shared.Config.Specimens)
local Rarities = require(Shared.Config.Rarities)
local EggModel = require(Shared.EggModel)
local Formulas = require(Shared.Formulas)
local Format = require(Shared.Format)
local State = require(script.Parent.Parent.State)
local Kit = require(script.Parent.Kit)
local Reveal = require(script.Parent.Reveal)
local SpecimenCard = require(script.Parent.SpecimenCard)

local C = Kit.C

return function()
	local panel = Kit.panel("Eggs", "🥚 EGG INCUBATOR", C.yellow, Vector2.new(820, 540))
	local selected = "Basic"
	local tabs = {}
	local cards = {}
	local busy = false

	local row = Kit.make("Frame", { BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 132), Parent = panel.content }, {
		Kit.make("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, Padding = UDim.new(0, 10), HorizontalAlignment = Enum.HorizontalAlignment.Center, SortOrder = Enum.SortOrder.LayoutOrder }),
	})
	local grid = Kit.grid({ Size = UDim2.new(1, 0, 1, -232), Position = UDim2.fromOffset(0, 172), Parent = panel.content }, UDim2.fromOffset(142, 158), 9)
	grid:FindFirstChildOfClass("UIGridLayout").HorizontalAlignment = Enum.HorizontalAlignment.Center
	local note = Kit.text({ Text = "", TextColor3 = C.yellow, TextSize = 20, Size = UDim2.new(1, 0, 0, 26), Position = UDim2.fromOffset(0, 140), Parent = panel.content })
	local refresh
	local open = Kit.button({ Text = "", TextSize = 26, Size = UDim2.fromOffset(320, 50), AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.fromScale(0.5, 1), Parent = panel.content, OnClick = function()
		if busy or Reveal.playing then
			return
		end
		busy = true
		local ok, data = Kit.call("OpenEgg", selected)
		busy = false
		if ok then
			Reveal.play(data)
		end
	end })

	for i, egg in Eggs.list do
		local tab = Kit.make("TextButton", { Text = "", LayoutOrder = i, Size = UDim2.fromOffset(122, 128), BackgroundColor3 = C.card, Parent = row }, { Kit.corner(12) })
		local border = Kit.stroke(3, C.stroke)
		border.Parent = tab
		Kit.viewport(EggModel.build(egg, 6), 6, { Size = UDim2.new(1, 0, 0, 84), Parent = tab })
		Kit.text({ Text = egg.name, TextSize = 17, Size = UDim2.new(1, -8, 0, 20), Position = UDim2.fromOffset(4, 82), Parent = tab })
		Kit.text({ Text = Format.money(egg.price), TextColor3 = C.green, TextSize = 17, Size = UDim2.new(1, -8, 0, 20), Position = UDim2.fromOffset(4, 103), Parent = tab })
		tab.Activated:Connect(function()
			selected = egg.id
			refresh()
		end)
		tabs[egg.id] = border
	end

	function refresh()
		local egg = Eggs.byId[selected]
		for id, border in tabs do
			border.Color = if id == selected then C.white else C.stroke
			border.Thickness = if id == selected then 4 else 3
		end
		local odds = Formulas.eggOdds(egg, State.luck())
		Kit.sync(cards, odds, function(o)
			return o.id
		end, function(o)
			return SpecimenCard(o.id, nil, grid)
		end, function(card, o, i)
			card.frame.LayoutOrder = i
			card.income.Text = `{Format.percent(o.chance)}  +{Format.money(Specimens.byId[o.id].income)}/s`
			card.income.TextColor3 = Rarities[Specimens.byId[o.id].rarity].color
		end)
		note.Text = `🥚 {egg.theme}: only from this egg, never in the Shop!`
		local locked = State.data.rebirths < (egg.rebirths or 0)
		open.Label.Text = if locked then `🔒 Needs Rebirth {egg.rebirths}` else "OPEN  " .. Format.money(egg.price)
		open.BackgroundColor3 = if not locked and State.money() >= egg.price then C.green else C.gray
	end

	panel.onOpen = function(arg)
		if arg and Eggs.byId[arg] then
			selected = arg
		end
		refresh()
	end
	local function live()
		if Kit.isOpen("Eggs") then
			refresh()
		end
	end
	State.onChange(live)
	workspace:GetAttributeChangedSignal("EventId"):Connect(live)
	State.onMoney(live)
end
