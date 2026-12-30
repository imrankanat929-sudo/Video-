--[[
	Покупки за Robux: геймпассы и товары (Config/Products).
	Номера Developer Products сервер находит сам по названию и сообщает клиентам атрибутами Product_<key> и Price_<key>.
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
local Specimens = require(Shared.Config.Specimens)
local Gear = require(Shared.Config.Gear)
local Format = require(Shared.Format)

local StoreService = {}
local S: any

local RECEIPTS = 60
local COLLECT_EVERY = 5
local FIND_EVERY = 300
local owned: { [Player]: { [string]: boolean } } = {}

function StoreService.has(player: Player, key: string): boolean
	local o = owned[player]
	return o ~= nil and o[key] == true
end

function StoreService.incomeMult(player: Player): number
	return (if StoreService.has(player, "DoubleMoney") then Products.DOUBLE else 1) * (if StoreService.has(player, "VIP") then Products.VIP else 1)
end

function StoreService.speedMult(player: Player): number
	return if StoreService.has(player, "FastRunner") then Products.RUN else 1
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
	if key == "DefensePack" then
		for _, g in Gear.list do
			if g.kind == "defense" then
				data.gear[g.id] = true
			end
		end
		S.GearService.refresh(player)
		S.PlayerDataService.markDirty(player)
	end
	S.CharacterService.refresh(player)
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
		-- купленное за Robux попадает и в обмен, а он разрешён не во всех странах
		player:SetAttribute("NoTrade", not ok or policy.IsPaidItemTradingAllowed ~= true)
	end)
	for key in S.PlayerDataService.get(player).owned do
		StoreService.unlock(player, key)
	end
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

-- Номер Developer Product: найденный по названию или вписанный в Config/Products
local function productId(p): number?
	return p.product or (if p.id ~= 0 and not p.isPass then p.id else nil)
end

local function plain(name: any): string
	return (tostring(name):lower():gsub("[^%w+]", ""))
end

-- Ищет товары этой игры. Название сверяется и по номеру: у записи списка есть два разных поля с номером
function StoreService.findProducts()
	local wanted = {}
	for _, p in Products.byKey do
		if not productId(p) then
			wanted[plain(p.name)] = p
		elseif p.id ~= 0 and not p.isPass then
			workspace:SetAttribute("Product_" .. p.key, p.id)
		end
	end
	if next(wanted) == nil then
		return
	end
	local ok, pages = pcall(MarketplaceService.GetDeveloperProductsAsync, MarketplaceService)
	while ok do
		for _, item in (pages :: any):GetCurrentPage() do
			local p = wanted[plain(item.Name or item.DisplayName)]
			for _, id in if p and not p.product then { item.ProductId or 0, item.DeveloperProductId or 0 } else {} do
				local found, info = pcall(MarketplaceService.GetProductInfoAsync, MarketplaceService, id, Enum.InfoType.Product)
				if id ~= 0 and found and plain(info.Name) == plain(p.name) then
					p.product = id
					workspace:SetAttribute("Price_" .. p.key, info.PriceInRobux)
					workspace:SetAttribute("Product_" .. p.key, id)
					break
				end
			end
		end
		if (pages :: any).IsFinished then
			break
		end
		ok = pcall(pages.AdvanceToNextPageAsync, pages)
	end
end

local function deliver(player: Player, product)
	if product.money then
		local amount = Formulas.reward(product, S.EconomyService.incomePerSecond(player))
		S.EconomyService.add(player, amount, true)
		S.Net.effect(player, "Quest", { amount = amount })
		S.Net.notify(player, `Thank you! +{Format.money(amount)}`, "good")
	elseif product.isPass then
		S.PlayerDataService.get(player).owned[product.key] = true
		StoreService.unlock(player, product.key)
		S.Net.notify(player, `Thank you! {product.name} is yours forever`, "good")
	elseif product.specimen then
		S.SpecimenService.grant(player, product.specimen)
		S.Net.effect(player, "Purchase", { id = product.specimen })
		S.Net.notifyAll(`⭐ {player.DisplayName} got the exclusive {product.name}!`, "info")
	elseif product.gadgets then
		for _, g in Gear.list do
			if g.kind == "gadget" then
				S.GearService.addItem(player, g.id, product.gadgets)
			end
		end
		S.Net.notify(player, "Thank you! Gadgets are ready", "good")
	elseif product.shield then
		-- минуты прибавляются к уже включённому щиту
		local left = math.max(0, (player:GetAttribute("ShieldUntil") or 0) - workspace:GetServerTimeNow())
		S.BaseService.setShield(player, left + product.shield, false)
		S.Net.notify(player, "Thank you! Your base is locked", "good")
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
	for _, p in Products.byKey do
		product = if productId(p) == receipt.ProductId then p else product
	end
	if not player or not data or not product then
		return later
	end
	local id = tostring(receipt.PurchaseId)
	if not table.find(data.receipts, id) then
		if product.specimen and not S.SpecimenService.hasRoom(player) then
			-- Roblox повторит чек позже, покупка не пропадёт
			S.Net.notify(player, `Free a place in your inventory to get {product.name}!`, "bad")
			return later
		end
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
	task.spawn(function()
		while true do
			StoreService.findProducts()
			task.wait(FIND_EVERY) -- новый товар появится без перезапуска сервера
		end
	end)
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
