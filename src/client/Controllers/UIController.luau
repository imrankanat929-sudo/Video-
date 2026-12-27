-- Главный экран: деньги, кнопки меню, щит, подсказка-цель. Панели живут в папке UI.
local Players = game:GetService("Players")
local Shared = game:GetService("ReplicatedStorage").Shared
local Format = require(Shared.Format)
local Formulas = require(Shared.Formulas)
local UI = script.Parent.Parent.UI
local State = require(script.Parent.Parent.State)
local Kit = require(UI.Kit)

local C = Kit.C
local make = Kit.make
local player = Players.LocalPlayer

local UIController = {}

local function buildMoney(parent)
	local f = make("Frame", { Name = "Money", Size = UDim2.fromOffset(236, 66), BackgroundColor3 = C.cardDark, Parent = parent }, { Kit.corner(16), Kit.stroke(4, C.green), Kit.gradient(C.white) })
	Kit.text({ Text = "💵", TextSize = 38, Stroke = 0, Size = UDim2.fromOffset(52, 52), Position = UDim2.fromOffset(8, 7), Parent = f })
	local amount = Kit.text({ Name = "Amount", Text = "$0", TextSize = 34, Stroke = 3, TextColor3 = Color3.fromRGB(110, 255, 130), TextXAlignment = Enum.TextXAlignment.Left, Size = UDim2.new(1, -74, 0, 38), Position = UDim2.fromOffset(64, 3), Parent = f })
	local income = Kit.text({ Name = "Income", Text = "+$0/s", TextSize = 17, TextColor3 = C.yellow, TextXAlignment = Enum.TextXAlignment.Left, Size = UDim2.new(1, -74, 0, 20), Position = UDim2.fromOffset(64, 40), Parent = f })

	-- число плавно «докручивается» до нового значения
	local shown, target, running = State.money(), State.money(), false
	local pop = make("UIScale", { Parent = f })
	State.onMoney(function(m)
		if m > target then
			pop.Scale = 1.08
			Kit.tween(pop, 0.25, { Scale = 1 })
		end
		target = m
		if running then
			return
		end
		running = true
		task.spawn(function()
			while math.abs(target - shown) > 0.5 do
				shown += (target - shown) * 0.3
				amount.Text = Format.money(shown + 0.5)
				task.wait()
			end
			shown = target
			amount.Text = Format.money(shown)
			running = false
		end)
	end)
	amount.Text = Format.money(shown)
	local function updateIncome()
		income.Text = "+" .. Format.money(player:GetAttribute("Income") or 0) .. "/s"
	end
	player:GetAttributeChangedSignal("Income"):Connect(updateIncome)
	updateIncome()
end

local MENU = {
	{ panel = "Shop", text = "Shop", icon = "🛒", color = C.orange },
	{ panel = "Inventory", text = "Specimens", icon = "🧪", color = C.blue },
	{ panel = "Mutation", text = "Mutate", icon = "🧬", color = C.purple },
	{ panel = "Upgrades", text = "Upgrades", icon = "⬆", color = C.green },
	{ panel = "Rebirth", text = "Rebirth", icon = "🌀", color = C.pink },
	{ panel = "Index", text = "Collection", icon = "📖", color = C.teal },
	{ panel = "Quests", text = "Quests", icon = "📜", color = C.red },
	{ panel = "Events", text = "Events", icon = "🎉", color = C.violet },
	{ panel = "Leaders", text = "Top", icon = "🏆", color = C.yellow },
}

-- Вторая группа кнопок, справа под подсказкой-целью
local SIDE = {
	{ panel = "Rewards", text = "Rewards", icon = "🎁", color = C.pink },
	{ panel = "Gear", text = "Gear", icon = "🪤", color = C.teal },
	{ panel = "Trade", text = "Trade", icon = "🤝", color = C.blue },
	{ panel = "Store", text = "Store", icon = "💎", color = C.violet },
}

-- Есть ли награда, которую можно забрать
local function questReady(): boolean
	local quests = State.data.quests
	if not quests then
		return false
	end
	local all = true
	for _, q in quests.list do
		if q.p >= q.g and not q.c then
			return true
		end
		all = all and q.c
	end
	return all and not quests.bonus
end

