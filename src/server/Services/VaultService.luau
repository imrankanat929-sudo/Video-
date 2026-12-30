-- Хранилище в главном здании: три редких существа, ассортимент общий и регулярно меняется.
local Shared = game:GetService("ReplicatedStorage").Shared
local GameConfig = require(Shared.Config.GameConfig)
local Specimens = require(Shared.Config.Specimens)
local Formulas = require(Shared.Formulas)
local Format = require(Shared.Format)
local SpecimenModels = require(Shared.SpecimenModels)

local VaultService = {}
local S: any

local POOLS = {
	{ { id = "LavaCreature", chance = 0.25 }, { id = "PharaohScarab", chance = 0.2 }, { id = "StormRay", chance = 0.2 }, { id = "PhantomKnight", chance = 0.18 }, { id = "ClockworkOwl", chance = 0.17 } },
	{ { id = "PlasmaBeast", chance = 0.25 }, { id = "PlasmaDragon", chance = 0.2 }, { id = "GoldenSpecimen", chance = 0.17 }, { id = "VoidCreature", chance = 0.13 }, { id = "VoidMonster", chance = 0.1 }, { id = "StormGolem", chance = 0.07 }, { id = "CrystalSerpent", chance = 0.05 }, { id = "ThunderDrake", chance = 0.03 } },
	{ { id = "GalaxyCreature", chance = 0.33 }, { id = "GalaxyBeast", chance = 0.23 }, { id = "AncientGuardian", chance = 0.15 }, { id = "AncientEntity", chance = 0.11 }, { id = "SolarLion", chance = 0.07 }, { id = "PhoenixPrime", chance = 0.04 }, { id = "QuantumMonster", chance = 0.02 }, { id = "Unknown001", chance = 0.02 }, { id = "Anomaly404", chance = 0.012 }, { id = "TheObserver", chance = 0.008 }, { id = "TimeKeeper", chance = 0.005 }, { id = "ExperimentZero", chance = 0.003 }, { id = "OmegaPrototype", chance = 0.002 } },
}

local stock: { Model } = {}
local nextAt = 0

local function vault(): any
	return (workspace :: any).Map.Vault
end

function VaultService.restock()
	for i, pool in POOLS do
		if stock[i] then
			stock[i]:Destroy()
			stock[i] = nil :: any
		end
		local id = Formulas.pick(pool, math.random())
		local info = Specimens.byId[id]
		local model = SpecimenModels.build(id)
		model.Name = "Vault" .. i
		model:SetAttribute("Price", info.price)
		model:SetAttribute("Income", info.income)
		model:PivotTo(vault()["Spot" .. i].CFrame)
		local prompt = Instance.new("ProximityPrompt")
		prompt.Name = "BuyPrompt"
		prompt.ObjectText = info.name
		prompt.ActionText = "Buy " .. Format.money(info.price)
		prompt.HoldDuration = 0.6
		prompt.MaxActivationDistance = 11
		prompt.RequiresLineOfSight = false
		prompt.Parent = model.PrimaryPart
		prompt.Triggered:Connect(function(player)
			-- каждое существо в хранилище продаётся один раз
			if stock[i] ~= model or not S.PlayerDataService.get(player) then
				return
			end
			local root = S.BaseService.rootOf(player)
			if not root or (root.Position - (prompt.Parent :: BasePart).Position).Magnitude > 20 or not S.GuardService.honest(player) then
				return -- кнопку «нажал» чит с другого конца карты
			end
			local ok, message = S.SpecimenService.purchase(player, id, info.price)
			if ok then
				stock[i] = nil :: any
				model:Destroy()
				S.Net.notifyAll(`💎 {player.DisplayName} bought {info.name} from the Vault!`, "info")
			end
			S.Net.notify(player, message, if ok then "good" else "bad")
		end)
		model:AddTag("Specimen")
		model.Parent = vault()
		stock[i] = model
	end
end

function VaultService.Init(services)
	S = services
end

function VaultService.Start()
	while true do
		if os.clock() >= nextAt then
			nextAt = os.clock() + GameConfig.VAULT_REFRESH
			VaultService.restock()
		end
		for _, gui in vault().Timer:GetChildren() do
			if gui:IsA("SurfaceGui") then
				(gui :: any).Line1.Text = "RESTOCK IN " .. Format.time(nextAt - os.clock())
			end
		end
		task.wait(1)
	end
end

return VaultService
