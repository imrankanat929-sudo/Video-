--[[
	Кражи. Весь процесс живёт на сервере:
	  удержание кнопки STEAL -> существо «в руках» -> добежать до своей базы.
	До финиша существо числится за владельцем и заблокировано, поэтому отмена всегда безопасна.
	Дикие существа из Steal Zone используют тот же механизм, только без жертвы.
]]
local Players = game:GetService("Players")
local Shared = game:GetService("ReplicatedStorage").Shared
local GameConfig = require(Shared.Config.GameConfig)
local Specimens = require(Shared.Config.Specimens)
local Formulas = require(Shared.Formulas)
local Format = require(Shared.Format)
local SpecimenModels = require(Shared.SpecimenModels)

local StealingService = {}
local S: any

type Carry = {
	victim: Player?, uid: number?, id: string, trait: string?, model: Model,
	started: number, lastPosition: Vector3, traveled: number, allowed: number, checked: number,
}
local carrying: { [Player]: Carry } = {}
local holdStart: { [Player]: { prompt: Instance, time: number } } = {}
local cooldownUntil: { [Player]: number } = {}
local pairCooldown: { [Player]: { [number]: number } } = {}

local wild: { model: Model?, id: string?, trait: string?, expires: number, nextAt: number } = { expires = 0, nextAt = 0 }

function StealingService.isCarrying(player: Player): boolean
	return carrying[player] ~= nil
end

-- У кого игрок сейчас крадёт
function StealingService.victimOf(player: Player): Player?
	local c = carrying[player]
	return c and c.victim
end

local function attach(player: Player, id: string, trait: string?): Model?
	local root = S.BaseService.rootOf(player)
	if not root then
		return nil
	end
	local model = SpecimenModels.build(id, trait)
	local modelRoot = model.PrimaryPart :: BasePart
	modelRoot.Anchored = false
	model:PivotTo(root.CFrame * CFrame.new(0, 3.4, 0))
	local weld = Instance.new("Weld")
	weld.Part0 = root
	weld.Part1 = modelRoot
	weld.C0 = CFrame.new(0, 3.4, 0)
	weld.Parent = modelRoot
	model.Name = "Carried"
	model:SetAttribute("Carried", true)
	model:AddTag("Specimen")
	model.Parent = player.Character
	return model
end

local function begin(player: Player, victim: Player?, uid: number?, id: string, trait: string?): boolean
	local root = S.BaseService.rootOf(player)
	local model = attach(player, id, trait)
	if not root or not model then
		return false
	end
	local t = os.clock()
	carrying[player] = {
		victim = victim, uid = uid, id = id, trait = trait, model = model,
		started = t, lastPosition = root.Position, traveled = 0, allowed = 35, checked = t,
	}
	player:SetAttribute("Carrying", SpecimenModels.displayName(id, trait))
	S.CharacterService.refresh(player)
	return true
end

local function finish(player: Player): Carry?
	local c = carrying[player]
	if not c then
		return nil
	end
	carrying[player] = nil
	c.model:Destroy()
	player:SetAttribute("Carrying", nil)
	S.CharacterService.refresh(player)
	return c
end

function StealingService.cancel(player: Player, reason: string?)
	local c = finish(player)
	if not c then
		return
	end
	cooldownUntil[player] = os.clock() + GameConfig.STEAL_FAIL_COOLDOWN
	if reason then
		S.Net.notify(player, reason, "bad")
	end
	local name = SpecimenModels.displayName(c.id, c.trait)
	if c.victim and c.uid then
		S.SpecimenService.setLocked(c.victim, c.uid, false)
		S.BaseService.refresh(c.victim)
		S.PlayerDataService.markDirty(c.victim)
		S.Net.notify(c.victim, `{name} is back on your base!`, "good")
	else
		StealingService.placeWild(c.id, c.trait)
	end
end

-- Гаджет передвинул вора: этот скачок не считаем телепортом
function StealingService.moved(player: Player)
	local c, root = carrying[player], S.BaseService.rootOf(player)
	if c and root then
		c.lastPosition = root.Position
	end
end

