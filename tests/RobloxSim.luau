--[[
	Небольшой симулятор Roblox для Lune: достаточно, чтобы выполнить настоящие скрипты игры вне Studio.
	Есть: дерево экземпляров, сигналы, атрибуты, теги, удалённые вызовы между сервером и клиентами,
	DataStore, виртуальное время. Имена свойств и их типы сверяются с базой классов Roblox (rbx-dom).
	Нет: физики, рендера, настоящей сети.
]]
local fs = require("@lune/fs")
local luau = require("@lune/luau")
local roblox = require("@lune/roblox")

local db = roblox.getReflectionDatabase()

local Sim = {}

-- CFrame.lookAt в Lune 0.8 разворачивает взгляд в обратную сторону; здесь — поведение Roblox
local CFrameFixed = {}
for _, k in { "new", "Angles", "identity" } do
	CFrameFixed[k] = (roblox.CFrame :: any)[k]
end
function CFrameFixed.lookAt(eye, target, up)
	local back = (eye - target).Unit
	local right = (up or roblox.Vector3.yAxis):Cross(back)
	right = if right.Magnitude < 1e-4 then roblox.Vector3.xAxis else right.Unit
	local u = back:Cross(right)
	return roblox.CFrame.new(eye.X, eye.Y, eye.Z, right.X, u.X, back.X, right.Y, u.Y, back.Y, right.Z, u.Z, back.Z)
end

function CFrameFixed.fromMatrix(p, x, y, z)
	return roblox.CFrame.new(p.X, p.Y, p.Z, x.X, y.X, z.X, x.Y, y.Y, z.Y, x.Z, y.Z, z.Z)
end

local EVENTS = {}
for _, n in { "PlayerAdded", "PlayerRemoving", "CharacterAdded", "Died", "Activated", "MouseEnter", "MouseLeave", "Triggered",
	"OnServerEvent", "PromptButtonHoldBegan", "RenderStepped", "Heartbeat", "PreSimulation", "Stepped", "Loaded", "AttributeChanged", "InputBegan", "AncestryChanged", "ChildAdded", "Completed", "PromptGamePassPurchaseFinished", "PromptProductPurchaseFinished", "FocusLost" } do
	EVENTS[n] = true
end

-- значения, которых нет в базе умолчаний
local EXTRA = {
	Player = { Character = false, UserId = 0, DisplayName = "" }, Players = { LocalPlayer = false },
	Humanoid = { WalkSpeed = 16, JumpHeight = 7.2, UseJumpPower = true, Health = 100 },
	Workspace = { CurrentCamera = false },
	Camera = { ViewportSize = roblox.Vector2.new(1280, 720) },
	Model = { PrimaryPart = false },
	Weld = { Part0 = false, Part1 = false },
	BillboardGui = { Adornee = false },
	BasePart = { AssemblyLinearVelocity = roblox.Vector3.zero },
	ViewportFrame = { CurrentCamera = false },
	MarketplaceService = { ProcessReceipt = false },
}
-- свойства, которых нет в базе, но они существуют в движке
local KNOWN = { Character = true, LocalPlayer = true, CurrentCamera = true, ViewportSize = true, PrimaryPart = true, Part0 = true, Part1 = true,
	AssemblyLinearVelocity = true, Adornee = true, OnServerInvoke = true, WalkSpeed = true, JumpHeight = true, UseJumpPower = true, UserId = true,
	ProcessReceipt = true, DisplayName = true, CharacterAutoLoads = true, Transform = true, Transparency = true }

local function ancestry(class: string)
	local out, c = {}, class
	while c do
		out[c] = true
		local k = db:GetClass(c)
		c = k and k.Superclass
	end
	return out
end
local classCache = {}
local function classInfo(class: string)
	local info = classCache[class]
	if info then
		return info
	end
	assert(db:GetClass(class), "unknown class " .. class)
	info = { isa = ancestry(class), props = {}, defaults = {} }
	for name in info.isa do
		local k = db:GetClass(name)
		for p, d in k.Properties do
			info.props[p] = d
		end
		for p, v in EXTRA[name] or {} do
			info.defaults[p] = v
		end
	end
	for p, v in db:GetClass(class).DefaultProperties do
		if info.defaults[p] == nil then
			info.defaults[p] = v
		end
	end
	classCache[class] = info
	return info
