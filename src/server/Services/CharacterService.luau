-- Персонаж: скорость, оглушение, дубинка для защиты базы.
local Players = game:GetService("Players")
local PhysicsService = game:GetService("PhysicsService")
local Shared = game:GetService("ReplicatedStorage").Shared
local GameConfig = require(Shared.Config.GameConfig)

local CharacterService = {}
local S: any

local stunnedUntil: { [Player]: number } = {}
local lastSwing: { [Player]: number } = {}
local GROUP = "Players"

local function humanoidOf(player: Player): Humanoid?
	local character = player.Character
	return character and character:FindFirstChildOfClass("Humanoid")
end

function CharacterService.isStunned(player: Player): boolean
	return (stunnedUntil[player] or 0) > os.clock()
end

function CharacterService.speedOf(player: Player): number
	if CharacterService.isStunned(player) then
		return 0
	end
	local data = S.PlayerDataService.get(player)
	local speed = GameConfig.WALK_SPEED + (data and data.upgrades.Speed or 0)
	if S.StealingService.isCarrying(player) then
		speed *= GameConfig.CARRY_SPEED
	end
	speed *= S.GearService.speedMult(player) * S.StoreService.speedMult(player)
	return speed
end

function CharacterService.refresh(player: Player)
	local humanoid = humanoidOf(player)
	if humanoid then
		humanoid.WalkSpeed = CharacterService.speedOf(player)
		humanoid.UseJumpPower = false
		humanoid.JumpHeight = if CharacterService.isStunned(player) then 0 elseif S.MoonService.isThere(player) then 22 else 7.2
	end
end

function CharacterService.stun(player: Player, from: Vector3, seconds: number?)
	local time = seconds or GameConfig.STUN_TIME
	stunnedUntil[player] = math.max(stunnedUntil[player] or 0, os.clock() + time)
	CharacterService.refresh(player)
	S.Net.effect(player, "Stunned", { from = from, time = time })
	task.delay(time + 0.05, function()
		if player.Parent then
			CharacterService.refresh(player)
		end
	end)
end

function CharacterService.swing(player: Player)
	local t = os.clock()
	if t - (lastSwing[player] or 0) < GameConfig.BATON_COOLDOWN or CharacterService.isStunned(player) then
		return
	end
	if S.StealingService.isCarrying(player) then
		return
	end
	lastSwing[player] = t
	local root = S.BaseService.rootOf(player)
	if not root then
		return
	end
	S.Net.effectAll("Swing", { userId = player.UserId })
	local best, bestDistance = nil, GameConfig.BATON_RANGE
	for _, other in Players:GetPlayers() do
		local target = other ~= player and S.BaseService.rootOf(other)
		if target then
			local offset = target.Position - root.Position
			-- цель должна быть перед игроком; вплотную направление не важно
			if offset.Magnitude <= bestDistance and (offset.Magnitude < 4 or offset.Unit:Dot(root.CFrame.LookVector) > 0.2) then
				best, bestDistance = other, offset.Magnitude
			end
		end
	end
	-- после оглушения даём уйти, иначе одного игрока можно бить без конца; на вора поблажка не действует
	local mercy = best and t - (stunnedUntil[best] or -math.huge) < GameConfig.STUN_MERCY and not S.StealingService.isCarrying(best)
	if best and not mercy and not CharacterService.isStunned(best) then
		S.StealingService.onHit(best, player)
		CharacterService.stun(best, root.Position)
	elseif not best then
		S.BossService.hit(player, root.Position)
	end
end

local function makeBaton(): Tool
	local tool = Instance.new("Tool")
	tool.Name = "Stun Baton"
	tool.ToolTip = "Hit thieves to take your specimen back"
	tool.CanBeDropped = false
	tool.Grip = CFrame.new(0, -1.1, 0)
	local handle = Instance.new("Part")
	handle.Name = "Handle"
	handle.Size = Vector3.new(0.4, 1.4, 0.4)
	handle.Color = Color3.fromRGB(40, 42, 64)
	handle.Material = Enum.Material.SmoothPlastic
	handle.CanCollide = false
	handle.Massless = true
	handle.Parent = tool
	local tip = Instance.new("Part")
	tip.Name = "Tip"
	tip.Size = Vector3.new(0.6, 2.4, 0.6)
	tip.Color = Color3.fromRGB(70, 220, 255)
	tip.Material = Enum.Material.Neon
	tip.CanCollide = false
	tip.Massless = true
	tip.Parent = tool
	local weld = Instance.new("Weld")
	weld.Part0 = handle
	weld.Part1 = tip
	weld.C0 = CFrame.new(0, 1.9, 0)
	weld.Parent = tip
	return tool
end

function CharacterService.onCharacter(player: Player, character: Model)
	stunnedUntil[player] = nil
	S.MoonService.left(player)
	local humanoid = character:WaitForChild("Humanoid", 10) :: Humanoid?
	local root = character:WaitForChild("HumanoidRootPart", 10)
	if not humanoid or not root then
		return
	end
	humanoid.Died:Connect(function()
		S.StealingService.cancel(player, "You dropped the specimen!")
		task.wait(3)
		if player.Parent and player.Character == character then
			player:LoadCharacterAsync()
		end
	end)
	local function group(o: Instance)
		if o:IsA("BasePart") and o.Parent == character then
			o.CollisionGroup = GROUP
		end
	end
	character.ChildAdded:Connect(group)
	for _, o in character:GetChildren() do
		group(o)
	end
	CharacterService.refresh(player)
	local baton = makeBaton()
	baton.Activated:Connect(function()
		CharacterService.swing(player)
	end)
	baton.Parent = player:WaitForChild("Backpack", 10)
	-- после того как движок сам поставит персонажа на точку появления
	task.wait()
	-- первый раз за вход — стартовая площадь с инструкцией, потом всегда своя база
	local at = S.BaseService.spawnCFrame(player)
	if not player:GetAttribute("Arrived") then
		player:SetAttribute("Arrived", true)
		at = (workspace :: any).Map.Spawn.CFrame * CFrame.new(math.random(-4, 4), 3.5, math.random(-4, 4))
	end
	if at and character.Parent then
		S.GuardService.teleport(player, at)
	end
	S.StoreService.dress(player)
end

-- Телепорт со стартовой площади. С украденным в руках нельзя: иначе это бесплатный побег
function CharacterService.goHome(player: Player)
	local at = S.BaseService.spawnCFrame(player)
	local character = player.Character
	if not at or not character or CharacterService.isStunned(player) then
		return
	end
	if S.StealingService.isCarrying(player) then
		S.Net.notify(player, "You can't teleport while stealing!", "bad")
		return
	end
	S.GuardService.teleport(player, at)
end

function CharacterService.Init(services)
	S = services
	-- игроки проходят друг сквозь друга: нельзя сбить с ног читом или перекрыть вход на базу
	PhysicsService:RegisterCollisionGroup(GROUP)
	PhysicsService:CollisionGroupSetCollidable(GROUP, GROUP, false)
	Players.PlayerRemoving:Connect(function(player)
		stunnedUntil[player] = nil
		lastSwing[player] = nil
	end)
end

return CharacterService
