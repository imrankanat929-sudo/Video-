-- Быстрые действия поверх игры: гаджеты вора, месть, полоса здоровья босса, приглашение к обмену.
local UserInputService = game:GetService("UserInputService")
local Shared = game:GetService("ReplicatedStorage").Shared
local Gear = require(Shared.Config.Gear)
local Format = require(Shared.Format)
local Remotes = require(Shared.Remotes)
local State = require(script.Parent.Parent.State)
local Sounds = require(script.Parent.Parent.Sounds)
local Kit = require(script.Parent.Parent.UI.Kit)

local C = Kit.C
local make = Kit.make
local player = State.player

local ActionController = {}

local KEYS = { Speed = Enum.KeyCode.Z, Hook = Enum.KeyCode.X, Cloak = Enum.KeyCode.C }

-- Кнопки гаджетов справа, над кнопкой прыжка
local function buildGadgets()
	local holder = make("Frame", { Name = "Gadgets", BackgroundTransparency = 1, AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -12, 0, 60), Size = UDim2.fromOffset(260, 330), Parent = Kit.gui() })
	Kit.scaled(holder)
	local buttons = {}
	local covered = false
	local function use(id: string)
		if (State.data.items[id] or 0) < 1 or buttons[id].readyAt > os.clock() then
			return
		end
		local ok, data = Kit.call("UseGadget", id)
		if ok then
			buttons[id].readyAt = os.clock() + data.cooldown
			Sounds.play(if id == "Cloak" then "teleport" else "swing")
		end
	end
	local i = 0
	for _, g in Gear.list do
		if g.kind ~= "gadget" then
			continue
		end
		local b = Kit.button({ Name = g.id, Text = "", Color = C.violet, TextSize = 16, Size = UDim2.fromOffset(72, 66), AnchorPoint = Vector2.new(1, 1), Position = UDim2.new(1, -(2 - i) * 80, 1, 0), Parent = holder, OnClick = function()
			use(g.id)
		end })
		i += 1
		b.Label.Size, b.Label.Position = UDim2.new(1, -6, 0, 20), UDim2.new(0, 3, 1, -23)
		Kit.text({ Name = "Icon", Text = g.icon, TextSize = 32, Stroke = 0, Size = UDim2.new(1, 0, 0, 40), Position = UDim2.fromOffset(0, 4), Parent = b })
		buttons[g.id] = { button = b, readyAt = 0 }
	end
	local function refresh()
		for id, e in buttons do
			local n = State.data.items[id] or 0
			local left = e.readyAt - os.clock()
			e.button.Visible = n > 0 and not covered
			e.button.Label.Text = if left > 0 then `{math.ceil(left)}s` elseif UserInputService.KeyboardEnabled then `{KEYS[id].Name}  x{n}` else `x{n}`
			e.button.BackgroundColor3 = if left > 0 then C.gray else C.violet
		end
	end
	Kit.onPanel(function(panel)
		covered = panel ~= nil
		refresh()
	end)
	State.onChange(refresh)
	task.spawn(function()
		while true do
			task.wait(0.25)
			refresh()
		end
	end)
	UserInputService.InputBegan:Connect(function(input, typing)
		if typing then
			return
		end
		for id, key in KEYS do
			if input.KeyCode == key then
				use(id)
			end
		end
	end)
end

-- Кнопка мести: нажал — стрелки ведут к базе вора
local function buildRevenge()
	local holder = make("Frame", { Name = "RevengeHolder", Visible = false, BackgroundTransparency = 1, AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -96), Size = UDim2.fromOffset(400, 52), Parent = Kit.gui() })
	Kit.scaled(holder)
	local b = Kit.button({ Name = "Revenge", Text = "", Color = C.red, TextSize = 21, Size = UDim2.fromScale(1, 1), Parent = holder, OnClick = function()
		State.revenge = not State.revenge
	end })
	task.spawn(function()
		while true do
			local left = (player:GetAttribute("RevengeUntil") or 0) - workspace:GetServerTimeNow()
			local here = game:GetService("Players"):GetPlayerByUserId(player:GetAttribute("RevengeId") or 0) ~= nil
			local active = left > 0 and here
			if not active then
				State.revenge = false
			end
			holder.Visible = active and not player:GetAttribute("Carrying")
			b.Label.Text = `😈 {if State.revenge then "Go to" else "Revenge on"} {player:GetAttribute("RevengeName")}!  {Format.time(math.max(0, left))}`
			b.BackgroundColor3 = if State.revenge then C.orange else C.red
			task.wait(0.25)
		end
	end)
end

local function buildBoss()
	local holder = make("Frame", { Name = "BossHolder", BackgroundTransparency = 1, Visible = false, AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromScale(0.5, 0), Size = UDim2.fromOffset(380, 150), Parent = Kit.gui() })
	Kit.scaled(holder)
	local bar = make("Frame", { Name = "Bar", Size = UDim2.new(1, 0, 0, 36), Position = UDim2.fromOffset(0, 104), BackgroundColor3 = C.cardDark, Parent = holder }, { Kit.corner(12), Kit.stroke(3, C.red) })
	local fill = make("Frame", { Name = "Fill", Size = UDim2.fromScale(1, 1), BackgroundColor3 = C.red, Parent = bar }, { Kit.corner(12) })
	local text = Kit.text({ Text = "", TextSize = 19, Size = UDim2.new(1, -16, 1, -8), Position = UDim2.fromOffset(8, 4), ZIndex = 2, Parent = bar })
	task.spawn(function()
		while true do
			local hp, max = workspace:GetAttribute("BossHp"), workspace:GetAttribute("BossMax")
			holder.Visible = hp ~= nil
			if hp then
				local left = math.max(0, workspace:GetAttribute("BossEnds") - workspace:GetServerTimeNow())
				text.Text = `👹 {workspace:GetAttribute("BossName")}  {hp}/{max}  {Format.time(left)}`
				Kit.tween(fill, 0.15, { Size = UDim2.fromScale(math.clamp(hp / max, 0.04, 1), 1) })
			end
			task.wait(0.2)
		end
	end)
end

-- Приглашение к обмену: карточка с ответом, гаснет сама
local invite: any = nil
function ActionController.invite(p)
	if invite then
		invite:Destroy()
	end
	local f = make("Frame", { Name = "TradeInvite", AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -160), Size = UDim2.fromOffset(470, 104), BackgroundColor3 = C.cardDark, ZIndex = 30, Parent = Kit.gui() }, { Kit.corner(14), Kit.stroke(4, C.blue) })
	Kit.scaled(f)
	invite = f
	Sounds.play("notify")
	Kit.text({ Text = `🤝 {p.name} wants to trade`, TextSize = 24, Size = UDim2.new(1, -20, 0, 36), Position = UDim2.fromOffset(10, 6), Parent = f })
	for i, o in { { "ACCEPT", C.green, true }, { "NO", C.red, false } } :: { any } do
		Kit.button({ Name = o[1], Text = o[1], Color = o[2], TextSize = 22, Size = UDim2.fromOffset(200, 44), Position = UDim2.fromOffset(26 + (i - 1) * 218, 50), Parent = f, OnClick = function()
			f:Destroy()
			Kit.call("TradeAnswer", p.userId, o[3])
		end })
	end
	task.delay(p.time, f.Destroy, f)
end

function ActionController.start()
	buildGadgets()
	buildRevenge()
	buildBoss()
	Remotes.event("Effect").OnClientEvent:Connect(function(name: string, payload: any)
		if name == "TradeInvite" then
			ActionController.invite(payload)
		end
	end)
end

return ActionController
