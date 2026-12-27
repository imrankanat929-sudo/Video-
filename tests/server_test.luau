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
	local world = { sim = sim, S = S, F = F, shared = shared }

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
		check(#model:GetChildren() >= 6 and #model:GetChildren() <= 45, s.id .. " parts " .. #model:GetChildren())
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
	for _, e in Eggs.list do
		local sum = 0
		for _, o in w.F.eggOdds(e, 1.5) do
			sum += o.chance
		end
		check(math.abs(sum - 1) < 1e-9, e.id .. " odds sum")
		-- яйцо не должно быть печатным станком: ожидаемая цена продажи ниже цены яйца
		for _, luck in { 1, w.F.luck(15) } do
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
	check(w.S.BaseService.contains(w.S.BaseService.of(p), p.Character.HumanoidRootPart.Position), "spawned at own base")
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
	b.Character:PivotTo(CFrame.new(at + Vector3.new(0, 0, 5)))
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
	for i = 5, 16 do
		w.give(p, 1e9)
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
	check(d.rebirths == 1 and #d.specimens == 0 and next(d.upgrades) == nil and d.money == 500 and d.pads == 16, "rebirth reset")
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
	check(placed == 16 and best, "equip best fills pads")
	w.clean("progress")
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
	check(clean.money == 0 and clean.pads == 16 and clean.rebirths == 0 and clean.upgrades.Income == 25 and clean.upgrades.Fake == nil, "sanitize scalars")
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
	w.sim.advance(4)
	check(w.sim.workspace.Map.Leaderboard.Back.Name1.Text == "1. Late", "leaderboard")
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

if only and passed + failed == 0 then
	failed += 1
	print(`  FAIL: test {only} ran no checks`)
end
print(`\n{passed} passed, {failed} failed`)
process.exit(if failed > 0 then 1 else 0)
