--[[
	Обмен. Без сделки — список игроков; во время сделки — два предложения и свои существа.
	Закрыл окно — отменил сделку. Всё решает сервер (TradeService), здесь только показ.
]]
local Players = game:GetService("Players")
local Shared = game:GetService("ReplicatedStorage").Shared
local GameConfig = require(Shared.Config.GameConfig)
local Formulas = require(Shared.Formulas)
local Remotes = require(Shared.Remotes)
local State = require(script.Parent.Parent.State)
local Kit = require(script.Parent.Kit)
local SpecimenCard = require(script.Parent.SpecimenCard)

local C = Kit.C
local make = Kit.make

return function()
	local panel = Kit.panel("Trade", "🤝 TRADE", C.blue, Vector2.new(860, 580))
	local c = panel.content
	local trade: any = nil
	local endsAt: number? = nil

	-------------------------------------------------- список игроков
	local lobby = make("Frame", { Name = "Lobby", BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), Parent = c })
	Kit.text({ Text = "Swap specimens with players on this server. Both must agree!", TextSize = 20, TextColor3 = C.dim, Size = UDim2.new(1, 0, 0, 28), Parent = lobby })
	local rows = {}
	for i = 1, 7 do
		local f = Kit.card({ Name = "Player" .. i, Visible = false, Size = UDim2.new(1, -4, 0, 54), Position = UDim2.fromOffset(2, 40 + (i - 1) * 62), Parent = lobby })
		local name = Kit.text({ Name = "Who", Text = "", TextSize = 24, TextXAlignment = Enum.TextXAlignment.Left, Size = UDim2.new(1, -200, 0, 38), Position = UDim2.fromOffset(16, 8), Parent = f })
		local row: any = { frame = f, name = name, id = nil }
		Kit.button({ Name = "Ask", Text = "TRADE", TextSize = 20, Size = UDim2.fromOffset(150, 40), Position = UDim2.new(1, -160, 0, 7), Parent = f, OnClick = function()
			if row.id then
				Kit.call("TradeRequest", tostring(row.id))
			end
		end })
		rows[i] = row
	end
	local empty = Kit.text({ Text = "Nobody else is here yet", TextSize = 26, TextColor3 = C.dim, Size = UDim2.new(1, 0, 0, 40), Position = UDim2.fromScale(0, 0.4), Parent = lobby })

	-------------------------------------------------- сделка
	local deal = make("Frame", { Name = "Deal", BackgroundTransparency = 1, Visible = false, Size = UDim2.fromScale(1, 1), Parent = c })
	local sides = {}
	for i = 1, 2 do
		local f = Kit.card({ Name = if i == 1 then "Mine" else "Theirs", BackgroundColor3 = C.cardDark, Size = UDim2.new(0.5, -6, 0, 204), Position = UDim2.new((i - 1) * 0.5, (i - 1) * 6, 0, 0), Parent = deal })
		local name = Kit.text({ Text = "", TextSize = 20, Size = UDim2.new(1, -16, 0, 26), Position = UDim2.fromOffset(8, 5), Parent = f })
		local grid = Kit.grid({ Size = UDim2.new(1, -8, 1, -36), Position = UDim2.fromOffset(4, 34), ScrollBarThickness = 0, Parent = f }, UDim2.fromOffset(94, 154), 5)
		sides[i] = { frame = f, name = name, grid = grid, border = f:FindFirstChildOfClass("UIStroke"), cards = {} }
	end
	Kit.text({ Text = "Tap your specimens to add or remove them", TextSize = 17, TextColor3 = C.dim, Size = UDim2.new(1, 0, 0, 22), Position = UDim2.fromOffset(0, 208), Parent = deal })
	local mine = Kit.grid({ Name = "Bag", Size = UDim2.new(1, 0, 1, -288), Position = UDim2.fromOffset(0, 232), Parent = deal }, UDim2.fromOffset(124, 154), 7)
	local bag = {}
	local confirm = Kit.button({ Name = "Confirm", Text = "", TextSize = 24, Size = UDim2.fromOffset(330, 48), AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 90, 1, 0), Parent = deal, OnClick = function()
		Kit.call("TradeConfirm")
	end })
	Kit.button({ Name = "Cancel", Text = "CANCEL", Color = C.red, TextSize = 22, Size = UDim2.fromOffset(170, 48), AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, -180, 1, 0), Parent = deal, OnClick = function()
		Kit.call("TradeCancel")
	end })

	local function card(parent: Instance, clickable: boolean)
		return function(s)
			local k = SpecimenCard(s.id, s.t, parent, clickable) :: any
			-- тот же размер, что у ячейки: иконка пониже обычной
			k.setIncome(Formulas.income(s.id, s.t, 1))
			if clickable then
				k.frame.Activated:Connect(function()
					Kit.call("TradeOffer", s.u)
				end)
			end
			return k
		end
	end
	local function uid(s)
		return s.u
	end
	local function order(k, _, i)
		k.frame.LayoutOrder = i
	end

	local function countdown()
		local left = if endsAt then math.ceil(math.max(0, endsAt - os.clock())) else nil
		confirm.Label.Text = if left then `TRADING IN {left}... (tap to stop)` elseif trade.ready then "WAITING FOR THEM..." else "CONFIRM"
		confirm.BackgroundColor3 = if left then C.orange elseif trade.ready then C.gray else C.green
	end

	local function refresh()
		lobby.Visible, deal.Visible = trade == nil, trade ~= nil
		if not trade then
			local list = {}
			for _, p in Players:GetPlayers() do
				if p ~= State.player then
					table.insert(list, p)
				end
			end
			for i, r in rows do
				local p = list[i]
				r.frame.Visible = p ~= nil
				r.id = p and p.UserId
				r.name.Text = p and p.DisplayName or ""
			end
			empty.Visible = #list == 0
			return
		end
		sides[1].name.Text = "YOU GIVE" .. (if trade.ready then "  ✔" else "")
		sides[2].name.Text = `{trade.name} GIVES` .. (if trade.theirReady then "  ✔" else "")
		sides[1].border.Color = if trade.ready then C.green else C.stroke
		sides[2].border.Color = if trade.theirReady then C.green else C.stroke
		Kit.sync(sides[1].cards, trade.mine, uid, card(sides[1].grid, true), order)
		Kit.sync(sides[2].cards, trade.theirs, uid, card(sides[2].grid, false), order)
		local offered = {}
		for _, s in trade.mine do
			offered[s.u] = true
		end
		local list = {}
		for _, s in State.data.specimens do
			if not offered[s.u] then
				table.insert(list, s)
			end
		end
		table.sort(list, function(a, b)
			local x, y = Formulas.income(a.id, a.t, 1), Formulas.income(b.id, b.t, 1)
			return if x == y then a.u < b.u else x > y
		end)
		Kit.sync(bag, list, uid, card(mine, true), order)
		countdown()
	end

	panel.onOpen = refresh
	Remotes.event("Trade").OnClientEvent:Connect(function(state)
		local before = trade
		trade = state
		endsAt = state and state.remaining and os.clock() + state.remaining
		if state and not Kit.isOpen("Trade") then
			Kit.open("Trade")
		elseif not state and before and Kit.isOpen("Trade") then
			Kit.close()
		else
			refresh()
		end
	end)
	Kit.onPanel(function(name)
		if trade and name ~= "Trade" then
			trade = nil
			task.spawn(Kit.call, "TradeCancel")
		end
	end)
	State.onChange(function()
		if Kit.isOpen("Trade") then
			refresh()
		end
	end)
	task.spawn(function()
		while true do
			task.wait(0.25)
			if Kit.isOpen("Trade") then
				if trade then
					countdown()
				else
					refresh()
				end
			end
		end
	end)
	assert(GameConfig.TRADE_MAX <= 4, "предложение рассчитано на четыре карточки в ряд")
end
