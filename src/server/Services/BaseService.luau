-- Базы: выдача игрокам, модели на платформах, щит, сборщик денег.
local Players = game:GetService("Players")
local ServerStorage = game:GetService("ServerStorage")
local Shared = game:GetService("ReplicatedStorage").Shared
local GameConfig = require(Shared.Config.GameConfig)
local Formulas = require(Shared.Formulas)
local Format = require(Shared.Format)
local Remotes = require(Shared.Remotes)
local Rarities = require(Shared.Config.Rarities)
local Specimens = require(Shared.Config.Specimens)
local SpecimenModels = require(Shared.SpecimenModels)

local BaseService = {}
local S: any

local rgb = Color3.fromRGB
-- цвет подсветки базы по уровню лаборатории
local LAB_COLORS = { [0] = rgb(70, 190, 255), rgb(60, 230, 140), rgb(255, 205, 50), rgb(255, 120, 40), rgb(230, 80, 255), rgb(255, 60, 100) }

type Base = {
	model: Model, origin: CFrame, owner: Player?, folder: Folder, shield: BasePart, slots: { [number]: any },
	shieldUntil: number, shieldReady: number, lastCollect: number,
	stages: { [string]: Instance },
}
local bases: { Base } = {}
local byPlayer: { [Player]: Base } = {}

local function now(): number
	return workspace:GetServerTimeNow()
end

local function setSign(base: Base, top: string, bottom: string)
	for _, gui in (base.model :: any).Sign:GetChildren() do
		if gui:IsA("SurfaceGui") then
			(gui :: any).Line1.Text = top;
			(gui :: any).Line2.Text = bottom
		end
	end
end

--[[
	Облик по уровню лаборатории: папки Stages/Lab1..Lab5 и Floor2 из карты.
	Лишние лежат в ServerStorage и не доходят до клиентов — пустые базы ничего не стоят телефонам.
]]
local function setStages(base: Base, lab: number, pads: number)
	for name, stage in base.stages do
		local on = if name == "Floor2" then Formulas.hasFloor2(lab, pads) else lab >= (tonumber(name:sub(4)) :: number)
		-- крыша и реактор стоят на втором этаже
		stage.Parent = if on then (base.model :: any).Stages else ServerStorage
	end
end

local function lookPads(base: Base, open: number, floor2: boolean, color: Color3)
	for _, pad in (base.model :: any).Pads:GetChildren() do
		local slot = pad:GetAttribute("Slot")
		local shown = slot <= 16 or floor2
		pad.Transparency = if shown then 0 else 1
		pad.CanCollide = shown
		pad.Color = if slot <= open then rgb(70, 72, 104) else rgb(34, 34, 48)
		pad.Ring.Color = color
		pad.Ring.Transparency = if not shown then 1 elseif slot <= open then 0 else 0.85
	end
end

function BaseService.of(player: Player): Base?
	return byPlayer[player]
end

function BaseService.all(): { Base }
	return bases
end

function BaseService.contains(base: Base, position: Vector3): boolean
	local p = base.origin:PointToObjectSpace(position)
	return math.abs(p.X) < 26 and math.abs(p.Z) < 28 and p.Y > -4 and p.Y < 40
end

function BaseService.isShielded(player: Player): boolean
	local base = byPlayer[player]
	return base ~= nil and base.shieldUntil > now()
end

function BaseService.spawnCFrame(player: Player): CFrame?
	local base = byPlayer[player]
	return if base then base.origin * CFrame.new(0, 3, 10) * CFrame.Angles(0, math.pi, 0) else nil
end

function BaseService.assign(player: Player): boolean
	for _, base in bases do
		if not base.owner then
			base.owner = player
			base.shieldUntil, base.shieldReady, base.lastCollect = 0, 0, 0
			byPlayer[player] = base
			base.model:SetAttribute("Owner", player.UserId)
			setSign(base, player.DisplayName, "LOADING...")
			return true
		end
	end
	return false
end

