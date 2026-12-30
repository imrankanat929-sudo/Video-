-- Коллекция игрока: выдача, покупка, продажа, расстановка по платформам.
local Shared = game:GetService("ReplicatedStorage").Shared
local GameConfig = require(Shared.Config.GameConfig)
local Specimens = require(Shared.Config.Specimens)
local Formulas = require(Shared.Formulas)
local Format = require(Shared.Format)
local SpecimenModels = require(Shared.SpecimenModels)

local SpecimenService = {}
local S: any

-- Существа, которые прямо сейчас несёт вор: с ними нельзя ничего делать
local locked: { [Player]: { [number]: boolean } } = {}

function SpecimenService.isLocked(player: Player, uid: number): boolean
	local l = locked[player]
	return l ~= nil and l[uid] == true
end

function SpecimenService.setLocked(player: Player, uid: number, value: boolean)
	local l = locked[player]
	if not l then
		if not value then
			return
		end
		l = {}
		locked[player] = l
	end
	l[uid] = if value then true else nil
end

function SpecimenService.clear(player: Player)
	locked[player] = nil
end

function SpecimenService.find(player: Player, uid: number): (any?, number?)
	local data = S.PlayerDataService.get(player)
	if data then
		for i, s in data.specimens do
			if s.u == uid then
				return s, i
			end
		end
	end
	return nil, nil
end

local function freeSlot(data): number?
	local used = {}
	for _, s in data.specimens do
		if s.s then
			used[s.s] = true
		end
	end
	for i = 1, data.pads do
		if not used[i] then
			return i
		end
	end
	return nil
end

function SpecimenService.hasRoom(player: Player): boolean
	local data = S.PlayerDataService.get(player)
	return data ~= nil and #data.specimens < GameConfig.MAX_INVENTORY
end

-- Выдаёт существо, ставит на свободную платформу, отмечает в коллекции
function SpecimenService.grant(player: Player, id: string, trait: string?): any?
	local data = S.PlayerDataService.get(player)
	if not data or #data.specimens >= GameConfig.MAX_INVENTORY then
		return nil
	end
	local s = { u = data.nextUid, id = id, t = trait, s = freeSlot(data), c = 0 }
	data.nextUid += 1
	table.insert(data.specimens, s)
	if not data.index[id] then
		data.index[id] = true
		S.Net.effect(player, "Discover", { id = id })
	end
	S.BaseService.refresh(player)
	S.PlayerDataService.markDirty(player)
	return s
end

-- Убирает существо; несобранные деньги отдаёт владельцу
function SpecimenService.remove(player: Player, uid: number): any?
	local data = S.PlayerDataService.get(player)
	local s, i = SpecimenService.find(player, uid)
	if not data or not s or not i then
		return nil
	end
	S.EconomyService.collect(player, s)
	table.remove(data.specimens, i)
	SpecimenService.setLocked(player, uid, false)
	S.BaseService.refresh(player)
	S.PlayerDataService.markDirty(player)
	return s
end

-- Общая проверка перед операциями игрока
function SpecimenService.usable(player: Player, uid: number): (any?, string?)
	local s = SpecimenService.find(player, uid)
	if not s then
		return nil, "Specimen not found"
	end
	if SpecimenService.isLocked(player, uid) then
		return nil, "This specimen is being stolen right now!"
	end
	return s, nil
end

function SpecimenService.purchase(player: Player, id: string, price: number): (boolean, string?)
	if S.StealingService.isCarrying(player) then
		return false, "You can't shop while stealing!"
	end
	if not SpecimenService.hasRoom(player) then
		return false, "Inventory is full"
	end
	if not S.EconomyService.trySpend(player, price) then
		return false, "Not enough money"
	end
	SpecimenService.grant(player, id)
	S.Net.effect(player, "Purchase", { id = id })
	S.QuestService.progress(player, "Buy", 1)
	return true, "You got " .. Specimens.byId[id].name .. "!"
end

local function equipBest(player: Player)
	local data = S.PlayerDataService.get(player)
	local free, slots = {}, {}
	for i = 1, data.pads do
		slots[i] = true
	end
	for _, s in data.specimens do
		if SpecimenService.isLocked(player, s.u) then
			-- платформа украденного остаётся за ним до исхода кражи
			if s.s then
				slots[s.s] = nil
			end
		else
			table.insert(free, s)
		end
	end
	table.sort(free, function(a, b)
		local ia, ib = Formulas.income(a.id, a.t, 1), Formulas.income(b.id, b.t, 1)
		if ia ~= ib then
			return ia > ib
		end
		return a.u < b.u
	end)
	S.EconomyService.collect(player)
	local order = {}
	for i = 1, data.pads do
		if slots[i] then
			table.insert(order, i)
		end
	end
	for i, s in free do
		s.s = order[i]
	end
	S.BaseService.refresh(player)
	S.PlayerDataService.markDirty(player)
end

function SpecimenService.Init(services)
	S = services
	local Net = S.Net

	Net.handle("BuySpecimen", { "string" }, 0.15, function(player, id)
		local info = Specimens.byId[id]
		if not info or not info.shop then
			return false, "Not for sale"
		end
		return SpecimenService.purchase(player, id, info.price)
	end)

	Net.handle("SellSpecimen", { "number" }, 0.1, function(player, uid)
		local s, err = SpecimenService.usable(player, uid)
		if not s then
			return false, err
		end
		if Specimens.byId[s.id].exclusive then
			return false, "Exclusive specimens can't be sold"
		end
		local price = Formulas.sellPrice(s.id, s.t)
		SpecimenService.remove(player, uid)
		S.EconomyService.add(player, price)
		return true, `Sold {SpecimenModels.displayName(s.id, s.t)} for {Format.money(price)}`
	end)

	Net.handle("PlaceSpecimen", { "number" }, 0.1, function(player, uid)
		local s, err = SpecimenService.usable(player, uid)
		if not s then
			return false, err
		end
		if s.s then
			return false, "Already placed"
		end
		local slot = freeSlot(S.PlayerDataService.get(player))
		if not slot then
			return false, "No free platforms"
		end
		s.s = slot
		S.BaseService.refresh(player)
		S.PlayerDataService.markDirty(player)
		return true
	end)

	Net.handle("StoreSpecimen", { "number" }, 0.1, function(player, uid)
		local s, err = SpecimenService.usable(player, uid)
		if not s then
			return false, err
		end
		S.EconomyService.collect(player, s)
		s.s = nil
		S.BaseService.refresh(player)
		S.PlayerDataService.markDirty(player)
		return true
	end)

	Net.handle("EquipBest", {}, 0.5, function(player)
		if not S.PlayerDataService.get(player) then
			return false, "Loading"
		end
		equipBest(player)
		return true, "Best specimens placed"
	end)
end

return SpecimenService
