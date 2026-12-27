--[[
	Проводник: бегущие стрелки по земле от игрока к цели текущей подсказки (State.goal)
	и метка YOUR BASE над своей базой. Всё видно только самому игроку.
]]
local RunService = game:GetService("RunService")
local State = require(script.Parent.Parent.State)

local ARROWS, GAP, NEAR = 8, 5, 24

local GuideController = {}
local arrows: { { BasePart } } = {}
local marker: BillboardGui?
local home: BasePart?

local function myBase(): BasePart?
	if home and home.Parent then
		return home
	end
	for _, base in (workspace :: any).Map.Bases:GetChildren() do
		if base:GetAttribute("Owner") == State.player.UserId then
			home = base.Origin
			return home
		end
	end
	return nil
end

-- Где находится цель: своя база или ближайшая кнопка зоны
local function target(goal: string, from: Vector3): Vector3?
	if goal == "Base" then
		local base = myBase()
		return base and base.Position
	end
	local zone = (workspace :: any).Map:FindFirstChild(goal)
	local best, distance = nil, math.huge
	for _, p in zone and zone:GetChildren() or {} do
		if p.Name == "PanelPoint" or p.Name == "WildSpot" then
			local d = (p.Position - from).Magnitude
			if d < distance then
				best, distance = p.Position, d
			end
		end
	end
	return best
end

local function build()
	local folder = Instance.new("Folder")
	folder.Name = "Guide"
	folder.Parent = workspace
	for i = 1, ARROWS do
		local pair = {}
		for s = 1, 2 do
			local p = Instance.new("Part")
			p.Name = "GuideArrow"
			p.Size = Vector3.new(0.6, 0.15, 2.2)
			p.Color = Color3.fromRGB(255, 214, 60)
			p.Material = Enum.Material.Neon
			p.Anchored, p.CanCollide, p.CanTouch, p.CanQuery, p.CastShadow = true, false, false, false, false
			p.Transparency = 1
			p.Parent = folder
			pair[s] = p
		end
		arrows[i] = pair
	end
end

local function mark()
	local base = myBase()
	if not base or marker then
		return
	end
	local gui = Instance.new("BillboardGui")
	gui.Name = "YourBase"
	gui.Size = UDim2.fromOffset(170, 44)
	gui.StudsOffsetWorldSpace = Vector3.new(0, 30, 0)
	gui.AlwaysOnTop = true
	gui.LightInfluence = 0
	local text = Instance.new("TextLabel")
	text.Size = UDim2.fromScale(1, 1)
	text.BackgroundTransparency = 1
	text.Font = Enum.Font.FredokaOne
	text.Text = "⬇ YOUR BASE"
	text.TextScaled = true
	text.TextColor3 = Color3.fromRGB(110, 255, 150)
	local stroke = Instance.new("UIStroke")
	stroke.Thickness = 3
	stroke.Color = Color3.fromRGB(16, 16, 30)
	stroke.Parent = text
	text.Parent = gui
	gui.Parent = base
	marker = gui
end

local shown = false
function GuideController.step()
	local character = State.player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not root or not State.loaded then
		return
	end
	mark()
	local from = root.Position
	local base = myBase()
	if base then
		local away = ((base.Position - from) * Vector3.new(1, 0, 1)).Magnitude
		if marker then
			marker.Enabled = away > 45
		end
		if not State.visited and away < 30 then
			State.visited = true
			State.refresh()
		end
	end
	local at = if State.goal then target(State.goal, from) else nil
	local flat = if at then (at - from) * Vector3.new(1, 0, 1) else Vector3.zero
	if flat.Magnitude < NEAR then
		if shown then
			shown = false
			for _, pair in arrows do
				pair[1].Transparency, pair[2].Transparency = 1, 1
			end
		end
		return
	end
	shown = true
	local ground = CFrame.lookAt(Vector3.new(from.X, 1.3, from.Z), Vector3.new(from.X, 1.3, from.Z) + flat)
	local run = os.clock() * 7 % GAP
	for i, pair in arrows do
		local d = 3 + (i - 1) * GAP + run
		-- у ног и вдали стрелки растворяются
		local fade = if d > flat.Magnitude - 4 then 1 else math.clamp(math.max(1 - (d - 3) / 4, (d - ARROWS * GAP + 6) / 8), 0.1, 1)
		for s, p in pair do
			local side = if s == 1 then -1 else 1
			p.CFrame = ground * CFrame.new(side * 0.72, 0, -d) * CFrame.Angles(0, side * 0.75, 0)
			p.Transparency = fade
		end
	end
end

function GuideController.start()
	build()
	RunService.RenderStepped:Connect(GuideController.step)
end

return GuideController