function BaseService.release(player: Player)
	local base = byPlayer[player]
	if not base then
		return
	end
	byPlayer[player] = nil
	base.owner = nil
	base.shieldUntil = 0
	for slot, entry in base.slots do
		entry.model:Destroy()
		base.slots[slot] = nil
	end
	base.model:SetAttribute("Owner", nil)
	base.model:SetAttribute("ShieldUntil", 0)
	base.shield.CanCollide = false
	base.shield.Transparency = 1
	setSign(base, "PLAYER", "BASE")
	for _, pad in (base.model :: any).Pads:GetChildren() do
		pad.Top.UnlockPrompt.Enabled = false
	end
	setStages(base, 0, 0)
	lookPads(base, 16, false, LAB_COLORS[0])
	S.GearService.clearBase(base)
end

-- Внешний вид базы: платформы, подсветка, табличка
function BaseService.refreshLook(player: Player)
	local base, data = byPlayer[player], S.PlayerDataService.get(player)
	if not base or not data then
		return
	end
	local lab = data.upgrades.Lab or 0
	local color = LAB_COLORS[lab]
	for _, a in (base.model :: any).Accents:GetChildren() do
		a.Color = color
	end
	setStages(base, lab, data.pads)
	for _, d in (base.model :: any).Stages:GetDescendants() do
		if d.Name == "Accent" then
			d.Color = color
		end
	end
	lookPads(base, data.pads, Formulas.hasFloor2(lab, data.pads), color)
	for slot, entry in base.slots do
		(base.model :: any).Pads["Pad" .. slot].Ring.Color = entry.color
	end
	for _, pad in (base.model :: any).Pads:GetChildren() do
		local slot = pad:GetAttribute("Slot")
		local prompt = pad.Top.UnlockPrompt
		prompt.Enabled = slot == data.pads + 1
		if prompt.Enabled then
			prompt.ObjectText = "Platform " .. slot
			prompt.ActionText = "Unlock " .. Format.money(Formulas.padCost(data.pads, data.extraPads))
		end
	end
	setSign(base, player.DisplayName, if lab > 0 then "LAB LV. " .. lab else "BASE")
end

-- Несобранные деньги видит только хозяин: одно сообщение ему вместо сотен атрибутов всему серверу
function BaseService.sendStored(player: Player)
	local data = S.PlayerDataService.get(player)
	local list = {}
	for _, s in data and data.specimens or {} do
		if s.s then
			table.insert(list, { s.u, math.floor(s.c) })
		end
	end
	if #list > 0 then
		Remotes.event("Stored"):FireClient(player, list)
	end
end

-- Синхронизирует модели на платформах с данными игрока
function BaseService.refresh(player: Player)
	local base, data = byPlayer[player], S.PlayerDataService.get(player)
	if not base or not data then
		return
	end
	local want = {}
	for _, s in data.specimens do
		if s.s and not S.SpecimenService.isLocked(player, s.u) then
			want[s.s] = s
		end
	end
	for slot, entry in base.slots do
		local s = want[slot]
		if not s or s.u ~= entry.uid then
			entry.model:Destroy()
			base.slots[slot] = nil;
			(base.model :: any).Pads["Pad" .. slot].Ring.Color = LAB_COLORS[data.upgrades.Lab or 0]
		end
	end
	local mult = S.EconomyService.mult(player)
	for slot, s in want do
		local entry = base.slots[slot]
		if not entry then
			local model = SpecimenModels.build(s.id, s.t)
			model:SetAttribute("Uid", s.u)
			model:SetAttribute("Owner", player.UserId)
			model:PivotTo((base.model :: any).Pads["Pad" .. slot].Top.CFrame)
			S.StealingService.addPrompt(model, player, s)
			model:AddTag("Specimen")
			model.Parent = base.folder
			-- кольцо платформы светится цветом редкости
			local color = Rarities[Specimens.byId[s.id].rarity].color
			entry = { uid = s.u, model = model, color = color };
			(base.model :: any).Pads["Pad" .. slot].Ring.Color = color
			base.slots[slot] = entry
		end
		entry.model:SetAttribute("Income", Formulas.income(s.id, s.t, mult))
	end
end