local function menuButton(item, order: number, holder: Instance)
	local b = Kit.button({ Name = item.panel, Text = item.text, Color = item.color, TextSize = 17, LayoutOrder = order, Size = UDim2.fromOffset(84, 80), Parent = holder, OnClick = function()
		Kit.open(item.panel)
	end })
	b.Label.Size = UDim2.new(1, -8, 0, 22)
	b.Label.Position = UDim2.new(0, 4, 1, -26)
	Kit.text({ Name = "Icon", Text = item.icon, TextSize = 38, Stroke = 0, Size = UDim2.new(1, 0, 0, 46), Position = UDim2.fromOffset(0, 6), Parent = b })
	-- красная метка «можно что-то сделать»
	local badge = make("Frame", { Name = "Badge", Visible = false, Size = UDim2.fromOffset(26, 26), Position = UDim2.new(1, -18, 0, -8), BackgroundColor3 = C.red, ZIndex = 3, Parent = b }, { Kit.corner(13), Kit.stroke(2) })
	Kit.text({ Text = "!", TextSize = 20, Size = UDim2.fromScale(1, 1), Parent = badge })
	return badge
end

local function buildMenu(parent)
	local cells = { CellSize = UDim2.fromOffset(82, 80), CellPadding = UDim2.fromOffset(9, 10), SortOrder = Enum.SortOrder.LayoutOrder }
	local holder = make("Frame", { Name = "Menu", BackgroundTransparency = 1, Position = UDim2.fromOffset(0, 80), Size = UDim2.fromOffset(268, 270), Parent = parent }, { make("UIGridLayout", cells) })
	-- отступ сверху — место подсказки-цели; Side масштабируется вместе с ней
	local side = make("Frame", { Name = "Side", BackgroundTransparency = 1, AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -12, 0, 60), Size = UDim2.fromOffset(175, 250), Parent = Kit.gui() })
	Kit.scaled(side)
	local sideMenu = make("Frame", { Name = "Menu", BackgroundTransparency = 1, Position = UDim2.fromOffset(0, 78), Size = UDim2.fromOffset(175, 172), Parent = side }, { make("UIGridLayout", cells) })
	local badges = {}
	for i, item in MENU do
		badges[item.panel] = menuButton(item, i, holder)
	end
	for i, item in SIDE do
		badges[item.panel] = menuButton(item, i, sideMenu)
	end
	Kit.onPanel(function(panel)
		side.Visible = panel == nil
	end)
	task.spawn(function()
		while true do
			task.wait(0.5)
			local m = State.data.mutation
			badges.Mutation.Visible = m ~= nil and os.clock() >= m.readyAt
			badges.Events.Visible = State.event() ~= nil or workspace:GetAttribute("BossHp") ~= nil
			badges.Rewards.Visible = State.rewardReady()
			badges.Quests.Visible = questReady()
			badges.Rebirth.Visible = State.loaded and State.money() >= Formulas.rebirthCost(State.data.rebirths)
		end
	end)
end

local function buildShield()
	local b = Kit.button({ Name = "Shield", Text = "", Color = C.red, TextSize = 20, Size = UDim2.fromOffset(330, 44), AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 8), OnClick = function()
		Kit.call("ActivateShield")
	end })
	local holder = make("Frame", { Name = "ShieldHolder", BackgroundTransparency = 1, AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromScale(0.5, 0), Size = UDim2.fromOffset(340, 56), Parent = Kit.gui() })
	b.Parent = holder
	Kit.scaled(holder)
	task.spawn(function()
		while true do
			local now = workspace:GetServerTimeNow()
			local active = (player:GetAttribute("ShieldUntil") or 0) - now
			local ready = (player:GetAttribute("ShieldReady") or 0) - now
			if active > 0 then
				b.Label.Text = "🛡 BASE PROTECTED  " .. Format.time(active)
				b.BackgroundColor3 = if active > 10 then C.green else C.orange
			elseif ready > 0 then
				b.Label.Text = "⏳ Shield recharging  " .. Format.time(ready)
				b.BackgroundColor3 = C.gray
			else
				b.Label.Text = "⚠ BASE OPEN! Tap to protect"
				b.BackgroundColor3 = C.red
			end
			task.wait(0.25)
		end
	end)
end

