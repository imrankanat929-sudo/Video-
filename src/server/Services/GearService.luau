--[[
	Охрана базы (капканы, лазерная дверь, сторожевой пёс) и гаджеты вора (ускорение, крюк, плащ).
	Всё решает сервер. Охрана не трогает хозяина и спит, пока база под щитом: туда и так не войти.
	Пёс двигается на клиенте: сервер сообщает ему цель атрибутом Follow.
]]
local Players = game:GetService("Players")
local Shared = game:GetService("ReplicatedStorage").Shared
local Gear = require(Shared.Config.Gear)
local Formulas = require(Shared.Formulas)
local SpecimenModels = require(Shared.SpecimenModels)

local GearService = {}
local S: any

local STEP = 0.1
local TRAPS = { Vector3.new(0, 0, 14), Vector3.new(0, 0, -6) } -- в проходе, от центра базы
local DOOR_Z = 25.4
local KENNEL = CFrame.new(-8.6, 0, 24) * CFrame.Angles(0, math.pi, 0)
local rgb = Color3.fromRGB

type Guard = { folder: Folder, traps: { any }, lasers: { BasePart }, laserOn: boolean, dog: Model?, dogAt: Vector3, dogRest: number, burned: { [Player]: number } }
local guards: { [any]: Guard } = {} -- ключ — база
local boosted: { [Player]: number } = {}
local cloaked: { [Player]: number } = {}
local cooldown: { [Player]: { [string]: number } } = {}

function GearService.speedMult(player: Player): number
	return if (boosted[player] or 0) > os.clock() then Gear.SPEED_MULT else 1
end

function GearService.isCloaked(player: Player): boolean
	return (cloaked[player] or 0) > os.clock()
end

------------------------------------------------------------------ охрана
local function part(parent: Instance, name: string, size: Vector3, at: CFrame, color: Color3, material: Enum.Material?): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Size = size
	p.CFrame = at
	p.Color = color
	p.Material = material or Enum.Material.SmoothPlastic
	p.Anchored, p.CanCollide, p.CanTouch, p.CanQuery = true, false, false, false
	p.Parent = parent
	return p
end

