-- Луна: вторая карта, открывается с первого Rebirth. Портал туда и обратно, низкая гравитация, кристаллы с деньгами. Здесь же сезонная площадка.
local Players = game:GetService("Players")
local ServerStorage = game:GetService("ServerStorage")
local Shared = game:GetService("ReplicatedStorage").Shared
local Eggs = require(Shared.Config.Eggs)
local Formulas = require(Shared.Formulas)

local MoonService = {}
local S: any

local NEED = Eggs.byId.Lunar.rebirths
local GAP, MAX = 4, 14

local there: { [Player]: boolean } = {}
local crystals: { BasePart } = {}
local folder: Folder

local function map(): any
	return (workspace :: any).Map
end

function MoonService.isThere(player: Player): boolean
	return there[player] == true
end

function MoonService.left(player: Player)
	there[player] = nil
	player:SetAttribute("OnMoon", nil)
end

function MoonService.travel(player: Player): (boolean, string?)
	local data, character = S.PlayerDataService.get(player), player.Character
	if not data or not character or not S.BaseService.rootOf(player) or S.CharacterService.isStunned(player) then
		return false
	end
	if S.StealingService.isCarrying(player) then
		return false, "You can't teleport while stealing!"
	end
	if there[player] then
		MoonService.left(player)
		S.GuardService.teleport(player, map().MoonGate.Exit.CFrame)
	else
		if data.rebirths < NEED then
			return false, `🌙 The Moon opens at Rebirth {NEED}`
		end
		there[player] = true
		player:SetAttribute("OnMoon", true)
		S.GuardService.teleport(player, map().Moon.Arrival.CFrame)
	end
	S.CharacterService.refresh(player)
	return true
end

local function trigger(player: Player)
	local ok, message = MoonService.travel(player)
	if not ok and message then
		S.Net.notify(player, message, "bad")
	end
end

function MoonService.Init(services)
	S = services
	S.Net.handle("MoonTravel", {}, 1, MoonService.travel)
	map().MoonGate.Gate.MoonPrompt.Triggered:Connect(trigger)
	map().Moon.Gate.MoonPrompt.Triggered:Connect(trigger)
	folder = Instance.new("Folder")
	folder.Name = "Crystals"
	folder.Parent = map().Moon
	-- вне сезона площадка не доходит до игроков
	if not Formulas.inSeason(Eggs.byId.Winter, os.time()) then
		map().Winter.Parent = ServerStorage
	end
	Players.PlayerRemoving:Connect(function(player)
		there[player] = nil
	end)
end

function MoonService.Start()
	local nextAt = 0
	while true do
		task.wait(0.25)
		if next(there) == nil then
			continue
		end
		local t = os.clock()
		if t >= nextAt and #crystals < MAX then
			nextAt = t + GAP
			table.insert(crystals, S.EventService.makeCrystal(map().Moon.Center.CFrame, 26, 62, Color3.fromRGB(120, 255, 240), folder))
		end
		S.EventService.collect(crystals)
		for player in there do
			local root = S.BaseService.rootOf(player)
			-- вернулся домой не через портал (например, кнопкой MY BASE или после гибели)
			if root and (root.Position - map().Moon.Center.Position).Magnitude > 400 then
				MoonService.left(player)
				S.CharacterService.refresh(player)
			end
		end
	end
end

return MoonService
