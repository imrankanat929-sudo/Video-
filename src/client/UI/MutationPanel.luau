local Shared = game:GetService("ReplicatedStorage").Shared
local Mutations = require(Shared.Config.Mutations)
local Specimens = require(Shared.Config.Specimens)
local GameConfig = require(Shared.Config.GameConfig)
local Formulas = require(Shared.Formulas)
local Format = require(Shared.Format)
local State = require(script.Parent.Parent.State)
local Kit = require(script.Parent.Kit)
local Reveal = require(script.Parent.Reveal)
local SpecimenCard = require(script.Parent.SpecimenCard)

local C = Kit.C
local make = Kit.make

return function()
	local panel = Kit.panel("Mutation", "🧬 MUTATION LAB", C.purple, Vector2.new(840, 560))
	local left = make("Frame", { Size = UDim2.new(0, 350, 1, 0), BackgroundColor3 = C.cardDark, Parent = panel.content }, { Kit.corner(14) })
	local grid = Kit.grid({ Size = UDim2.new(1, -362, 1, 0), Position = UDim2.fromOffset(362, 0), Parent = panel.content }, UDim2.fromOffset(134, 158), 8)

	local picked: { number } = {}
	local cards = {}
	local busy = false
	local refresh

	-- два гнезда для родителей
	local slots = {}
	for i = 1, 2 do
		local f = make("TextButton", { Text = "", Size = UDim2.fromOffset(140, 140), Position = UDim2.fromOffset(if i == 1 then 16 else 194, 14), BackgroundColor3 = C.card, Parent = left }, { Kit.corner(14), Kit.stroke(3, C.purple) })
		local label = Kit.text({ Text = "?", TextSize = 60, TextColor3 = C.dim, Size = UDim2.fromScale(1, 1), Parent = f })
		f.Activated:Connect(function()
			table.remove(picked, i)
			refresh()
		end)
		slots[i] = { frame = f, label = label, icon = nil :: any, key = "" }
	end
	Kit.text({ Text = "+", TextSize = 44, Size = UDim2.fromOffset(38, 50), Position = UDim2.fromOffset(156, 58), Parent = left })

	local hint = Kit.text({ Text = "", TextSize = 20, TextWrapped = true, Size = UDim2.new(1, -24, 0, 50), Position = UDim2.fromOffset(12, 160), Parent = left })
	local bar = make("Frame", { Size = UDim2.new(1, -32, 0, 18), Position = UDim2.fromOffset(16, 216), BackgroundColor3 = C.stroke, Visible = false, Parent = left }, { Kit.corner(9) })
	local fill = make("Frame", { Size = UDim2.fromScale(0, 1), BackgroundColor3 = C.purple, Parent = bar }, { Kit.corner(9) })
	local action = Kit.button({ Text = "MUTATE", Color = C.purple, TextSize = 26, Size = UDim2.new(1, -32, 0, 54), Position = UDim2.fromOffset(16, 242), Parent = left, OnClick = function()
		if busy then
			return
		end
		busy = true
		local m = State.data.mutation
		if m then
			if os.clock() >= m.readyAt then
				local ok, data = Kit.call("ClaimMutation")
				if ok then
					task.spawn(Reveal.play, data)
				end
			end
		elseif #picked == 2 then
			if Kit.call("StartMutation", picked[1], picked[2]) then
				table.clear(picked)
			end
		end
		busy = false
		refresh()
	end })

	Kit.text({ Text = "KNOWN RECIPES", TextSize = 17, TextColor3 = C.dim, Size = UDim2.new(1, 0, 0, 20), Position = UDim2.fromOffset(0, 304), Parent = left })
	local recipes = make("ScrollingFrame", { BackgroundTransparency = 1, ScrollBarThickness = 6, CanvasSize = UDim2.new(), AutomaticCanvasSize = Enum.AutomaticSize.Y, Size = UDim2.new(1, -24, 1, -334), Position = UDim2.fromOffset(12, 326), Parent = left }, {
		make("UIListLayout", { Padding = UDim.new(0, 3), SortOrder = Enum.SortOrder.LayoutOrder }),
	})
	local recipeLabels = {}
	for i, r in Mutations.recipes do
		recipeLabels[i] = Kit.text({ Text = "", LayoutOrder = i, TextSize = 15, Stroke = 1, TextXAlignment = Enum.TextXAlignment.Left, Size = UDim2.new(1, -10, 0, 20), Parent = recipes })
	end

	local function find(uid: number)
		for _, s in State.data.specimens do
			if s.u == uid then
				return s
			end
		end
		return nil
	end

	local function setSlot(slot, s)
		local key = if s then s.id .. (s.t or "") else ""
		if slot.key == key then
			return
		end
		slot.key = key
		if slot.icon then
			slot.icon:Destroy()
			slot.icon = nil
		end
		slot.label.Visible = s == nil
		if s then
			slot.icon = Kit.specimenIcon(s.id, s.t, { Size = UDim2.fromScale(1, 1), Parent = slot.frame })
		end
	end

	local function updateMachine()
		local m = State.data.mutation
		bar.Visible = m ~= nil
		if m then
			local remaining = m.readyAt - os.clock()
			fill.Size = UDim2.fromScale(math.clamp(1 - remaining / GameConfig.MUTATION_TIME, 0, 1), 1)
			hint.Text = if remaining > 0 then "Mixing DNA... " .. Format.time(remaining) else "The mutation is ready!"
			action.Label.Text = if remaining > 0 then "PLEASE WAIT" else "CLAIM!"
			action.BackgroundColor3 = if remaining > 0 then C.gray else C.green
			return
		end
		local a, b = picked[1] and find(picked[1]), picked[2] and find(picked[2])
		if a and b then
			local fee = Formulas.mutationFee(a, b)
			local hybrid = Mutations.recipeFor(a.id, b.id)
			hint.Text = if hybrid
				then (if State.data.index[hybrid] then `Recipe: {Specimens.byId[hybrid].name}!` else "These two react strangely... New hybrid!")
				else "One of them will come back with a random mutation"
			action.Label.Text = "MUTATE  " .. Format.money(fee)
			action.BackgroundColor3 = if State.money() >= fee then C.purple else C.gray
		else
			hint.Text = "Pick two specimens. Both will be used up!"
			action.Label.Text = "MUTATE"
			action.BackgroundColor3 = C.gray
		end
	end

	function refresh()
		local data = State.data
		-- выбранное могли продать или украсть
		for i = #picked, 1, -1 do
			if not find(picked[i]) then
				table.remove(picked, i)
			end
		end
		local m = data.mutation
		setSlot(slots[1], if m then m.a else picked[1] and find(picked[1]))
		setSlot(slots[2], if m then m.b else picked[2] and find(picked[2]))
		local mult = State.mult()
		local list = table.clone(data.specimens)
		table.sort(list, function(x, y)
			local ix, iy = Specimens.byId[x.id].index, Specimens.byId[y.id].index
			if ix ~= iy then
				return ix < iy
			end
			return x.u < y.u
		end)
		Kit.sync(cards, list, function(s)
			return s.u
		end, function(s)
			local card = SpecimenCard(s.id, s.t, grid, true) :: any
			card.color = card.border.Color
			card.frame.Activated:Connect(function()
				if State.data.mutation then
					return
				end
				local at = table.find(picked, s.u)
				if at then
					table.remove(picked, at)
				else
					if #picked == 2 then
						table.remove(picked, 1)
					end
					table.insert(picked, s.u)
				end
				refresh()
			end)
			return card
		end, function(card, s, i)
			card.frame.LayoutOrder = i
			card.setIncome(Formulas.income(s.id, s.t, mult))
			local on = table.find(picked, s.u) ~= nil
			card.border.Color = if on then C.white else card.color
			card.border.Thickness = if on then 5 else 3
		end)
		for i, r in Mutations.recipes do
			local known = data.index[r[3]]
			local function name(id)
				return if data.index[id] then Specimens.byId[id].name else "???"
			end
			recipeLabels[i].Text = `{name(r[1])} + {name(r[2])} = {if known then Specimens.byId[r[3]].name else "???"}`
			recipeLabels[i].TextColor3 = if known then C.green else C.dim
		end
		updateMachine()
	end

	panel.onOpen = refresh
	State.onChange(function()
		if Kit.isOpen("Mutation") then
			refresh()
		end
	end)
	task.spawn(function()
		while true do
			task.wait(0.25)
			if Kit.isOpen("Mutation") then
				updateMachine()
			end
		end
	end)
end