-- Месть: жертве на REVENGE_TIME показываем базу вора, за удачную месть — премия
function StealingService.settle(thief: Player, victim: Player)
	local t = workspace:GetServerTimeNow()
	if thief:GetAttribute("RevengeId") == victim.UserId and (thief:GetAttribute("RevengeUntil") or 0) > t then
		thief:SetAttribute("RevengeUntil", 0)
		local amount = Formulas.reward({ money = 1000, minutes = GameConfig.REVENGE_MINUTES }, S.EconomyService.incomePerSecond(thief))
		S.EconomyService.add(thief, amount, true)
		S.Net.notify(thief, `😈 Revenge! Bonus {Format.money(amount)}`, "good")
		return -- на месть не мстят по кругу
	end
	victim:SetAttribute("RevengeId", thief.UserId)
	victim:SetAttribute("RevengeName", thief.DisplayName)
	victim:SetAttribute("RevengeUntil", t + GameConfig.REVENGE_TIME)
end

local function succeed(player: Player)
	local c = finish(player)
	if not c then
		return
	end
	local name = SpecimenModels.displayName(c.id, c.trait)
	local victim = c.victim
	if victim and c.uid then
		-- данные обоих меняются в одном шаге без ожиданий между ними
		if not S.SpecimenService.hasRoom(player) or not S.SpecimenService.find(victim, c.uid) then
			S.SpecimenService.setLocked(victim, c.uid, false)
			S.BaseService.refresh(victim)
			S.PlayerDataService.markDirty(victim)
			S.Net.notify(player, "Inventory is full, the specimen went back", "bad")
			return
		end
		S.SpecimenService.remove(victim, c.uid)
		S.SpecimenService.grant(player, c.id, c.trait)
		StealingService.settle(player, victim)
		local pairs_ = pairCooldown[player] or {}
		pairs_[victim.UserId] = os.clock() + GameConfig.STEAL_SAME_VICTIM_COOLDOWN
		pairCooldown[player] = pairs_
		S.BaseService.setShield(victim, GameConfig.ROBBED_PROTECTION, false)
		S.Net.notify(victim, `{player.DisplayName} stole your {name}! Your base is protected for {GameConfig.ROBBED_PROTECTION}s`, "alert")
		task.spawn(S.PlayerDataService.save, victim)
	else
		if not S.SpecimenService.grant(player, c.id, c.trait) then
			S.Net.notify(player, "Inventory is full!", "bad")
			return
		end
	end
	local data = S.PlayerDataService.get(player)
	data.stats.steals += 1
	S.QuestService.progress(player, "Steal", 1)
	S.PlayerDataService.markDirty(player)
	S.Net.notify(player, `{name} is yours!`, "good")
	S.Net.effect(player, "StealSuccess", { id = c.id, trait = c.trait })
	if Specimens.byId[c.id].price >= 100000 then
		S.Net.notifyAll(`🔥 {player.DisplayName} got away with {name}!`, "info")
	end
	task.spawn(S.PlayerDataService.save, player)
end

-- Общие условия для начала кражи
local function canStart(player: Player, prompt: ProximityPrompt, hold: number): (boolean, string?)
	local h = holdStart[player]
	holdStart[player] = nil
	-- клиент мог подделать длительность удержания: сверяем время на сервере
	if not h or h.prompt ~= prompt or os.clock() - h.time < hold * 0.8 - 0.1 then
		return false, "Hold the button a bit longer"
	end
	if carrying[player] then
		return false, "Your hands are full!"
	end
	if S.CharacterService.isStunned(player) then
		return false, nil
	end
	if not S.PlayerDataService.get(player) then
		return false, nil
	end
	local wait_ = (cooldownUntil[player] or 0) - os.clock()
	if wait_ > 0 then
		return false, `Catch your breath: {math.ceil(wait_)}s`
	end
	if not S.SpecimenService.hasRoom(player) then
		return false, "Inventory is full"
	end
	local root = S.BaseService.rootOf(player)
	local spot = (prompt.Parent :: BasePart).Position
	if not root or (root.Position - spot).Magnitude > GameConfig.STEAL_DISTANCE + 6 or not S.GuardService.honest(player) then
		return false, nil
	end
	return true, nil
