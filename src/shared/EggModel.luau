--[[
	Яйцо настоящей формы: широкий низ и вытянутый верх из трёх эллипсоидов с общим швом под узором.
	У каждого яйца свой узор (PATTERN). Используется на карте, в сцене открытия и при вылуплении над гнездом.
]]
local EggModel = {}

local v, cf, ang = Vector3.new, CFrame.new, CFrame.Angles
local rad = math.rad
local NEON, METAL, SMOOTH = Enum.Material.Neon, Enum.Material.Metal, Enum.Material.SmoothPlastic
local WHITE = Color3.new(1, 1, 1)

-- { высота центра, радиус, полувысота } в долях высоты яйца
local BODY = { { 0.42, 0.38, 0.42 }, { 0.48, 0.364, 0.46 }, { 0.56, 0.33, 0.44 } }
local CENTER = BODY[1][1]

-- Радиус яйца на высоте y (0..1)
local function radius(y: number): number
	local r = 0
	for _, e in BODY do
		local k = (y - e[1]) / e[3]
		if math.abs(k) < 1 then
			r = math.max(r, e[2] * math.sqrt(1 - k * k))
		end
	end
	return r
end

local function solid(parent: Instance, name: string, class: string, size: Vector3, at: CFrame, color: Color3, material: Enum.Material?): any
	local p = Instance.new(class) :: any
	p.Name = name
	p.Size = size
	p.CFrame = at
	p.Color = color
	p.Material = material or SMOOTH
	p.Anchored, p.CanCollide, p.CanTouch, p.CanQuery = true, false, false, false
	p.Parent = parent
	return p
end

local function ball(parent: Instance, name: string, size: Vector3, at: CFrame, color: Color3, material: Enum.Material?): any
	local p = solid(parent, name, "Part", size, at, color, material)
	local m = Instance.new("SpecialMesh")
	m.MeshType = Enum.MeshType.Sphere
	m.Parent = p
	return p
end

local function disc(parent: Instance, name: string, d: number, h: number, at: CFrame, color: Color3, material: Enum.Material?): any
	local p = solid(parent, name, "Part", v(h, d, d), at * ang(0, 0, math.pi / 2), color, material)
	p.Shape = Enum.PartType.Cylinder
	return p
end

-- Точка на скорлупе: азимут в градусах, высота 0..1, out — множитель радиуса. Смотрит наружу по нормали.
local function surface(height: number, lon: number, y: number, out: number?): CFrame
	local a, r = rad(lon), radius(y)
	local slope = (radius(math.min(y + 0.02, 0.985)) - radius(math.max(y - 0.02, 0.015))) / 0.04
	local flat = v(math.sin(a), 0, math.cos(a))
	local at = flat * r * height * (out or 1) + v(0, y * height, 0)
	return CFrame.lookAt(at, at + (flat - v(0, slope, 0)).Unit)
end

------------------------------------------------------------------ узоры

