-- Лаборатория мутаций: два существа -> одно новое.
local Shared = game:GetService("ReplicatedStorage").Shared
local GameConfig = require(Shared.Config.GameConfig)
local Specimens = require(Shared.Config.Specimens)
local Mutations = require(Shared.Config.Mutations)
local Rarities = require(Shared.Config.Rarities)
local Formulas = require(Shared.Formulas)
local SpecimenModels = require(Shared.SpecimenModels)

local MutationService = {}
local S: any

local function bestTrait(a: string?, b: string?): string?
	local ta, tb = a and Mutations.traits[a], b and Mutations.traits[b]
	if not ta or not tb then
		return if ta then a else b
	end
	return if ta.order >= tb.order then a else b
end

--[[
	Результат: roll — функция, возвращающая число [0, 1).
	По рецепту — гибрид (с шансом RECIPE_CHANCE), и он иногда рождается с чертой.
	Иначе — один из родителей, но всегда с чертой. Лучшая черта родителей не теряется.
]]
function MutationService.resolve(a, b, luck: number, roll: () -> number): (string, string?)
	local inherited = bestTrait(a.t, b.t)
	local rolled = Formulas.pick(Formulas.traitOdds(luck), roll())
	local hybrid = Mutations.recipeFor(a.id, b.id)
	if hybrid and roll() < GameConfig.RECIPE_CHANCE then
		return hybrid, if roll() < 0.2 then bestTrait(inherited, rolled) else inherited
	end
	local hi, lo = a, b
	if Specimens.byId[b.id].price > Specimens.byId[a.id].price then
		hi, lo = b, a
	end
	return (if roll() < 0.6 then hi.id else lo.id), bestTrait(inherited, rolled)
end

function MutationService.start(player: Player, uidA: number, uidB: number): (boolean, string?)
	local data = S.PlayerDataService.get(player)
	if not data then
		return false, "Loading"
	end
	if S.StealingService.isCarrying(player) then
		return false, "You can't mutate while stealing!"
	end
	if data.mutation then
		return false, "The machine is busy"
	end
	if uidA == uidB then
		return false, "Pick two different specimens"
	end
	local a, errA = S.SpecimenService.usable(player, uidA)
	local b, errB = S.SpecimenService.usable(player, uidB)
	if not a or not b then
		return false, errA or errB
	end
	if Specimens.byId[a.id].exclusive or Specimens.byId[b.id].exclusive then
		return false, "Exclusive specimens can't be mutated"
	end
	if not S.EconomyService.trySpend(player, Formulas.mutationFee(a, b)) then
		return false, "Not enough money"
	end
	S.SpecimenService.remove(player, uidA)
	S.SpecimenService.remove(player, uidB)
	data.mutation = { a = { id = a.id, t = a.t }, b = { id = b.id, t = b.t }, ready = os.time() + math.ceil(GameConfig.MUTATION_TIME * S.EventService.mult("mutationTime")) }
	S.Net.effectAll("LabWork", {})
	S.PlayerDataService.markDirty(player)
	return true, "Mutation started!"
end

function MutationService.claim(player: Player): (boolean, string?, any?)
	local data = S.PlayerDataService.get(player)
	local m = data and data.mutation
	if not data or not m then
		return false, "Nothing to claim"
	end
	if os.time() < m.ready then
		return false, "Not ready yet"
	end
	if not S.SpecimenService.hasRoom(player) then
		return false, "Inventory is full"
	end
	local id, trait = MutationService.resolve(m.a, m.b, Formulas.luck(data.upgrades.Luck) * S.EventService.mult("mutationLuck"), math.random)
	data.mutation = nil
	data.stats.mutations += 1
	S.QuestService.progress(player, "Mutate", 1)
	S.Net.effectAll("LabDone", { id = id, trait = trait })
	S.SpecimenService.grant(player, id, trait)
	S.PlayerDataService.markDirty(player)
	if (trait and Mutations.traits[trait].order >= 4) or Rarities[Specimens.byId[id].rarity].order >= 6 then
		S.Net.notifyAll(`🧬 {player.DisplayName} created {SpecimenModels.displayName(id, trait)}!`, "info")
	end
	return true, nil, { id = id, trait = trait }
end

function MutationService.Init(services)
	S = services
	S.Net.handle("StartMutation", { "number", "number" }, 0.5, MutationService.start)
	S.Net.handle("ClaimMutation", {}, 0.5, MutationService.claim)
end

return MutationService
