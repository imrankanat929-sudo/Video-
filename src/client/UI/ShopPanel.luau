local Shared = game:GetService("ReplicatedStorage").Shared
local Specimens = require(Shared.Config.Specimens)
local Formulas = require(Shared.Formulas)
local Format = require(Shared.Format)
local State = require(script.Parent.Parent.State)
local Kit = require(script.Parent.Kit)
local SpecimenCard = require(script.Parent.SpecimenCard)

return function()
	local panel = Kit.panel("Shop", "🛒 SPECIMEN SHOP", Kit.C.orange, Vector2.new(800, 540))
	local grid = Kit.grid({ Size = UDim2.fromScale(1, 1), Parent = panel.content }, UDim2.fromOffset(142, 196), 9)
	local cards = {}

	local function build()
		for i, info in Specimens.list do
			if info.shop then
				local card = SpecimenCard(info.id, nil, grid) :: any
				card.frame.LayoutOrder = i
				card.info = info
				card.buy = Kit.button({
					Text = Format.money(info.price), Size = UDim2.new(1, -16, 0, 38), Position = UDim2.new(0, 8, 1, -45), Parent = card.frame,
					OnClick = function()
						Kit.call("BuySpecimen", info.id)
					end,
				})
				table.insert(cards, card)
			end
		end
	end

	local function refresh()
		local money, mult = State.money(), State.mult()
		for _, card in cards do
			card.setIncome(Formulas.income(card.info.id, nil, mult))
			card.buy.BackgroundColor3 = if money >= card.info.price then Kit.C.green else Kit.C.gray
		end
	end

	panel.onOpen = function()
		if #cards == 0 then
			build()
		end
		refresh()
	end
	local function live()
		if Kit.isOpen("Shop") then
			refresh()
		end
	end
	State.onChange(live)
	State.onMoney(live)
end