local PATTERN: { [string]: (any, any) -> () } = {
	-- ферма: крупные горошины и поясок с фестонами
	Basic = function(e, p)
		p.band(0.45, 0.07, Color3.fromRGB(255, 170, 205))
		for i = 0, 9 do
			p.spot(i * 36, 0.5, 0.13, Color3.fromRGB(255, 170, 205))
		end
		for i = 0, 5 do
			p.spot(i * 60 + 20, 0.27, 0.15)
			p.spot(i * 60 + 48, 0.7, 0.12)
		end
	end,
	-- океан: волны и пузырьки
	Rare = function(e, p)
		for i = 0, 11 do
			p.spot(i * 30, 0.36 + (i % 2) * 0.05, 0.15, WHITE)
			p.spot(i * 30 + 8, 0.29 + (i % 2) * 0.05, 0.17, Color3.fromRGB(30, 100, 215))
		end
		for i = 0, 7 do
			p.spot(i * 45 + 12, 0.62 + (i * 5 % 3) * 0.09, 0.07 + (i % 3) * 0.02)
		end
	end,
	-- сладости: глазурь сверху и посыпка
	Epic = function(e, p)
		for i = 0, 8 do
			p.spot(i * 40, 0.66 - (i % 3) * 0.05, 0.22, e.spots)
		end
		p.cap(0.7, e.spots)
		local mix = { Color3.fromRGB(255, 240, 110), Color3.fromRGB(120, 235, 255), WHITE, Color3.fromRGB(130, 255, 160) }
		for i = 0, 15 do
			p.spot(i * 67, 0.18 + (i * 7 % 16) * 0.045, 0.05, mix[i % 4 + 1], nil, 2.1)
		end
	end,
	-- Луна: кратеры и бирюзовое кольцо
	Lunar = function(e, p)
		for i = 0, 8 do
			p.spot(i * 40 + (i % 2) * 14, 0.24 + (i * 5 % 9) * 0.065, 0.13 + (i % 3) * 0.04, Color3.fromRGB(112, 122, 164))
			p.spot(i * 40 + (i % 2) * 14 + 3, 0.245 + (i * 5 % 9) * 0.065, 0.08 + (i % 3) * 0.03, Color3.fromRGB(92, 100, 142), nil, 1, 1.02)
		end
		p.band(0.45, 0.035, e.spots, NEON)
	end,
	-- Новый год: красная лента, звёздочки и снежная шапка
	Winter = function(e, p)
		p.band(0.44, 0.1, e.spots)
		p.cap(0.74, WHITE)
		for i = 0, 8 do
			p.spot(i * 40, 0.72 - (i % 2) * 0.04, 0.16, WHITE)
			p.spot(i * 40 + 20, 0.44, 0.06, Color3.fromRGB(255, 220, 90), NEON, 1, 1.06)
		end
		for i = 0, 11 do
			p.spot(i * 53, 0.16 + (i * 5 % 12) * 0.018, 0.06, Color3.fromRGB(120, 200, 255))
		end
	end,
	-- легенды: золотые обручи с самоцветами
	Legendary = function(e, p)
		local gold = Color3.fromRGB(255, 226, 120)
		p.band(0.3, 0.05, gold, METAL)
		p.band(0.62, 0.05, gold, METAL)
		for i = 0, 5 do
			p.spot(i * 60, 0.46, 0.15, gold, METAL)
			p.spot(i * 60, 0.46, 0.1, if i % 2 == 0 then e.spots else Color3.fromRGB(255, 80, 110), NEON, 1, 1.03)
			p.tooth(i * 60 + 30, 0.68, 0.14, gold, METAL)
		end
	end,
	-- кошмары: шипы и горящие глаза
	Secret = function(e, p)
		for i = 0, 6 do
			p.tooth(i * 51.4, 0.66, 0.2, Color3.fromRGB(70, 58, 96))
			p.tooth(i * 51.4 + 25, 0.24, 0.13, Color3.fromRGB(70, 58, 96))
		end
		for i = 0, 7 do
			p.spot(i * 45 + 10, 0.42 + (i % 2) * 0.1, 0.13, e.spots, NEON, 1.7)
			p.spot(i * 45 + 10, 0.42 + (i % 2) * 0.1, 0.05, Color3.fromRGB(20, 10, 24), nil, 0.6, 1.03)
		end
	end,
	-- будущее: светящиеся орбиты и узлы схемы
	Quantum = function(e, p)
		for _, y in { 0.24, 0.45, 0.66 } do
			p.band(y, 0.022, e.spots, NEON)
		end
		for i = 0, 7 do
			p.spot(i * 45, ({ 0.24, 0.45, 0.66 })[i % 3 + 1], 0.09, WHITE, NEON)
			p.spot(i * 45 + 22, 0.55, 0.06, e.spots, NEON, 1.8)
		end
	end,
	-- капсула мутации
	Mutation = function(e, p)
		p.band(0.42, 0.06, Color3.fromRGB(70, 30, 110), METAL)
		for i = 0, 9 do
			p.spot(i * 97, 0.2 + (i * 3 % 10) * 0.065, 0.09 + (i % 3) * 0.03, e.spots, NEON)
		end
	end,
}

function EggModel.build(egg, height: number): Model
	local model = Instance.new("Model")
	model.Name = egg.id .. "Egg"
	for i, e in BODY do
		local p = ball(model, if i == 1 then "Shell" else "ShellTop", v(e[2] * 2, e[3] * 2, e[2] * 2) * height, cf(0, e[1] * height, 0), egg.color)
		p.Reflectance = 0.06
		if i == 1 then
			model.PrimaryPart = p
		end
	end
	local paint: any = {}
	-- пятно: long растягивает его по вертикали, out приподнимает над скорлупой
	function paint.spot(lon, y, d, color, material, long, out)
		return ball(model, "Spot", v(d, d * (long or 1), 0.05) * height, surface(height, lon, y, (out or 1) * 0.985), color or egg.spots, material)
	end
	function paint.band(y, h, color, material)
		return disc(model, "Band", (radius(y) * 2 + 0.018) * height, h * height, cf(0, y * height, 0), color, material)
	end
	function paint.tooth(lon, y, len, color, material)
		local at = surface(height, lon, y, 0.96) * ang(rad(-62), 0, 0)
		ball(model, "Spot", v(0.07, len, 0.07) * height, at * cf(0, len * height * 0.3, 0), color, material)
	end
	-- шапочка глазури поверх макушки
	function paint.cap(y, color)
		ball(model, "Spot", v(radius(y) * 2 + 0.03, (1 - y) * 2 + 0.03, radius(y) * 2 + 0.03) * height, cf(0, y * height, 0), color)
	end
	PATTERN[if PATTERN[egg.id] then egg.id else "Mutation"](egg, paint)
	-- блики
	for _, s in { 1, -1 } do
		local g = ball(model, "Gloss", v(0.1, 0.2, 0.03) * height, surface(height, if s > 0 then 220 else 40, 0.72, 1), WHITE)
		g.Transparency = 0.25
	end
	return model
end

