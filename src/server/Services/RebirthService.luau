-- Rebirth: сбрасывает деньги, существ и улучшения. Платформы, коллекция и статистика остаются.
local Shared = game:GetService("ReplicatedStorage").Shared
local GameConfig = require(Shared.Config.GameConfig)
local Formulas = require(Shared.Formulas)

local RebirthService = {}
local S: any

function RebirthService.rebirth(player: Player): (boolean, string?)
	local data = S.PlayerDataService.get(player)
	if not data then
		return false, "Loading"
	end
	if data.money < Formulas.rebirthCost(data.rebirths) then
		return false, "Not enough money"
	end
	if S.StealingService.isCarrying(player) then
		return false, "You can't do that while stealing!"
	end
	if data.mutation then
		return false, "Claim your mutation first"
	end
	for _, s in data.specimens do
		if S.SpecimenService.isLocked(player, s.u) then
			return false, "Someone is stealing from you right now!"
		end
	end
	data.rebirths += 1
	table.clear(data.specimens)
	table.clear(data.upgrades)
	S.EconomyService.set(player, GameConfig.START_MONEY * (1 + data.rebirths))
	local stats = player:FindFirstChild("leaderstats")
	if stats then
		(stats :: any).Rebirths.Value = data.rebirths
	end
	S.BaseService.refresh(player)
	S.BaseService.refreshLook(player)
	S.CharacterService.refresh(player)
	S.PlayerDataService.markDirty(player)
	S.Net.effect(player, "Rebirth", { count = data.rebirths })
	S.Net.notifyAll(`🌀 {player.DisplayName} reached Rebirth {data.rebirths}!`, "info")
	task.spawn(S.PlayerDataService.save, player)
	return true, `Income is now x{Formulas.rebirthMult(data.rebirths)}!`
end

function RebirthService.Init(services)
	S = services
	S.Net.handle("Rebirth", {}, 1, RebirthService.rebirth)
end

return RebirthService
