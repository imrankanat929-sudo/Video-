--[[
	Данные игрока: загрузка, автосохранение, блокировка сессии.

	Блокировка: в записи хранится, какой сервер сейчас владеет данными. Пока она активна,
	другой сервер не загрузит запись — это защищает от дублирования существ при быстром перезаходе.
	Если загрузить данные не удалось, игрока отключаем: играть «с нуля» и затереть прогресс нельзя.
]]
local DataStoreService = game:GetService("DataStoreService")
local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")

local Shared = game:GetService("ReplicatedStorage").Shared
local GameConfig = require(Shared.Config.GameConfig)
local Specimens = require(Shared.Config.Specimens)
local Mutations = require(Shared.Config.Mutations)
local Upgrades = require(Shared.Config.Upgrades)
local Quests = require(Shared.Config.Quests)
local Gear = require(Shared.Config.Gear)
local Products = require(Shared.Config.Products)
local Rewards = require(Shared.Config.Rewards)
local Remotes = require(Shared.Remotes)

local PlayerDataService = {}
local S: any

-- specimens: { u = uid, id = вид, t = черта?, s = номер платформы?, c = несобранные деньги }
export type Data = {
	money: number,
	specimens: { any },
	nextUid: number,
	rebirths: number,
	upgrades: { [string]: number },
	pads: number,
	index: { [string]: boolean },
	mutation: any?,
	quests: any?,
	stats: { [string]: number },
	daily: { day: number, streak: number }, -- день последней награды за вход и длина серии
	gifts: { day: number, time: number, n: number }, -- секунды в игре за день и сколько подарков забрано
	codes: { [string]: boolean },
	gear: { [string]: boolean },
	items: { [string]: number },
	extraPads: number, -- платформы, подаренные геймпассом (входят в pads)
	owned: { [string]: boolean }, -- покупки навсегда, сделанные как Developer Product
	receipts: { string }, -- последние покупки за Robux, чтобы не выдать дважды
}

local SESSION = HttpService:GenerateGUID(false)
local LOCK_TTL = GameConfig.AUTOSAVE * 2.5
local LOAD_ATTEMPTS = 8

local store: any = nil
local offline = false -- true только в Studio без доступа к DataStore

type Profile = { player: Player, data: Data, key: string, saving: boolean, closed: boolean, dirty: boolean }
local profiles: { [Player]: Profile } = {}

local function defaults(): Data
	return {
		money = GameConfig.START_MONEY, specimens = {}, nextUid = 1, rebirths = 0,
		upgrades = {}, pads = GameConfig.START_PADS, index = {}, mutation = nil,
		stats = { steals = 0, hatched = 0, mutations = 0, earned = 0, bosses = 0 },
		daily = { day = 0, streak = 0 }, gifts = { day = 0, time = 0, n = 0 }, codes = {}, gear = {}, items = {}, extraPads = 0, receipts = {}, owned = {},
	}
end

local function num(value: any, fallback: number, min: number, max: number): number
	if type(value) ~= "number" or value ~= value then
		return fallback
	end
	return math.clamp(value, min, max)
end

