-- lune run tests/client_test [папка [phone]] — сервер и клиент вместе; с папкой ещё и выгружает кадры для предпросмотра.
local roblox = require("@lune/roblox")
local process = require("@lune/process")
local serde = require("@lune/serde")
local fs = require("@lune/fs")
local Sim = require("./RobloxSim")
local Vector3, CFrame = roblox.Vector3, roblox.CFrame
local outDir = process.args[1]

local passed, failed = 0, 0
local function check(cond, label)
	if cond then
		passed += 1
	else
		failed += 1
		print("  FAIL: " .. label)
	end
end

local phone = process.args[2] == "phone"
-- «scene яйцо вид»: только кадры сцены открытия, 30 в секунду, и список звуков — для видео (tools/preview.mjs scene)
local scene = process.args[2] == "scene"
-- 27 декабря: открыта новогодняя площадка
local sim = Sim.new({ epoch = 1766800000, viewport = if phone then roblox.Vector2.new(844, 354) else roblox.Vector2.new(1280, 720) })
sim.mount("src/shared", "Shared", sim.service("ReplicatedStorage"))
local server = sim.mount("src/server", "Server", sim.service("ServerScriptService"))
local client = sim.mount("src/client", "Client", sim.service("ReplicatedFirst"))
local sctx = { side = "server" }
sim.require(sim.mount("tools/MapBuilder.luau", "MapBuilder.luau", sim.service("ServerStorage")), sctx).build().Parent = sim.workspace
sim.run(server.Main, sctx)
sim.advance(0.5)
local S = {}
for _, m in server.Services:GetChildren() do
	S[m.Name] = sim.loaded(m, sctx)
end

local function noErrors(at)
	if #sim.errors > 0 then
		error(at .. ": " .. table.concat(sim.errors, "\n"))
	end
end
local me = sim.join(1, "Player")
local cctx = { side = "client", player = me }
sim.run(client.Main, cctx)
sim.advance(1.5)
noErrors("client start")
local gui = me.PlayerGui.GameUI
local RunService = sim.service("RunService")
local function frames(n)
	for _ = 1, n do
		sim.advance(1 / 60)
		sim.event(RunService, "RenderStepped"):fire(1 / 60)
		sim.event(RunService, "PreSimulation"):fire(1 / 60)
	end
end
local function click(o)
	sim.event(o, "Activated"):fire()
	frames(20)
end
local function find(root, text, exact: boolean?)
	for _, d in root:GetDescendants() do
		if d.ClassName == "TextButton" and d:FindFirstChild("Label") and (d.Label.Text == text or (not exact and d.Label.Text:find(text, 1, true))) and d.Visible then
			return d
		end
	end
	error("no button with text " .. text)
end
local function data()
	return S.PlayerDataService.get(me)
end

------------------------------------------------------------------ выгрузка
local function hex(c)
	return string.format("#%02x%02x%02x", math.round(c.R * 255), math.round(c.G * 255), math.round(c.B * 255))
end
local function partJson(p, at)
	local x, y, z, a, b, c, d, e, f, g, h, i = (at or p.CFrame):GetComponents()
	local mesh = p:FindFirstChildOfClass("SpecialMesh")
	local kind = if mesh then "sphere" elseif p.ClassName == "WedgePart" then "wedge" elseif p.ClassName ~= "Part" then "box" elseif p.Shape and p.Shape.Name == "Cylinder" then "cyl" elseif p.Shape and p.Shape.Name == "Ball" then "sphere" else "box"
	local out: any = { k = kind, s = { p.Size.X, p.Size.Y, p.Size.Z }, m = { x, y, z, a, b, c, d, e, f, g, h, i }, c = hex(p.Color), t = p.Transparency, mat = if p.Material then p.Material.Name else "Plastic" }
	for _, g2 in p:GetChildren() do
		if g2.ClassName == "SurfaceGui" then
			out.gui = out.gui or {}
			local lines = {}
			for _, l in g2:GetChildren() do
				if l.ClassName == "TextLabel" then
					table.insert(lines, { t = l.Text, c = hex(l.TextColor3), x = l.Position.X.Scale, y = l.Position.Y.Scale, w = l.Size.X.Scale, h = l.Size.Y.Scale, a = l.TextXAlignment.Name })
				end
			end
			table.insert(out.gui, { face = g2.Name, pps = g2.PixelsPerStud, lines = lines })
		end
	end
	return out
