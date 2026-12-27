-- Улучшения лаборатории и открытие платформ.
local Shared = game:GetService("ReplicatedStorage").Shared
local GameConfig = require(Shared.Config.GameConfig)
local Upgrades = require(Shared.Config.Upgrades)
local Formulas = require(Shared.Formulas)

local UpgradeService = {}
local S: any

function UpgradeService.buy(player: Player, id: string): (boolean, string?)
	local u = Upgrades.byId[id]
	local data = S.PlayerDataService.get(player)
	if not u or not data then
		return false, "Unknown upgrade"
	end
	local level = data.upgrades[id] or 0
	if level >= u.max then
		return false, "Max level reached"
	end
	if not S.EconomyService.trySpend(player, Formulas.upgradeCost(id, level)) then
		return false, "Not enough money"
	end
	data.upgrades[id] = level + 1
	S.BaseService.refresh(player)
	S.BaseService.refreshLook(player)
	S.CharacterService.refresh(player)
	S.PlayerDataService.markDirty(player)
	return true, `{u.name} is now level {level + 1}!`
end

function UpgradeService.unlockPad(player: Player): (boolean, string?)
	local data = S.PlayerDataService.get(player)
	if not data then
		return false, "Loading"
	end
	if data.pads >= GameConfig.MAX_PADS then
		return false, "All platforms are unlocked"
	end
	if not S.EconomyService.trySpend(player, Formulas.padCost(data.pads, data.extraPads)) then
		return false, "Not enough money"
	end
	data.pads += 1
	S.BaseService.refreshLook(player)
	S.PlayerDataService.markDirty(player)
	return true, `Platform {data.pads} unlocked!`
end

function UpgradeService.Init(services)
	S = services
	S.Net.handle("BuyUpgrade", { "string" }, 0.1, UpgradeService.buy)
	S.Net.handle("UnlockPad", {}, 0.1, UpgradeService.unlockPad)
end

return UpgradeService
