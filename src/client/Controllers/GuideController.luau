--[[
	Проводник: бегущие стрелки по земле от игрока к цели текущей подсказки (State.goal)
	или, если нажата кнопка мести, к базе вора. Всё видно только самому игроку.
]]
local RunService = game:GetService("RunService")
local State = require(script.Parent.Parent.State)

local ARROWS, GAP, NEAR = 8, 5, 24
local GOAL, REVENGE = Color3.fromRGB(255, 214, 60), Color3.fromRGB(255, 80, 80)

local GuideController = {}
local arrows: { { BasePart } } = {}
local home: BasePart?

local function baseOf(userId: number): BasePart?
	for _, base in (workspace :: any).Map.Bases:GetChildren() do
		if base:GetAttribute("Owner") == userId then
			return base.Origin
		end
	end
	return nil
end

local function myBase(): BasePart?
	if not (home and home.Parent) then
		home = baseOf(State.player.UserId)
	end
	return home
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
			p.Color = GOAL
			p.Material = Enum.Material.Neon
			p.Anchored, p.CanCollide, p.CanTouch, p.CanQuery, p.CastShadow = true, false, false, false, false
			p.Transparency = 1
			p.Parent = folder
			pair[s] = p
		end
		arrows[i] = pair
	end
end

local shown = false
function GuideController.step()
	local character = State.player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not root or not State.loaded then
		return
	end
	local from = root.Position
	local base = myBase()
	if base then
		local away = ((base.Position - from) * Vector3.new(1, 0, 1)).Magnitude
		if not State.visited and away < 30 then
			State.visited = true
			State.refresh()
		end
	end
	local at: Vector3? = nil
	if State.player:GetAttribute("OnMoon") then
		at = nil -- на Луне вести некуда
	elseif State.revenge then
		local thief = baseOf(State.player:GetAttribute("RevengeId") or 0)
		at = thief and thief.Position
	elseif State.goal then
		at = target(State.goal, from)
	end
	local color = if State.revenge then REVENGE else GOAL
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
			p.Color = color
		end
	end
end

function GuideController.start()
	build()
	RunService.RenderStepped:Connect(GuideController.step)
end

return GuideController
