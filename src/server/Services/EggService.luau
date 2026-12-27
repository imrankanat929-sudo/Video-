-- Яйца: сервер списывает деньги и бросает кубик, клиент только показывает анимацию.
local Shared = game:GetService("ReplicatedStorage").Shared
local Eggs = require(Shared.Config.Eggs)
local Rarities = require(Shared.Config.Rarities)
local Specimens = require(Shared.Config.Specimens)
local Formulas = require(Shared.Formulas)

local EggService = {}
local S: any

function EggService.open(player: Player, eggId: string): (boolean, string?, any?)
	local egg = Eggs.byId[eggId]
	local data = S.PlayerDataService.get(player)
	if not egg or not data then
		return false, "Unknown egg"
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
	local id = Formulas.pick(Formulas.eggOdds(egg, Formulas.luck(data.upgrades.Luck)), math.random())
	local isNew = not data.index[id]
	data.stats.hatched += 1
	S.SpecimenService.grant(player, id)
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
