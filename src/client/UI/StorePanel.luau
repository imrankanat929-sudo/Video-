-- Покупки за Robux. Товар без номера (Config/Products) виден как SOON.
local MarketplaceService = game:GetService("MarketplaceService")
local Shared = game:GetService("ReplicatedStorage").Shared
local Products = require(Shared.Config.Products)
local State = require(script.Parent.Parent.State)
local Kit = require(script.Parent.Kit)

local C = Kit.C

return function()
	local panel = Kit.panel("Store", "💎 STORE", C.violet, Vector2.new(820, 540))
	local rows = {}
	local function row(p, i: number, column: number, isPass: boolean)
		local f = Kit.card({ Name = p.key, Size = UDim2.fromOffset(388, 100), Position = UDim2.fromOffset(column * 398, 28 + (i - 1) * 108), Parent = panel.content })
		Kit.text({ Text = p.icon, TextSize = 44, Stroke = 0, Size = UDim2.fromOffset(62, 62), Position = UDim2.fromOffset(8, 19), Parent = f })
		Kit.text({ Text = p.name, TextSize = 22, TextXAlignment = Enum.TextXAlignment.Left, Size = UDim2.fromOffset(176, 28), Position = UDim2.fromOffset(78, 10), Parent = f })
		Kit.text({ Text = p.desc, TextSize = 16, Stroke = 1, TextWrapped = true, TextColor3 = C.dim, TextXAlignment = Enum.TextXAlignment.Left, Size = UDim2.fromOffset(176, 52), Position = UDim2.fromOffset(78, 40), Parent = f })
		local buy = Kit.button({ Name = "Buy", Text = "SOON", Color = C.gray, TextSize = 20, Size = UDim2.fromOffset(116, 48), Position = UDim2.new(1, -126, 0, 26), Parent = f, OnClick = function()
			if p.id == 0 or State.player:GetAttribute("Pass" .. p.key) then
				return
			elseif isPass then
				MarketplaceService:PromptGamePassPurchase(State.player, p.id)
			else
				MarketplaceService:PromptProductPurchase(State.player, p.id)
			end
		end })
		table.insert(rows, { p = p, frame = f, buy = buy, isPass = isPass, price = nil })
	end
	for column, group in { { "FOREVER", Products.passes, true }, { "BOOSTS", Products.products, false } } :: { any } do
		Kit.text({ Text = group[1], TextSize = 19, TextColor3 = C.yellow, Size = UDim2.fromOffset(388, 24), Position = UDim2.fromOffset((column - 1) * 398, 0), Parent = panel.content })
		for i, p in group[2] do
			row(p, i, column - 1, group[3])
		end
	end
	local none = Kit.text({ Text = "Not available in your region", TextSize = 20, TextColor3 = C.dim, Visible = false, Size = UDim2.fromOffset(388, 40), Position = UDim2.fromOffset(398, 180), Parent = panel.content })

	local function refresh()
		local blocked = State.player:GetAttribute("NoRandom") ~= false
		none.Visible = blocked
		for _, r in rows do
			r.frame.Visible = not (r.p.random and blocked)
			local owned = r.isPass and State.player:GetAttribute("Pass" .. r.p.key)
			r.buy.Label.Text = if owned then "OWNED ✔" elseif r.p.id == 0 then "SOON" else r.price or "BUY"
			r.buy.BackgroundColor3 = if owned or r.p.id == 0 then C.gray else C.green
		end
	end
	panel.onOpen = function()
		refresh()
		for _, r in rows do
			if r.p.id ~= 0 and not r.price then
				task.spawn(function()
					local ok, info = pcall(function()
						return MarketplaceService:GetProductInfoAsync(r.p.id, if r.isPass then Enum.InfoType.GamePass else Enum.InfoType.Product)
					end)
					if ok and info.PriceInRobux then
						r.price = `R$ {info.PriceInRobux}`
						refresh()
					end
				end)
			end
		end
	end
	State.player.AttributeChanged:Connect(function(name: string)
		if Kit.isOpen("Store") and (name == "NoRandom" or name:sub(1, 4) == "Pass") then
			refresh()
		end
	end)
end