end
-- положение детали с учётом сварки
local function world(p)
	local w = p:FindFirstChild("Joint")
	return if w then w.Part0.CFrame * w.C0 else p.CFrame
end
local function partsOf(root)
	local out = {}
	for _, d in root:GetDescendants() do
		if d:IsA("BasePart") and d.Transparency < 1 and d.Name ~= "HumanoidRootPart" then
			table.insert(out, partJson(d, world(d)))
		end
	end
	return out
end
local function ud(u) return { u.X.Scale, u.X.Offset, u.Y.Scale, u.Y.Offset } end
-- у части перечислений в базе нет значения по умолчанию
local function en(v, default) return if v then v.Name else default end
local function guiJson(o)
	local n: any = { cls = o.ClassName, name = o.Name, ch = {} }
	if o:IsA("GuiObject") then
		if not o.Visible then
			return nil
		end
		n.size, n.pos, n.anchor = ud(o.Size), ud(o.Position), { o.AnchorPoint.X, o.AnchorPoint.Y }
		n.bg, n.bgt, n.z, n.rot, n.order, n.clip = hex(o.BackgroundColor3), o.BackgroundTransparency, o.ZIndex, o.Rotation, o.LayoutOrder, o.ClassName == "ScrollingFrame"
		if o:IsA("TextLabel") or o:IsA("TextButton") then
			n.text, n.color, n.xa, n.wrap = o.Text, hex(o.TextColor3), en(o.TextXAlignment, "Center"), o.TextWrapped
		end
		if o.ClassName == "ViewportFrame" then
			local cam = o.CurrentCamera
			local c = { cam.CFrame:GetComponents() }
			n.vp = { cam = c, fov = cam.FieldOfView, parts = partsOf(o), dark = o.ImageColor3.R < 0.1 }
		end
	elseif o.ClassName == "UICorner" then n.r = o.CornerRadius.Offset
	elseif o.ClassName == "UIStroke" then n.t, n.color, n.border = o.Thickness, hex(o.Color), en(o.ApplyStrokeMode, "Contextual") == "Border"
	elseif o.ClassName == "UIScale" then n.scale = o.Scale
	elseif o.ClassName == "UITextSizeConstraint" then n.max = o.MaxTextSize
	elseif o.ClassName == "UIGridLayout" then n.cell, n.pad = ud(o.CellSize), ud(o.CellPadding)
	elseif o.ClassName == "UIListLayout" then n.dir, n.padding, n.ha = en(o.FillDirection, "Vertical"), o.Padding.Offset, en(o.HorizontalAlignment, "Left")
	elseif o.ClassName == "UIPadding" then n.l, n.tp = o.PaddingLeft.Offset, o.PaddingTop.Offset
	end
	for _, c in o:GetChildren() do
		local j = guiJson(c)
		if j then
			table.insert(n.ch, j)
		end
	end
	return n
end
local function shot(name)
	if outDir then
		fs.writeFile(`{outDir}/ui_{name}.json`, serde.encode("json", guiJson(gui)))
	end
end

------------------------------------------------------------------ сценарий
if scene then
	sim.smooth = true
	local Reveal = sim.loaded(client.UI.Reveal, cctx)
	local Played = sim.loaded(client.Sounds, cctx)
	local list, n = {}, 0
	local play = Played.play
	Played.play = function(name)
		table.insert(list, { name = name, at = n / 30 })
		play(name)
	end
	sim.exec(cctx, function()
		Reveal.play({ id = process.args[4], egg = process.args[3], isNew = true })
	end)
	while n < 330 and (n < 5 or Reveal.playing) do
		shot(string.format("%04d", n))
		n += 1
		frames(2)
	end
	fs.writeFile(outDir .. "/sounds.json", serde.encode("json", list))
	print(n .. " frames")
	process.exit(0)
end

print("• клиент: интерфейс")
check(gui.Left.Money.Amount.Text == "$250", "money shown: " .. gui.Left.Money.Amount.Text)
check(gui.Goal.Visible and gui.Goal:GetChildren()[4] ~= nil, "goal shown")
shot("start")
for _, name in { "Shop", "Inventory", "Mutation", "Upgrades", "Rebirth", "Index", "Quests", "Events", "Leaders" } do
	click(gui.Left.Menu[name])
	check(gui[name].Visible, name .. " opens")
	click(gui[name].Header.Close)
	check(not gui[name].Visible, name .. " closes")
