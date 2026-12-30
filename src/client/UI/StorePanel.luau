-- Покупки за Robux. Номера товаров сообщает сервер атрибутами workspace (StoreService); нет номера — на кнопке SOON.
local MarketplaceService = game:GetService("MarketplaceService")
local Shared = game:GetService("ReplicatedStorage").Shared
local GameConfig = require(Shared.Config.GameConfig)
local Gear = require(Shared.Config.Gear)
local Products = require(Shared.Config.Products)
local Rarities = require(Shared.Config.Rarities)
local Specimens = require(Shared.Config.Specimens)
local Format = require(Shared.Format)
local State = require(script.Parent.Parent.State)
local Kit = require(script.Parent.Kit)

local C = Kit.C
local player = State.player

-- Почему покупка сейчас пропадёт зря (или nil)
local function useless(p): string?
	if p.specimen and #State.data.specimens >= GameConfig.MAX_INVENTORY then
		return "Your inventory is full"
	elseif p.gadgets then
		for _, g in Gear.list do
			if g.kind == "gadget" and (State.data.items[g.id] or 0) + p.gadgets > Gear.MAX_ITEMS then
				return `You already have many {g.name}s. Use them first!`
			end
		end
	end
	return nil
end

return function()
	local panel = Kit.panel("Store", "💎 STORE", C.violet, Vector2.new(840, 560))
	local list = Kit.make("ScrollingFrame", { Name = "List", BackgroundTransparency = 1, ScrollBarThickness = 8, ScrollBarImageColor3 = C.dim, ScrollingDirection = Enum.ScrollingDirection.Y, Size = UDim2.fromScale(1, 1), Parent = panel.content })
	local rows, sections = {}, {}
	local refresh

	local function kindOf(p): (string?, number?)
		if p.id ~= 0 and p.isPass then
			return "pass", p.id
		end
		local id = workspace:GetAttribute("Product_" .. p.key)
		return if id then "product" else nil, id
	end

	local function buy(p)
		local kind, id = kindOf(p)
		if player:GetAttribute("Pass" .. p.key) then
			return
		elseif not kind then
			Kit.toast("Not on sale yet, come back soon!", "info")
			return
		end
		local reason = useless(p)
		if reason then
			Kit.toast(reason, "bad")
		elseif kind == "pass" then
			MarketplaceService:PromptGamePassPurchase(player, id :: number)
		else
			MarketplaceService:PromptProductPurchase(player, id :: number)
		end
	end

	local function row(section, p)
		local info = p.specimen and Specimens.byId[p.specimen]
		local f = Kit.card({ Name = p.key, Size = if info then UDim2.fromOffset(256, 222) else UDim2.fromOffset(388, 92), Parent = list })
		local button
		if info then
			local color = Rarities[info.rarity].color
			f:FindFirstChildOfClass("UIStroke").Color = color
			Kit.make("Frame", { Name = "Glow", Size = UDim2.new(1, 0, 0, 122), BackgroundColor3 = color, BackgroundTransparency = 0.7, Parent = f }, { Kit.corner(12) })
			Kit.specimenIcon(info.id, nil, { Size = UDim2.new(1, 0, 0, 122), ZIndex = 2, Parent = f })
			Kit.text({ Text = p.name, TextSize = 21, Size = UDim2.new(1, -12, 0, 26), Position = UDim2.fromOffset(6, 121), ZIndex = 3, Parent = f })
			Kit.text({ Text = `{info.rarity:upper()}  +{Format.money(info.income)}/s`, TextSize = 17, TextColor3 = color, Size = UDim2.new(1, -12, 0, 22), Position = UDim2.fromOffset(6, 146), ZIndex = 3, Parent = f })
			button = { Size = UDim2.new(1, -24, 0, 42), Position = UDim2.fromOffset(12, 172) }
		else
			Kit.text({ Text = p.icon, TextSize = 42, Stroke = 0, Size = UDim2.fromOffset(60, 60), Position = UDim2.fromOffset(8, 16), Parent = f })
			Kit.text({ Text = p.name, TextSize = 22, TextXAlignment = Enum.TextXAlignment.Left, Size = UDim2.fromOffset(176, 28), Position = UDim2.fromOffset(76, 7), Parent = f })
			Kit.text({ Text = p.desc, TextSize = 16, Stroke = 1, TextWrapped = true, TextColor3 = C.dim, TextXAlignment = Enum.TextXAlignment.Left, Size = UDim2.fromOffset(176, 48), Position = UDim2.fromOffset(76, 36), Parent = f })
			button = { Size = UDim2.fromOffset(118, 48), Position = UDim2.new(1, -128, 0, 22) }
		end
		local b = Kit.button({ Name = "Buy", Text = "SOON", Color = C.gray, TextSize = 21, Size = button.Size, Position = button.Position, ZIndex = 3, Parent = f, OnClick = function()
			buy(p)
		end })
		table.insert(section.rows, { p = p, frame = f, buy = b })
		table.insert(rows, section.rows[#section.rows])
	end

	local function section(title: string, note: string?, columns: number, width: number, height: number, items)
		local s = { rows = {}, columns = columns, width = width, height = height }
		s.title = Kit.text({ Text = title, TextSize = 22, TextColor3 = C.yellow, TextXAlignment = Enum.TextXAlignment.Left, Size = UDim2.fromOffset(780, 26), Parent = list })
		s.note = note and Kit.text({ Text = note, TextSize = 16, Stroke = 1, TextColor3 = C.dim, TextXAlignment = Enum.TextXAlignment.Left, Size = UDim2.fromOffset(780, 20), Parent = list })
		for _, p in items do
			row(s, p)
		end
		table.insert(sections, s)
	end
	local exclusive, boosts = {}, {}
	for _, p in Products.products :: { any } do
		table.insert(if p.specimen then exclusive else boosts, p)
	end
	section("⭐ EXCLUSIVE SPECIMENS", "Can't be stolen and stay with you after Rebirth", 3, 264, 230, exclusive)
	section("♾ FOREVER", nil, 2, 396, 100, Products.passes)
	section("⚡ BOOSTS", nil, 2, 396, 100, boosts)

	-- раскладка сверху вниз: недоступные в стране товары не оставляют дыр
	function refresh()
		local blocked = player:GetAttribute("NoRandom") ~= false
		local y = 2
		for _, s in sections do
			s.title.Position = UDim2.fromOffset(4, y)
			y += 30
			if s.note then
				s.note.Position = UDim2.fromOffset(4, y - 3)
				y += 22
			end
			local n = 0
			for _, r in s.rows do
				r.frame.Visible = not (r.p.random and blocked)
				if r.frame.Visible then
					r.frame.Position = UDim2.fromOffset(4 + n % s.columns * s.width, y + n // s.columns * s.height)
					n += 1
				end
				local owned = player:GetAttribute("Pass" .. r.p.key)
				local kind = kindOf(r.p)
				local price = r.price or workspace:GetAttribute("Price_" .. r.p.key)
				r.buy.Label.Text = if owned then "OWNED ✔" elseif not kind then "SOON" elseif price then `R$ {price}` else "BUY"
				r.buy.BackgroundColor3 = if owned or not kind then C.gray else C.green
			end
			y += math.ceil(n / s.columns) * s.height + 8
		end
		list.CanvasSize = UDim2.fromOffset(0, y)
	end
	panel.onOpen = function()
		refresh()
		for _, r in rows do
			if r.p.isPass and r.p.id ~= 0 and not r.price then
				task.spawn(function()
					local ok, info = pcall(function()
						return MarketplaceService:GetProductInfoAsync(r.p.id, Enum.InfoType.GamePass)
					end)
					if ok and info.PriceInRobux then
						r.price = info.PriceInRobux
						refresh()
					end
				end)
			end
		end
	end
	local function live(name: string)
		if Kit.isOpen("Store") and (name == "NoRandom" or name:match("^Pass") or name:match("^Pr[oi]")) then
			refresh()
		end
	end
	player.AttributeChanged:Connect(live)
	workspace.AttributeChanged:Connect(live)
end
