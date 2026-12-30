local Shared = game:GetService("ReplicatedStorage").Shared
local GameConfig = require(Shared.Config.GameConfig)
local Specimens = require(Shared.Config.Specimens)
local Formulas = require(Shared.Formulas)
local Format = require(Shared.Format)
local State = require(script.Parent.Parent.State)
local Kit = require(script.Parent.Kit)
local SpecimenCard = require(script.Parent.SpecimenCard)

local C = Kit.C

return function()
	local panel = Kit.panel("Inventory", "🧪 MY SPECIMENS", C.blue, Vector2.new(800, 540))
	local info = Kit.text({ Text = "", TextSize = 20, TextXAlignment = Enum.TextXAlignment.Left, Size = UDim2.new(1, -440, 0, 40), Position = UDim2.fromOffset(4, 0), Parent = panel.content })
	Kit.button({ Text = "Equip Best", Color = C.blue, Size = UDim2.fromOffset(170, 40), Position = UDim2.new(1, -176, 0, 0), Parent = panel.content, OnClick = function()
		Kit.call("EquipBest")
	end })
	local unlock = Kit.button({ Text = "", Color = C.yellow, TextSize = 18, Size = UDim2.fromOffset(240, 40), Position = UDim2.new(1, -426, 0, 0), Parent = panel.content, OnClick = function()
		Kit.call("UnlockPad")
	end })
	local grid = Kit.grid({ Size = UDim2.new(1, 0, 1, -50), Position = UDim2.fromOffset(0, 50), Parent = panel.content }, UDim2.fromOffset(142, 232), 9)
	local empty = Kit.text({ Text = "Nothing here yet.\nBuy a specimen in the Shop!", TextSize = 26, TextColor3 = C.dim, Size = UDim2.fromScale(0.7, 0.3), Position = UDim2.fromScale(0.15, 0.35), Parent = panel.content })
	local cards = {}

	local function create(s)
		local card = SpecimenCard(s.id, s.t, grid) :: any
		card.place = Kit.button({ Text = "Place", TextSize = 18, Size = UDim2.new(1, -16, 0, 34), Position = UDim2.new(0, 8, 1, -79), Parent = card.frame, OnClick = function()
			Kit.call(if card.placed then "StoreSpecimen" else "PlaceSpecimen", s.u)
		end })
		local price = Formulas.sellPrice(s.id, s.t)
		local armed = 0
		local sell
		-- продажа в два нажатия, чтобы не продать случайно
		local exclusive = Specimens.byId[s.id].exclusive
		sell = Kit.button({ Text = if exclusive then "EXCLUSIVE" else "Sell " .. Format.money(price), Color = if exclusive then C.violet else C.red, TextSize = 18, Size = UDim2.new(1, -16, 0, 34), Position = UDim2.new(0, 8, 1, -40), Parent = card.frame, OnClick = function()
			if exclusive then
				Kit.toast("Exclusive specimens can't be sold", "info")
			elseif os.clock() - armed < 2.5 then
				armed = 0
				Kit.call("SellSpecimen", s.u)
			else
				armed = os.clock()
				local label = sell.Label -- карточка может исчезнуть раньше таймера
				label.Text = "Sure?"
				task.delay(2.5, function()
					label.Text = "Sell " .. Format.money(price)
				end)
			end
		end })
		return card
	end

	local function refresh()
		local data = State.data
		local mult = State.mult()
		local list = table.clone(data.specimens)
		table.sort(list, function(a, b)
			if (a.s ~= nil) ~= (b.s ~= nil) then
				return a.s ~= nil
			end
			local ia, ib = Formulas.income(a.id, a.t, 1), Formulas.income(b.id, b.t, 1)
			if ia ~= ib then
				return ia > ib
			end
			return a.u < b.u
		end)
		local placed = 0
		Kit.sync(cards, list, function(s)
			return s.u
		end, create, function(card, s, i)
			card.frame.LayoutOrder = i
			card.placed = s.s ~= nil
			placed += if s.s then 1 else 0
			card.setIncome(Formulas.income(s.id, s.t, mult))
			card.place.Label.Text = if s.s then "Store" else "Place"
			card.place.BackgroundColor3 = if s.s then C.gray else C.green
		end)
		empty.Visible = #list == 0
		info.Text = `{#list}/{GameConfig.MAX_INVENTORY} owned  •  {placed}/{data.pads} placed`
		unlock.Visible = data.pads < GameConfig.MAX_PADS
		unlock.Label.Text = "+1 Platform: " .. Format.money(Formulas.padCost(data.pads, data.extraPads))
	end

	panel.onOpen = refresh
	State.onChange(function()
		if Kit.isOpen("Inventory") then
			refresh()
		end
	end)
end