end

local function holdFor(player: Player): number
	local data = S.PlayerDataService.get(player)
	return Formulas.stealHold(data and data.upgrades.Hands)
end

local function makePrompt(model: Model, action: string): ProximityPrompt
	local prompt = Instance.new("ProximityPrompt")
	prompt.Name = "StealPrompt"
	prompt.ActionText = action
	prompt.ObjectText = SpecimenModels.displayName(model:GetAttribute("SpeciesId") :: string, model:GetAttribute("Trait") :: string?)
	prompt.HoldDuration = GameConfig.STEAL_HOLD
	prompt.MaxActivationDistance = GameConfig.STEAL_DISTANCE
	prompt.RequiresLineOfSight = false
	prompt.Parent = model.PrimaryPart
	prompt.PromptButtonHoldBegan:Connect(function(player)
		-- держать кнопку издалека нельзя
		local root = S.BaseService.rootOf(player)
		local near = root and prompt.Parent and (root.Position - (prompt.Parent :: BasePart).Position).Magnitude <= GameConfig.STEAL_DISTANCE + 6
		holdStart[player] = if near then { prompt = prompt, time = os.clock() } else nil :: any
	end)
	return prompt
end

local function startTheft(player: Player, prompt: ProximityPrompt, owner: Player, s)
	if player == owner or not S.PlayerDataService.get(owner) then
		return
	end
	local ok, message = canStart(player, prompt, holdFor(player))
	if ok and S.BaseService.isShielded(owner) then
		ok, message = false, "This base is protected!"
	end
	local pairUntil = pairCooldown[player] and pairCooldown[player][owner.UserId] or 0
	if ok and pairUntil > os.clock() then
		ok, message = false, `You robbed this player recently. Wait {math.ceil(pairUntil - os.clock())}s`
	end
	if ok and (not s.s or not S.SpecimenService.usable(owner, s.u)) then
		ok = false
	end
	if not ok then
		if message then
			S.Net.notify(player, message, "bad")
		end
		return
	end
	if begin(player, owner, s.u, s.id, s.t) then
		S.SpecimenService.setLocked(owner, s.u, true)
		S.BaseService.refresh(owner)
		S.PlayerDataService.markDirty(owner)
		local name = SpecimenModels.displayName(s.id, s.t)
		S.Net.notify(owner, `🚨 {player.DisplayName} is stealing your {name}! Stop them!`, "alert")
		S.Net.effect(owner, "Alarm", { thief = player.UserId })
		S.Net.notify(player, "Run to your base!", "info")
	end
end

-- Вызывается BaseService для каждой модели на платформе
function StealingService.addPrompt(model: Model, owner: Player, s)
	if Specimens.byId[s.id].exclusive then
		return -- купленное за Robux украсть нельзя
	end
	local prompt = makePrompt(model, "STEAL")
	prompt.Triggered:Connect(function(player)
		startTheft(player, prompt, owner, s)
	end)
end

-- Игрока ударили дубинкой
function StealingService.onHit(target: Player, by: Player)
	if carrying[target] then
		StealingService.cancel(target, `{by.DisplayName} stopped you!`)
		S.Net.notify(by, "Thief stopped!", "good")
	end
end

-- Игрок выходит: отменяем и его кражу, и кражи у него
function StealingService.cancelAllFor(player: Player)
	StealingService.cancel(player)
	for thief, c in table.clone(carrying) do
		if c.victim == player then
			StealingService.cancel(thief, "The owner left the game")
		end
	end
end

function StealingService.step()
	local t = os.clock()
	for player, c in table.clone(carrying) do
		local root = S.BaseService.rootOf(player)
		if not root then
			StealingService.cancel(player)
			continue
		end
		-- Телепорт с добычей: весь путь сравниваем с тем, что можно было пробежать.
		-- Запас в 35 стадов прощает лаги, но до своей базы на нём не допрыгнуть.
		c.traveled += ((root.Position - c.lastPosition) * Vector3.new(1, 0, 1)).Magnitude
		c.lastPosition = root.Position
		c.allowed += (S.CharacterService.speedOf(player) * 1.3 + 2) * (t - c.checked)
		c.checked = t
		if c.traveled > c.allowed then
			StealingService.cancel(player, "The specimen slipped away!")
		elseif t - c.started > GameConfig.STEAL_TIMEOUT then
			StealingService.cancel(player, "Too slow! The specimen escaped")
		else
			local base = S.BaseService.of(player)
			if base and S.BaseService.contains(base, root.Position) then
				succeed(player)
			end
		end
	end