-- Приводит сохранённую запись к актуальному виду; неизвестное и битое отбрасывает.
function PlayerDataService.sanitize(raw: any): Data
	local d = defaults()
	if type(raw) ~= "table" then
		return d
	end
	d.money = num(raw.money, d.money, 0, GameConfig.MAX_MONEY)
	d.rebirths = math.floor(num(raw.rebirths, 0, 0, 1000))
	d.pads = math.floor(num(raw.pads, d.pads, GameConfig.START_PADS, GameConfig.MAX_PADS))
	for id, u in Upgrades.byId do
		local level = type(raw.upgrades) == "table" and raw.upgrades[id]
		if level then
			d.upgrades[id] = math.floor(num(level, 0, 0, u.max))
		end
	end
	if type(raw.index) == "table" then
		for id in raw.index do
			if Specimens.byId[id] then
				d.index[id] = true
			end
		end
	end
	if type(raw.stats) == "table" then
		for k in d.stats do
			d.stats[k] = num(raw.stats[k], 0, 0, math.huge)
		end
	end
	local usedSlots, usedUids = {}, {}
	if type(raw.specimens) == "table" then
		for _, s in raw.specimens do
			if type(s) == "table" and Specimens.byId[s.id] and #d.specimens < GameConfig.MAX_INVENTORY then
				local uid = math.floor(num(s.u, 0, 0, 1e9))
				if uid == 0 or usedUids[uid] then
					uid = d.nextUid
				end
				usedUids[uid] = true
				d.nextUid = math.max(d.nextUid, uid + 1)
				local slot: number? = math.floor(num(s.s, 0, 0, d.pads))
				if slot == 0 or usedSlots[slot] then
					slot = nil
				else
					usedSlots[slot] = true
				end
				table.insert(d.specimens, {
					u = uid, id = s.id, t = if Mutations.traits[s.t or ""] then s.t else nil,
					s = slot, c = num(s.c, 0, 0, GameConfig.MAX_MONEY),
				})
			end
		end
	end
	local q = raw.quests
	if type(q) == "table" and type(q.list) == "table" then
		local list = {}
		for _, def in Quests.list do
			local s = q.list[def.id]
			if type(s) == "table" then
				local goal = num(s.g, def.goal, 1, GameConfig.MAX_MONEY)
				list[def.id] = { p = num(s.p, 0, 0, goal), g = goal, c = s.c == true }
			else
				list[def.id] = { p = 0, g = def.goal, c = false }
			end
		end
		d.quests = { day = num(q.day, 0, 0, 1e9), bonus = q.bonus == true, list = list }
	end
	if type(raw.daily) == "table" then
		d.daily = { day = num(raw.daily.day, 0, 0, 1e9), streak = math.floor(num(raw.daily.streak, 0, 0, #Rewards.daily)) }
	end
	if type(raw.gifts) == "table" then
		d.gifts = { day = num(raw.gifts.day, 0, 0, 1e9), time = num(raw.gifts.time, 0, 0, 86400), n = math.floor(num(raw.gifts.n, 0, 0, #Rewards.gifts)) }
	end
	for id, g in Gear.byId do
		if g.kind == "defense" then
			d.gear[id] = if type(raw.gear) == "table" and raw.gear[id] == true then true else nil
		elseif type(raw.items) == "table" then
			local n = math.floor(num(raw.items[id], 0, 0, Gear.MAX_ITEMS))
			d.items[id] = if n > 0 then n else nil
		end
	end
	if type(raw.codes) == "table" then
		for code in raw.codes do
			if type(code) == "string" then
				d.codes[code] = true
			end
		end
	end
	for _, p in Products.passes do
		d.owned[p.key] = if type(raw.owned) == "table" and raw.owned[p.key] == true then true else nil
	end
	if type(raw.receipts) == "table" then
		for _, r in raw.receipts do
			if type(r) == "string" then
				table.insert(d.receipts, r)
			end
		end
	end
	d.extraPads = math.floor(num(raw.extraPads, 0, 0, GameConfig.MAX_PADS))
	local m = raw.mutation
	if type(m) == "table" and type(m.a) == "table" and type(m.b) == "table" and Specimens.byId[m.a.id] and Specimens.byId[m.b.id] then
		d.mutation = { a = { id = m.a.id, t = m.a.t }, b = { id = m.b.id, t = m.b.t }, ready = num(m.ready, 0, 0, os.time() + GameConfig.MUTATION_TIME) }
	end
	return d
end

local function retry(attempts: number, fn: () -> any): (boolean, any)
	local ok, result
	for i = 1, attempts do
		ok, result = pcall(fn)
		if ok then
			return true, result
		end
		warn(`[Data] attempt {i}: {result}`)
		if i < attempts then
			task.wait(i)
		end
	end
	return false, result
end

function PlayerDataService.get(player: Player): Data?
	local p = profiles[player]
	return if p and not p.closed then p.data else nil
end

-- Помечает, что клиенту нужно прислать свежий снимок
function PlayerDataService.markDirty(player: Player)
	local p = profiles[player]
	if p then
		p.dirty = true
	end
end

function PlayerDataService.load(player: Player): boolean
	local key = "player_" .. player.UserId
	local raw: any = nil
	if not offline then
		local loaded = false
		for attempt = 1, LOAD_ATTEMPTS do
			local locked = false
			local ok, record = retry(3, function()
				return store:UpdateAsync(key, function(old)
					old = old or {}
					local lock = old.lock
					locked = lock ~= nil and lock.session ~= SESSION and os.time() - lock.time < LOCK_TTL
					if locked then
						return nil -- не меняем запись, ждём освобождения
					end
					old.lock = { session = SESSION, time = os.time() }
					return old
				end)
			end)
			if not ok then
				break
			end
			if not locked then
				raw = record and record.data
				loaded = true
				break
			end
			if attempt < LOAD_ATTEMPTS then
				task.wait(5)
			end
			if not player.Parent then
				return false
			end
		end
		if not loaded then
			player:Kick("Could not load your progress. Nothing is lost — please rejoin in a minute.")
			return false
		end
	end
	local profile = { player = player, data = PlayerDataService.sanitize(raw), key = key, saving = false, closed = false, dirty = true }
	profiles[player] = profile
	if not player.Parent then
		-- вышел, пока шла загрузка: сразу освобождаем запись
		PlayerDataService.release(player)
		return false
	end
	return true
end

local function write(profile: Profile, release: boolean): boolean
	if offline then
		return true
	end
	while profile.saving do
		task.wait(0.1)
	end
	if profile.closed and not release then
		return false -- пока ждали очереди, игрок вышел; последнее слово за release
	end
	profile.saving = true
	local lost = false
	local ok = retry(if release then 5 else 2, function()
		store:UpdateAsync(profile.key, function(old)
			old = old or {}
			lost = false
			if not old.lock or old.lock.session ~= SESSION then
				lost = true
				warn("[Data] lock lost for " .. profile.key)
				return nil
			end
			old.data = profile.data
			old.lock = if release then nil else { session = SESSION, time = os.time() }
			return old
		end)
	end)
	profile.saving = false
	if ok and lost and not release then
		-- запись уже ведёт другой сервер: играть здесь дальше — терять прогресс и давать лазейку для копий существ
		profile.player:Kick("Your game was opened on another server. Please rejoin.")
	end
	return ok and not lost
end

function PlayerDataService.save(player: Player): boolean
	local p = profiles[player]
	return p ~= nil and not p.closed and write(p, false)
end

-- Последнее сохранение при выходе
function PlayerDataService.release(player: Player)
	local p = profiles[player]
	if not p or p.closed then
		return
	end
	p.closed = true
	write(p, true)
	profiles[player] = nil
end

local function snapshot(data: Data)
	local mutation = nil
	if data.mutation then
		mutation = { a = data.mutation.a, b = data.mutation.b, remaining = math.max(0, data.mutation.ready - os.time()) }
	end
	local list = {}
	for _, s in data.specimens do
		-- uid уходит клиенту, несобранные деньги он видит на самой модели
		table.insert(list, { u = s.u, id = s.id, t = s.t, s = s.s })
	end
	return {
		specimens = list, upgrades = data.upgrades, pads = data.pads,
		rebirths = data.rebirths, index = data.index, mutation = mutation, stats = data.stats, quests = data.quests,
		daily = data.daily, gifts = data.gifts, gear = data.gear, items = data.items, extraPads = data.extraPads,
	}
end

function PlayerDataService.Init(services)
	S = services
	local ok, err = pcall(function()
		store = DataStoreService:GetDataStore(GameConfig.DATASTORE)
		if RunService:IsStudio() then
			store:GetAsync("connection_test")
		end
	end)
	if not ok then
		if RunService:IsStudio() then
			offline = true
			warn("[Data] DataStore недоступен в Studio, прогресс не сохраняется: " .. tostring(err))
		else
			error(err)
		end
	end
	S.Net.handle("GetState", {}, 0.5, function(player)
		local data = PlayerDataService.get(player)
		if not data then
			return false, "Loading"
		end
		return true, nil, snapshot(data)
	end)
end

function PlayerDataService.Start()
	-- отправка снимков
	task.spawn(function()
		while true do
			task.wait(0.15)
			for player, p in profiles do
				if p.dirty and not p.closed then
					p.dirty = false
					Remotes.event("State"):FireClient(player, snapshot(p.data))
				end
			end
		end
	end)
	game:BindToClose(function()
		local pending = 0
		for _, player in Players:GetPlayers() do
			pending += 1
			task.spawn(function()
				S.StealingService.cancelAllFor(player)
				PlayerDataService.release(player)
				pending -= 1
			end)
		end
		local deadline = os.clock() + 25
		-- profiles включает и тех, кто вышел только что и ещё сохраняется
		while (pending > 0 or next(profiles) ~= nil) and os.clock() < deadline do
			task.wait(0.1)
		end
	end)
	while true do
		task.wait(GameConfig.AUTOSAVE)
		for player in table.clone(profiles) do
			task.spawn(PlayerDataService.save, player)
		end
	end
end

return PlayerDataService