end

-- Диск трогаем как можно реже (один раз на файл, без isDir): частые вызовы fs иногда навсегда зацикливают Lune
local disk = {}
local function readDisk(path: string)
	local entry = disk[path]
	if not entry then
		entry = if not path:find("%.luau$") then { list = fs.readDir(path) } else { text = fs.readFile(path) }
		disk[path] = entry
	end
	return entry
end

function Sim.new(options: any?)
	options = options or {}
	local sim = { time = 1000, errors = {}, warnings = {}, kicked = {}, stores = {}, storeFails = 0, studio = options.studio == true }
	local current: any = nil -- контекст выполняющегося кода: { side = "server" | "client", player }

	------------------------------------------------------------ планировщик
	local queue = {}
	local seq = 0
	local contextOf = setmetatable({}, { __mode = "k" })
	local function schedule(at, thread, ...)
		seq += 1
		table.insert(queue, { at = at, seq = seq, thread = thread, args = table.pack(...) })
	end
	local cancelled = setmetatable({}, { __mode = "k" })
	local function resume(thread, ...)
		if coroutine.status(thread) ~= "suspended" or cancelled[thread] then
			return
		end
		local saved = current
		current = contextOf[thread]
		local ok, err = coroutine.resume(thread, ...)
		current = saved
		if not ok then
			table.insert(sim.errors, tostring(err) .. "\n" .. debug.traceback(thread))
		end
	end
	local function start(context, fn, ...)
		local thread = if type(fn) == "thread" then fn else coroutine.create(fn)
		contextOf[thread] = contextOf[thread] or context
		resume(thread, ...)
		return thread
	end
	local task = {}
	function task.spawn(fn, ...)
		return start(current, fn, ...)
	end
	function task.defer(fn, ...)
		local thread = coroutine.create(fn)
		contextOf[thread] = current
		schedule(sim.time, thread, ...)
		return thread
	end
	function task.delay(t, fn, ...)
		local thread = coroutine.create(fn)
		contextOf[thread] = current
		schedule(sim.time + math.max(t, 1 / 60), thread, ...)
		return thread
	end
	function task.wait(t)
		local from = sim.time
		schedule(sim.time + math.max(t or 0, 1 / 60), coroutine.running())
		coroutine.yield()
		return sim.time - from
	end
	function task.cancel(thread)
		cancelled[thread] = true
	end
	function sim.advance(seconds: number)
		local target = sim.time + seconds
		while true do
			local best
			for i, q in queue do
				if q.at <= target and (not best or q.at < queue[best].at or (q.at == queue[best].at and q.seq < queue[best].seq)) then
					best = i
				end
			end
			if not best then
				break
			end
			local q = table.remove(queue, best)
			sim.time = math.max(sim.time, q.at)
			resume(q.thread, table.unpack(q.args, 1, q.args.n))
		end
		sim.time = target
	end

	------------------------------------------------------------ сигналы
	local function signal()
		local s = { list = {} }
		function s.Connect(_, fn)
			local c = { fn = fn, context = current, Connected = true }
			function c.Disconnect()
				c.Connected = false
				local i = table.find(s.list, c)
				if i then
					table.remove(s.list, i)
				end
			end
			table.insert(s.list, c)
			return c
		end
		function s.Wait()
			local thread = coroutine.running()
			local c
			c = s:Connect(function(...)
				c:Disconnect()
				resume(thread, ...)
			end)
			return coroutine.yield()
		end
		function s.fire(_, ...)
			for _, c in table.clone(s.list) do
				if c.Connected then
					start(c.context, c.fn, ...)
				end
			end
		end
		return s
	end

	------------------------------------------------------------ экземпляры
	local mt = {}
	local methods = {}
	local raw = setmetatable({}, { __mode = "k" })
	local tags = {} -- тег -> { экземпляр = true }
	local tagSignals = {}
	local game

	local function tagSignal(kind, tag)
		local key = kind .. tag
		tagSignals[key] = tagSignals[key] or signal()
		return tagSignals[key]
	end

	local function new(class: string)
		local info = classInfo(class)
		local o = setmetatable({}, mt)
		raw[o] = { class = class, info = info, props = { Name = class }, children = {}, parent = nil, attrs = {}, signals = {}, tags = {}, destroyed = false }
		return o
	end
	local function inGame(o)
		while o do
			if o == game then
				return true
			end
			o = raw[o].parent
		end
		return false
	end
	local function eachTagged(o, fn)
		for t in raw[o].tags do
			fn(o, t)
		end
		for _, c in raw[o].children do
			eachTagged(c, fn)
		end
	end
	local function setParent(o, parent)
		local r = raw[o]
		assert(not (r.destroyed and parent), "The Parent property of " .. r.props.Name .. " is locked (destroyed)")
		if r.parent == parent then
			return
		end
		local was = inGame(o)
		if r.parent then
			local list = raw[r.parent].children
			table.remove(list, table.find(list, o))
		end
		r.parent = parent
		if parent then
			table.insert(raw[parent].children, o)
		end
		local is = inGame(o)
		if was ~= is then
			eachTagged(o, function(x, t)
				tagSignal(if is then "+" else "-", t):fire(x)
			end)
		end
	end
	local function eventOf(o, key)
		local r = raw[o]
		r.signals[key] = r.signals[key] or signal()
		return r.signals[key]
	end
	sim.event = eventOf

	-- соответствие имени типа из базы и typeof
	local function checkType(o, key, desc, value)
		if value == nil then
			return
		end
		local expected = desc.Datatype
		local got = roblox and typeof(value)
		if type(value) == "table" and raw[value] then
			got = "Instance"
		end
		local want = expected
		if expected:sub(1, 5) == "Enum." then
			want = "EnumItem"
			if got == "EnumItem" and tostring(value.EnumType) ~= expected then
				error(`{raw[o].class}.{key}: expected {expected}, got {tostring(value.EnumType)}`, 4)
			end
		end
		local map = { Float32 = "number", Float64 = "number", Int32 = "number", Int64 = "number", String = "string", Bool = "boolean", Ref = "Instance",
			Content = "string", ContentId = "string", BinaryString = "string", Color3uint8 = "Color3", OptionalCFrame = "CFrame" }
		want = map[want] or want
		if want ~= got and not (want == "Instance") then
			error(`{raw[o].class}.{key}: expected {want}, got {got}`, 4)
		end
	end

	function mt.__index(o, key)
		local r = raw[o]
		if key == "Parent" then
			return r.parent
		elseif key == "ClassName" then
			return r.class
		elseif methods[key] then
			return methods[key]
		elseif key == "OnClientEvent" then
			assert(current.side == "client", "OnClientEvent on the server")
			return eventOf(o, "client" .. raw[current.player].props.UserId)
		elseif EVENTS[key] then
			return eventOf(o, key)
		end
		if r.class == "Players" and key == "LocalPlayer" then
			return current and current.player
		end
		local v = r.props[key]
		if v ~= nil then
			return v
		end
		if r.info.isa.BasePart then
			if key == "Position" then
				return o.CFrame.Position
			end
		end
		v = r.info.defaults[key]
		if v ~= nil then
			return if v == false and KNOWN[key] and key ~= "UseJumpPower" then nil else v
		end
		for _, c in r.children do
			if raw[c].props.Name == key then
				return c
			end
		end
		if r.info.props[key] or KNOWN[key] then
			return nil
		end
		error(`{tostring(key)} is not a valid member of {r.class} "{r.props.Name}"`, 2)
	end
	function mt.__newindex(o, key, value)
		local r = raw[o]
		if key == "Parent" then
			setParent(o, value)
			return
		end
		local desc = r.info.props[key]
		if not desc and not KNOWN[key] then
			error(`{tostring(key)} is not a valid member of {r.class} "{r.props.Name}"`, 2)
		end
		if desc then
			checkType(o, key, desc, value)
		end
		if key == "Position" and r.info.isa.BasePart then
			key, value = "CFrame", roblox.CFrame.new(value) * (o.CFrame - o.CFrame.Position)
		end
		local old = r.props[key]
		r.props[key] = value
		if old ~= value and r.signals["prop" .. key] then
			r.signals["prop" .. key]:fire()
		end
	end
	function mt.__tostring(o)
		return raw[o].props.Name
	end

	function methods.GetChildren(o) return table.clone(raw[o].children) end
	function methods.GetDescendants(o)
		local out = {}
		local function walk(x)
			for _, c in raw[x].children do
				table.insert(out, c)
				walk(c)
			end
		end
		walk(o)
		return out
	end
	function methods.IsA(o, class) return raw[o].info.isa[class] == true end
	function methods.FindFirstChild(o, name)
		for _, c in raw[o].children do
			if raw[c].props.Name == name then
				return c
			end
		end
		return nil
	end
	function methods.FindFirstChildOfClass(o, class)
		for _, c in raw[o].children do
			if raw[c].class == class then
				return c
			end
		end
		return nil
	end
	function methods.WaitForChild(o, name, timeout)
		local deadline = sim.time + (timeout or 20)
		while true do
			local c = methods.FindFirstChild(o, name)
			if c then
				return c
			end
			if sim.time > deadline then
				if timeout then
					return nil
				end
				error(`Infinite yield possible on {o}:WaitForChild("{name}")`)
			end
			task.wait(0.05)
		end
	end
	function methods.IsDescendantOf(o, other)
		local p = raw[o].parent
		while p do
			if p == other then
				return true
			end
			p = raw[p].parent
		end
		return false
	end
	function methods.Destroy(o)
		setParent(o, nil)
		local r = raw[o]
		r.destroyed = true
		for _, c in table.clone(r.children) do
			methods.Destroy(c)
		end
		for _, s in r.signals do
			table.clear(s.list)
		end
	end
	function methods.GetAttribute(o, k) return raw[o].attrs[k] end
	function methods.SetAttribute(o, k, v)
		local r = raw[o]
		local t = typeof(v)
		assert(v == nil or t == "number" or t == "string" or t == "boolean" or t == "Color3" or t == "Vector3" or t == "CFrame", "bad attribute type " .. t)
		if r.attrs[k] ~= v then
			r.attrs[k] = v
			if r.signals["attr" .. k] then
				r.signals["attr" .. k]:fire()
			end
			if r.signals.AttributeChanged then
				r.signals.AttributeChanged:fire(k)
			end
		end
	end
	function methods.GetAttributeChangedSignal(o, k) return eventOf(o, "attr" .. k) end
	function methods.GetPropertyChangedSignal(o, k) return eventOf(o, "prop" .. k) end
	function methods.AddTag(o, t)
		raw[o].tags[t] = true
		tags[t] = tags[t] or {}
		tags[t][o] = true
		if inGame(o) then
			tagSignal("+", t):fire(o)
		end
	end
	function methods.HasTag(o, t) return raw[o].tags[t] == true end
	function methods.PivotTo(o, cf)
		local primary = o.PrimaryPart
		assert(primary, "PivotTo without PrimaryPart in tests: " .. tostring(o))
		local delta = cf * primary.CFrame:Inverse()
		for _, d in methods.GetDescendants(o) do
			if raw[d].info.isa.BasePart then
				d.CFrame = delta * d.CFrame
			end
		end
	end
	function methods.Emit() end
	function methods.AddItem(_, o, life)
		task.delay(life, function()
			methods.Destroy(o)
		end)
	end
	function methods.Play() end
	-- сеть
	function methods.FireClient(o, player, ...)
		assert(raw[player].class == "Player")
		local s = eventOf(o, "client" .. raw[player].props.UserId)
		sim.log = sim.log or {}
		table.insert(sim.log, { player = player, remote = raw[o].props.Name, args = { ... } })
		s:fire(...)
	end
	function methods.FireAllClients(o, ...)
		for _, p in game:GetService("Players"):GetPlayers() do
			methods.FireClient(o, p, ...)
		end
	end
	function methods.InvokeServer(o, ...)
		local player = current.player
		local handler = raw[o].props.OnServerInvoke
		assert(handler, "no handler for " .. raw[o].props.Name)
		local thread = coroutine.running()
		local result
		local args = table.pack(...)
		start({ side = "server" }, function()
			result = table.pack(handler(player, table.unpack(args, 1, args.n)))
			if coroutine.status(thread) == "suspended" then
				resume(thread)
			end
		end)
		if not result then
			coroutine.yield()
		end
		return table.unpack(result, 1, result.n)
	end
	-- игрок
	function methods.LoadCharacterAsync(o) methods.LoadCharacter(o) end
	function methods.Kick(o, reason)
		sim.kicked[raw[o].props.UserId] = reason
		sim.leave(o)
	end
	function methods.LoadCharacter(o)
		if o.Character then
			o.Character:Destroy()
		end
		local c = new("Model")
		c.Name = raw[o].props.Name
		local root = new("Part")
		root.Name = "HumanoidRootPart"
		root.Parent = c
		c.PrimaryPart = root
		local h = new("Humanoid")
		h.Parent = c
		local backpack = methods.FindFirstChild(o, "Backpack")
		if backpack then
			backpack:Destroy()
		end
		backpack = new("Backpack")
		backpack.Parent = o
		c.Parent = sim.workspace
		o.Character = c
		eventOf(o, "CharacterAdded"):fire(c)
	end

	------------------------------------------------------------ сервисы
	game = new("DataModel")
	raw[game].props.Name = "Game"
	sim.game = game
	local services = {}
	local closers = {}
	local function service(class)
		if not services[class] then
			local s = new(class)
			services[class] = s
			setParent(s, game)
		end
		return services[class]
	end
	function methods.GetService(_, class) return service(class) end
	function methods.IsLoaded() return true end
	function methods.BindToClose(_, fn) table.insert(closers, fn) end
	function sim.shutdown()
		local left = #closers
		for _, fn in closers do
			start({ side = "server" }, function()
				fn()
				left -= 1
			end)
		end
		sim.advance(30)
		assert(left == 0, "BindToClose did not finish in 30s")
	end
	function methods.GetPlayers(o)
		local out = {}
		for _, c in raw[o].children do
			if raw[c].class == "Player" then
				table.insert(out, c)
			end
		end
		return out
	end
	function methods.GetPlayerByUserId(o, id)
		for _, p in methods.GetPlayers(o) do
			if p.UserId == id then
				return p
			end
		end
		return nil
	end
	-- друзья, правила страны, покупки: ответы задаёт тест
	sim.friends, sim.policy, sim.passes = {}, { ArePaidRandomItemsRestricted = false, IsPaidItemTradingAllowed = true }, {}
	function methods.IsFriendsWithAsync(o, id)
		return sim.friends[o.UserId .. "-" .. id] == true or sim.friends[id .. "-" .. o.UserId] == true
	end
	function methods.GetNameFromUserIdAsync(_, id) return "User" .. id end
	function methods.GetPolicyInfoForPlayerAsync() return sim.policy end
	function methods.UserOwnsGamePassAsync(_, user, pass) return sim.passes[user .. "-" .. pass] == true end
	function methods.PromptGamePassPurchase(_, _, id) sim.prompted = id end
	function methods.PromptProductPurchase(_, _, id) sim.prompted = id end
	sim.products = {} -- номер -> название: товары, созданные в игре
	function methods.GetProductInfoAsync(_, id)
		return { Name = sim.products[id], PriceInRobux = 99 }
	end
	function methods.GetDeveloperProductsAsync()
		local list = {}
		for id, name in sim.products do
			table.insert(list, { Name = name, DeveloperProductId = id, ProductId = id + 5000 })
		end
		return { IsFinished = true, GetCurrentPage = function() return list end }
	end
	-- луч: тест задаёт, на каком расстоянии стена
	function methods.Raycast(_, from, direction)
		return if sim.wall then { Position = from + direction.Unit * sim.wall } else nil
	end
	-- земля под ногами есть всегда, пока тест не поднял игрока в небо
	function methods.Blockcast()
		return if sim.sky then nil else { Position = roblox.Vector3.zero }
	end
	function methods.RegisterCollisionGroup() end
	function methods.CollisionGroupSetCollidable() end
	function methods.IsServer() return current == nil or current.side == "server" end
	function methods.IsStudio() return sim.studio end
	function methods.GetServerTimeNow() return (options.epoch or 1.7e9) + sim.time end
	local guid = 0
	function methods.GenerateGUID()
		guid += 1
		return "guid-" .. tostring(sim) .. guid
	end
	function methods.GetTagged(_, t)
		local out = {}
		for o in tags[t] or {} do
			if inGame(o) then
				table.insert(out, o)
			end
		end
		return out
	end
	function methods.GetInstanceAddedSignal(_, t) return tagSignal("+", t) end
	function methods.GetInstanceRemovedSignal(_, t) return tagSignal("-", t) end
	function methods.Create(_, o, info, goal)
		-- твин: сразу проверяем свойства, значение ставим по окончании
		for k in goal do
			local _ = o[k]
		end
		local tween = { Completed = signal() }
		function tween.Play()
			if sim.smooth then
				-- для видео: честные промежуточные значения
				local from, began = {}, sim.time
				for k in goal do
					from[k] = o[k]
				end
				task.spawn(function()
					while not raw[o].destroyed do
						local x = math.min(1, (sim.time - began) / math.max(info.Time, 1e-3))
						local y = x - 1
						local e = if info.Style == "Linear" then x elseif info.Style == "Back" then 1 + 2.7 * y * y * y + 1.7 * y * y else 1 - y * y
						for k, v in goal do
							o[k] = if type(v) == "number" then from[k] + (v - from[k]) * e else (from[k] :: any):Lerp(v, e)
						end
						if x >= 1 then
							break
						end
						task.wait(1 / 60)
					end
				end)
				return
			end
			task.delay(info.Time, function()
				if not raw[o].destroyed then
					for k, v in goal do
						o[k] = v
					end
				end
				tween.Completed:fire()
			end)
		end
		return tween
	end
	-- DataStore: значения проходят глубокое копирование, как при настоящей сериализации
	local function copy(v)
		if type(v) == "table" then
			assert(not raw[v], "Instance in DataStore")
			local out, arr, map = {}, false, false
			for k, x in v do
				if type(k) == "number" then arr = true else map = true end
				out[k] = copy(x)
			end
			assert(not (arr and map), "mixed table in DataStore")
			return out
		end
		assert(v == nil or type(v) == "number" or type(v) == "string" or type(v) == "boolean", "cannot store " .. typeof(v))
		assert(v == v and v ~= math.huge, "bad number in DataStore")
		return v
	end
	sim.shared = options.stores or {} -- общие между «серверами» данные
	function methods.GetDataStore(_, name)
		sim.shared[name] = sim.shared[name] or {}
		local store = {}
		local data = sim.shared[name]
		local function hit()
			task.wait(0.1)
			if sim.storeFails > 0 then
				sim.storeFails -= 1
				error("DataStore: simulated outage")
			end
		end
		function store.GetAsync(_, key)
			hit()
			return copy(data[key])
		end
		function store.UpdateAsync(_, key, fn)
			hit()
			local result = fn(copy(data[key]))
			if result ~= nil then
				data[key] = copy(result)
			end
			return copy(result)
		end
		return store
	end

	function methods.GetOrderedDataStore(_, name)
		sim.shared[name] = sim.shared[name] or {}
		local data, store = sim.shared[name], {}
		local function hit()
			task.wait(0.1)
			if sim.storeFails > 0 then
				sim.storeFails -= 1
				error("DataStore: simulated outage")
			end
		end
		function store.SetAsync(_, key, value)
			hit()
			assert(type(value) == "number" and value % 1 == 0 and value >= 0 and value < 2 ^ 63, "OrderedDataStore needs a whole number")
			data[key] = value
		end
		function store.GetSortedAsync(_, ascending, size)
			hit()
			local list = {}
			for k, x in data do
				table.insert(list, { key = k, value = x })
			end
			table.sort(list, function(a, b) return if ascending then a.value < b.value else a.value > b.value end)
			return { GetCurrentPage = function() return table.move(list, 1, math.min(size, #list), 1, {}) end }
		end
		return store
	end

	------------------------------------------------------------ выполнение скриптов
	sim.workspace = service("Workspace")
	local camera = new("Camera")
	camera.ViewportSize = options.viewport or roblox.Vector2.new(1280, 720)
	camera.CFrame = roblox.CFrame.new(0, 60, 200)
	camera.Parent = sim.workspace
	sim.workspace.CurrentCamera = camera

	local sources = {}
	local function mount(path, name, parent)
		local o
		local entry = readDisk(path)
		if entry.list then
			o = new("Folder")
			o.Name = name
			o.Parent = parent
			for _, child in entry.list do
				mount(path .. "/" .. child, child, o)
			end
		else
			local base = name:gsub("%.luau$", "")
			local class = "ModuleScript"
			if base:match("%.server$") then
				class = "Script"
			elseif base:match("%.client$") then
				class = "LocalScript"
			end
			o = new(class)
			o.Name = base:gsub("%.server$", ""):gsub("%.client$", "")
			o.Parent = parent
			-- читаем сразу: файловые операции Lune асинхронны и сбили бы наш планировщик
			sources[o] = { path = path, text = entry.text }
		end
		return o
	end
	sim.mount = mount

	local InstanceLib = options.Instance or { new = new }
	local modules = {} -- контекст -> модуль -> результат
	local osLib = table.clone(os)
	osLib.clock = function() return sim.time end
	osLib.time = function(t) return if t then os.time(t) else (options.epoch or 1700000000) + math.floor(sim.time) end
	local function typeofSim(v)
		return if type(v) == "table" and raw[v] then "Instance" else typeof(v)
	end
	local function run(script, context)
		local env = {
			game = game, workspace = sim.workspace, script = script, Instance = InstanceLib, task = task, os = osLib, typeof = typeofSim,
			warn = function(...)
				table.insert(sim.warnings, table.concat({ ... }, " "))
			end,
		}
		for _, k in { "Vector3", "Vector2", "CFrame", "Color3", "UDim", "UDim2", "Enum", "NumberRange", "NumberSequence", "NumberSequenceKeypoint", "ColorSequence", "ColorSequenceKeypoint" } do
			env[k] = (roblox :: any)[k]
		end
		env.CFrame = CFrameFixed
		env.RaycastParams = { new = function() return {} end }
		env.Random = { new = function(seed)
			local state = seed or 1
			local r = {}
			function r.NextNumber(_, a, b)
				state = (state * 1103515245 + 12345) % 2147483648
				local x = state / 2147483648
				return if a then a + (b - a) * x else x
			end
			function r.NextInteger(_, a, b) return math.floor(r:NextNumber(a, b + 1)) end
			return r
		end }
		-- в Lune нет TweenInfo; нам важно только время
		env.TweenInfo = { new = function(t, style) return { Time = t, Style = style and style.Name } end }
		env.require = function(module)
			assert(raw[module], "require of a non-instance")
			local cache = modules[context.key]
			local entry = cache[module]
			if not entry then
				entry = { loading = true }
				cache[module] = entry
				entry.value = run(module, context)
				entry.loading = false
				assert(entry.value ~= nil, tostring(module) .. " returned nothing")
			end
			assert(not entry.loading, "cyclic require: " .. tostring(module))
			return entry.value
		end
		local fn = luau.load(sources[script].text, { debugName = sources[script].path, environment = env, injectGlobals = true })
		return fn()
	end
	function sim.run(script, context)
		context.key = context.key or context
		modules[context.key] = modules[context.key] or {}
		start(context, function()
			run(script, context)
		end)
	end
	function sim.require(module, context)
		context.key = context.key or context
		modules[context.key] = modules[context.key] or {}
		local saved = current
		current = context
		local value = run(module, context)
		modules[context.key][module] = { value = value, loading = false }
		current = saved
		return value
	end
	-- уже загруженный скриптом модуль
	function sim.loaded(module, context)
		local e = modules[context.key][module]
		return e and e.value
	end
	function sim.exec(context, fn, ...)
		start(context, fn, ...)
	end

	------------------------------------------------------------ игроки
	function sim.join(id, name)
		local p = new("Player")
		p.Name = name
		raw[p].props.UserId = id
		raw[p].props.DisplayName = name
		local gui = new("PlayerGui")
		gui.Parent = p
		p.Parent = service("Players")
		eventOf(service("Players"), "PlayerAdded"):fire(p)
		return p
	end
	function sim.leave(p)
		if not raw[p].parent then
			return
		end
		eventOf(service("Players"), "PlayerRemoving"):fire(p)
		if p.Character then
			p.Character:Destroy()
			p.Character = nil
		end
		setParent(p, nil)
	end
	sim.new, sim.raw, sim.service, sim.isInstance = new, raw, service, function(v) return raw[v] ~= nil end
	return sim
end

return Sim