end

------------------------------------------------------------------ ДИКИЕ СУЩЕСТВА

local WILD_POOL = {
	{ id = "FrostFox", chance = 0.12 }, { id = "CrystalWolf", chance = 0.07 }, { id = "NeonSpider", chance = 0.07 }, { id = "MagnetCrab", chance = 0.24 }, { id = "ToxicMonster", chance = 0.1 }, { id = "CyberMonkey", chance = 0.1 },
	{ id = "LavaCreature", chance = 0.14 }, { id = "ClockworkOwl", chance = 0.09 }, { id = "PlasmaBeast", chance = 0.03 }, { id = "PlasmaDragon", chance = 0.02 },
	{ id = "GoldenSpecimen", chance = 0.019 }, { id = "Unknown001", chance = 0.001 },
}

local function stealZone(): any
	return (workspace :: any).Map.StealZone
end

local function setWildTimer(text: string)
	for _, gui in stealZone().WildTimer:GetChildren() do
		if gui:IsA("SurfaceGui") then
			(gui :: any).Line1.Text = text
		end
	end
end

function StealingService.placeWild(id: string, trait: string?)
	if wild.model or os.clock() >= wild.expires then
		return
	end
	local model = SpecimenModels.build(id, trait)
	model.Name = "Wild"
	model:SetAttribute("Wild", true)
	model:SetAttribute("Income", Formulas.income(id, trait, 1))
	model:PivotTo(stealZone().WildSpot.CFrame)
	model:AddTag("Specimen")
	model.Parent = stealZone()
	wild.model, wild.id, wild.trait = model, id, trait
	local prompt = makePrompt(model, "GRAB")
	prompt.Triggered:Connect(function(player)
		local ok, message = canStart(player, prompt, holdFor(player))
		if ok and wild.model == model and begin(player, nil, nil, id, trait) then
			wild.model = nil
			model:Destroy()
			S.Net.notifyAll(`{player.DisplayName} grabbed the wild {SpecimenModels.displayName(id, trait)}!`, "alert")
		elseif message then
			S.Net.notify(player, message, "bad")
		end
	end)
end

function StealingService.spawnWild()
	if wild.model then
		wild.model:Destroy()
		wild.model = nil
	end
	wild.expires = os.clock() + GameConfig.WILD_LIFETIME
	local id = Formulas.pick(WILD_POOL, math.random())
	StealingService.placeWild(id, nil)
	S.Net.notifyAll(`👀 A wild {Specimens.byId[id].name} appeared in the Steal Zone!`, "alert")
end

function StealingService.Init(services)
	S = services
	S.Net.handle("CancelSteal", {}, 0.5, function(player)
		if not carrying[player] then
			return false
		end
		StealingService.cancel(player, "You let the specimen go")
		return true
	end)
	Players.PlayerRemoving:Connect(function(player)
		holdStart[player] = nil
		cooldownUntil[player] = nil
		pairCooldown[player] = nil
	end)
end

function StealingService.Start()
	wild.nextAt = os.clock() + 30
	local nextLabel = 0
	while true do
		task.wait(0.15)
		StealingService.step()
		local t = os.clock()
		if wild.model and t >= wild.expires then
			wild.model:Destroy()
			wild.model = nil
		end
		if t >= wild.nextAt then
			wild.nextAt = t + GameConfig.WILD_INTERVAL
			StealingService.spawnWild()
		end
		if t >= nextLabel then
			nextLabel = t + 1
			setWildTimer(if wild.model then "GRAB IT!" else "NEXT WILD " .. Format.time(wild.nextAt - t))
		end
	end
end

return StealingService
