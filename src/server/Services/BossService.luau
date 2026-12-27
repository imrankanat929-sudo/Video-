--[[
	Босс: раз в BOSS_INTERVAL встаёт у сцены Event Zone. Бьют дубинками всем сервером, награда каждому участнику,
	лучшему бойцу ещё и яйцо. Клиент узнаёт о нём из атрибутов workspace: BossName, BossHp, BossMax, BossEnds, BossNext.
]]
local Players = game:GetService("Players")
local Shared = game:GetService("ReplicatedStorage").Shared
local GameConfig = require(Shared.Config.GameConfig)
local Formulas = require(Shared.Formulas)
local Format = require(Shared.Format)
local SpecimenModels = require(Shared.SpecimenModels)

local BossService = {}
local S: any

local BOSSES = {
	{ id = "SlimeKing", name = "Giant Slime King", scale = 3.6 },
	{ id = "MeteorGolem", name = "Meteor Titan", scale = 3.2 },
	{ id = "YetiKing", name = "Frost Yeti", scale = 3.2 },
}
local SLAM_EVERY, SLAM_WARNING, SLAM_RADIUS = 8, 1.8, 19

local boss: { model: Model, position: Vector3, hp: number, max: number, endsAt: number, slamAt: number, damage: { [Player]: number }, name: string }? = nil
local nextAt, order = 0, 0

local function now(): number
	return workspace:GetServerTimeNow()
end

local function publish()
	workspace:SetAttribute("BossName", boss and boss.name or nil)
	workspace:SetAttribute("BossHp", boss and boss.hp or nil)
	workspace:SetAttribute("BossMax", boss and boss.max or nil)
	workspace:SetAttribute("BossEnds", boss and boss.endsAt or nil)
	workspace:SetAttribute("BossNext", nextAt)
end

function BossService.isAlive(): boolean
	return boss ~= nil
end

function BossService.spawn()
	if boss then
		return
	end
	order = order % #BOSSES + 1
	local kind = BOSSES[order]
	local zone = (workspace :: any).Map.EventZone
	local at = zone.Center.CFrame * CFrame.new(0, 0.6, 25)
	local model = SpecimenModels.scale(SpecimenModels.build(kind.id), kind.scale)
	model.Name = "Boss"
	model:PivotTo(at)
	model:AddTag("Display")
	model.Parent = zone
	local max = GameConfig.BOSS_HP + GameConfig.BOSS_HP_PER_PLAYER * #Players:GetPlayers()
	boss = { model = model, position = at.Position, hp = max, max = max, endsAt = now() + GameConfig.BOSS_DURATION, slamAt = now() + SLAM_EVERY, damage = {}, name = kind.name }
	nextAt = now() + GameConfig.BOSS_INTERVAL
	publish()
	S.Net.notifyAll(`👹 {kind.name} is in the Event Zone! Hit it with your baton!`, "alert")
	S.Net.effectAll("BossSpawn", { position = at.Position })
end

local function finish()
	local b = boss
	if not b then
		return
	end
	boss = nil
	b.model:Destroy()
	publish()
end

local function defeated()
	local b = boss :: any
	local best, bestDamage = nil, 0
	for player, damage in b.damage do
		if damage > bestDamage and S.PlayerDataService.get(player) then
			best, bestDamage = player, damage
		end
	end
	finish()
	S.Net.effectAll("BossDown", { position = b.position })
	S.Net.notifyAll(`👹 {b.name} is defeated! Best fighter: {if best then best.DisplayName else "nobody"}`, "info")
	for player in b.damage do
		local data = S.PlayerDataService.get(player)
		if data then
			local amount = Formulas.reward({ money = 5000, minutes = 4 }, S.EconomyService.incomePerSecond(player))
			S.EconomyService.add(player, amount, true)
			data.stats.bosses += 1
			S.PlayerDataService.markDirty(player)
			S.Net.effect(player, "Quest", { amount = amount })
			S.Net.notify(player, `Boss reward: {Format.money(amount)}`, "good")
		end
	end
	if best and S.SpecimenService.hasRoom(best) then
		S.Net.effect(best, "FreeEgg", S.EggService.gift(best, Formulas.bonusEgg(S.PlayerDataService.get(best).rebirths)))
	end
end

-- Удар дубинкой; игроки рядом важнее, поэтому CharacterService зовёт это, если никого не задел
function BossService.hit(player: Player, from: Vector3)
	local b = boss
	if not b or ((from - b.position) * Vector3.new(1, 0, 1)).Magnitude > GameConfig.BOSS_REACH or math.abs(from.Y - b.position.Y) > 25 then
		return
	end
	b.damage[player] = (b.damage[player] or 0) + 1
	b.hp -= 1
	S.Net.effectAll("BossHit", { position = b.position + (from - b.position).Unit * 7 + Vector3.new(0, 5, 0) })
	if b.hp <= 0 then
		defeated()
	else
		publish()
	end
end

function BossService.step()
	local t = now()
	if t >= nextAt then
		BossService.spawn()
	end
	local b = boss
	if not b then
		return
	end
	if t >= b.endsAt then
		S.Net.notifyAll(`👹 {b.name} got away!`, "info")
		finish()
	elseif t >= b.slamAt then
		b.slamAt = t + SLAM_EVERY
		S.Net.effectAll("BossSlam", { position = b.position, radius = SLAM_RADIUS, time = SLAM_WARNING })
		task.delay(SLAM_WARNING, function()
			if boss ~= b then
				return
			end
			for _, player in Players:GetPlayers() do
				local root = S.BaseService.rootOf(player)
				-- удар идёт по земле: в прыжке не заденет
				if root and ((root.Position - b.position) * Vector3.new(1, 0, 1)).Magnitude < SLAM_RADIUS and root.Position.Y - b.position.Y < 5.5 and root.Position.Y > b.position.Y - 5 then
					S.CharacterService.stun(player, b.position, 1.2)
				end
			end
		end)
	end
end

function BossService.Init(services)
	S = services
	nextAt = now() + GameConfig.BOSS_FIRST
	order = math.random(0, #BOSSES - 1)
	publish()
	Players.PlayerRemoving:Connect(function(player)
		if boss then
			boss.damage[player] = nil
		end
	end)
end

function BossService.Start()
	while true do
		task.wait(0.25)
		BossService.step()
	end
end

return BossService