local function makeTrap(parent: Instance, at: CFrame)
	local steel = rgb(120, 126, 150)
	local plate = part(parent, "TrapPlate", Vector3.new(0.3, 3.4, 3.4), at * CFrame.new(0, 0.15, 0) * CFrame.Angles(0, 0, math.pi / 2), rgb(60, 62, 86), Enum.Material.Metal)
	plate.Shape = Enum.PartType.Cylinder
	local lamp = part(parent, "TrapLamp", Vector3.new(0.9, 0.3, 0.9), at * CFrame.new(0, 0.35, 0), rgb(255, 70, 70), Enum.Material.Neon)
	local jaws = {}
	for _, s in { -1, 1 } do
		for i = -2, 2 do
			local tooth = part(parent, "TrapTooth", Vector3.new(0.5, 1.3, 0.3), CFrame.identity, steel, Enum.Material.Metal)
			table.insert(jaws, {
				part = tooth,
				open = at * CFrame.new(i * 0.62, 0.35, s * 1.7) * CFrame.Angles(s * 1.25, 0, 0),
				shut = at * CFrame.new(i * 0.62, 0.95, s * 0.25) * CFrame.Angles(s * -0.25, 0, 0),
			})
			tooth.CFrame = jaws[#jaws].open
		end
	end
	return { position = at.Position, lamp = lamp, jaws = jaws, readyAt = 0, shut = false }
end

local function setTrap(trap, shut: boolean)
	trap.shut = shut
	trap.lamp.Color = if shut then rgb(70, 74, 96) else rgb(255, 70, 70)
	for _, j in trap.jaws do
		j.part.CFrame = if shut then j.shut else j.open
	end
end

function GearService.clearBase(base)
	local g = guards[base]
	if g then
		g.folder:Destroy()
		guards[base] = nil
	end
end

-- Ставит на базу всё, что куплено
function GearService.refresh(player: Player)
	local base, data = S.BaseService.of(player), S.PlayerDataService.get(player)
	if not base or not data then
		return
	end
	GearService.clearBase(base)
	if next(data.gear) == nil then
		return
	end
	local folder = Instance.new("Folder")
	folder.Name = "Defense"
	folder.Parent = base.model
	local g: Guard = { folder = folder, traps = {}, lasers = {}, laserOn = false, dog = nil, dogAt = Vector3.zero, dogRest = 0, burned = {} }
	if data.gear.Trap then
		for _, at in TRAPS do
			table.insert(g.traps, makeTrap(folder, base.origin * CFrame.new(at)))
		end
	end
	if data.gear.Laser then
		for i = 0, 3 do
			table.insert(g.lasers, part(folder, "LaserBeam", Vector3.new(22.6, 0.22, 0.22), base.origin * CFrame.new(0, 1.2 + i * 1.7, DOOR_Z), rgb(255, 50, 70), Enum.Material.Neon))
		end
		for _, s in { -1, 1 } do
			part(folder, "LaserPost", Vector3.new(0.7, 7.4, 0.9), base.origin * CFrame.new(s * 11.3, 3.6, DOOR_Z), rgb(44, 45, 68), Enum.Material.Metal)
		end
	end
	if data.gear.Dog then
		local dog = SpecimenModels.scale(SpecimenModels.build("Cerberus"), 0.8)
		dog.Name = "GuardDog"
		dog:PivotTo(base.origin * KENNEL)
		dog:AddTag("Display")
		dog.Parent = folder
		g.dog = dog
		g.dogAt = (base.origin * KENNEL).Position
	end
	guards[base] = g
end

local function stepDog(base, g: Guard, thief: BasePart?, now: number, dt: number): boolean
	local dog = g.dog :: Model
	local kennel = base.origin * KENNEL
	local goal = if thief and now >= g.dogRest then Vector3.new(thief.Position.X, kennel.Y, thief.Position.Z) else kennel.Position
	local d = goal - g.dogAt
	if d.Magnitude < 0.5 then
		if dog:GetAttribute("Follow") then
			dog:SetAttribute("Follow", nil) -- вернулся в будку: клиент ставит его на место
		end
		return thief ~= nil and now >= g.dogRest
	end
	g.dogAt += d.Unit * math.min(d.Magnitude, Gear.DOG_SPEED * dt)
	dog:SetAttribute("Follow", CFrame.lookAt(g.dogAt, g.dogAt + d))
	return thief ~= nil and now >= g.dogRest and (goal - g.dogAt).Magnitude < 3.5
end

function GearService.step(dt: number)
	local now = os.clock()
	for base, g in guards do
		local on = now % (Gear.LASER_ON + Gear.LASER_OFF) < Gear.LASER_ON
		local guarded = base.owner ~= nil and not S.BaseService.isShielded(base.owner)
		if g.laserOn ~= on then
			g.laserOn = on
			for _, beam in g.lasers do
				beam.Transparency = if on then 0 else 0.85
			end
		end
		for _, trap in g.traps do
			if trap.shut and now >= trap.readyAt then
				setTrap(trap, false)
			end
		end
		local thief: BasePart?, thiefPlayer = nil, nil
		if guarded then
			for _, other in Players:GetPlayers() do
				local root = other ~= base.owner and S.BaseService.rootOf(other)
				if not root then
					continue
				end
				local p = base.origin:PointToObjectSpace(root.Position)
				if math.abs(p.X) > 40 or math.abs(p.Z) > 52 then
					continue
				end
				local stunned, hidden = S.CharacterService.isStunned(other), GearService.isCloaked(other)
				if on and #g.lasers > 0 and not stunned and math.abs(p.Z - DOOR_Z) < 1.6 and math.abs(p.X) < 11.5 and p.Y < 9 and now > (g.burned[other] or 0) then
					g.burned[other] = now + Gear.LASER_IMMUNITY
					-- отбрасывает наружу, а вора с добычей — обратно внутрь
					local from = base.origin * CFrame.new(p.X, 0, if S.StealingService.isCarrying(other) then DOOR_Z + 6 else DOOR_Z - 6)
					S.CharacterService.stun(other, from.Position, Gear.LASER_STUN)
					S.Net.notify(other, "Zapped by the laser door!", "bad")
					stunned = true
				end
				if hidden then
					continue
				end
				for _, trap in g.traps do
					if not trap.shut and not stunned and ((root.Position - trap.position) * Vector3.new(1, 0, 1)).Magnitude < 2.4 and p.Y < 7 then
						trap.readyAt = now + Gear.TRAP_REARM
						setTrap(trap, true)
						S.CharacterService.stun(other, root.Position, Gear.TRAP_STUN)
						S.StealingService.cancel(other)
						S.Net.notify(other, "You stepped into a bear trap!", "bad")
						S.Net.notify(base.owner, `🪤 {other.DisplayName} got caught in your trap!`, "alert")
						stunned = true
					end
				end
				if S.StealingService.victimOf(other) == base.owner then
					thief, thiefPlayer = root, other
				end
			end
		end
		if g.dog and stepDog(base, g, thief, now, dt) and thief and thiefPlayer then
			g.dogRest = now + Gear.DOG_REST
			S.CharacterService.stun(thiefPlayer, g.dogAt, Gear.DOG_STUN)
			S.StealingService.cancel(thiefPlayer)
			S.Net.notify(thiefPlayer, "The guard dog bit you!", "bad")
			S.Net.notify(base.owner, `🐕 Your dog caught {thiefPlayer.DisplayName}!`, "alert")
		end
	end
	for player, t in cloaked do
		if now >= t then
			cloaked[player] = nil
			GearService.fade(player, false)
		end
	end
	for player, t in boosted do
		if now >= t then
			boosted[player] = nil
			S.CharacterService.refresh(player)
		end
	end
end

------------------------------------------------------------------ гаджеты
-- Прозрачность персонажа; прежнее значение хранится в атрибуте
function GearService.fade(player: Player, on: boolean)
	player:SetAttribute("Cloaked", if on then true else nil)
	local character = player.Character
	for _, d in character and character:GetDescendants() or {} do
		if d:IsA("BasePart") or d:IsA("Decal") then
			local was = d:GetAttribute("Solid")
			if on and was == nil and d.Transparency < 0.9 then
				d:SetAttribute("Solid", d.Transparency)
				d.Transparency = 0.9
			elseif not on and was ~= nil then
				d.Transparency = was
				d:SetAttribute("Solid", nil)
			end
		end
	end
end

local USE = {
	Speed = function(player: Player)
		boosted[player] = os.clock() + Gear.SPEED_TIME
		S.CharacterService.refresh(player)
		S.StealingService.forgive(player, S.CharacterService.speedOf(player) * Gear.SPEED_TIME * 0.5)
		return true, "⚡ Run!"
	end,
	Cloak = function(player: Player)
		cloaked[player] = os.clock() + Gear.CLOAK_TIME
		GearService.fade(player, true)
		return true, "👻 Nobody sees you"
	end,
	Hook = function(player: Player)
		local root = S.BaseService.rootOf(player) :: BasePart
		local look = root.CFrame.LookVector * Vector3.new(1, 0, 1)
		if look.Magnitude < 0.1 then
			return false, "Look forward first"
		end
		local params = RaycastParams.new()
		params.FilterType = Enum.RaycastFilterType.Exclude
		params.FilterDescendantsInstances = { player.Character :: any }
		local hit = workspace:Raycast(root.Position, look.Unit * Gear.HOOK_RANGE, params)
		local distance = (if hit then (hit.Position - root.Position).Magnitude else Gear.HOOK_RANGE) - 3
		if distance < 6 then
			return false, "Something is in the way"
		end
		local from = root.Position;
		(player.Character :: Model):PivotTo(root.CFrame + look.Unit * distance)
		S.StealingService.moved(player)
		S.Net.effectAll("Hook", { from = from, to = root.Position })
		return true, nil
	end,
}

function GearService.addItem(player: Player, id: string, count: number)
	local data = S.PlayerDataService.get(player)
	data.items[id] = math.min((data.items[id] or 0) + count, Gear.MAX_ITEMS)
	S.PlayerDataService.markDirty(player)
end

function GearService.use(player: Player, id: string): (boolean, string?, any?)
	local data, now = S.PlayerDataService.get(player), os.clock()
	if not data or not USE[id] or (data.items[id] or 0) < 1 then
		return false, "Buy it in the Gear menu first"
	end
	if not S.BaseService.rootOf(player) or S.CharacterService.isStunned(player) then
		return false, "Not right now"
	end
	local c = cooldown[player] or {}
	cooldown[player] = c
	if (c[id] or 0) > now then
		return false, `Ready in {math.ceil(c[id] - now)}s`
	end
	local ok, message = USE[id](player)
	if ok then
		c[id] = now + Gear.COOLDOWN
		data.items[id] = if data.items[id] > 1 then data.items[id] - 1 else nil
		S.PlayerDataService.markDirty(player)
	end
	return ok, message, { cooldown = Gear.COOLDOWN }
end

function GearService.buy(player: Player, id: string): (boolean, string?)
	local g, data = Gear.byId[id], S.PlayerDataService.get(player)
	if not g or not data then
		return false, "Unknown item"
	end
	if g.kind == "defense" then
		if data.gear[id] then
			return false, "You already have it"
		end
		if not S.EconomyService.trySpend(player, g.price) then
			return false, "Not enough money"
		end
		data.gear[id] = true
		GearService.refresh(player)
		S.PlayerDataService.markDirty(player)
		return true, `{g.name} installed at your base!`
	end
	if (data.items[id] or 0) >= Gear.MAX_ITEMS then
		return false, "You can't carry more"
	end
	if not S.EconomyService.trySpend(player, Formulas.gadgetPrice(g, S.EconomyService.incomePerSecond(player))) then
		return false, "Not enough money"
	end
	GearService.addItem(player, id, 1)
	return true, `+1 {g.name}`
end

function GearService.Init(services)
	S = services
	S.Net.handle("BuyGear", { "string" }, 0.15, GearService.buy)
	S.Net.handle("UseGadget", { "string" }, 0.3, GearService.use)
	Players.PlayerRemoving:Connect(function(player)
		boosted[player], cloaked[player], cooldown[player] = nil, nil, nil
		for _, g in guards do
			g.burned[player] = nil
		end
	end)
end

function GearService.Start()
	while true do
		local dt = task.wait(STEP)
		GearService.step(dt or STEP)
	end
end

return GearService