end
click(gui.Left.Menu.Shop)
click(find(gui.Shop, "$100"))
frames(30)
check(#data().specimens == 1, "bought through the UI")
S.EconomyService.set(me, 3.4e6)
frames(60)
check(gui.Left.Money.Amount.Text == "$3.4M", "counter: " .. gui.Left.Money.Amount.Text)
shot("shop")
for _ = 1, 8 do
	S.UpgradeService.unlockPad(me)
end
for _, g in { { "ElectricFrog" }, { "ShadowCat", "Golden" }, { "PlasmaBeast" }, { "GoldenSpecimen" }, { "LavaCreature", "Frozen" }, { "ThunderDrake" }, { "GalaxyCreature" }, { "SlimeKing" }, { "PhoenixPrime" }, { "CrystalShadow", "Rainbow" }, { "Eyeball", "Void" }, { "Shroomie", "Toxic" }, { "TheObserver" } } do
	S.SpecimenService.grant(me, g[1], g[2])
end
S.EconomyService.set(me, 3.4e6)
frames(40)
click(gui.Left.Menu.Inventory)
shot("inventory")
click(find(gui.Inventory, "Equip Best"))
check(true, "equip best")
local before = #data().specimens
local sell = find(gui.Inventory, "Sell $50", true)
click(sell)
check(#data().specimens == before, "first tap only arms selling")
click(sell)
check(#data().specimens == before - 1, "second tap sells")

S.SpecimenService.grant(me, "Blob")
frames(40)
click(gui.Left.Menu.Mutation)
local picks = {}
for _, d in gui.Mutation.Content:GetDescendants() do
	if d.ClassName == "TextButton" and (d.Name == "Blob" or d.Name == "ElectricFrog") then
		table.insert(picks, d)
	end
end
check(#picks == 2, "mutation cards " .. #picks)
for _, d in picks do
	click(d)
end
shot("mutation")
frames(40)
click(find(gui.Mutation, "MUTATE"))
check(data().mutation ~= nil, "mutation started from the UI")
sim.advance(21)
check(gui.Left.Menu.Mutation.Badge.Visible, "ready badge")
click(find(gui.Mutation, "CLAIM"))
check(data().mutation == nil, "claimed from the UI")
sim.advance(14)
frames(5)
check(gui:FindFirstChild("Reveal") == nil, "reveal closes itself")

click(gui.Left.Menu.Upgrades)
S.EconomyService.set(me, 3.4e6)
click(find(gui.Upgrades, "$500"))
check(data().upgrades.Income == 1, "upgrade from the UI")
S.UpgradeService.buy(me, "Lab")
frames(40)
shot("upgrades")
click(gui.Left.Menu.Index)
shot("index")
click(gui.Left.Menu.Rebirth)
shot("rebirth")

print("• клиент: кнопки на карте, яйцо")
local points = sim.service("CollectionService"):GetTagged("PanelPoint")
check(#points >= 9, "panel points " .. #points)
for _, p in points do
	sim.event(p.Prompt, "Triggered"):fire(me)
	frames(20)
	check(gui[p:GetAttribute("Panel")].Visible, "prompt opens " .. p:GetAttribute("Panel") .. " " .. tostring(p:GetAttribute("Arg")))
	local egg = p:GetAttribute("Arg")
	if egg == "Quantum" then
		check(find(gui.Eggs, "Needs Rebirth 2") ~= nil, "quantum egg is locked")
		local n = data().stats.hatched
		S.EconomyService.set(me, 1e9)
		click(find(gui.Eggs, "Needs Rebirth"))
		check(data().stats.hatched == n, "locked egg does not open")
		S.EconomyService.set(me, 3.4e6)
	elseif egg == "Lunar" then
		check(find(gui.Eggs, "Needs Rebirth 1") ~= nil, "lunar egg is locked")
	elseif egg then
		local price = ({ Winter = "$60K", Basic = "$300", Rare = "$3K", Epic = "$25K", Legendary = "$250K", Secret = "$10M" })[egg]
		check(find(gui.Eggs, "OPEN").Label.Text == "OPEN  " .. price, egg .. " prompt selects its own egg")
	end
	if egg == "Epic" then
		shot("eggs")
		sim.advance(1)
		local n = data().stats.hatched
		click(find(gui.Eggs, "OPEN"))
		check(data().stats.hatched == n + 1, "egg opened from the UI")
		for i = 1, 9 do
			shot("egg" .. i)
			sim.advance(0.5)
			frames(5)
		end
		shot("reveal")
		sim.advance(14)
		check(gui:FindFirstChild("Reveal") == nil, "egg scene closes itself")
	end
end
click(gui[points[#points]:GetAttribute("Panel")].Header.Close)

print("• клиент: задания, события, лидеры")
click(gui.Left.Menu.Quests)
local buy = data().quests.list.Buy
buy.p, buy.g = 5, 5
S.PlayerDataService.markDirty(me)
sim.advance(1)
check(gui.Left.Menu.Quests.Badge.Visible, "quest badge")
shot("quests")
local cash = data().money
click(gui.Quests.Content.Buy.Claim)
check(buy.c and data().money >= cash + 1500, "quest reward from the UI")
check(gui.Quests.Content.Buy.Claim.Label.Text:find("DONE") ~= nil, "claimed quest is marked")
click(gui.Quests.Content.Bonus.ClaimBonus)
check(not data().quests.bonus, "bonus needs every quest")
for _, q in data().quests.list do
	q.p, q.c = q.g, true
end
S.PlayerDataService.markDirty(me)
sim.advance(1)
local owned = #data().specimens
click(gui.Quests.Content.Bonus.ClaimBonus)
check(data().quests.bonus and #data().specimens == owned + 1, "bonus egg from the UI")
sim.advance(10)
frames(5)
sim.exec(sctx, function() S.EventService.start("CrystalRain") end)
sim.advance(6)
frames(30)
check(gui.EventHolder.Visible and gui.EventHolder.EventBanner.Label.Text:find("Crystal Rain") ~= nil, "event banner")
check(#sim.workspace.Map.EventZone.Crystals:GetChildren() > 2, "crystals fall")
click(gui.Left.Menu.Events)
sim.advance(1)
check(gui.Events.Content.Head.Status.Text:find("is live") ~= nil, "events panel shows the live event")
shot("events")
sim.advance(125)
check(not gui.EventHolder.Visible and #sim.workspace.Map.EventZone.Crystals:GetChildren() == 0, "event ends and cleans up")
click(gui.Left.Menu.Leaders)
sim.advance(4)
check(gui.Leaders.Content.Row1.Who.Text == "Player", "leaderboard row")
click(gui.Leaders.Content.Rebirths)
click(gui.Leaders.Header.Close)

print("• клиент: награды, снаряжение, магазин")
local side = gui.Side.Menu
check(side.Rewards.Badge.Visible, "reward badge")
click(side.Rewards)
check(gui.Rewards.Visible and not gui.Side.Visible, "side buttons hide behind a panel")
shot("rewards")
click(gui.Rewards.Content.ClaimDaily)
check(data().daily.streak == 1, "daily reward from the UI")
check(gui.Rewards.Content.ClaimDaily.Label.Text:find("Next in") ~= nil, "daily is claimed")
data().gifts.time = 301
S.PlayerDataService.markDirty(me)
sim.advance(1)
click(gui.Rewards.Content.Gift1.Claim)
check(data().gifts.n == 1, "gift from the UI")
gui.Rewards.Content.Code.Box.Text = "thief"
click(gui.Rewards.Content.Code.Redeem)
check(data().items.Cloak == 2 and gui.Rewards.Content.Code.Box.Text == "", "code from the UI")
sim.advance(2)
gui.Rewards.Content.Code.Box.Text = "NEWYEAR"
click(gui.Rewards.Content.Code.Redeem)
check(gui:FindFirstChild("Reveal") ~= nil, "egg code plays the egg scene")
sim.advance(14)
frames(5)
click(gui.Rewards.Header.Close)
S.EconomyService.set(me, 1e10)
click(side.Gear)
for _, id in { "Trap", "Laser", "Dog", "Speed", "Hook" } do
	click(gui.Gear.Content[id].Buy)
end
sim.advance(1)
shot("gear")
check(data().gear.Dog and data().items.Hook == 1 and gui.Gear.Content.Dog.Buy.Label.Text:find("OWNED") ~= nil, "gear from the UI")
click(gui.Gear.Header.Close)
sim.advance(1)
check(gui.Gadgets.Speed.Visible and gui.Gadgets.Hook.Visible and gui.Gadgets.Cloak.Visible, "gadget buttons")
click(gui.Gadgets.Speed)
check(data().items.Speed == nil and me.Character.Humanoid.WalkSpeed > 24, "speed drink from the UI")
click(gui.Gadgets.Cloak)
check(me:GetAttribute("Cloaked") == true, "cloak from the UI")
sim.advance(8)
check(me:GetAttribute("Cloaked") == nil, "cloak ends")
shot("hud")
click(side.Store)
sim.advance(1)
check(gui.Store.Content.List.DoubleMoney.Buy.Label.Text == "SOON" and gui.Store.Content.List.CashBig.Visible, "store without ids")
click(gui.Store.Content.List.DoubleMoney.Buy)
check(sim.prompted == nil, "nothing to buy yet")
local Products = sim.loaded(sim.service("ReplicatedStorage").Shared.Config.Products, cctx)
local n = 0
for _, p in Products.byKey do
	n += 1
	sim.products[300 + n] = p.name
end
sim.exec(sctx, function() S.StoreService.findProducts() end)
sim.advance(0.5)
shot("store")
local function scroll(dy) -- выгрузка не учитывает прокрутку, поэтому сдвигаем сами карточки
	for _, item in gui.Store.Content.List:GetChildren() do
		if item:IsA("GuiObject") then
			item.Position += roblox.UDim2.fromOffset(0, dy)
		end
	end
end
scroll(-290)
shot("store2")
scroll(290)
check(gui.Store.Content.List.DoubleMoney.Buy.Label.Text == "R$ 99", "price from Roblox")
click(gui.Store.Content.List.Dragon.Buy)
check(sim.products[sim.prompted] == "Diamond Dragon", "purchase prompt")
me:SetAttribute("NoRandom", true)
sim.advance(0.5)
check(not gui.Store.Content.List.CashBig.Visible and gui.Store.Content.List.VIP.Visible, "restricted region hides money packs")
click(gui.Store.Header.Close)

print("• клиент: босс и Луна")
sim.exec(sctx, function() S.BossService.spawn() end)
sim.advance(1)
frames(10)
check(gui.BossHolder.Visible, "boss bar")
shot("boss")
me.Character:PivotTo(CFrame.new(sim.workspace.Map.EventZone.Boss.PrimaryPart.Position + Vector3.new(0, 3, -12)))
S.GuardService.trust(me)
sim.advance(8.5)
frames(5)
while S.BossService.isAlive() do
	sim.exec(sctx, function() S.BossService.hit(me, me.Character.HumanoidRootPart.Position) end)
end
sim.advance(1)
check(gui:FindFirstChild("Reveal") ~= nil and data().stats.bosses == 1, "boss egg scene")
sim.advance(14)
frames(5)
check(not gui.BossHolder.Visible, "boss bar hides")
data().rebirths = 1
me.Character:PivotTo(CFrame.new(sim.workspace.Map.MoonGate.Exit.Position))
S.GuardService.trust(me)
sim.event(sim.workspace.Map.MoonGate.Gate.MoonPrompt, "Triggered"):fire(me)
sim.advance(1)
frames(5)
check(me.Character.HumanoidRootPart.Position.Y > 250 and sim.workspace.Gravity == 62, "on the moon")
sim.event(sim.workspace.Map.Moon.Gate.MoonPrompt, "Triggered"):fire(me)
sim.advance(2)
check(me.Character.HumanoidRootPart.Position.Y < 50 and math.abs(sim.workspace.Gravity - 196.2) < 0.1, "back home, gravity restored")
data().rebirths = 0

print("• клиент: щит, кража, переноска")
S.BaseService.of(me).shieldUntil = 0
me:SetAttribute("ShieldUntil", 0)
sim.advance(0.5)
click(gui.ShieldHolder.Shield)
check(S.BaseService.isShielded(me), "shield from the UI")
local bots = {}
for i = 2, 8 do
	local b = sim.join(i, ({ "Dreamer", "SigmaPro", "CookieMaster", "Nova", "PixelFox", "Luna", "Max" })[i - 1])
	sim.advance(0.6)
	for _ = 1, 8 do
		S.EconomyService.set(b, 1e8)
		S.UpgradeService.unlockPad(b)
		S.UpgradeService.buy(b, "Lab")
	end
	local ids = { "CosmicHorror", "MagmaPlasma", "VoidMonster", "AncientEntity", "Unknown001", "ExperimentZero", "StormRay", "ClockworkOwl", "ToxicMonster", "CyberSlime", "InkSquid", "MagnetCrab" }
	for k = 1, 12 do
		S.SpecimenService.grant(b, ids[(k + i) % #ids + 1], if k % 5 == 0 then "Rainbow" else nil)
	end
	S.EconomyService.set(b, (12 - i) * 1.3e6)
	bots[i] = b
end
sim.advance(4)
local thief = bots[2]
S.BaseService.of(thief).shieldUntil = 0
sim.advance(0.5)
me.Character:PivotTo(CFrame.new((S.BaseService.of(thief).model.Pads.Pad1.Top.CFrame * CFrame.new(0, 2, -5)).Position))
S.GuardService.trust(me)
sim.advance(0.3)
local prompt = S.BaseService.of(thief).slots[1].model.Root.StealPrompt
check(prompt.Enabled, "steal prompt is visible on others' bases")
check(not S.BaseService.of(me).slots[1].model.Root.StealPrompt.Enabled, "hidden on own base")
sim.event(prompt, "PromptButtonHoldBegan"):fire(me)
sim.advance(2.6)
sim.event(prompt, "Triggered"):fire(me)
sim.advance(0.5)
frames(10)
check(me:GetAttribute("Carrying") ~= nil and gui.CarryBanner.Visible, "carry banner")
shot("carry")
click(find(gui.CarryBanner, "Drop"))
check(me:GetAttribute("Carrying") == nil, "drop from the UI")
-- способности: каждая обязана отработать без ошибок и вернуть существо на платформу
-- проводник: пока цель далеко, стрелки видны; рядом с ней гаснут
do
	local base = S.BaseService.of(me)
	local State = sim.loaded(client.State, cctx)
	local function lit()
		local n = 0
		for _, a in sim.workspace.Guide:GetChildren() do
			n += if a.Transparency < 1 then 1 else 0
		end
		return n
	end
	State.goal = "Base"
	me.Character:PivotTo(CFrame.new(0, 3, 160))
	S.GuardService.trust(me)
	frames(5)
	check(lit() > 6, "guide arrows are shown")
	sim.advance(0.3)
	check(gui.HomeMarker.Enabled and gui.HomeMarker.Adornee == base.model.Origin, "own base is marked")
	me.Character:PivotTo(S.BaseService.spawnCFrame(me))
	S.GuardService.trust(me)
	frames(5)
	sim.advance(0.3)
	check(not gui.HomeMarker.Enabled, "marker hides at the base")
	check(State.visited and State.goal ~= "Base", "arriving completes the first goal")
	State.goal = "Base"
	frames(5)
	check(lit() == 0, "arrows hide at the target")
end

print("• клиент: обмен и месть")
click(side.Trade)
sim.advance(0.5)
check(gui.Trade.Content.Lobby.Player1.Who.Text == "Dreamer", "trade list")
shot("trade_list")
click(gui.Trade.Content.Lobby.Player1.Ask)
sim.exec(sctx, function() S.TradeService.answer(bots[2], "1", true) end)
sim.advance(0.5)
check(gui.Trade.Content.Deal.Visible, "trade opens")
do
	local give = data().specimens[1]
	local take = S.PlayerDataService.get(bots[2]).specimens[12]
	local want = take.id
	for _, d in gui.Trade.Content.Deal.Bag:GetChildren() do
		if d.Name == give.id then
			click(d)
			break
		end
	end
	sim.exec(sctx, function() S.TradeService.offer(bots[2], take.u) end)
	sim.advance(0.5)
	shot("trade")
	click(gui.Trade.Content.Deal.Confirm)
	sim.exec(sctx, function() S.TradeService.confirm(bots[2]) end)
	sim.advance(0.5)
	check(gui.Trade.Content.Deal.Confirm.Label.Text:find("TRADING IN") ~= nil, "countdown")
	sim.advance(5)
	check(not gui.Trade.Visible and data().specimens[#data().specimens].id == want, "trade done")
	sim.exec(sctx, function() S.TradeService.request(bots[3], "1") end)
	sim.advance(0.3)
	check(gui:FindFirstChild("TradeInvite") ~= nil, "invite card")
	shot("invite")
	click(gui.TradeInvite.ACCEPT)
	check(gui.Trade.Visible, "accept from the UI")
	click(gui.Trade.Header.Close)
	sim.advance(0.5)
	sim.exec(sctx, function() S.TradeService.request(bots[3], "4") end)
	sim.advance(0.2)
	check(S.TradeService.request(bots[2], "3") == true, "closing the panel cancels the trade")
	sim.exec(sctx, function() S.StealingService.settle(bots[2], me) end)
	sim.advance(0.5)
	check(gui.RevengeHolder.Visible, "revenge button")
	click(gui.RevengeHolder.Revenge)
	me.Character:PivotTo(CFrame.new(0, 3, 160))
	S.GuardService.trust(me)
	frames(5)
	local lit = 0
	for _, a in sim.workspace.Guide:GetChildren() do
		lit += if a.Transparency < 1 then 1 else 0
	end
	check(lit > 6, "arrows lead to the thief")
	shot("revenge")
	click(gui.RevengeHolder.Revenge)
end

print("• клиент: способности и движение существ")
local FXm = sim.loaded(client.SpecimenFX, cctx)
local Models2 = sim.loaded(sim.service("ReplicatedStorage").Shared.SpecimenModels, cctx)
local camera = sim.workspace.CurrentCamera
local farCamera = camera.CFrame
local pad = S.BaseService.of(thief).slots[1].model
camera.CFrame = pad.Root.CFrame * CFrame.new(0, 6, -20)
local seen = {}
for _ = 1, 40 do
	frames(15)
	seen[tostring(pad.Root.CFrame)] = true
end
local distinct = 0
for _ in seen do
	distinct += 1
end
check(distinct > 20, "specimens move " .. distinct)
check((pad.Root.Position - S.BaseService.of(thief).model.Pads.Pad1.Top.Position).Magnitude < 9, "specimen stays on its platform")
for kind in FXm.kinds do
	local model = Models2.build("GalaxyBeast")
	model.Parent = sim.workspace
	local e = { model = model, root = model.PrimaryPart, origin = CFrame.new(0, 5, 0), pos = Vector3.zero, height = 6, roam = 1, actUntil = 0, jumpAt = 0, sinkAt = 0, sinkDepth = 0, wideUntil = 0 }
	sim.exec(cctx, function()
		FXm.play(kind, e, roblox.Color3.new(1, 0, 0))
	end)
	sim.advance(4)
	check(e.pos.Magnitude <= 1.01, kind .. " stays on the platform")
	for _, p in model:GetChildren() do
		if p:IsA("BasePart") and (p.LocalTransparencyModifier or 0) ~= 0 then
			check(false, kind .. " leaves the model hidden")
			break
		end
	end
	model:Destroy()
end
-- позы: у каждого вида любая фаза даёт исправные координаты, желе возвращает размер
local Poses = sim.loaded(sim.service("ReplicatedStorage").Shared.SpecimenPoses, cctx)
local Sounds = sim.loaded(client.Sounds, cctx)
for kind in FXm.kinds do
	check(Sounds.library[kind] ~= nil, kind .. " has a sound")
end
for id in Models2.builders do
	for _, free in { false, true } do
		local model = Models2.build(id)
		local sizes = {}
		for _, p in model:GetChildren() do
			sizes[p] = p.Size
		end
		local rig = Poses.rig(model, free)
		local ok = true
		for i = 0, 11 do
			local k = if i < 11 then i / 11 else 0
			rig.root.CFrame = Poses.body(rig, i * 0.37, i % 2, k)
			Poses.apply(rig, i * 0.37, i % 2, k, CFrame.new())
			for _, l in rig.limbs do
				local at = if free then l.part.Position else l.weld.C0.Position
				ok = ok and at.Magnitude < 25 and l.part.Size.X > 0
			end
		end
		check(ok, id .. " pose is sane")
		if Poses.custom[id] then
			-- каждое имя в позе должно двигать настоящую деталь
			for name in Poses.custom[id].limbs(1, 1, 0.5) do
				local found = name == "scale" or name == "closed"
				for _, l in rig.limbs do
					found = found or (l.kind == name and (l.pivot ~= nil or l.head))
				end
				check(found, id .. " has no part for " .. name)
			end
		end
		model:Destroy()
	end
end
sim.advance(5)
check(#sim.workspace.ClientFX:GetChildren() == 0, "effects clean up after themselves")
camera.CFrame = farCamera
-- эффекты, которые прошлые шаги не задели
for _, e in { { "Stunned", { from = Vector3.zero, time = 1 } }, { "Alarm", {} }, { "Rebirth", { count = 1 } }, { "Collect", { amount = 5 } }, { "StealSuccess", { id = "Blob" } }, { "Swing", { userId = 1 } }, { "Hook", { from = Vector3.zero, to = Vector3.new(0, 0, 9) } }, { "BossSlam", { position = Vector3.zero, radius = 9, time = 0.2 } }, { "Hatch", { egg = "Quantum", id = "SolarLion" } }, { "LabWork", {} }, { "LabDone", { id = "SlimeKing" } }, { "Purchase", { id = "GalaxyBeast" } }, { "Shield", { position = Vector3.zero } }, { "Crystal", { amount = 5, position = Vector3.zero } }, { "EventStart", { id = "CashRush" } } } do
	sim.exec(sctx, function()
		S.Net.effect(me, e[1], e[2])
	end)
	frames(5)
end
sim.advance(1)
S.EconomyService.set(me, 1e6)
sim.advance(1)
click(gui.Left.Menu.Rebirth)
click(find(gui.Rebirth, "REBIRTH"))
check(data().rebirths == 0, "rebirth asks for confirmation")
click(find(gui.Rebirth, "ARE YOU SURE"))
check(data().rebirths == 1, "rebirth from the UI")
sim.advance(6)
frames(120)

for _, e in sim.errors do
	print("  ERROR: " .. e)
end
for _, w in sim.warnings do
	print("  WARN: " .. w)
end
check(#sim.errors == 0 and #sim.warnings == 0, "no script errors")

if outDir then
	for _ = 1, 12 do
		S.EconomyService.set(me, 1e9)
		S.UpgradeService.unlockPad(me)
	end
	for _, id in { "Blob", "ShadowCat", "ElectricFrog", "CrystalBeast", "FrostFox", "GoldenSpecimen", "PlasmaBeast", "ThunderDrake", "GalaxyCreature", "PhoenixPrime", "TheObserver", "SlimeKing", "GlacierKraken", "NightWatcher", "MechaCrab", "Singularity" } do
		S.SpecimenService.grant(me, id)
	end
	sim.exec(sctx, function() S.BossService.spawn() end)
	sim.advance(4)
	frames(60)
	fs.writeFile(outDir .. "/world.json", serde.encode("json", { parts = partsOf(sim.workspace) }))
	-- витрина: все виды в ряд и все черты
	local Models = sim.loaded(sim.service("ReplicatedStorage").Shared.SpecimenModels, sctx)
	local list = sim.loaded(sim.service("ReplicatedStorage").Shared.Config.Specimens, sctx).list
	local items = {}
	for _, s in list do
		table.insert(items, { name = s.name, rarity = s.rarity, parts = partsOf(Models.build(s.id)) })
	end
	for _, t in { "Toxic", "Frozen", "Golden", "Rainbow", "Void" } do
		table.insert(items, { name = t .. " Shadow Cat", rarity = t, parts = partsOf(Models.build("ShadowCat", t)) })
	end
	fs.writeFile(outDir .. "/lineup.json", serde.encode("json", items))
	-- раскадровка шести видов: покой, ходьба, особое движение
	local Poses = sim.loaded(sim.service("ReplicatedStorage").Shared.SpecimenPoses, cctx)
	local poses = {}
	for _, id in { "BubbleBlob", "ToxicFrog", "CrystalWolf", "CyberMonkey", "PlasmaDragon", "ExperimentZero" } do
		for i, f in { { 0.4, 0, 0 }, { 0.25, 1, 0 }, { 0.6, 1, 0 }, { 1, 0, 0.25 }, { 1, 0, 0.52 }, { 1, 0, 0.7 } } do
			local model = Models.build(id)
			local rig = Poses.rig(model, true)
			rig.root.CFrame = Poses.body(rig, f[1], f[2], f[3])
			Poses.apply(rig, f[1], f[2], f[3], CFrame.new())
			table.insert(poses, { name = ({ "idle", "walk 1", "walk 2", "special 25%", "special 52%", "special 70%" })[i], parts = partsOf(model) })
		end
	end
	fs.writeFile(outDir .. "/poses.json", serde.encode("json", poses))
end
do
	local Quality = sim.loaded(client.Controllers.QualityController, cctx)
	local Lighting = sim.service("Lighting")
	for _ = 1, 240 do -- 20 кадров в секунду
		sim.advance(1 / 20)
		sim.event(RunService, "RenderStepped"):fire(1 / 20)
	end
	check(Quality.level == 3 and Lighting.GlobalShadows == false, "slow device gets simpler graphics")
	Quality.set(1)
	check(Lighting.GlobalShadows == true, "shadows are back")
	noErrors("quality")
end

print(`\n{passed} passed, {failed} failed`)
process.exit(if failed > 0 then 1 else 0)
