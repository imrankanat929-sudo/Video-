-- Вход и выход игрока: порядок действий между сервисами.
local Players = game:GetService("Players")
local GameConfig = require(game:GetService("ReplicatedStorage").Shared.Config.GameConfig)

local PlayerLifecycle = {}
local S: any

local function onAdded(player: Player)
	if not S.BaseService.assign(player) then
		player:Kick("All bases are taken on this server. Please join another one!")
		return
	end
	if not S.PlayerDataService.load(player) then
		return
	end
	S.EconomyService.setup(player)
	S.QuestService.refresh(player)
	S.RewardService.setup(player)
	S.StoreService.setup(player)
	S.BaseService.refresh(player)
	S.BaseService.refreshLook(player)
	S.GearService.refresh(player)
	S.BaseService.setShield(player, GameConfig.JOIN_PROTECTION, false)
	player.CharacterAdded:Connect(function(character)
		S.CharacterService.onCharacter(player, character)
	end)
	player:SetAttribute("Loaded", true)
	player:LoadCharacterAsync()
end

local function onRemoving(player: Player)
	-- сначала возвращаем всё, что в пути, и только потом сохраняем
	S.StealingService.cancelAllFor(player)
	S.TradeService.cancel(player, "The other player left")
	S.BaseService.release(player)
	S.PlayerDataService.release(player)
	S.SpecimenService.clear(player)
end

function PlayerLifecycle.Init(services)
	S = services
end

function PlayerLifecycle.Start()
	Players.PlayerAdded:Connect(onAdded)
	Players.PlayerRemoving:Connect(onRemoving);
	(workspace :: any).Map.Start.HomePortal.HomePrompt.Triggered:Connect(S.CharacterService.goHome)
	for _, player in Players:GetPlayers() do
		task.spawn(onAdded, player)
	end
end

return PlayerLifecycle
