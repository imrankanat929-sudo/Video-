--[[
	Покупки за Robux: геймпассы и товары (Config/Products).
	Товар выдаётся в ProcessReceipt и подтверждается только после удачного сохранения; номер чека хранится в данных,
	поэтому повторный вызов Roblox не выдаёт покупку второй раз.
]]
local MarketplaceService = game:GetService("MarketplaceService")
local Players = game:GetService("Players")
local PolicyService = game:GetService("PolicyService")
local Shared = game:GetService("ReplicatedStorage").Shared
local GameConfig = require(Shared.Config.GameConfig)
local Products = require(Shared.Config.Products)
local Formulas = require(Shared.Formulas)
local Format = require(Shared.Format)

local StoreService = {}
local S: any

local RECEIPTS = 60
local COLLECT_EVERY = 5
local owned: { [Player]: { [string]: boolean } } = {}

function StoreService.has(player: Player, key: string): boolean
	local o = owned[player]
	return o ~= nil and o[key] == true
end

function StoreService.incomeMult(player: Player): number
	return (if StoreService.has(player, "DoubleMoney") then Products.DOUBLE else 1) * (if StoreService.has(player, "VIP") then Products.VIP else 1)
end

function StoreService.luckMult(): number
	return if (workspace:GetAttribute("LuckUntil") or 0) > workspace:GetServerTimeNow() then Products.LUCK else 1
end

-- Золотая табличка VIP над головой
function StoreService.dress(player: Player)
	local root = S.BaseService.rootOf(player)
	if not root or not StoreService.has(player, "VIP") or root:FindFirstChild("VipTag") then
		return
	end
	local gui = Instance.new("BillboardGui")
	gui.Name = "VipTag"
	gui.Size = UDim2.fromScale(3.4, 1)
	gui.StudsOffsetWorldSpace = Vector3.new(0, 4.6, 0)
	gui.MaxDistance = 60
	gui.LightInfluence = 0
	local text = Instance.new("TextLabel")
	text.Size = UDim2.fromScale(1, 1)
	text.BackgroundTransparency = 1
	text.Font = Enum.Font.FredokaOne
	text.Text = "👑 VIP"
	text.TextScaled = true
	text.TextColor3 = Color3.fromRGB(255, 205, 60)
	text.Parent = gui
	gui.Parent = root
end

-- Включает геймпасс игроку: при входе и сразу после покупки
function StoreService.unlock(player: Player, key: string)
	local data = S.PlayerDataService.get(player)
	local o = owned[player]
	if not data or not o or o[key] then
		return
	end
	o[key] = true
	player:SetAttribute("Pass" .. key, true)
	if key == "ExtraPads" and data.extraPads == 0 then
		local before = data.pads
		data.pads = math.min(before + Products.PADS, GameConfig.MAX_PADS)
		data.extraPads = data.pads - before
		S.BaseService.refreshLook(player)
		S.PlayerDataService.markDirty(player)
	end
	StoreService.dress(player)
	S.EconomyService.refreshBoost(player)
end

function StoreService.setup(player: Player)
	owned[player] = {}
	S.EconomyService.refreshBoost(player)
	task.spawn(function()
		-- не удалось узнать правила страны — считаем, что нельзя
		local ok, policy = pcall(PolicyService.GetPolicyInfoForPlayerAsync, PolicyService, player)
		player:SetAttribute("NoRandom", not ok or policy.ArePaidRandomItemsRestricted ~= false)
	end)
	for _, pass in Products.passes do
		if pass.id ~= 0 then
			task.spawn(function()
				local ok, has = pcall(MarketplaceService.UserOwnsGamePassAsync, MarketplaceService, player.UserId, pass.id)
				if ok and has and player.Parent then
					StoreService.unlock(player, pass.key)
				end
			end)
		end
	end
end

local function deliver(player: Player, product)
	if product.money then
		local amount = Formulas.reward(product, S.EconomyService.incomePerSecond(player))
		S.EconomyService.add(player, amount, true)
		S.Net.effect(player, "Quest", { amount = amount })
		S.Net.notify(player, `Thank you! +{Format.money(amount)}`, "good")
	elseif product.luck then
		local now = workspace:GetServerTimeNow()
		workspace:SetAttribute("LuckUntil", math.max(now, workspace:GetAttribute("LuckUntil") or 0) + product.luck)
		S.Net.notifyAll(`🍀 {player.DisplayName} turned on Server Luck for everyone!`, "alert")
	end
end

function StoreService.processReceipt(receipt): Enum.ProductPurchaseDecision
	local later = Enum.ProductPurchaseDecision.NotProcessedYet
	local player = Players:GetPlayerByUserId(receipt.PlayerId)
	local data = player and S.PlayerDataService.get(player)
	local product
	for _, p in Products.products do
		product = if p.id ~= 0 and p.id == receipt.ProductId then p else product
	end
	if not player or not data or not product then
		return later
	end
	local id = tostring(receipt.PurchaseId)
	if not table.find(data.receipts, id) then
		table.insert(data.receipts, id)
		if #data.receipts > RECEIPTS then
			table.remove(data.receipts, 1)
		end
		deliver(player, product)
	end
	return if S.PlayerDataService.save(player) then Enum.ProductPurchaseDecision.PurchaseGranted else later
end

function StoreService.Init(services)
	S = services
	MarketplaceService.ProcessReceipt = StoreService.processReceipt
	MarketplaceService.PromptGamePassPurchaseFinished:Connect(function(player, passId, bought)
		for _, pass in Products.passes do
			if bought and pass.id ~= 0 and pass.id == passId then
				StoreService.unlock(player, pass.key)
				S.Net.notify(player, `Thank you! {pass.name} is yours`, "good")
			end
		end
	end)
	Players.PlayerRemoving:Connect(function(player)
		owned[player] = nil
	end)
end

function StoreService.Start()
	while true do
		task.wait(COLLECT_EVERY)
		for player, o in owned do
			if o.AutoCollect then
				S.EconomyService.collect(player, nil, true)
			end
		end
	end
end

return StoreService