function BaseService.setShield(player: Player, duration: number, startCooldown: boolean)
	local base = byPlayer[player]
	if not base then
		return
	end
	base.shieldUntil = math.max(base.shieldUntil, now() + duration)
	if startCooldown then
		base.shieldReady = base.shieldUntil + GameConfig.SHIELD_COOLDOWN
	end
	base.shield.Transparency = 0.2
	base.shield.CanCollide = true
	base.model:SetAttribute("ShieldUntil", base.shieldUntil)
	player:SetAttribute("ShieldUntil", base.shieldUntil)
	player:SetAttribute("ShieldReady", base.shieldReady)
end

function BaseService.activateShield(player: Player): (boolean, string?)
	local base, data = byPlayer[player], S.PlayerDataService.get(player)
	if not base or not data then
		return false, "Loading"
	end
	if S.StealingService.isCarrying(player) then
		return false, "You can't do that while stealing!"
	end
	local t = now()
	if base.shieldUntil > t then
		return false, "Shield is already active"
	end
	if base.shieldReady > t then
		return false, "Shield recharges in " .. Format.time(base.shieldReady - t)
	end
	BaseService.setShield(player, Formulas.shieldDuration(data.upgrades.Shield), true)
	S.Net.effectAll("Shield", { position = base.origin.Position })
	return true, "Base protected!"
end

local function rootOf(player: Player): BasePart?
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	-- чит может прислать «не число» или бесконечность: с ними любое сравнение расстояний врёт
	return if root and root.Position.Magnitude < 20000 then root else nil
end
BaseService.rootOf = rootOf

-- Один шаг проверки: щит, посторонние, сборщик
function BaseService.step()
	local t = now()
	for _, base in bases do
		local shielded = base.shieldUntil > t
		if not shielded and base.shield.CanCollide then
			base.shield.CanCollide = false
			base.shield.Transparency = 1
			if base.owner then
				S.Net.notify(base.owner, "Your base shield is down!", "alert")
			end
		end
		if shielded then
			for _, other in Players:GetPlayers() do
				local root = other ~= base.owner and rootOf(other)
				if root and BaseService.contains(base, root.Position) then
					S.StealingService.cancel(other)
					S.GuardService.teleport(other, base.origin * CFrame.new(0, 3, 40))
					S.Net.notify(other, "This base is protected!", "bad")
				end
			end
		end
		local owner = base.owner
		local root = owner and rootOf(owner)
		if owner and root and t - base.lastCollect > 0.6 then
			local p = base.origin:PointToObjectSpace(root.Position)
			if Vector2.new(p.X, p.Z - 21).Magnitude < 5 and math.abs(p.Y) < 8 then
				base.lastCollect = t
				S.EconomyService.collect(owner)
			end
		end
	end
end

function BaseService.Init(services)
	S = services
	local folder = workspace:WaitForChild("Map"):WaitForChild("Bases")
	for i = 1, #folder:GetChildren() do
		local model = folder:WaitForChild("Base" .. i) :: any
		local specimens = Instance.new("Folder")
		specimens.Name = "Specimens"
		specimens.Parent = model
		bases[i] = {
			model = model, origin = model.Origin.CFrame, owner = nil, folder = specimens, shield = model.Shield,
			slots = {}, shieldUntil = 0, shieldReady = 0, lastCollect = 0, stages = {},
		}
		local base = bases[i]
		for _, stage in model.Stages:GetChildren() do
			base.stages[stage.Name] = stage
		end
		setStages(base, 0, 0)
		lookPads(base, 16, false, LAB_COLORS[0])
		model.ShieldConsole.ShieldPrompt.Triggered:Connect(function(player)
			if player == base.owner then
				local ok, message = BaseService.activateShield(player)
				S.Net.notify(player, message, if ok then "good" else "bad")
			end
		end)
		for _, pad in model.Pads:GetChildren() do
			pad.Top.UnlockPrompt.Triggered:Connect(function(player)
				if player == base.owner then
					local ok, message = S.UpgradeService.unlockPad(player)
					S.Net.notify(player, message, if ok then "good" else "bad")
				end
			end)
		end
	end
	S.Net.handle("ActivateShield", {}, 0.5, function(player)
		return BaseService.activateShield(player)
	end)
end

function BaseService.Start()
	while true do
		task.wait(0.2)
		BaseService.step()
	end
end

return BaseService