-- Подставка-инкубатор под яйцом в сцене; верх на высоте 0
function EggModel.stand(height: number, color: Color3): Model
	local m = Instance.new("Model")
	m.Name = "Stand"
	local dark, steel = Color3.fromRGB(44, 45, 68), Color3.fromRGB(112, 116, 154)
	disc(m, "Base", height * 1.02, height * 0.07, cf(0, -height * 0.17, 0), steel)
	disc(m, "Glow", height * 0.96, height * 0.05, cf(0, -height * 0.12, 0), color, NEON)
	m.PrimaryPart = disc(m, "Top", height * 0.86, height * 0.09, cf(0, -height * 0.075, 0), dark)
	for i = 0, 11 do
		local straw = if i % 2 == 0 then Color3.fromRGB(240, 200, 112) else Color3.fromRGB(212, 164, 84)
		ball(m, "Straw", v(0.4, 0.11, 0.13) * height, ang(0, rad(i * 30), 0) * cf(0, (i % 3) * height * 0.02, height * 0.3) * ang(0, 0.3, 0.1), straw)
	end
	return m
end

------------------------------------------------------------------ трещины
--[[ Светящаяся трещина-зигзаг вокруг яйца. Возвращает список частей: их показывают по порядку.
	Растёт от лица, повёрнутого к камере интерфейса, в обе стороны. ]]
function EggModel.cracks(model: Model, height: number, color: Color3): { BasePart }
	local list = {}
	local function segment(a: Vector3, b: Vector3, w: number)
		local p = solid(model, "Crack", "Part", v(height * w, height * w, (b - a).Magnitude + height * 0.012), CFrame.lookAt((a + b) / 2, b), color, NEON)
		p.Transparency = 1
		p.CastShadow = false
		table.insert(list, p)
	end
	local function point(lon: number, y: number): Vector3
		return surface(height, 209 + lon, y, 1.02).Position
	end
	local function at(i: number): Vector3
		return point(i * 18, 0.55 + (if i % 2 == 0 then 0.055 else -0.055) + ((i * 37) % 7) / 160)
	end
	for i = 0, 9 do
		segment(at(i), at(i + 1), 0.026)
		segment(at(-i), at(-i - 1), 0.026)
		if i % 2 == 1 then
			-- ветвистые трещины вверх и вниз
			local up, down = point(i * 18 + 6, 0.72), point(-i * 18 - 8, 0.37)
			segment(at(i), up, 0.02)
			segment(up, point(i * 18 - 6, 0.84), 0.014)
			segment(at(-i), down, 0.02)
			segment(down, point(-i * 18 + 6, 0.24), 0.014)
		end
	end
	return list
end

-- Накал изнутри: k 0..1. Скорлупа перенимает цвет сияния, у самого взрыва вся светится
function EggModel.heat(model: Model, k: number, color: Color3)
	for _, p in model:GetChildren() :: { any } do
		if p.Name == "Shell" or p.Name == "ShellTop" then
			local base = p:GetAttribute("Base") or p.Color
			p:SetAttribute("Base", base)
			p.Color = base:Lerp(color, k * 0.75)
			p.Material = if k > 0.85 then NEON else SMOOTH
		end
	end
end

------------------------------------------------------------------ осколки
-- { деталь, направление }. Начальное место — на поверхности яйца. Крупные куски скорлупы и мелкие крошки.
function EggModel.shards(egg, height: number, parent: Instance): { any }
	local list = {}
	for i = 1, 24 do
		local big = i <= 14
		local from = surface(height, i * 137.5, 0.12 + (i * 53) % 80 / 100, 0.97)
		local dir = (from.Position - v(0, height * 0.38, 0)).Unit
		local d = height * (if big then 0.2 + (i % 4) * 0.035 else 0.07)
		local p = if big then ball(parent, "Shard", v(d, d * 0.8, height * 0.05), from, if i % 4 == 0 then egg.spots else egg.color)
			else solid(parent, "Shard", "WedgePart", v(height * 0.03, d, d), from, if i % 2 == 0 then egg.spots else egg.color)
		p.CastShadow = false
		table.insert(list, { part = p, from = p.CFrame, dir = dir, speed = if big then 1 else 1.35 })
	end
	return list
end

-- Полёт осколков через t секунд после взрыва; at — основание яйца
function EggModel.fly(shards: { any }, t: number, at: CFrame, height: number)
	for i, s in shards do
		local move = s.dir * height * 1.9 * s.speed * t + v(0, height * (0.9 * t - 2.4 * t * t), 0)
		s.part.CFrame = at * cf(move) * s.from * ang(t * (5 + i % 4), t * 4, t * (i % 5 - 2) * 2)
		s.part.Transparency = math.clamp((t - 0.45) / 0.35, 0, 1)
	end
end

-- Качает яйцо вокруг основания
function EggModel.tilt(model: Model, at: CFrame, height: number, tilt: number, turn: number, lift: number)
	model:PivotTo(at * cf(0, lift, 0) * ang(0, turn, tilt) * cf(0, height * CENTER, 0))
end

return EggModel
