-- Яйца: сервер списывает деньги и бросает кубик, клиент только показывает анимацию.
local Shared = game:GetService("ReplicatedStorage").Shared
local Eggs = require(Shared.Config.Eggs)
local Rarities = require(Shared.Config.Rarities)
local Specimens = require(Shared.Config.Specimens)
local Formulas = require(Shared.Formulas)

local EggService = {}
local S: any

function EggService.luckOf(player: Player): number
	local data = S.PlayerDataService.get(player)
	return Formulas.luck(data and data.upgrades.Luck) * S.EventService.mult("luck")
end

function EggService.open(player: Player, eggId: string): (boolean, string?, any?)
	local egg = Eggs.byId[eggId]
	local data = S.PlayerDataService.get(player)
	if not egg or not data then
		return false, "Unknown egg"
	end
	if data.rebirths < (egg.rebirths or 0) then
		return false, `This egg needs Rebirth {egg.rebirths}`
	end
	if S.StealingService.isCarrying(player) then
		return false, "You can't hatch while stealing!"
	end
	if not S.SpecimenService.hasRoom(player) then
		return false, "Inventory is full"
	end
	if not S.EconomyService.trySpend(player, egg.price) then
		return false, "Not enough money"
	end
	local id = Formulas.pick(Formulas.eggOdds(egg, EggService.luckOf(player)), math.random())
	local isNew = not data.index[id]
	data.stats.hatched += 1
	S.SpecimenService.grant(player, id)
	S.QuestService.progress(player, "Hatch", 1)
	S.Net.effectAll("Hatch", { egg = eggId, id = id })
	if Rarities[Specimens.byId[id].rarity].order >= 6 then
		-- не раньше, чем закончится анимация у самого игрока
		task.delay(4, S.Net.notifyAll, `🥚 {player.DisplayName} hatched {Specimens.byId[id].name}!`, "info")
	end
	return true, nil, { id = id, egg = eggId, isNew = isNew }
end

function EggService.Init(services)
	S = services
	S.Net.handle("OpenEgg", { "string" }, 1, EggService.open)
end

return EggService
