-- lune run tests/server_test [номер] — прогоняет настоящий серверный код на симуляторе.
-- Без номера идут все тесты подряд; tests/run.sh запускает их параллельно.
local roblox = require("@lune/roblox")
local process = require("@lune/process")
local Sim = require("./RobloxSim")
local Vector3, CFrame = roblox.Vector3, roblox.CFrame

local passed, failed = 0, 0
local function check(cond, label)
	if cond then
		passed += 1
	else
		failed += 1
		print("  FAIL: " .. label)
	end
end

local function boot(stores, options)
	options = options or {}
	options.stores = stores
	local sim = Sim.new(options)
	local shared = sim.mount("src/shared", "Shared", sim.service("ReplicatedStorage"))
	local server = sim.mount("src/server", "Server", sim.service("ServerScriptService"))
	local ctx = { side = "server" }
	local builder = sim.require(sim.mount("tools/MapBuilder.luau", "MapBuilder.luau", sim.service("ServerStorage")), ctx)
	builder.build().Parent = sim.workspace
	sim.run(server.Main, ctx)
	sim.advance(0.5)
	assert(#sim.errors == 0, "server failed to start: " .. table.concat(sim.errors, "\n"))
	local S = {}
	for _, m in server.Services:GetChildren() do
		S[m.Name] = sim.loaded(m, ctx)
	end
	local F = sim.loaded(shared.Formulas, ctx)
	local world = { ctx = ctx, sim = sim, S = S, F = F, shared = shared }

	-- вызов удалённой функции от имени игрока, как это делает клиент
	function world.call(player, name, ...)
		local out
		local args = table.pack(...)
		sim.exec({ side = "client", player = player }, function()
			out = table.pack(sim.service("ReplicatedStorage").Remotes[name]:InvokeServer(table.unpack(args, 1, args.n)))
		end)
		sim.advance(0.01)
		return table.unpack(out or {})
	end
	function world.data(p) return S.PlayerDataService.get(p) end
	function world.join(id, name)
		local p = sim.join(id, name)
		sim.advance(1)
		return p
	end
	function world.move(p, position)
		p.Character:PivotTo(CFrame.new(position))
		S.GuardService.trust(p) -- тест переносит игрока сам, это не чит
	end
	function world.home(p) return S.BaseService.of(p).origin.Position + Vector3.new(0, 3, 0) end
	-- место рядом с первой платформой
	function world.byPad(p) return (S.BaseService.of(p).model.Pads.Pad1.Top.CFrame * CFrame.new(0, 2, -5)).Position end
	function world.give(p, money) S.EconomyService.set(p, money) end
	function world.unshield(p)
		S.BaseService.of(p).shieldUntil = 0
		sim.advance(0.5)
	end
	-- пешком: шагами, с честной скоростью
	function world.walk(p, target)
		for _ = 1, 400 do
			if not p.Character then return end
			local at = p.Character.HumanoidRootPart.Position
			local d = target - at
			if d.Magnitude < 1 then break end
			local step = math.min(d.Magnitude, p.Character.Humanoid.WalkSpeed * 0.1)
			p.Character:PivotTo(CFrame.new(at + d.Unit * step))
			sim.advance(0.1)
		end
	end
	function world.promptOf(owner, slot)
		local e = S.BaseService.of(owner).slots[slot]
		return e and e.model.Root.StealPrompt, e and e.model
	end
	function world.hold(p, prompt, seconds)
		sim.event(prompt, "PromptButtonHoldBegan"):fire(p)
		sim.advance(seconds)
		sim.event(prompt, "Triggered"):fire(p)
	end
	function world.notified(p, text)
		for _, l in sim.log or {} do
			if l.player == p and l.remote == "Notify" and l.args[1]:find(text, 1, true) then
				return true
			end
		end
		return false
	end
	function world.clean(label)
		for _, e in sim.errors do
			print("  ERROR in " .. label .. ": " .. e)
		end
		for _, w in sim.warnings do
			if not w:find("simulated outage") and not w:find("недоступен") then
				print("  WARN in " .. label .. ": " .. w)
				failed += 1
			end
		end
		check(#sim.errors == 0, label .. ": no script errors")
	end
	return world
end

local only = tonumber(process.args[1])
local index = 0
local function test(name, fn)
	index += 1
	if only and only ~= index then
		return
	end
	print("• " .. name)
	local ok, err = pcall(fn)
	if not ok then
		failed += 1
		print("  CRASH: " .. tostring(err))
	end
end

test("контент: 30+ видов, модели уникальны, рецепты и яйца корректны", function()
	local w = boot({})
	local ctx = { side = "server" }
	local Specimens = w.sim.require(w.shared.Config.Specimens, ctx)
	local Models = w.sim.require(w.shared.SpecimenModels, ctx)
	local Poses = w.sim.require(w.shared.SpecimenPoses, ctx)
	local Mutations = w.sim.require(w.shared.Config.Mutations, ctx)
	local Eggs = w.sim.require(w.shared.Config.Eggs, ctx)
	local Rarities = w.sim.require(w.shared.Config.Rarities, ctx)
	local base, shapes, count = 0, {}, {}
	for _, s in Specimens.list do
		base += if s.hybrid then 0 else 1
		count[s.rarity] = (count[s.rarity] or 0) + 1
		check(Rarities[s.rarity] ~= nil, s.id .. " rarity")
		local model = Models.build(s.id)
		-- отпечаток геометрии без цвета: совпадение значит «просто перекраска»
		local sig = {}
		for _, p in model:GetChildren() do
			table.insert(sig, tostring(p.Size) .. tostring(p.CFrame.Position))
		end
		local key = table.concat(sig, "|")
		check(not shapes[key], s.id .. " is a recolour of " .. tostring(shapes[key]))
		shapes[key] = s.id
		check(#model:GetChildren() >= 6 and #model:GetChildren() <= (if Poses.custom[s.id] then 125 else 95), s.id .. " parts " .. #model:GetChildren())
		for _, t in Mutations.traitOrder do
			Models.build(s.id, t)
		end
	end
	check(base >= 30, "base species " .. base)
	for r in Rarities do
		check(count[r] ~= nil, "has " .. r)
	end
	for _, r in Mutations.recipes do
		check(Specimens.byId[r[1]] and Specimens.byId[r[2]] and Specimens.byId[r[3]].hybrid, "recipe " .. r[3])
		local parents = Specimens.byId[r[1]].income + Specimens.byId[r[2]].income
		check(Specimens.byId[r[3]].income > parents, r[3] .. " should beat its parents")
	end
	for _, s in Specimens.list do
		local inPool = false
		for _, e in Eggs.list do
			for _, o in e.pool do
				inPool = inPool or (o[1] == s.id and e.id == s.egg)
			end
		end
		check(inPool == (s.egg ~= nil), s.id .. " egg exclusivity")
		check(not (s.egg and s.shop), s.id .. " must not be in the shop")
	end
	for _, e in Eggs.list do
		-- яйцо должно быть выгоднее магазина: ожидаемый доход выше, чем у лучшего существа за те же деньги
		local best, expected = 0, 0
		for _, s in Specimens.list do
			if not s.egg and not s.hybrid and not s.exclusive and s.price <= e.price then
				best = math.max(best, s.income / s.price)
				best = if s.price > e.price * 0.5 then s.income / s.price else best
			end
		end
		for _, o in w.F.eggOdds(e, 1) do
			check(Specimens.byId[o.id].egg == e.id, e.id .. " drops shop specimen " .. o.id)
			expected += o.chance * Specimens.byId[o.id].income
		end
		check(expected / e.price > best * 1.3, `{e.id} egg income {expected / e.price} vs shop {best}`)
		local sum = 0
		for _, o in w.F.eggOdds(e, 1.5) do
			sum += o.chance
		end
		check(math.abs(sum - 1) < 1e-9, e.id .. " odds sum")
		-- яйцо не должно быть печатным станком: ожидаемая цена продажи ниже цены яйца
		for _, luck in { 1, w.F.luck(15), w.F.luck(15) * 1.5 } do
			local ev = 0
			for _, o in w.F.eggOdds(e, luck) do
				ev += o.chance * w.F.sellPrice(o.id)
			end
			check(ev < e.price, `{e.id} egg resale EV {math.floor(ev)} >= price {e.price} at luck {luck}`)
		end
	end
	w.clean("content")
end)

test("вход, покупка, доход, сбор, продажа", function()
	local w = boot({})
	local p = w.join(1, "Ann")
	check(w.data(p).money == 250, "start money")
	local function home()
		return w.S.BaseService.contains(w.S.BaseService.of(p), p.Character.HumanoidRootPart.Position)
	end
	local start = w.sim.workspace.Map.Spawn.Position
	check((p.Character.HumanoidRootPart.Position - start).Magnitude < 9, "first spawn is the start plaza")
	w.sim.event(w.sim.workspace.Map.Start.HomePortal.HomePrompt, "Triggered"):fire(p)
	check(home(), "portal leads to own base")
	w.move(p, start)
	p:LoadCharacterAsync()
	w.sim.advance(0.5)
	check(home(), "later spawns are at own base")
	check(w.call(p, "BuySpecimen", "Blob") == true, "buy blob")
	check(w.data(p).money == 150, "paid")
	check(w.data(p).specimens[1].s == 1, "auto placed")
	local ok, msg = w.call(p, "BuySpecimen", "PlasmaBeast")
	check(not ok, "too expensive: " .. tostring(msg))
	w.sim.advance(10)
	check(w.data(p).specimens[1].c > 40, "accrued " .. w.data(p).specimens[1].c)
	local before = w.data(p).money
	w.move(p, (w.S.BaseService.of(p).origin * CFrame.new(0, 3, 21)).Position)
	w.sim.advance(1)
	check(w.data(p).money >= before + 40, "collected on pad")
	w.move(p, w.home(p))
	local uid = w.data(p).specimens[1].u
	check(w.call(p, "StoreSpecimen", uid) == true and w.data(p).specimens[1].s == nil, "store")
	check(w.S.EconomyService.incomePerSecond(p) == 0, "stored gives no income")
	w.sim.advance(0.2)
	check(w.call(p, "PlaceSpecimen", uid) == true and w.data(p).specimens[1].s == 1, "place")
	w.sim.advance(0.2)
	before = w.data(p).money
	check(w.call(p, "SellSpecimen", uid) == true, "sell")
	check(w.data(p).money >= before + 50 and #w.data(p).specimens == 0, "sold for half")
	check(next(w.S.BaseService.of(p).slots) == nil, "model removed")
	w.clean("basic")
end)

test("подделанные запросы клиента отклоняются", function()
	local w = boot({})
	local p, q = w.join(1, "Ann"), w.join(2, "Bob")
	w.give(q, 1000)
	w.call(q, "BuySpecimen", "Blob")
	local bad = {
		{ "BuySpecimen", 5 }, { "BuySpecimen", "Nope" }, { "BuySpecimen" }, { "BuySpecimen", "TheObserver" }, { "BuySpecimen", "ElectricBlob" },
		{ "SellSpecimen", 0 / 0 }, { "SellSpecimen", 1.5 }, { "SellSpecimen", 1 }, { "SellSpecimen", "1" }, { "OpenEgg", "Secret" }, { "OpenEgg", {} },
		{ "BuyUpgrade", "Hack" }, { "BuyUpgrade", "Lab" }, { "Rebirth" }, { "StartMutation", 1, 1 }, { "StartMutation", 1, 2 }, { "ClaimMutation" }, { "UnlockPad" }, { "CancelSteal" },
	}
	for _, b in bad do
		w.sim.advance(1.1)
		local ok = w.call(p, table.unpack(b))
		check(ok == false, "rejected " .. b[1] .. " " .. tostring(b[2]))
	end
	check(w.data(p).money == 250 and #w.data(p).specimens == 0, "state untouched")
	check(#w.data(q).specimens == 1, "victim untouched")
	w.sim.advance(1)
	w.call(p, "BuySpecimen", "Blob")
	local ok, msg = w.call(p, "BuySpecimen", "Blob")
	check(ok == false and msg == "Too fast!", "rate limit")
	w.clean("exploits")
end)

local function heist(w)
	local a, b = w.join(1, "Ann"), w.join(2, "Bob")
	w.give(b, 10000)
	w.call(b, "BuySpecimen", "ShadowCat")
	w.unshield(a)
	w.unshield(b)
	w.move(a, w.byPad(b))
	w.sim.advance(0.3)
	return a, b
end

test("кража: успех", function()
	local w = boot({})
	local a, b = heist(w)
	local prompt = w.promptOf(b, 1)
	w.hold(a, prompt, 2.6)
	check(w.S.StealingService.isCarrying(a), "carrying")
	local before = a.Character.HumanoidRootPart.Position
	w.sim.event(w.sim.workspace.Map.Start.HomePortal.HomePrompt, "Triggered"):fire(a)
	check(a.Character.HumanoidRootPart.Position == before, "no teleport with loot")
	check(w.notified(b, "is stealing your Shadow Cat"), "owner warned")
	check(w.S.BaseService.of(b).slots[1] == nil, "pad is empty while stolen")
	check(#w.data(b).specimens == 1, "still belongs to the owner")
	check(a.Character.Humanoid.WalkSpeed < 20, "slowed")
	check(a.Character:FindFirstChild("Carried") ~= nil, "visible in hands")
	local uid = w.data(b).specimens[1].u
	check(w.call(b, "SellSpecimen", uid) == false, "owner can't sell it mid-steal")
	check(w.call(b, "Rebirth") == false, "owner can't rebirth mid-steal")
	check(w.call(a, "BuySpecimen", "Blob") == false, "thief can't shop")
	check(w.call(a, "ActivateShield") == false, "thief can't shield")
	check(w.S.EconomyService.incomePerSecond(b) == 0, "no income mid-steal")
	w.walk(a, w.home(a))
	w.sim.advance(0.3)
	check(#w.data(a).specimens == 1 and w.data(a).specimens[1].id == "ShadowCat", "thief got it")
	check(#w.data(b).specimens == 0, "owner lost it")
	check(w.data(a).stats.steals == 1 and w.data(a).index.ShadowCat, "stats and index")
	check(w.S.BaseService.isShielded(b), "victim gets protection")
	check(a.Character.Humanoid.WalkSpeed == 20, "speed restored")
	-- повторная кража у того же игрока
	w.call(b, "BuySpecimen", "Blob")
	w.unshield(b)
	w.move(a, w.byPad(b))
	w.sim.advance(0.3)
	w.hold(a, w.promptOf(b, 1), 2.6)
	check(not w.S.StealingService.isCarrying(a) and w.notified(a, "robbed this player recently"), "repeat-steal cooldown")
	w.clean("steal")
end)

test("кража: отмены и защита от читов", function()
	local w = boot({})
	local a, b = heist(w)
	local function owned() return #w.data(b).specimens == 1 and #w.data(a).specimens == 0 end
	local function restore(label)
		check(not w.S.StealingService.isCarrying(a), label .. ": stopped")
		check(owned() and w.promptOf(b, 1) ~= nil, label .. ": returned to the pad")
		w.sim.advance(9)
		w.move(a, w.byPad(b))
		w.sim.advance(0.2)
	end
	-- слишком короткое удержание
	w.hold(a, w.promptOf(b, 1), 0.3)
	restore("short hold")
	-- Triggered без начала удержания
	w.sim.event(w.promptOf(b, 1), "Triggered"):fire(a)
	restore("no hold")
	-- издалека
	w.move(a, Vector3.new(0, 3, 0))
	w.hold(a, w.promptOf(b, 1), 2.6)
	restore("far away")
	-- телепорт домой с добычей
	w.hold(a, w.promptOf(b, 1), 2.6)
	w.move(a, w.home(a))
	w.sim.advance(0.3)
	restore("teleport")
	-- удар дубинкой
	w.hold(a, w.promptOf(b, 1), 2.6)
	check(w.S.StealingService.isCarrying(a), "carrying before the hit")
	local at = a.Character.HumanoidRootPart.Position
	w.move(b, at + Vector3.new(0, 0, 5))
	w.sim.event(b.Backpack["Stun Baton"], "Activated"):fire()
	w.sim.advance(0.1)
	check(a.Character.Humanoid.WalkSpeed == 0, "stunned")
	restore("baton")
	check(a.Character.Humanoid.WalkSpeed == 20, "stun ended")
	-- смерть вора
	w.hold(a, w.promptOf(b, 1), 2.6)
	w.sim.event(a.Character.Humanoid, "Died"):fire()
	w.sim.advance(4)
	restore("death")
	-- бросил сам
	w.hold(a, w.promptOf(b, 1), 2.6)
	check(w.call(a, "CancelSteal") == true, "drop")
	restore("drop")
	-- истекло время
	w.hold(a, w.promptOf(b, 1), 2.6)
	w.sim.advance(91)
	restore("timeout")
	-- хозяин включает щит, вора выбрасывает
	w.hold(a, w.promptOf(b, 1), 2.6)
	check(w.call(b, "ActivateShield") == true, "shield on")
	w.sim.advance(0.5)
	check(not w.S.BaseService.contains(w.S.BaseService.of(b), a.Character.HumanoidRootPart.Position), "thief ejected")
	restore("shield")
	check(not w.S.BaseService.contains(w.S.BaseService.of(b), a.Character.HumanoidRootPart.Position), "can't walk back in")
	check(w.call(b, "ActivateShield") == false, "no double shield")
	w.sim.advance(61)
	check(w.call(b, "ActivateShield") == false, "recharging")
	w.sim.advance(91)
	check(w.call(b, "ActivateShield") == true, "recharged")
	-- жертва выходит посреди кражи
	w.unshield(b)
	w.move(a, w.byPad(b))
	w.sim.advance(0.2)
	w.hold(a, w.promptOf(b, 1), 2.6)
	check(w.S.StealingService.isCarrying(a), "carrying before owner leaves")
	w.sim.leave(b)
	w.sim.advance(2)
	check(not w.S.StealingService.isCarrying(a) and #w.data(a).specimens == 0, "owner left: cancelled")
	local back = w.join(2, "Bob")
	check(#w.data(back).specimens == 1, "owner still has it after rejoin")
	w.clean("steal cancel")
end)

test("дикие существа и хранилище", function()
	local w = boot({})
	local p = w.join(1, "Ann")
	w.sim.advance(31)
	local wild = w.sim.workspace.Map.StealZone:FindFirstChild("Wild")
	check(wild ~= nil, "wild spawned")
	local zone = w.sim.workspace.Map.StealZone.WildSpot.Position + Vector3.new(0, 3, 0)
	w.move(p, zone)
	w.hold(p, wild.Root.StealPrompt, 2.6)
	check(w.S.StealingService.isCarrying(p), "grabbed")
	w.call(p, "CancelSteal")
	check(w.sim.workspace.Map.StealZone:FindFirstChild("Wild") ~= nil, "dropped back to the zone")
	w.sim.advance(9)
	w.hold(p, w.sim.workspace.Map.StealZone.Wild.Root.StealPrompt, 2.6)
	w.walk(p, w.home(p))
	w.sim.advance(0.3)
	check(#w.data(p).specimens == 1, "wild delivered")
	w.sim.advance(200)
	local v = w.sim.workspace.Map.Vault:FindFirstChild("Vault1")
	check(v ~= nil, "vault stocked")
	w.give(p, 100000)
	w.sim.event(v.Root.BuyPrompt, "Triggered"):fire(p)
	check(#w.data(p).specimens == 1, "no buying from across the map")
	w.move(p, v.Root.Position + Vector3.new(0, 2, 8))
	w.sim.event(v.Root.BuyPrompt, "Triggered"):fire(p)
	check(#w.data(p).specimens == 2 and w.sim.workspace.Map.Vault:FindFirstChild("Vault1") == nil, "vault purchase is one-off")
	w.sim.advance(301)
	check(w.sim.workspace.Map.Vault:FindFirstChild("Vault1") ~= nil, "restocked")
	w.clean("wild")
end)

test("мутации", function()
	local stores = {}
	local w = boot(stores)
	local p = w.join(1, "Ann")
	w.give(p, 1e6)
	w.call(p, "BuySpecimen", "Blob")
	w.sim.advance(0.2)
	w.call(p, "BuySpecimen", "ElectricFrog")
	local d = w.data(p)
	check(w.call(p, "StartMutation", d.specimens[1].u, d.specimens[2].u) == true, "start")
	check(#d.specimens == 0 and d.mutation ~= nil, "parents consumed")
	check(w.call(p, "ClaimMutation") == false, "too early")
	-- выход во время мутации
	w.sim.leave(p)
	w.sim.advance(25)
	p = w.join(1, "Ann")
	d = w.data(p)
	check(d.mutation ~= nil, "mutation survives rejoin")
	w.sim.advance(1)
	local ok, _, r = w.call(p, "ClaimMutation")
	check(ok == true and r.id ~= nil and #d.specimens == 1 and d.mutation == nil, "claimed " .. tostring(r and r.id))
	w.sim.advance(1)
	check(w.call(p, "ClaimMutation") == false, "no double claim")
	-- распределение результатов
	local M, n, hybrids, traits = w.S.MutationService, 20000, 0, {}
	for _ = 1, n do
		local id, t = M.resolve({ id = "Blob" }, { id = "ElectricFrog" }, 1, math.random)
		hybrids += if id == "ElectricBlob" then 1 else 0
		check(id == "ElectricBlob" or t ~= nil, "a failed recipe always gives a trait")
		local id2, t2 = M.resolve({ id = "Blob", t = "Golden" }, { id = "Eyeball" }, 1, math.random)
		if t2 == "Toxic" or t2 == "Frozen" or not (id2 == "Blob" or id2 == "Eyeball") then
			check(false, "best parent trait is kept")
		end
		local _, t3 = M.resolve({ id = "Blob" }, { id = "Eyeball" }, 1, math.random)
		traits[t3] = (traits[t3] or 0) + 1
	end
	check(math.abs(hybrids / n - 0.7) < 0.02, "recipe chance " .. hybrids / n)
	check(math.abs(traits.Toxic / n - 0.5) < 0.02 and (traits.Void or 0) > 0, "trait odds")
	w.clean("mutation")
end)

test("яйца, улучшения, платформы, rebirth", function()
	local w = boot({})
	local p = w.join(1, "Ann")
	w.give(p, 1e6)
	local ok, _, r = w.call(p, "OpenEgg", "Basic")
	check(ok == true and w.data(p).specimens[1].id == r.id and w.data(p).money == 1e6 - 300, "egg")
	check(w.call(p, "BuyUpgrade", "Speed") == true and p.Character.Humanoid.WalkSpeed == 21, "speed upgrade")
	local before = w.S.EconomyService.incomePerSecond(p)
	w.sim.advance(1)
	check(w.call(p, "BuyUpgrade", "Income") == true and w.S.EconomyService.incomePerSecond(p) > before, "income upgrade")
	w.sim.advance(1)
	check(w.call(p, "BuyUpgrade", "Lab") == true, "lab upgrade")
	check(w.S.BaseService.of(p).model.Sign.Back.Line2.Text == "LAB LV. 1", "sign shows lab level")
	for i = 5, 24 do
		w.give(p, 1e12)
		w.sim.advance(1)
		check(w.call(p, "UnlockPad") == true and w.data(p).pads == i, "pad " .. i)
	end
	w.sim.advance(1)
	check(w.call(p, "UnlockPad") == false, "pad limit")
	for _ = 1, 15 do
		w.sim.advance(0.2)
		w.call(p, "BuyUpgrade", "Speed")
	end
	check(w.data(p).upgrades.Speed == 10, "upgrade max")
	w.give(p, 249999)
	check(w.call(p, "Rebirth") == false, "rebirth too early")
	w.give(p, 250000)
	w.sim.advance(1.1)
	check(w.call(p, "Rebirth") == true, "rebirth")
	local d = w.data(p)
	check(d.rebirths == 1 and #d.specimens == 0 and next(d.upgrades) == nil and d.money == 500 and d.pads == 24, "rebirth reset")
	check(w.F.rebirthMult(1) == 1.5 and w.F.rebirthMult(2) == 2 and w.F.rebirthMult(3) == 3, "rebirth multipliers")
	check(p.Character.Humanoid.WalkSpeed == 20, "speed reset")
	-- переполнение инвентаря
	w.give(p, 1e6)
	for _ = 1, 100 do
		w.S.SpecimenService.grant(p, "Blob")
	end
	local money = w.data(p).money
	check(w.call(p, "BuySpecimen", "Blob") == false and w.call(p, "OpenEgg", "Basic") == false and w.data(p).money == money, "full inventory costs nothing")
	w.sim.advance(1)
	w.S.SpecimenService.remove(p, w.data(p).specimens[50].u)
	w.S.SpecimenService.grant(p, "TheObserver")
	check(w.call(p, "EquipBest") == true, "equip best")
	local placed, best = 0, false
	for _, s in w.data(p).specimens do
		placed += if s.s then 1 else 0
		best = best or (s.id == "TheObserver" and s.s ~= nil)
	end
	check(placed == 24 and best, "equip best fills pads")
	w.clean("progress")
end)

test("базы: облик по уровню лаборатории и второй этаж", function()
	local w = boot({})
	local p = w.join(1, "Ann")
	local base = w.S.BaseService.of(p)
	local m = base.model
	local function shown(name) return m.Stages:FindFirstChild(name) ~= nil end
	check(#m.Stages:GetChildren() == 0, "a new base starts plain")
	check(m.Pads.Pad17.Transparency == 1 and not m.Pads.Pad17.CanCollide and m.Pads.Pad16.CanCollide, "second floor pads are hidden")
	for lab = 1, 5 do
		w.give(p, 1e12)
		w.sim.advance(0.5)
		check(w.call(p, "BuyUpgrade", "Lab") == true, "lab " .. lab)
		for k = 1, 5 do
			check(shown("Lab" .. k) == (k <= lab), `level {lab}: stage {k}`)
		end
		check(shown("Floor2") == (lab >= 3), `level {lab}: second floor`)
	end
	check(m.Pads.Pad17.Transparency == 0 and m.Pads.Pad17.CanCollide, "second floor pads appear")
	for _ = 5, 20 do
		w.give(p, 1e12)
		w.sim.advance(1)
		w.call(p, "UnlockPad")
	end
	for _ = 1, 20 do
		w.S.SpecimenService.grant(p, "SolarLion")
	end
	w.sim.advance(1)
	check(base.slots[20] ~= nil and base.slots[20].model.Root.Position.Y > 14, "specimens stand on the second floor")
	check(w.S.BaseService.contains(base, base.slots[20].model.Root.Position + Vector3.new(0, 3, 0)), "second floor belongs to the base")
	-- украсть со второго этажа можно так же, как с первого
	local thief = w.join(2, "Bob")
	w.unshield(p)
	w.move(thief, (m.Pads.Pad20.Top.CFrame * CFrame.new(0, 2, -5)).Position)
	w.sim.advance(0.2)
	w.hold(thief, (w.promptOf(p, 20)), 2.6)
	check(thief:GetAttribute("Carrying") ~= nil, "stealing from the second floor")
	w.call(thief, "CancelSteal")
	w.sim.leave(p)
	w.sim.advance(1)
	check(#m.Stages:GetChildren() == 0 and m.Pads.Pad20.Transparency == 1, "base resets for the next player")
	w.clean("bases")
end)

test("задания: счёт, награды, новый день, приз", function()
	local w = boot({})
	local p = w.join(1, "Ann")
	local function q() return w.data(p).quests end
	check(q() ~= nil and q().list.Buy.p == 0 and q().list.Earn.g >= 5000, "quests are issued")
	check(w.call(p, "ClaimQuest", "Buy") == false, "unfinished quest gives nothing")
	check(w.call(p, "ClaimQuest", "Nope") == false and w.call(p, "ClaimQuest", 5) == false, "bad quest ids")
	w.give(p, 1e6)
	for i = 1, 5 do
		w.sim.advance(1)
		check(w.call(p, "BuySpecimen", "Blob") == true and q().list.Buy.p == i, "buy counts " .. i)
	end
	for i = 1, 3 do
		w.sim.advance(2)
		check(w.call(p, "OpenEgg", "Basic") == true and q().list.Hatch.p == i, "hatch counts " .. i)
	end
	local money = w.data(p).money
	w.sim.advance(1)
	check(w.call(p, "ClaimQuest", "Buy") == true and w.data(p).money >= money + 1500, "reward")
	money = w.data(p).money
	w.sim.advance(1)
	check(w.call(p, "ClaimQuest", "Buy") == false and w.data(p).money - money < 1000, "reward is given once")
	-- награда сама по себе не продвигает «заработай денег»
	local earned = q().list.Earn.p
	w.S.EconomyService.add(p, 777, true)
	check(q().list.Earn.p == earned, "rewards do not count as earnings")
	w.S.EconomyService.add(p, 1e7)
	check(q().list.Earn.p == q().list.Earn.g, "earn quest is capped")
	w.sim.advance(1.1)
	check(w.call(p, "ClaimQuestBonus") == false, "bonus needs every quest")
	-- мутация
	w.S.SpecimenService.grant(p, "Blob")
	w.S.SpecimenService.grant(p, "ElectricFrog")
	local n = #w.data(p).specimens
	w.give(p, 1e7)
	w.sim.advance(1)
	w.call(p, "StartMutation", w.data(p).specimens[n - 1].u, w.data(p).specimens[n].u)
	w.sim.advance(22)
	w.call(p, "ClaimMutation")
	check(q().list.Mutate.p == 1, "mutation counts")
	-- кражи
	local owner = w.join(2, "Bob")
	for i = 1, 2 do
		w.S.SpecimenService.grant(owner, "Blob")
		w.sim.advance(1)
		w.S.BaseService.of(p).shieldUntil = 0
		w.unshield(owner)
		w.move(p, w.byPad(owner))
		w.sim.advance(0.3)
		w.hold(p, (w.promptOf(owner, 1)), 2.6)
		w.walk(p, w.home(p))
		w.sim.advance(1)
		check(q().list.Steal.p == i, "steal counts " .. i)
		w.sim.advance(60)
	end
	for _, id in { "Steal", "Hatch", "Earn", "Mutate" } do
		w.sim.advance(1)
		check(w.call(p, "ClaimQuest", id) == true, "claim " .. id)
	end
	w.sim.advance(1.1)
	local count = #w.data(p).specimens
	local ok, _, prize = w.call(p, "ClaimQuestBonus")
	check(ok == true and prize.egg == "Rare" and #w.data(p).specimens == count + 1, "bonus prize")
	w.sim.advance(1.1)
	check(w.call(p, "ClaimQuestBonus") == false, "bonus is given once")
	-- перезаход сохраняет прогресс, новый день выдаёт новые
	w.sim.leave(p)
	w.sim.advance(8)
	p = w.join(1, "Ann")
	w.sim.advance(1)
	check(q().bonus and q().list.Buy.c, "progress is saved")
	q().day -= 1
	w.sim.advance(11)
	check(not q().bonus and q().list.Buy.p == 0 and not q().list.Buy.c, "a new day brings new quests")
	w.clean("quests")
end)

test("события: очередь, множители, кристаллы, квантовое яйцо", function()
	local w = boot({})
	local p = w.join(1, "Ann")
	local E = w.S.EventService
	check(w.sim.workspace:GetAttribute("EventId") == nil and w.sim.workspace:GetAttribute("EventNext") > 0, "quiet start")
	w.S.SpecimenService.grant(p, "LavaCreature")
	w.sim.advance(1)
	local income = w.S.EconomyService.incomePerSecond(p)
	E.start("CashRush")
	check(math.abs(w.S.EconomyService.incomePerSecond(p) - income * 2) < 1e-6, "double income")
	E.stop()
	check(w.S.EconomyService.incomePerSecond(p) == income, "income returns to normal")
	local luck = w.S.EggService.luckOf(p)
	E.start("LuckyStars")
	check(math.abs(w.S.EggService.luckOf(p) - luck * 1.5) < 1e-6, "lucky eggs")
	E.stop()
	E.start("MutationStorm")
	w.S.SpecimenService.grant(p, "Blob")
	w.S.SpecimenService.grant(p, "ElectricFrog")
	w.give(p, 1e7)
	local list = w.data(p).specimens
	check(w.call(p, "StartMutation", list[2].u, list[3].u) == true, "mutation during the storm")
	w.sim.advance(6)
	check(w.call(p, "ClaimMutation") == true, "mutation takes 5 seconds")
	E.stop()
	E.start("CrystalRain")
	w.sim.advance(20)
	local crystals = w.sim.workspace.Map.EventZone.Crystals
	check(#crystals:GetChildren() >= 10, "crystals fall")
	local before = w.data(p).money
	local c = crystals:GetChildren()[1]
	w.move(p, c.Position)
	w.sim.advance(0.3)
	check(w.data(p).money >= before + E.crystalReward(p) * 0.99 and c.Parent == nil, "crystal pays")
	w.sim.advance(200)
	check(#crystals:GetChildren() == 0 and w.sim.workspace:GetAttribute("EventId") == nil, "event ends by itself")
	local seen, kinds = {}, 0
	for _ = 1, 260 do
		w.sim.advance(10)
		local id = w.sim.workspace:GetAttribute("EventId")
		if id and not seen[id] then
			seen[id] = true
			kinds += 1
		end
	end
	check(kinds == 4, "all events take turns " .. kinds)
	E.stop()
	w.give(p, 1e9)
	w.sim.advance(2)
	check(w.call(p, "OpenEgg", "Quantum") == false and w.data(p).money >= 1e9, "quantum egg needs rebirths")
	w.data(p).rebirths = 2
	w.sim.advance(2)
	check(w.call(p, "OpenEgg", "Quantum") == true, "quantum egg opens at rebirth 2")
	w.clean("events")
end)

test("старые сохранения открываются после обновления", function()
	local stores = {}
	local w = boot(stores)
	local p = w.join(1, "Ann")
	w.give(p, 123456)
	for _, id in { "Blob", "ShadowCat", "TheObserver" } do
		w.S.SpecimenService.grant(p, id, if id == "ShadowCat" then "Golden" else nil)
	end
	w.data(p).upgrades.Lab = 2
	w.data(p).pads = 16
	w.data(p).rebirths = 3
	w.sim.leave(p)
	w.sim.advance(8)
	-- так выглядела запись до обновления: заданий в ней нет
	local touched = 0
	local function strip(t)
		for k, x in t do
			if k == "quests" then
				t[k] = nil
				touched += 1
			elseif k == "daily" or k == "gifts" or k == "codes" or k == "gear" or k == "items" or k == "extraPads" or k == "receipts" then
				t[k] = nil
			elseif type(x) == "table" then
				strip(x)
			end
		end
	end
	strip(stores)
	check(touched == 1, "old record prepared")
	local w2 = boot(stores)
	local q = w2.join(1, "Ann")
	local d = w2.data(q)
	check(d.money >= 123456 and d.pads == 16 and d.rebirths == 3 and d.upgrades.Lab == 2 and #d.specimens == 3, "nothing is lost")
	check(d.specimens[2].t == "Golden" or d.specimens[2].trait == "Golden", "traits survive")
	check(d.quests ~= nil and d.quests.list.Buy.p == 0, "quests appear")
	check(d.daily.streak == 0 and d.gifts.n == 0 and next(d.gear) == nil and d.extraPads == 0, "new fields appear")
	check(w2.S.BaseService.of(q).model.Stages:FindFirstChild("Floor2") ~= nil, "a full first floor opens the second one")
	w.clean("old")
	w2.clean("migration")
end)

test("сохранения: перезаход, блокировка сессии, сбои, выключение сервера", function()
	local stores = {}
	local w = boot(stores)
	local p = w.join(1, "Ann")
	w.give(p, 1e6)
	w.call(p, "BuySpecimen", "LavaCreature")
	w.sim.advance(1)
	w.call(p, "BuyUpgrade", "Income")
	w.call(p, "UnlockPad")
	w.S.SpecimenService.grant(p, "Blob", "Rainbow")
	w.sim.leave(p)
	w.sim.advance(2)
	local record = stores.StealASpecimen_v1.player_1
	check(record.lock == nil and record.data ~= nil, "saved and unlocked")
	p = w.join(1, "Ann")
	local d = w.data(p)
	check(d.upgrades.Income == 1 and d.pads == 5 and #d.specimens == 2 and d.specimens[2].t == "Rainbow" and d.index.LavaCreature, "everything restored")

	-- второй сервер, пока первый держит блокировку
	local w2 = boot(stores)
	w2.sim.time = w.sim.time
	local p2 = w2.join(1, "Ann")
	check(w2.data(p2) == nil, "second server waits for the lock")
	w.sim.leave(p)
	w.sim.advance(2)
	w2.sim.advance(12)
	check(w2.data(p2) ~= nil and #w2.data(p2).specimens == 2, "loads once released")
	-- выключение сервера
	w2.give(p2, 777)
	w2.sim.shutdown()
	check(stores.StealASpecimen_v1.player_1.data.money == 777 and stores.StealASpecimen_v1.player_1.lock == nil, "BindToClose saves")

	-- упавший сервер: блокировка протухает
	stores.StealASpecimen_v1.player_1.lock = { session = "dead", time = 1700000000 }
	local w3 = boot(stores)
	local p3 = w3.join(1, "Ann")
	check(w3.data(p3) ~= nil and w3.data(p3).money == 777, "stale lock is ignored")
	-- кратковременный сбой при выходе
	w3.give(p3, 888)
	w3.sim.storeFails = 3
	w3.sim.leave(p3)
	w3.sim.advance(20)
	check(stores.StealASpecimen_v1.player_1.data.money == 888, "retries survive an outage")
	-- полный отказ при входе: кик, а не обнуление
	w3.sim.storeFails = 1000
	local p4 = w3.sim.join(1, "Ann")
	w3.sim.advance(60)
	check(w3.sim.kicked[1] ~= nil, "kicked when data can't load")
	w3.sim.storeFails = 0
	w3.sim.advance(5)
	check(stores.StealASpecimen_v1.player_1.data.money == 888, "progress is not overwritten")
	w3.clean("saving")

	-- битые данные
	local clean = w3.S.PlayerDataService.sanitize({
		money = -5, pads = 99, rebirths = "x", upgrades = { Income = 999, Fake = 3 }, index = { Blob = true, Gone = true },
		specimens = { { u = 1, id = "Blob", s = 1 }, { u = 1, id = "Eyeball", s = 1 }, { id = "Deleted" }, 5 }, mutation = { a = 1 },
	})
	check(clean.money == 0 and clean.pads == 24 and clean.rebirths == 0 and clean.upgrades.Income == 25 and clean.upgrades.Fake == nil, "sanitize scalars")
	check(#clean.specimens == 2 and clean.specimens[1].u ~= clean.specimens[2].u and clean.specimens[2].s == nil and clean.mutation == nil and clean.index.Gone == nil, "sanitize lists")
end)

test("полный сервер: 8 игроков, девятый не ломает игру", function()
	local w = boot({})
	local players = {}
	for i = 1, 8 do
		players[i] = w.join(i, "P" .. i)
	end
	local seen = {}
	for _, p in players do
		local b = w.S.BaseService.of(p)
		check(b ~= nil and not seen[b], "own base")
		seen[b] = true
	end
	w.sim.join(9, "P9")
	w.sim.advance(1)
	check(w.sim.kicked[9] ~= nil, "ninth is told to join another server")
	w.sim.leave(players[3])
	w.sim.advance(1)
	local late = w.join(10, "Late")
	check(w.S.BaseService.of(late) ~= nil, "freed base is reused")
	w.give(late, 5e5)
	w.sim.advance(130) -- мировая доска обновляется раз в две минуты
	check(w.sim.workspace.Map.Leaderboard.Back.Name1.Text == "1. Late" and w.sim.workspace.Map.TopMoney.Back.Name1.Text == "1. Late", "leaderboard")
	check(w.sim.workspace.Map.TopSteals.Back.Value1.Text == "0", "thief board")
	w.sim.advance(300)
	w.clean("full server")
end)

test("Studio без доступа к DataStore: игра работает без сохранений", function()
	local sim = boot({}, { studio = true })
	sim.sim.storeFails = 0
	local p = sim.join(1, "Ann")
	check(sim.data(p) ~= nil, "loads")
	sim.clean("studio")
end)

test("награды: вход каждый день, подарки за время, коды, друзья", function()
	local w = boot({})
	local a = w.join(1, "Ann")
	local d = w.data(a)
	local before = d.money
	check(w.call(a, "ClaimDaily") == true and d.money == before + 1000 and d.daily.streak == 1, "day 1")
	w.sim.advance(2)
	check(w.call(a, "ClaimDaily") == false and d.money == before + 1000, "once a day")
	for day = 2, 7 do
		w.sim.time += 86400
		w.sim.advance(2)
		local n = #d.specimens
		local ok, _, egg = w.call(a, "ClaimDaily")
		check(ok and d.daily.streak == day, "day " .. day)
		check((day == 4 or day == 7) == (egg ~= nil and egg.egg ~= nil) and #d.specimens == n + (if egg then 1 else 0), "eggs on days 4 and 7")
	end
	w.sim.time += 86400
	w.sim.advance(2)
	check(w.call(a, "ClaimDaily") and d.daily.streak == 1, "the week starts over")
	w.sim.time += 3 * 86400
	w.sim.advance(2)
	d.daily.streak = 5
	check(w.call(a, "ClaimDaily") and d.daily.streak == 1, "a missed day resets the streak")
	-- подарки
	w.sim.advance(6)
	check(d.gifts.n == 0 and w.call(a, "ClaimGift") == false, "gift is not ready")
	w.sim.advance(300)
	check(w.notified(a, "free gift"), "gift notice")
	check(w.call(a, "ClaimGift") == true and d.gifts.n == 1, "gift after 5 minutes")
	w.sim.advance(2)
	check(w.call(a, "ClaimGift") == false and d.gifts.n == 1, "second gift needs 15 minutes")
	w.sim.time += 86400
	w.sim.advance(6)
	check(d.gifts.n == 0 and d.gifts.time < 60, "gifts reset at midnight")
	-- коды
	before = d.money
	check(w.call(a, "RedeemCode", " welcome ") == true and d.money > before, "code works in any case")
	w.sim.advance(2)
	before = d.money
	check(w.call(a, "RedeemCode", "WELCOME") == false and d.money == before, "code works once")
	w.sim.advance(2)
	check(w.call(a, "RedeemCode", "NOPE") == false, "unknown code")
	w.sim.advance(2)
	check(w.call(a, "RedeemCode", "THIEF") == true and d.items.Cloak == 2, "item code")
	-- друзья
	w.give(a, 1000)
	w.call(a, "BuySpecimen", "Blob")
	w.sim.advance(1)
	local alone = w.S.EconomyService.incomePerSecond(a)
	w.sim.friends["1-2"] = true
	local b = w.join(2, "Bob")
	w.sim.advance(1)
	check(alone > 0 and math.abs(w.S.EconomyService.incomePerSecond(a) - alone * 1.1) < 1e-6 and a:GetAttribute("Boost") > 1.09, "friend bonus")
	w.sim.leave(b)
	w.sim.advance(3)
	check(math.abs(w.S.EconomyService.incomePerSecond(a) - alone) < 1e-6, "bonus ends when the friend leaves")
	w.clean("rewards")
end)

test("промокод с датой окончания и сезонное яйцо", function()
	local w = boot({}, { epoch = 1766800000 }) -- 27 декабря 2025
	local a = w.join(1, "Ann")
	check(w.sim.workspace.Map:FindFirstChild("Winter") ~= nil, "winter spot is open")
	w.give(a, 1e5)
	local ok, _, egg = w.call(a, "OpenEgg", "Winter")
	check(ok and egg.egg == "Winter", "winter egg opens in December")
	w.sim.advance(2)
	check(w.call(a, "RedeemCode", "NEWYEAR") == true, "new year code")
	w.clean("winter")
	local s = boot({}, { epoch = 1800000000 }) -- 15 января 2027, утро
	local b = s.join(1, "Ann")
	check(s.sim.workspace.Map:FindFirstChild("Winter") ~= nil and s.call(b, "RedeemCode", "NEWYEAR") == true, "last day")
	s.sim.time += 2 * 86400
	s.sim.advance(2)
	s.give(b, 1e5)
	check(s.call(b, "OpenEgg", "Winter") == false and s.data(b).money == 1e5, "season is over")
	local c = s.join(2, "Bob")
	check(s.call(c, "RedeemCode", "NEWYEAR") == false, "code has expired")
	local off = boot({})
	check(off.sim.workspace.Map:FindFirstChild("Winter") == nil, "no winter spot in November")
end)

test("охрана базы: капкан, лазер, пёс; гаджеты вора", function()
	local w = boot({})
	local a, b = w.join(1, "Ann"), w.join(2, "Bob")
	local Stun = w.S.CharacterService.isStunned
	check(w.call(a, "BuyGear", "Trap") == false and w.data(a).gear.Trap == nil, "no money, no trap")
	w.give(a, 1e9)
	for _, id in { "Trap", "Laser", "Dog" } do
		w.sim.advance(0.3)
		check(w.call(a, "BuyGear", id) == true, "buy " .. id)
	end
	w.sim.advance(0.3)
	local money = w.data(a).money
	check(w.call(a, "BuyGear", "Dog") == false and w.data(a).money == money, "defense is bought once")
	local base = w.S.BaseService.of(a)
	check(base.model:FindFirstChild("Defense") ~= nil and base.model.Defense:FindFirstChild("GuardDog") ~= nil, "defense stands on the base")
	w.call(a, "BuySpecimen", "Blob")
	local function at(x, z) return (base.origin * CFrame.new(x, 3, z)).Position end
	-- хозяина не трогает
	w.move(a, at(0, 14))
	w.sim.advance(1)
	check(not Stun(a), "the owner is safe")
	w.move(a, at(10, -20))
	-- капкан
	w.unshield(a)
	w.move(b, at(0, 14))
	w.sim.advance(0.3)
	check(Stun(b) and w.notified(b, "bear trap"), "trap catches")
	w.sim.advance(4)
	check(not Stun(b), "trap is closed for a while")
	w.sim.advance(16.5)
	check(Stun(b), "trap rearms")
	w.move(b, Vector3.new(0, 3, 100))
	w.sim.advance(4)
	-- плащ: капкан не видит
	w.S.GearService.addItem(b, "Cloak", 1)
	check(w.call(b, "UseGadget", "Cloak") == true and b.Character.HumanoidRootPart ~= nil and w.data(b).items.Cloak == nil, "cloak is used up")
	w.sim.advance(20)
	w.unshield(a)
	w.S.GearService.addItem(b, "Cloak", 1)
	w.call(b, "UseGadget", "Cloak")
	w.move(b, at(0, -6))
	w.sim.advance(1)
	check(not Stun(b), "traps don't see the cloak")
	w.sim.advance(8)
	check(Stun(b) and b:GetAttribute("Cloaked") == nil, "cloak ends")
	w.sim.advance(4)
	-- лазер
	w.move(b, at(6, 25.4))
	w.sim.advance(6)
	check(w.notified(b, "Zapped"), "laser stuns")
	-- пёс гонится за вором
	w.move(b, w.byPad(a))
	w.unshield(a)
	w.sim.advance(3)
	local prompt = w.promptOf(a, 1)
	w.hold(b, prompt, 3)
	w.sim.advance(0.1)
	check(w.S.StealingService.isCarrying(b), "stealing")
	w.sim.advance(3)
	check(not w.S.StealingService.isCarrying(b) and w.notified(b, "dog bit"), "dog bites the thief")
	check(w.data(a).specimens[1] ~= nil, "specimen returns")
	-- снаряжение остаётся после rebirth и перезахода
	w.give(a, 1e9)
	w.sim.advance(1)
	w.S.RebirthService.rebirth(a)
	check(w.data(a).rebirths == 1 and w.data(a).gear.Dog == true, "defense survives rebirth")
	w.sim.leave(a)
	w.sim.advance(3)
	check(base.model:FindFirstChild("Defense") == nil, "base is cleared")
	a = w.join(1, "Ann")
	w.sim.advance(1)
	check(w.data(a).gear.Laser == true and w.S.BaseService.of(a).model:FindFirstChild("Defense") ~= nil, "defense is saved")
	-- гаджеты
	w.give(b, 1e5)
	w.sim.advance(3)
	check(w.call(b, "UseGadget", "Hook") == false, "nothing to use")
	check(w.call(b, "BuyGear", "Hook") == true, "buy a hook")
	w.move(b, Vector3.new(0, 3, 60))
	w.sim.advance(1)
	w.sim.wall = 20
	check(w.call(b, "UseGadget", "Hook") == true, "hook")
	local z = b.Character.HumanoidRootPart.Position.Z
	check(math.abs(z - 43) < 0.1, "hook stops before the wall " .. z)
	w.sim.wall = nil
	w.S.GearService.addItem(b, "Hook", 20)
	check(w.data(b).items.Hook == 9, "at most nine")
	w.sim.advance(1)
	check(w.call(b, "UseGadget", "Hook") == false and w.data(b).items.Hook == 9, "cooldown")
	w.sim.advance(1)
	w.S.GearService.addItem(b, "Speed", 1)
	local walk = b.Character.Humanoid.WalkSpeed
	w.call(b, "UseGadget", "Speed")
	check(b.Character.Humanoid.WalkSpeed > walk * 1.4, "speed drink")
	w.sim.advance(7)
	check(math.abs(b.Character.Humanoid.WalkSpeed - walk) < 0.01, "speed ends")
	check(w.call(b, "UseGadget", "Dog") == false and w.call(b, "BuyGear", "Nope") == false, "bad ids")
	w.clean("gear")
end)

test("гаджеты при краже не считаются читом; месть", function()
	local w = boot({})
	local a, b = w.join(1, "Ann"), w.join(2, "Bob")
	w.give(a, 1000)
	w.call(a, "BuySpecimen", "Blob")
	w.give(b, 1000)
	w.call(b, "BuySpecimen", "Blob")
	w.sim.advance(1)
	w.unshield(a)
	w.move(b, w.byPad(a))
	w.sim.advance(0.5)
	w.hold(b, w.promptOf(a, 1), 3)
	w.S.GearService.addItem(b, "Hook", 1)
	w.S.GearService.addItem(b, "Speed", 1)
	w.sim.advance(1)
	check(w.call(b, "UseGadget", "Hook") == true, "hook while carrying")
	w.sim.advance(0.5)
	check(w.S.StealingService.isCarrying(b), "hook is not a teleport cheat")
	check(w.call(b, "UseGadget", "Speed") == true, "speed while carrying")
	w.walk(b, w.home(b))
	w.sim.advance(1)
	check(#w.data(b).specimens == 2, "stolen with gadgets")
	check(a:GetAttribute("RevengeId") == 2 and a:GetAttribute("RevengeName") == "Bob", "victim can take revenge")
	-- месть
	w.unshield(b)
	w.move(a, w.byPad(b))
	w.sim.advance(0.5)
	w.hold(a, w.promptOf(b, 1), 3)
	w.sim.advance(0.2)
	w.walk(a, w.home(a))
	w.sim.advance(1)
	check(w.notified(a, "Revenge!") and b:GetAttribute("RevengeId") == nil, "revenge pays and does not loop")
	w.clean("revenge")
end)

test("обмен: согласие, подмена, отмена, проверки", function()
	local w = boot({})
	local a, b, c = w.join(1, "Ann"), w.join(2, "Bob"), w.join(3, "Cat")
	local A, B = w.data(a), w.data(b)
	w.S.SpecimenService.grant(a, "Blob")
	w.sim.policy = { ArePaidRandomItemsRestricted = false, IsPaidItemTradingAllowed = false }
	local far = w.join(4, "Dan")
	check(w.call(far, "TradeRequest", "1") == false and w.call(a, "TradeRequest", "4") == false, "no trading where the law forbids it")
	w.sim.advance(1.1)
	w.S.SpecimenService.grant(a, "ShadowCat", "Golden")
	w.S.SpecimenService.grant(b, "GalaxyCreature")
	local a1, a2, b1 = A.specimens[1].u, A.specimens[2].u, B.specimens[1].u
	check(w.call(a, "TradeRequest", "1") == false and w.call(b, "TradeRequest", "99") == false, "bad targets")
	w.sim.advance(1.1)
	check(w.call(b, "TradeAnswer", "1", true) == false, "no request to accept")
	check(w.call(a, "TradeRequest", "2") == true, "request")
	w.sim.advance(0.5)
	check(w.call(c, "TradeAnswer", "1", true) == false, "someone else can't accept")
	check(w.call(b, "TradeAnswer", "1", true) == true, "accept")
	check(w.call(c, "TradeRequest", "1") == false, "busy")
	check(w.call(a, "TradeConfirm") == false, "empty trade")
	check(w.call(a, "TradeOffer", a2) == true and w.call(b, "TradeOffer", b1) == true, "offers")
	check(w.call(a, "TradeOffer", 999) == false, "not mine")
	w.sim.advance(0.5)
	check(w.call(a, "TradeConfirm") == true, "first confirm")
	w.sim.advance(5)
	check(#A.specimens == 2 and A.specimens[2].id == "ShadowCat", "one confirm is not enough")
	w.call(b, "TradeConfirm")
	w.sim.advance(1)
	-- подмена во время отсчёта
	check(w.call(b, "TradeOffer", b1) == true, "remove during the countdown")
	w.sim.advance(6)
	check(#A.specimens == 2 and #B.specimens == 1, "any change stops the trade")
	w.call(b, "TradeOffer", b1)
	w.call(a, "TradeConfirm")
	w.call(b, "TradeConfirm")
	w.sim.advance(1)
	check(#A.specimens == 2, "countdown")
	w.sim.advance(5)
	check(A.specimens[2].id == "GalaxyCreature" and B.specimens[1].id == "ShadowCat" and B.specimens[1].t == "Golden", "swapped with the trait")
	check(#A.specimens == 2 and #B.specimens == 1, "nothing duplicated")
	check(B.index.ShadowCat ~= nil, "index")
	-- продал предложенное до обмена
	w.call(a, "TradeRequest", "2")
	w.sim.advance(0.5)
	w.call(b, "TradeAnswer", "1", true)
	w.call(a, "TradeOffer", a1)
	w.sim.advance(0.5)
	w.call(a, "TradeConfirm")
	w.call(b, "TradeConfirm")
	w.call(a, "SellSpecimen", a1)
	w.sim.advance(6)
	check(#B.specimens == 1 and #A.specimens == 1, "sold specimen is not traded")
	-- отмена и выход
	w.sim.advance(1)
	w.call(a, "TradeRequest", "2")
	w.sim.advance(0.5)
	w.call(b, "TradeAnswer", "1", true)
	w.sim.leave(b)
	w.sim.advance(2)
	check(w.notified(a, "left"), "partner left")
	check(w.call(a, "TradeRequest", "3") == true, "free again")
	w.sim.advance(1.1)
	check(w.call(c, "TradeRequest", "1") == true, "mutual request accepts")
	check(w.call(c, "TradeCancel") == true and w.call(a, "TradeOffer", A.specimens[1].u) == false, "cancel")
	b = w.join(2, "Bob")
	check(#w.data(b).specimens == 1 and w.data(b).specimens[1].id == "ShadowCat", "trade is saved")
	w.clean("trade")
end)

test("босс: расписание, удары, награды", function()
	local w = boot({})
	local a, b = w.join(1, "Ann"), w.join(2, "Bob")
	check(not w.S.BossService.isAlive(), "no boss at start")
	w.sim.advance(425)
	check(w.S.BossService.isAlive() and w.notified(a, "Event Zone"), "boss comes by itself")
	local at = w.sim.workspace.Map.EventZone.Boss.PrimaryPart.Position
	local hp = w.sim.workspace:GetAttribute("BossHp")
	check(hp == 56, "hp grows with players")
	w.S.BossService.hit(b, Vector3.new(0, 3, 0))
	check(w.sim.workspace:GetAttribute("BossHp") == hp, "too far")
	w.move(a, at + Vector3.new(0, 3, -14))
	w.sim.advance(20)
	local n = 0
	for _, l in w.sim.log do
		n += if l.remote == "Effect" and l.args[1] == "Stunned" and l.player == a then 1 else 0
	end
	check(n > 0, "slam stuns")
	local money, eggs = w.data(a).money, #w.data(a).specimens
	w.S.BossService.hit(b, at + Vector3.new(0, 3, -10))
	for _ = 1, 100 do
		w.S.BossService.hit(a, at + Vector3.new(0, 3, -10))
	end
	w.sim.advance(1)
	check(not w.S.BossService.isAlive() and w.sim.workspace:GetAttribute("BossHp") == nil, "defeated")
	check(w.data(a).money >= money + 5000 and #w.data(a).specimens == eggs + 1, "best fighter gets an egg")
	check(w.notified(b, "Boss reward") and #w.data(b).specimens == 0, "everyone gets money")
	w.sim.advance(900)
	check(w.S.BossService.isAlive(), "next boss")
	w.sim.advance(185)
	check(not w.S.BossService.isAlive() and w.sim.workspace.Map.EventZone:FindFirstChild("Boss") == nil, "boss leaves")
	w.clean("boss")
end)

test("Луна: доступ, кристаллы, возвращение", function()
	local w = boot({})
	local a = w.join(1, "Ann")
	local gate = w.sim.workspace.Map.MoonGate
	local function use(g) w.sim.event(g.Gate.MoonPrompt, "Triggered"):fire(a); w.sim.advance(0.5) end
	w.move(a, gate.Exit.Position)
	use(gate)
	check(a.Character.HumanoidRootPart.Position.Y < 50 and w.notified(a, "Rebirth 1"), "needs a rebirth")
	w.data(a).rebirths = 1
	use(gate)
	check(a.Character.HumanoidRootPart.Position.Y > 250 and a:GetAttribute("OnMoon") == true, "travel")
	check(a.Character.Humanoid.JumpHeight == 22, "high jump")
	w.sim.advance(60)
	local crystals = w.sim.workspace.Map.Moon.Crystals:GetChildren()
	check(#crystals > 5 and #crystals <= 14, "crystals " .. #crystals)
	local money = w.data(a).money
	w.move(a, crystals[1].Position)
	w.sim.advance(1)
	check(w.data(a).money > money, "crystal pays")
	w.give(a, 2e6)
	local ok, _, egg = w.call(a, "OpenEgg", "Lunar")
	check(ok and egg.egg == "Lunar", "lunar egg")
	use(w.sim.workspace.Map.Moon)
	check(a.Character.HumanoidRootPart.Position.Y < 50 and a:GetAttribute("OnMoon") == nil and a.Character.Humanoid.JumpHeight < 10, "return")
	use(gate)
	w.S.CharacterService.goHome(a)
	w.sim.advance(1)
	w.move(a, w.home(a))
	w.sim.advance(1)
	check(a:GetAttribute("OnMoon") == nil, "leaving another way also counts")
	w.clean("moon")
end)

test("Robux: геймпассы, чеки, правила страны", function()
	local w = boot({})
	local Products = w.sim.loaded(w.shared.Config.Products, w.ctx)
	local Granted, Later = "PurchaseGranted", "NotProcessedYet"
	for i, p in Products.passes do p.id = 100 + i end
	for i, p in Products.products do p.id = 200 + i end
	w.sim.passes["1-101"] = true
	local a = w.join(1, "Ann")
	w.S.SpecimenService.grant(a, "Blob")
	w.sim.advance(1)
	check(a:GetAttribute("PassDoubleMoney") == true and a:GetAttribute("Boost") == 2, "owned pass works")
	check(a:GetAttribute("NoRandom") == false, "policy")
	local pads = w.data(a).pads
	local cost = w.F.padCost(pads, 0)
	local market = w.sim.service("MarketplaceService")
	local bought = w.sim.event(market, "PromptGamePassPurchaseFinished")
	bought:fire(a, 104, false)
	w.sim.advance(0.5)
	check(w.data(a).pads == pads, "cancelled purchase gives nothing")
	bought:fire(a, 104, true)
	bought:fire(a, 104, true)
	w.sim.advance(0.5)
	check(w.data(a).pads == pads + 4 and w.F.padCost(w.data(a).pads, w.data(a).extraPads) == cost, "extra pads once, price is the same")
	-- чеки
	local function pay(id, product)
		local out
		w.sim.exec({ side = "server" }, function()
			out = market.ProcessReceipt({ PlayerId = 1, ProductId = product, PurchaseId = id })
		end)
		w.sim.advance(8)
		return out and out.Name
	end
	local function near(x, y) return math.abs(x - y) < 100 end
	local money = w.data(a).money
	local pack = w.F.reward(Products.products[1], w.S.EconomyService.incomePerSecond(a))
	check(pay("r1", 201) == Granted and near(w.data(a).money, money + pack), "money pack " .. w.data(a).money - money)
	money = w.data(a).money
	check(pay("r1", 201) == Granted and near(w.data(a).money, money), "the same receipt pays once")
	check(pay("r2", 999) == Later, "unknown product")
	w.sim.advance(10)
	w.sim.storeFails = 50
	money = w.data(a).money
	w.sim.warnings = {}
	check(pay("r3", 201) ~= Granted, "no confirmation without a save")
	w.sim.storeFails = 0
	w.sim.advance(70)
	money = w.data(a).money
	check(pay("r3", 201) == Granted and near(w.data(a).money, money), "retry confirms without a second payout")
	local luck = w.S.EggService.luckOf(a)
	check(pay("r4", 204) == Granted and math.abs(w.S.EggService.luckOf(a) - luck * 1.5) < 1e-6, "server luck")
	w.sim.advance(901)
	check(w.S.EggService.luckOf(a) == luck, "luck ends")
	-- автосбор
	bought:fire(a, 103, true)
	w.sim.advance(1)
	local earned = w.data(a).stats.earned
	w.sim.advance(20)
	check(w.data(a).stats.earned > earned, "auto collect")
	-- перезаход: платформы не удваиваются
	w.sim.passes["1-104"] = true
	w.sim.leave(a)
	w.sim.advance(3)
	w.sim.policy = { ArePaidRandomItemsRestricted = true }
	a = w.join(1, "Ann")
	check(w.data(a).pads == pads + 4 and a:GetAttribute("NoRandom") == true, "pads are not given twice")
	w.clean("store")
end)

test("Robux: товары находятся по названию, эксклюзивы не теряются", function()
	local w = boot({})
	local Products = w.sim.loaded(w.shared.Config.Products, w.ctx)
	local ids, n = {}, 0
	for key, p in Products.byKey do
		n += 1
		w.sim.products[500 + n] = p.name:upper() -- регистр в кабинете может отличаться
		ids[key] = 500 + n
	end
	local a, b = w.join(1, "Ann"), w.join(2, "Bob")
	check(w.sim.workspace:GetAttribute("Product_VIP") == nil, "nothing before the search")
	w.sim.advance(301)
	for key, id in ids do
		check(w.sim.workspace:GetAttribute("Product_" .. key) == id, key .. " is found")
	end
	local market = w.sim.service("MarketplaceService")
	local function pay(id, key)
		local out
		w.sim.exec({ side = "server" }, function()
			out = market.ProcessReceipt({ PlayerId = 1, ProductId = ids[key], PurchaseId = id })
		end)
		w.sim.advance(8)
		return out ~= nil and out.Name == "PurchaseGranted"
	end
	local d = w.data(a)
	local walk = a.Character.Humanoid.WalkSpeed
	check(pay("a", "FastRunner") and math.abs(a.Character.Humanoid.WalkSpeed - walk * 1.15) < 0.01, "fast runner")
	check(pay("b", "DefensePack") and d.gear.Dog and w.S.BaseService.of(a).model:FindFirstChild("Defense") ~= nil, "defense pack")
	check(pay("c", "GadgetPack") and d.items.Hook == 3 and d.items.Cloak == 3 and d.items.Speed == 3, "gadgets")
	w.unshield(a)
	check(pay("d", "MegaShield") and w.S.BaseService.isShielded(a), "mega shield")
	w.sim.advance(500)
	check(w.S.BaseService.isShielded(a), "it is long")
	w.sim.advance(100)
	check(not w.S.BaseService.isShielded(a), "it ends")
	check(pay("e", "Dragon") and d.specimens[1].id == "DiamondDragon", "exclusive specimen")
	check(w.S.BaseService.of(a).slots[1].model.Root:FindFirstChild("StealPrompt") == nil, "can't be stolen")
	local uid = d.specimens[1].u
	check(w.call(a, "SellSpecimen", uid) == false and #d.specimens == 1, "can't be sold")
	w.S.SpecimenService.grant(a, "Blob")
	w.give(a, 1e9)
	check(w.call(a, "StartMutation", uid, d.specimens[2].u) == false and #d.specimens == 2, "can't be mutated")
	check(w.call(a, "Rebirth") == true and #d.specimens == 1 and d.specimens[1].u == uid, "stays after rebirth")
	-- нет места: чек ждёт
	while w.S.SpecimenService.hasRoom(a) do
		w.S.SpecimenService.grant(a, "Blob")
	end
	local full = #d.specimens
	check(not pay("f", "Pegasus"), "full inventory postpones the receipt")
	w.S.SpecimenService.remove(a, d.specimens[full].u)
	check(pay("f", "Pegasus") and d.specimens[full].id == "StarPegasus", "delivered later")
	w.sim.leave(a)
	w.sim.advance(3)
	a = w.join(1, "Ann")
	check(a:GetAttribute("PassFastRunner") == true and w.data(a).gear.Trap == true and w.data(a).specimens[1].id == "DiamondDragon", "purchases are saved")
	w.clean("products")
end)

test("защита: скорость, телепорт, полёт, битые координаты, поток запросов", function()
	local w = boot({})
	local a, b = w.join(1, "Ann"), w.join(2, "Bob")
	local function root(p) return p.Character.HumanoidRootPart end
	local function raw(p, position) p.Character:PivotTo(CFrame.new(position)) end
	-- честный бег на полной скорости проходит
	w.move(a, Vector3.new(0, 3, 150))
	for i = 1, 60 do
		raw(a, Vector3.new(0, 3, 150 - i * 2))
		w.sim.advance(0.1)
	end
	check(math.abs(root(a).Position.Z - 30) < 0.1, "honest run is not touched")
	-- провал связи на две секунды прощается
	w.sim.advance(1)
	raw(a, Vector3.new(0, 3, 75))
	w.sim.advance(1)
	check(math.abs(root(a).Position.Z - 75) < 0.1, "a lag spike is forgiven")
	-- телепорт через карту
	raw(a, Vector3.new(0, 3, -150))
	w.sim.advance(0.6)
	check(root(a).Position.Z > 60, "teleport is undone")
	-- скорость втрое больше
	w.sim.advance(3)
	local from = root(a).Position
	for _ = 1, 40 do
		raw(a, root(a).Position + Vector3.new(7, 0, 0))
		w.sim.advance(0.1)
	end
	check((root(a).Position - from).Magnitude < 190, "speed hack is held back")
	-- полёт
	w.sim.advance(3)
	w.sim.sky = true
	raw(a, root(a).Position + Vector3.new(0, 60, 0))
	w.sim.advance(6)
	check(root(a).Position.Y < 20, "flying is undone")
	w.sim.sky = false
	-- портал и Луна не считаются читом
	w.data(a).rebirths = 1
	w.sim.advance(1)
	check(w.call(a, "MoonTravel") == true, "moon")
	w.sim.advance(2)
	check(root(a).Position.Y > 1000, "server teleport is trusted")
	w.call(a, "MoonTravel")
	w.sim.advance(2)
	-- кража издалека: удержание начато с другого конца карты, потом прыжок к существу
	w.S.SpecimenService.grant(b, "Blob")
	w.unshield(a)
	w.unshield(b)
	local prompt = w.promptOf(b, 1)
	w.move(a, w.home(a))
	w.sim.event(prompt, "PromptButtonHoldBegan"):fire(a)
	w.sim.advance(3)
	raw(a, w.byPad(b))
	w.sim.event(prompt, "Triggered"):fire(a)
	check(not w.S.StealingService.isCarrying(a), "no remote stealing")
	-- честно взял, но с «битой» координатой: добыча возвращается
	w.move(a, w.byPad(b))
	w.hold(a, prompt, 2.6)
	check(w.S.StealingService.isCarrying(a), "honest steal still works")
	raw(a, Vector3.new(0 / 0, 0 / 0, 0 / 0))
	w.sim.advance(0.3)
	raw(a, w.home(a))
	w.sim.advance(1)
	check(#w.data(a).specimens == 0 and #w.data(b).specimens == 1, "NaN does not break the check")
	-- поток запросов
	local refused = 0
	for _ = 1, 5 do
		for _, name in { "EquipBest", "GetState", "CancelSteal", "TradeCancel", "TradeConfirm", "Rebirth", "UnlockPad", "ClaimDaily", "ClaimGift", "ClaimMutation" } do
			local _, message = w.call(b, name)
			refused += if message == "Too fast!" then 1 else 0
		end
	end
	check(refused >= 20, "request flood is cut")
	-- постоянный телепорт заканчивается отключением
	a:LoadCharacterAsync() -- после «битой» координаты тело испорчено, нужен новый персонаж
	w.sim.advance(3)
	for i = 1, 60 do
		if not a.Parent then break end
		raw(a, Vector3.new(if i % 2 == 0 then 150 else -150, 3, 0))
		w.sim.advance(1.1)
	end
	check(a.Parent == nil, "persistent cheater is kicked")
	w.clean("guard")
end)

test("сохранение: запись перехватил другой сервер", function()
	local stores = {}
	local w = boot(stores)
	local a = w.join(1, "Ann")
	w.give(a, 5000)
	stores.StealASpecimen_v1.player_1.lock = { session = "other", time = 1700000000 }
	local ok
	w.sim.exec({ side = "server" }, function() ok = w.S.PlayerDataService.save(a) end)
	w.sim.advance(2)
	check(ok == false, "save reports the loss")
	check(a.Parent == nil, "player leaves the stale server")
	check(stores.StealASpecimen_v1.player_1.lock.session == "other", "the other server's record is untouched")
end)

test("сеть: накопленные деньги идут хозяину одним сообщением", function()
	local w = boot({})
	local a, b = w.join(1, "Ann"), w.join(2, "Bob")
	for _ = 1, 4 do w.S.SpecimenService.grant(a, "Blob") end
	w.sim.log = {}
	w.sim.advance(5)
	local mine, other = 0, 0
	for _, l in w.sim.log do
		if l.remote == "Stored" then
			if l.player == a then mine += 1 else other += 1 end
		end
	end
	check(mine >= 4 and mine <= 6 and other == 0, "one message a second, owner only: " .. mine .. "/" .. other)
	w.clean("stored")
end)

if only and passed + failed == 0 then
	failed += 1
	print(`  FAIL: test {only} ran no checks`)
end
print(`\n{passed} passed, {failed} failed`)
process.exit(if failed > 0 then 1 else 0)
