-- Единый список сетевых точек. Сервер создаёт их при старте, клиент ждёт.
local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local EVENTS = { "State", "Notify", "Effect", "Trade", "Stored" }
local FUNCTIONS = {
	"GetState", "BuySpecimen", "SellSpecimen", "PlaceSpecimen", "StoreSpecimen", "EquipBest",
	"OpenEgg", "StartMutation", "ClaimMutation", "BuyUpgrade", "UnlockPad", "Rebirth", "ActivateShield",
	"CancelSteal", "ClaimQuest", "ClaimQuestBonus",
	"ClaimDaily", "ClaimGift", "RedeemCode", "BuyGear", "UseGadget", "MoonTravel",
	"TradeRequest", "TradeAnswer", "TradeOffer", "TradeConfirm", "TradeCancel",
}

local Remotes = {}
local folder: Instance

if RunService:IsServer() then
	folder = Instance.new("Folder")
	folder.Name = "Remotes"
	for _, name in EVENTS do
		local e = Instance.new("RemoteEvent")
		e.Name = name
		e.Parent = folder
	end
	for _, name in FUNCTIONS do
		local f = Instance.new("RemoteFunction")
		f.Name = name
		f.Parent = folder
	end
	folder.Parent = ReplicatedStorage
else
	folder = ReplicatedStorage:WaitForChild("Remotes")
end

function Remotes.folder(): Instance
	return folder
end

function Remotes.event(name: string): RemoteEvent
	return folder:WaitForChild(name) :: RemoteEvent
end

function Remotes.func(name: string): RemoteFunction
	return folder:WaitForChild(name) :: RemoteFunction
end

return Remotes