-- Полоса текущего события под кнопкой щита
local function buildEvent()
	local b = Kit.button({ Name = "EventBanner", Text = "", Color = C.purple, TextSize = 19, Size = UDim2.fromOffset(300, 38), AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 0), OnClick = function()
		Kit.open("Events")
	end })
	local holder = make("Frame", { Name = "EventHolder", BackgroundTransparency = 1, Visible = false, AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 0), Size = UDim2.fromOffset(300, 100), Parent = Kit.gui() })
	b.Position = UDim2.new(0.5, 0, 0, 58)
	b.Parent = holder
	Kit.scaled(holder)
	task.spawn(function()
		while true do
			local active, left = State.event()
			holder.Visible = active ~= nil
			if active then
				b.Label.Text = `{active.icon} {active.name}  {Format.time(left)}`
				b.BackgroundColor3 = active.color:Lerp(C.stroke, 0.35)
			end
			task.wait(0.25)
		end
	end)
end

-- Подсказка-цель ведёт новичка по всем механикам
-- to — куда ведут стрелки (GuideController): Base или папка зоны на карте
local GOALS = {
	{ text = "Follow the arrows to your base", to = "Base", done = function(d) return State.visited or next(d.index) ~= nil end },
	{ text = "Open the Shop and buy your first specimen", to = "Shop", done = function(d) return next(d.index) ~= nil end },
	{ text = "Step on the green pad in your base to collect cash", to = "Base", done = function(d) return (d.stats.earned or 0) > 0 end },
	{ text = "Fill all your platforms with specimens", to = "Shop", done = function(d) return #d.specimens >= d.pads or d.pads > 4 or d.rebirths > 0 end },
	{ text = "Hatch an egg at the Egg zone", to = "Eggs", done = function(d) return (d.stats.hatched or 0) > 0 end },
	{ text = "Unlock a 5th platform in your base", to = "Base", done = function(d) return d.pads > 4 end },
	{ text = "Create a mutation in the Mutation Lab", to = "MutationLab", done = function(d) return (d.stats.mutations or 0) > 0 end },
	{ text = "Steal a specimen from another base or the Steal Zone", to = "StealZone", done = function(d) return (d.stats.steals or 0) > 0 end },
	{ text = "Earn enough money for your first Rebirth", done = function(d) return d.rebirths > 0 end },
}

local function buildGoal()
	local f = make("Frame", { Name = "Goal", AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -12, 0, 60), Size = UDim2.fromOffset(300, 66), BackgroundColor3 = C.cardDark, BackgroundTransparency = 0.15, Visible = false, Parent = Kit.gui() }, { Kit.corner(14), Kit.stroke(3, C.yellow) })
	Kit.scaled(f)
	Kit.text({ Text = "🎯 GOAL", TextSize = 17, TextColor3 = C.yellow, TextXAlignment = Enum.TextXAlignment.Left, Size = UDim2.new(1, -20, 0, 20), Position = UDim2.fromOffset(10, 4), Parent = f })
	local text = Kit.text({ Text = "", TextSize = 18, TextWrapped = true, TextXAlignment = Enum.TextXAlignment.Left, Size = UDim2.new(1, -20, 0, 38), Position = UDim2.fromOffset(10, 24), Parent = f })
	local active, covered = false, false
	State.onChange(function()
		active = false
		State.goal = nil
		for _, goal in GOALS do
			if not goal.done(State.data) then
				text.Text = goal.text
				State.goal = goal.to
				active = true
				break
			end
		end
		f.Visible = active and not covered
	end)
	Kit.onPanel(function(panel)
		covered = panel ~= nil
		f.Visible = active and not covered
	end)
end

function UIController.start()
	Kit.watchViewport()
	-- стандартный список игроков занимает правый верхний угол; то же самое показывает панель Top
	pcall(function()
		game:GetService("StarterGui"):SetCoreGuiEnabled(Enum.CoreGuiType.PlayerList, false)
	end)
	local left = make("Frame", { Name = "Left", BackgroundTransparency = 1, AnchorPoint = Vector2.new(0, 0), Position = UDim2.new(0, 12, 0, 8), Size = UDim2.fromOffset(268, 360), Parent = Kit.gui() })
	Kit.scaled(left)
	buildMoney(left)
	buildMenu(left)
	buildShield()
	buildEvent()
	buildGoal()
	for _, name in { "ShopPanel", "InventoryPanel", "MutationPanel", "UpgradePanel", "RebirthPanel", "IndexPanel", "EggPanel", "QuestPanel", "EventPanel", "LeaderPanel", "RewardsPanel", "GearPanel", "TradePanel", "StorePanel" } do
		(require(UI:WaitForChild(name)) :: any)()
	end
end

return UIController
