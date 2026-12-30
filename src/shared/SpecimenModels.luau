--[[
	Модели всех существ собираются из примитивов кодом.
	Координаты: ноги на y = 0, лицо смотрит в -Z.
	Имена деталей, которые двигает клиентский аниматор:
	  WingL / WingR — крылья, Orbit — вращение вокруг тела, Tail — хвост,
	  Leg1 / Leg2 — ноги в противофазе, Head / HeadEye — голова (поворачивается к игроку), Eye — глаза (моргают).
	b:head(x, y, z) ... b:body() — всё между ними относится к голове; x, y, z — точка шеи.
	b:limb(имя, точка) ... — конечность из нескольких деталей с общей точкой вращения; двигает её SpecimenPoses.
]]
local Specimens = require(script.Parent.Config.Specimens)
local Mutations = require(script.Parent.Config.Mutations)

local SpecimenModels = {}

local rgb = Color3.fromRGB
local v = Vector3.new
local cf = CFrame.new
local rad = math.rad

local BLACK = rgb(22, 20, 30)
local WHITE = rgb(255, 255, 255)
local NEON = Enum.Material.Neon
local GLASS = Enum.Material.Glass
local METAL = Enum.Material.Metal

local function ang(x: number, y: number, z: number): CFrame
	return CFrame.Angles(rad(x), rad(y), rad(z))
end

local FRONT = CFrame.Angles(0, math.pi / 2, 0) -- шип, сужающийся при взгляде спереди

local Builder = {}
Builder.__index = Builder

function Builder.add(self, kind: string, size: Vector3, at: any, color: Color3, material: Enum.Material?, name: string?, transparency: number?)
	local p = Instance.new("Part")
	local c: CFrame = if typeof(at) == "Vector3" then CFrame.new(at) else at
	if kind == "wedge" then
		p:Destroy()
		p = Instance.new("WedgePart") :: any
	elseif kind == "cyl" then
		-- size задаётся как (диаметр, высота, диаметр)
		p.Shape = Enum.PartType.Cylinder
		size = v(size.Y, size.X, size.Z)
		c = c * ang(0, 0, 90)
	end
	p.Name = name or self.group or "Part"
	p.Size = size
	p.Color = color
	p.Material = material or Enum.Material.SmoothPlastic
	p.Transparency = transparency or 0
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.CanCollide = false
	p.CanTouch = false
	p.CanQuery = false
	p.Massless = true
	p.CastShadow = size.X * size.Y * size.Z > 2
	p.CFrame = c
	if kind == "ball" then
		local m = Instance.new("SpecialMesh")
		m.MeshType = Enum.MeshType.Sphere
		m.Parent = p
	end
	if self.pivot and not name then
		p:SetAttribute("Pivot", self.pivot)
	end
	p.Parent = self.model
	local w = Instance.new("Weld")
	w.Name = "Joint"
	w.Part0 = self.root
	w.Part1 = p
	w.C0 = c
	w.Parent = p
	return p
end

function Builder.ball(self, size: Vector3, at, color, material: Enum.Material?, name: string?, t: number?)
	return self:add("ball", size, at, color, material, name, t)
end

function Builder.box(self, size: Vector3, at, color, material: Enum.Material?, name: string?, t: number?)
	local least = math.min(size.X, size.Y, size.Z)
	if least < 0.75 or material == NEON or (t or 0) > 0 or self.square then
		return self:add("box", size, at, color, material, name, t)
	end
	-- крупный блок: три пересекающихся бруска дают ступенчатую фаску вместо острого ребра
	local e = math.min(0.26, least * 0.16)
	self:add("box", size - v(e, e, 0), at, color, material, name)
	self:add("box", size - v(0, e, e), at, color, material, name)
	return self:add("box", size - v(e, 0, e), at, color, material, name)
end

function Builder.cyl(self, d: number, h: number, at, color, material: Enum.Material?, name: string?, t: number?)
	return self:add("cyl", v(d, h, d), at, color, material, name, t)
end

-- Следующие детали — голова, вращается вокруг точки шеи
function Builder.head(self, x: number, y: number, z: number)
	self.group, self.pivot = "Head", nil
	self.model:SetAttribute("Neck", v(x, y, z))
end

function Builder.limb(self, name: string, pivot: Vector3)
	self.group, self.pivot = name, pivot
end

function Builder.body(self)
	self.group, self.pivot = nil, nil
end

-- Деталь конечности с общей точкой вращения: все части лапы или крыла двигаются как одно целое
local function limbs(self, name: string, pivot: Vector3, fn: () -> ())
	local group, old = self.group, self.pivot
	self.group, self.pivot = name, pivot
	fn()
	self.group, self.pivot = group, old
end

-- Гранёный кристалл: два скрещенных лезвия из клиньев, сужается с любой стороны. at — центр основания, растёт вдоль +Y.
function Builder.gem(self, w: number, len: number, at: CFrame, color, material: Enum.Material?, name: string?)
	for i = 0, 3 do
		local h = if i % 2 == 0 then len else len * 0.86
		self:add("wedge", v(w * 0.42, h, w / 2), at * ang(0, 90 + i * 90, 0) * cf(0, h / 2, -w / 4), if i % 2 == 0 then color else color:Lerp(WHITE, 0.16), material, name)
	end
end

-- Рог, ухо, зуб, язык пламени: плавно сужается. Металл, стекло и кристальные виды — гранёные.
function Builder.spike(self, w: number, len: number, at: CFrame, color, material: Enum.Material?, name: string?)
	if self.facet or material == METAL or material == GLASS then
		self:gem(w, len, at, color, material, name)
		return
	end
	self:ball(v(w, len * 1.15, w * 0.8), at * cf(0, len * 0.22, 0), color, material, name)
	self:ball(v(w * 0.56, len * 0.95, w * 0.5), at * cf(0, len * 0.58, 0), color, material, name)
end

-- Пара глаз на высоте y, на поверхности z (лицо в -Z): белок или светящаяся радужка, зрачок, блики
function Builder.eyes(self, y: number, z: number, gap: number, d: number, iris: Color3?)
	local n = if self.group == "Head" then "HeadEye" else "Eye"
	for _, s in { -1, 1 } do
		local x = s * gap
		if iris then
			self:ball(v(d * 1.28, d * 1.28, d * 0.45), v(x, y, z + d * 0.06), rgb(24, 20, 36), nil, n)
			self:ball(v(d, d, d * 0.5), v(x, y, z - d * 0.04), iris, NEON, n)
			self:ball(v(d * 0.36, d * 0.62, d * 0.3), v(x * 0.96, y, z - d * 0.2), BLACK, nil, n)
		else
			self:ball(v(d * 1.1, d * 1.25, d * 0.5), v(x, y, z), WHITE, nil, n)
			self:ball(v(d * 0.68, d * 0.84, d * 0.34), v(x * 0.93, y - d * 0.03, z - d * 0.17), BLACK, nil, n)
		end
		self:ball(v(d * 0.25, d * 0.28, d * 0.14), v(x * 0.93 - d * 0.14, y + d * 0.2, z - d * 0.32), WHITE, nil, n)
	end
end

function Builder.mouth(self, y: number, z: number, w: number, color: Color3?)
	self:ball(v(w, w * 0.55, 0.26), v(0, y, z), color or rgb(70, 28, 44))
	self:ball(v(w * 0.62, w * 0.26, 0.2), v(0, y - w * 0.12, z - 0.07), rgb(255, 120, 145))
end

local function shade(c: Color3, k: number): Color3
	return if k > 0 then c:Lerp(WHITE, k) else c:Lerp(BLACK, -k)
end

-- Округлая кость от точки a до точки c
function Builder.bone(self, a: Vector3, c: Vector3, w: number, color, material: Enum.Material?, name: string?)
	self:ball(v(w, (c - a).Magnitude + w * 0.5, w), CFrame.lookAt((a + c) / 2, c, if math.abs((c - a).Unit.Y) > 0.98 then Vector3.xAxis else Vector3.yAxis) * ang(90, 0, 0), color, material, name)
end

-- Лапа насекомого: бедро вверх, колено, голень вниз. hip — у тела, foot — на полу, up — высота колена над бедром
function Builder.insect(self, name: string, hip: Vector3, foot: Vector3, up: number, w: number, color, tip, material: Enum.Material?)
	limbs(self, name, hip, function()
		local knee = hip:Lerp(foot, 0.45)
		knee = v(knee.X, hip.Y + up, knee.Z)
		self:bone(hip, knee, w, color, material)
		self:bone(knee, foot, w * 0.72, tip or color, if tip then NEON else material)
		self:ball(v(1, 1, 1) * w * 1.25, knee, color, material)
	end)
end

-- Щупальца по кругу: каждое изгибается наружу и заворачивает кончик
function Builder.tentacles(self, n: number, r: number, y: number, len: number, w: number, color, second: Color3?, tip: Color3?)
	for i = 1, n do
		local a = (i + 0.5) / n * math.pi * 2
		local dir = v(math.cos(a), 0, math.sin(a))
		local c = if second and i % 2 == 0 then second else color
		local p = { dir * r + v(0, y, 0), dir * r * 1.45 + v(0, y - len * 0.5, 0), dir * r * 2.05 + v(0, y - len * 0.92, 0), dir * r * 2.75 + v(0, y - len * 0.78, 0) }
		limbs(self, "Tail", p[1], function()
			self:bone(p[1], p[2], w, c)
			self:bone(p[2], p[3], w * 0.82, c)
			self:bone(p[3], p[4], w * 0.6, tip or shade(c, 0.2), if tip then NEON else nil)
		end)
	end
end

-- Лепестки, сегменты, панцири: полоса сплюснутых шариков вдоль тела
function Builder.plates(self, n: number, from: Vector3, to: Vector3, size: Vector3, color, material: Enum.Material?)
	for i = 0, n - 1 do
		self:ball(size, from:Lerp(to, i / math.max(1, n - 1)), color, material)
	end
end

-- Четыре лапы: бедро, голень, ступня; диагональные пары шагают в противофазе
function Builder.legs(self, dx: number, dz: number, w: number, h: number, color, material: Enum.Material?)
	for _, sx in { -1, 1 } do
		for _, sz in { -1, 1 } do
			limbs(self, if sx == sz then "Leg1" else "Leg2", v(sx * dx, h, sz * dz), function()
				self:ball(v(w * 1.5, math.max(h * 0.95, w * 1.3), w * 1.75), v(sx * dx, h * 0.85, sz * dz), color, material)
				self:cyl(w * 1.05, h * 0.7, v(sx * dx, h * 0.42, sz * dz), color, material)
				self:ball(v(w * 1.4, w * 0.85, w * 1.8), v(sx * dx, w * 0.36, sz * dz - w * 0.25), shade(color, -0.18), material)
			end)
		end
	end
end

-- Ступни с тремя пальцами
function Builder.feet(self, dx: number, d: number, color)
	for _, s in { -1, 1 } do
		limbs(self, if s < 0 then "Leg1" else "Leg2", v(s * dx, d * 0.3 + 0.8, 0), function()
			self:ball(v(d * 1.05, d * 0.7, d * 1.35), v(s * dx, d * 0.33, -d * 0.15), color)
			for i = -1, 1 do
				self:ball(v(d * 0.42, d * 0.4, d * 0.5), v(s * dx + i * d * 0.32, d * 0.2, -d * (0.78 - math.abs(i) * 0.1)), shade(color, 0.12))
			end
		end)
	end
end

-- Крыло: плечо и веер маховых перьев, концы другого цвета
function Builder.wings(self, y: number, z: number, x: number, span: number, color, material: Enum.Material?, tip: Color3?)
	local total = span * 1.45
	for _, s in { -1, 1 } do
		limbs(self, if s < 0 then "WingL" else "WingR", v(s * x, y, z), function()
			local root = cf(s * x, y, z) * ang(0, 0, s * 24)
			self:ball(v(total * 0.72, span * 0.2, span * 0.24), root * cf(s * total * 0.32, 0.05, -span * 0.08), shade(color, 0.12), material)
			for i = 0, 3 do
				local len = total * (1 - i * 0.14)
				local at = root * cf(0, -i * 0.04, i * span * 0.12) * ang(0, s * (-6 - i * 17), s * (6 - i * 5))
				self:ball(v(len, span * 0.09, span * 0.34), at * cf(s * len * 0.52, 0, 0), if i % 2 == 0 then color else shade(color, -0.12), material)
				self:ball(v(len * 0.4, span * 0.1, span * 0.25), at * cf(s * len * 0.86, 0.02, 0), tip or shade(color, 0.28), if tip then NEON else material)
			end
		end)
	end
end

-- n шариков или осколков по орбите
function Builder.orbit(self, n: number, r: number, y: number, size: number, color, material: Enum.Material?, cube: boolean?)
	for i = 1, n do
		local a = i / n * math.pi * 2
		local at = cf(math.cos(a) * r, y + math.sin(a * 2) * 0.4, math.sin(a) * r)
		self:add(if cube then "box" else "ball", v(size, size, size), if cube then at * ang(45, i * 40, 45) else at, color, material or NEON, "Orbit")
	end
end

-- Тело «капля»: широкий низ, круглый верх, блик
function Builder.slime(self, w: number, h: number, color, material: Enum.Material?, t: number?)
	self:ball(v(w * 1.15, h * 0.55, w * 1.1), v(0, h * 0.24, 0), color, material, nil, t)
	self:ball(v(w, h, w * 0.95), v(0, h * 0.5, 0), color, material, nil, t)
	self:ball(v(w * 0.22, h * 0.2, w * 0.14), v(-w * 0.24, h * 0.8, -w * 0.28), WHITE, nil, nil, 0.25)
end

local D: { [string]: (any) -> () } = {}

---------------------------------------------------------------- COMMON
function D.Blob(b)
	local c = rgb(95, 205, 255)
	b:slime(3.4, 3, c)
	b:eyes(1.8, -1.45, 0.6, 0.75)
	b:mouth(1.05, -1.6, 0.8)
end

function D.MiniSlime(b)
	local c = rgb(110, 230, 100)
	b:slime(2.4, 2, c, nil, 0.1)
	b:eyes(1.2, -1.05, 0.42, 0.5)
	b:cyl(0.16, 0.9, v(0, 2.3, 0), c, nil, "Tail")
	b:ball(v(0.5, 0.5, 0.5), v(0, 2.8, 0), rgb(190, 255, 130), NEON, "Tail")
	b:ball(v(0.8, 0.5, 0.8), v(1.5, 0.25, 0.5), c)
end

function D.TinyBug(b)
	local shell, dark = rgb(240, 62, 54), rgb(48, 38, 56)
	b:ball(v(2.3, 1.4, 2.7), v(0, 1.05, 0.35), dark)
	for _, s in { -1, 1 } do
		limbs(b, if s < 0 then "WingL" else "WingR", v(s * 0.2, 1.9, -0.7), function()
			b:ball(v(1.4, 1.8, 2.8), cf(s * 0.6, 1.3, 0.45) * ang(0, s * -7, s * 8), shell)
			for _, q in { { 0.85, 2, 0 }, { 0.75, 1.95, 1.1 }, { 1.18, 1.4, 0.6 } } do
				b:ball(v(0.55, 0.4, 0.55), cf(s * q[1], q[2], q[3]) * ang(0, 0, s * -38), dark)
			end
		end)
		for k = -1, 1 do
			b:insect(if (k + s) % 2 == 0 then "Leg1" else "Leg2", v(s * 0.8, 0.8, k * 0.8 + 0.3), v(s * 1.9, 0.08, k * 1.15 + 0.3), 0.3, 0.26, dark)
		end
	end
	b:head(0, 1, -0.8)
	b:ball(v(1.8, 1.6, 1.4), v(0, 1.2, -1.3), dark)
	b:eyes(1.4, -1.9, 0.42, 0.58)
	b:mouth(0.88, -1.92, 0.42)
	for _, s in { -1, 1 } do
		b:ball(v(0.36, 0.22, 0.14), v(s * 0.68, 1.02, -1.78), rgb(255, 130, 140))
		b:bone(v(s * 0.35, 1.8, -1.3), v(s * 0.75, 2.6, -1.6), 0.14, dark)
		b:ball(v(0.34, 0.34, 0.34), v(s * 0.78, 2.68, -1.63), shell)
	end
	b:body()
end

function D.Eyeball(b)
	b:ball(v(3, 3, 3), v(0, 2.3, 0), rgb(250, 245, 240))
	b:ball(v(1.8, 1.8, 0.7), v(0, 2.3, -1.25), rgb(60, 170, 255), nil, "Eye")
	b:ball(v(0.9, 0.9, 0.5), v(0, 2.3, -1.5), BLACK, nil, "Eye")
	b:ball(v(0.3, 0.3, 0.2), v(-0.3, 2.65, -1.72), WHITE, NEON, "Eye")
	for i = 1, 4 do
		b:box(v(0.12, 0.12, 1.3), cf(math.cos(i * 1.6) * 1.05, 2.3 + math.sin(i * 1.6) * 1.05, 0.6) * ang(i * 20, i * 25, 0), rgb(235, 80, 90))
	end
	b:cyl(0.5, 1, v(0, 0.6, 0.3), rgb(230, 110, 120), nil, "Tail")
	b:feet(0.6, 0.8, rgb(230, 110, 120))
end

function D.Sproutling(b)
	b:cyl(2.4, 1.6, v(0, 0.8, 0), rgb(190, 110, 70))
	b:cyl(2.8, 0.5, v(0, 1.6, 0), rgb(210, 130, 85))
	b:ball(v(2, 2, 1.9), v(0, 2.5, 0), rgb(140, 215, 90))
	b:eyes(2.6, -0.85, 0.42, 0.5)
	b:mouth(2.1, -0.9, 0.45)
	b:cyl(0.2, 1, v(0, 3.8, 0), rgb(80, 160, 60), nil, "Tail")
	b:ball(v(1.5, 0.25, 0.8), cf(0.7, 4.4, 0) * ang(0, 0, 25), rgb(90, 200, 70), nil, "Tail")
	b:ball(v(1.5, 0.25, 0.8), cf(-0.7, 4.4, 0) * ang(0, 0, -25), rgb(90, 200, 70), nil, "Tail")
end

function D.PebblePal(b)
	local c = rgb(150, 155, 170)
	b:box(v(2.6, 2.2, 2.2), cf(0, 2, 0) * ang(0, 0, 6), c)
	b:box(v(1.8, 1, 1.7), cf(0.2, 3.4, 0.1) * ang(0, 15, -5), rgb(170, 175, 190))
	b:box(v(1.6, 0.3, 1.5), cf(0.2, 3.95, 0.1) * ang(0, 15, -5), rgb(100, 200, 90))
	b:eyes(2.3, -1.15, 0.55, 0.55)
	b:box(v(0.9, 0.18, 0.2), v(0, 1.5, -1.1), BLACK)
	b:box(v(0.8, 1, 0.9), v(-0.7, 0.5, 0), rgb(125, 130, 145), nil, "Leg1")
	b:box(v(0.8, 1, 0.9), v(0.7, 0.5, 0), rgb(125, 130, 145), nil, "Leg2")
	b:box(v(0.7, 1.1, 0.7), v(-1.7, 1.7, 0), rgb(125, 130, 145), nil, "WingL")
	b:box(v(0.7, 1.1, 0.7), v(1.7, 1.7, 0), rgb(125, 130, 145), nil, "WingR")
end

---------------------------------------------------------------- UNCOMMON
function D.JellyFloater(b)
	local c, l = rgb(255, 122, 196), rgb(255, 184, 226)
	b:ball(v(3.5, 2.8, 3.5), v(0, 3.7, 0), c, nil, nil, 0.12)
	b:ball(v(1.6, 1.2, 1.6), v(0, 4, 0), rgb(255, 222, 120), NEON)
	for i = 0, 9 do
		b:ball(v(1.1, 0.75, 0.75), cf(0, 3.05, 0) * ang(0, i * 36, 0) * cf(0, 0, -1.4), if i % 2 == 0 then l else c)
	end
	b:eyes(3.75, -1.62, 0.6, 0.72)
	b:mouth(3.25, -1.68, 0.46)
	for _, s in { -1, 1 } do
		b:ball(v(0.42, 0.26, 0.2), v(s * 1.02, 3.35, -1.42), rgb(255, 90, 140))
		b:ball(v(0.42, 0.36, 0.42), v(s * 0.9, 4.75, -0.6), WHITE)
	end
	b:tentacles(6, 0.75, 3, 2.7, 0.36, l, c, rgb(255, 222, 120))
end

function D.Shroomie(b)
	b:cyl(1.7, 2.2, v(0, 1.4, 0), rgb(255, 235, 210))
	b:ball(v(4, 2.3, 4), v(0, 3.1, 0), rgb(230, 60, 70))
	b:ball(v(1, 0.4, 1), v(0, 4.15, 0), WHITE)
	for i = 1, 4 do
		local a = i / 4 * math.pi * 2 + 0.6
		b:ball(v(0.8, 0.8, 0.8), v(math.cos(a) * 1.5, 3.45, math.sin(a) * 1.5), WHITE)
	end
	b:eyes(1.7, -0.85, 0.36, 0.45)
	b:mouth(1.2, -0.87, 0.4)
	b:feet(0.5, 0.7, rgb(240, 200, 170))
end

function D.LabBat(b)
	local c = rgb(120, 85, 190)
	b:ball(v(2, 2.2, 1.9), v(0, 3, 0), c)
	b:ball(v(1.2, 1.3, 0.5), v(0, 2.7, -0.8), rgb(175, 140, 235))
	b:spike(0.7, 1.2, cf(-0.6, 3.8, 0) * ang(0, 0, 15), c)
	b:spike(0.7, 1.2, cf(0.6, 3.8, 0) * ang(0, 0, -15), c)
	b:eyes(3.3, -0.88, 0.4, 0.5, rgb(255, 230, 70))
	b:box(v(0.15, 0.35, 0.12), v(-0.2, 2.65, -1.05), WHITE)
	b:box(v(0.15, 0.35, 0.12), v(0.2, 2.65, -1.05), WHITE)
	b:wings(3.1, 0.2, 0.8, 1.8, rgb(85, 55, 145))
end

function D.SpikePuff(b)
	local c = rgb(255, 170, 60)
	b:ball(v(3, 3, 3), v(0, 2.2, 0), c)
	b:ball(v(2.3, 2, 1.4), v(0, 1.8, -0.9), rgb(255, 235, 190))
	b:eyes(2.7, -1.35, 0.7, 0.7)
	b:mouth(1.9, -1.6, 0.5, rgb(230, 90, 90))
	for i = 1, 6 do
		local a = i / 6 * 360
		b:spike(0.5, 0.8, cf(0, 2.2, 0.2) * ang(0, 0, a) * cf(0, 1.4, 0), rgb(230, 100, 40))
	end
	b:add("wedge", v(0.3, 1.1, 1), cf(0, 2.2, 1.9) * ang(90, 0, 0), rgb(230, 100, 40), nil, "Tail")
end

function D.TubeTimmy(b)
	b:cyl(1.9, 3.2, v(0, 2.4, 0), rgb(200, 235, 255), GLASS, nil, 0.55)
	b:cyl(1.65, 1.9, v(0, 1.85, 0), rgb(80, 255, 170), NEON)
	b:ball(v(1.9, 1.4, 1.9), v(0, 0.9, 0), rgb(80, 255, 170), NEON)
	b:cyl(2.3, 0.35, v(0, 4.05, 0), rgb(230, 240, 250))
	b:cyl(1.4, 0.7, v(0, 4.4, 0), rgb(190, 130, 80))
	b:eyes(2.3, -0.95, 0.4, 0.55)
	b:mouth(1.7, -0.95, 0.5)
	b:box(v(0.3, 1.1, 0.3), cf(-1.25, 2.2, 0) * ang(0, 0, -30), rgb(230, 240, 250), nil, "WingL")
	b:box(v(0.3, 1.1, 0.3), cf(1.25, 2.2, 0) * ang(0, 0, 30), rgb(230, 240, 250), nil, "WingR")
	b:feet(0.5, 0.7, rgb(60, 70, 95))
end

function D.SnailBot(b)
	local m, dk, n, o = rgb(168, 182, 208), rgb(72, 82, 110), rgb(80, 230, 255), rgb(255, 140, 50)
	b:ball(v(1.9, 1, 4.6), v(0, 0.48, 0), m)
	b:ball(v(1.95, 0.4, 4.7), v(0, 0.3, 0), dk)
	b:bone(v(0, 0.7, -1.3), v(0, 1.9, -1.9), 1.15, m)
	b:add("cyl", v(3.2, 1.2, 3.2), cf(0, 2, 0.6) * ang(0, 0, 90), o)
	b:add("cyl", v(2.8, 1.5, 2.8), cf(0, 2, 0.6) * ang(0, 0, 90), shade(o, 0.15))
	b:add("cyl", v(2.1, 1.62, 2.1), cf(0, 2, 0.6) * ang(0, 0, 90), dk)
	b:add("cyl", v(1.5, 1.7, 1.5), cf(0, 2, 0.6) * ang(0, 0, 90), n, NEON)
	b:add("cyl", v(1.1, 1.78, 1.1), cf(0, 2, 0.6) * ang(0, 0, 90), dk)
	for i = 0, 5 do
		b:box(v(1.3, 0.45, 0.5), cf(0, 2, 0.6) * ang(i * 60, 0, 0) * cf(0, 1.65, 0), dk)
	end
	b:head(0, 1.6, -1.6)
	b:ball(v(1.7, 1.4, 1.5), v(0, 2, -2.1), m)
	b:ball(v(1.35, 0.7, 0.5), v(0, 1.95, -2.65), dk)
	b:ball(v(0.8, 0.24, 0.2), v(0, 1.88, -2.88), n, NEON)
	for _, s in { -1, 1 } do
		b:bone(v(s * 0.4, 2.5, -2), v(s * 0.65, 3.35, -2.2), 0.2, dk)
		b:ball(v(0.8, 0.8, 0.8), v(s * 0.68, 3.5, -2.2), m)
		b:ball(v(0.55, 0.6, 0.35), v(s * 0.68, 3.52, -2.52), n, NEON, "HeadEye")
		b:ball(v(0.22, 0.36, 0.2), v(s * 0.66, 3.52, -2.65), BLACK, nil, "HeadEye")
	end
	b:body()
end

---------------------------------------------------------------- RARE
local function cat(b, c, inner, eye, tailTip)
	b:ball(v(1.9, 1.9, 3.2), v(0, 1.8, 0.4), c)
	b:head(0, 2.5, -0.7)
	b:ball(v(2.2, 1.9, 1.9), v(0, 2.9, -1.4), c)
	for _, s in { -1, 1 } do
		b:spike(0.8, 1.1, cf(s * 0.7, 3.5, -1.3) * ang(0, 0, s * -12), c)
		b:spike(0.4, 0.6, cf(s * 0.7, 3.55, -1.6) * ang(0, 0, s * -12), inner)
	end
	b:eyes(3, -2.25, 0.48, 0.55, eye)
	b:ball(v(1, 0.65, 0.7), v(0, 2.55, -2.2), shade(c, 0.14))
	b:ball(v(0.26, 0.2, 0.2), v(0, 2.72, -2.55), inner)
	for _, s in { -1, 1 } do
		b:spike(0.6, 0.7, cf(s * 0.9, 2.7, -1.4) * ang(0, 0, s * -115), c)
	end
	b:body()
	b:ball(v(1.5, 1.6, 1.3), v(0, 2, -0.8), shade(c, 0.1))
	b:legs(0.6, 1, 0.55, 1.2, c)
	b:cyl(0.45, 1.8, cf(0, 2.7, 2.2) * ang(25, 0, 0), c, nil, "Tail")
	b:ball(v(0.75, 0.9, 0.75), v(0, 3.7, 2.65), tailTip, NEON, "Tail")
end

function D.ShadowCat(b)
	cat(b, rgb(40, 34, 62), rgb(150, 80, 230), rgb(255, 225, 70), rgb(150, 80, 230))
end

function D.ElectricFrog(b)
	local c, l, y = rgb(56, 190, 122), rgb(226, 250, 192), rgb(255, 235, 60)
	b:ball(v(3.3, 2.2, 3.3), v(0, 1.5, 0.1), c)
	b:ball(v(2.7, 1.5, 1.8), v(0, 1.15, -0.8), l)
	for _, s in { -1, 1 } do
		b:ball(v(1.25, 1.25, 1.25), v(s * 0.88, 2.55, -0.75), c)
		b:ball(v(0.95, 0.95, 0.5), v(s * 0.88, 2.65, -1.18), y, NEON, "Eye")
		b:ball(v(0.62, 0.3, 0.3), v(s * 0.86, 2.65, -1.38), BLACK, nil, "Eye")
		b:ball(v(0.2, 0.2, 0.14), v(s * 0.86 - 0.18, 2.86, -1.42), WHITE, nil, "Eye")
		b:ball(v(0.5, 0.32, 0.2), v(s * 1.05, 1.75, -1.42), rgb(255, 150, 130))
		b:ball(v(0.12, 0.1, 0.1), v(s * 0.2, 2.05, -1.55), rgb(30, 90, 60))
		limbs(b, if s < 0 then "Leg1" else "Leg2", v(s * 1.4, 1.2, 0.8), function()
			b:ball(v(1.2, 1.5, 2.3), v(s * 1.6, 0.9, 0.8), shade(c, -0.12))
			for i = -1, 1 do
				b:bone(v(s * 1.7, 0.14, 0.2), v(s * 1.8 + i * 0.4, 0.12, -0.55), 0.26, y)
			end
		end)
		limbs(b, if s < 0 then "Leg2" else "Leg1", v(s * 1.15, 1.2, -0.7), function()
			b:bone(v(s * 1.1, 1.2, -0.7), v(s * 1.3, 0.2, -1.2), 0.55, c)
			for i = -1, 1 do
				b:bone(v(s * 1.3, 0.14, -1.2), v(s * 1.35 + i * 0.3, 0.12, -1.75), 0.24, y)
			end
		end)
		-- молния на спине
		b:box(v(0.32, 0.24, 0.9), cf(s * 0.5, 2.5, 0.35) * ang(-14, s * 32, s * -14), y, NEON)
		b:box(v(0.32, 0.24, 0.9), cf(s * 0.5, 2.36, 0.95) * ang(-26, s * -32, s * -14), y, NEON)
	end
	b:ball(v(2, 0.16, 0.5), v(0, 1.5, -1.5), rgb(40, 60, 50))
	b:orbit(3, 2.3, 2, 0.3, y, NEON, true)
end

function D.CrystalBeast(b)
	local rock, r2, cr = rgb(98, 92, 140), rgb(126, 120, 172), rgb(90, 235, 255)
	b:ball(v(3, 2.7, 3.8), v(0, 2.3, 0.2), rock)
	b:ball(v(3.1, 2.7, 2.2), v(0, 2.6, -0.8), r2)
	b:ball(v(2, 1.3, 3), v(0, 1.5, 0.1), shade(r2, 0.2))
	b:legs(1, 1.25, 0.95, 1.7, rock)
	b:head(0, 2.8, -1.4)
	b:ball(v(2.3, 2, 2), v(0, 3.2, -2.1), r2)
	b:ball(v(1.5, 0.9, 1), v(0, 2.8, -2.95), shade(r2, 0.2))
	b:ball(v(0.5, 0.3, 0.3), v(0, 3.05, -3.4), rgb(50, 44, 80))
	b:eyes(3.5, -2.95, 0.55, 0.52, cr)
	for _, s in { -1, 1 } do
		b:gem(0.6, 1.2, cf(s * 0.8, 3.9, -1.9) * ang(10, 45, s * -30), cr, NEON)
		b:spike(0.28, 0.5, cf(s * 0.45, 2.55, -3.2) * ang(10, 0, 0), WHITE)
	end
	b:gem(0.6, 1.2, cf(0, 4.05, -2.2) * ang(-12, 45, 0), rgb(200, 140, 255), NEON)
	b:body()
	for i, q in { { 0, 3.5, 0, 1.2, 2.6, 4, 0 }, { -0.9, 3.2, 0.5, 0.95, 2, 12, 26 }, { 0.9, 3.2, 0.5, 0.95, 2, 12, -26 }, { 0, 3.3, 1.2, 0.95, 1.8, 32, 0 }, { -0.6, 3.4, -0.6, 0.7, 1.4, -10, 18 }, { 0.6, 3.4, -0.6, 0.7, 1.4, -10, -18 } } do
		b:gem(q[4], q[5], cf(q[1], q[2], q[3]) * ang(q[6], 0, q[7]) * ang(0, 45, 0), ({ cr, rgb(150, 160, 255), rgb(200, 140, 255) })[i % 3 + 1], if i % 3 == 1 then GLASS else NEON)
	end
	limbs(b, "Tail", v(0, 2.5, 1.8), function()
		b:bone(v(0, 2.4, 1.7), v(0, 2.7, 2.9), 0.9, rock)
		b:gem(0.8, 1.5, cf(0, 2.7, 2.8) * ang(55, 45, 0), cr, NEON)
	end)
end

function D.FrostFox(b)
	local c = rgb(225, 243, 255)
	cat(b, c, rgb(110, 190, 255), rgb(60, 160, 255), rgb(140, 220, 255))
	b:ball(v(0.9, 0.7, 1.3), v(0, 2.55, -2.5), WHITE)
	b:ball(v(0.3, 0.3, 0.3), v(0, 2.7, -3.15), BLACK)
	b:ball(v(1.4, 1.5, 2), v(0, 3, 2.5), c, nil, "Tail")
	b:spike(0.5, 1.1, cf(0, 2.6, 0.6) * ang(15, 45, 0), rgb(140, 220, 255), GLASS)
end

function D.InkSquid(b)
	local c, c2 = rgb(78, 66, 186), rgb(118, 104, 236)
	b:ball(v(2.6, 3.8, 2.5), v(0, 4.3, 0), c)
	b:ball(v(2.4, 2, 2.3), v(0, 3.4, 0), shade(c, 0.12))
	for _, s in { -1, 1 } do
		limbs(b, if s < 0 then "WingL" else "WingR", v(s * 0.6, 5.3, 0), function()
			b:ball(v(1.9, 1.7, 0.35), cf(s * 1, 5.4, 0.1) * ang(0, 0, s * -28), c2)
		end)
		b:ball(v(0.45, 0.3, 0.2), v(s * 0.85, 2.95, -1), rgb(255, 130, 190))
	end
	b:spike(1.2, 1.3, cf(0, 5.8, 0), c2)
	for i, q in { { -0.5, 5.2, 0.45 }, { 0.4, 5.6, 0.3 }, { 0.15, 4.8, 0.36 } } do
		b:ball(v(q[3], q[3], 0.2), v(q[1], q[2], -1.12 + i * 0.06), rgb(150, 235, 255), NEON)
	end
	b:eyes(3.6, -1.08, 0.62, 0.85)
	b:mouth(2.85, -1.08, 0.45)
	b:tentacles(8, 0.72, 2.6, 2.4, 0.55, c, c2)
	b:orbit(3, 2.2, 3, 0.45, rgb(30, 25, 70), Enum.Material.SmoothPlastic)
end

function D.MagnetCrab(b)
	local c, dk, tip = rgb(238, 72, 62), rgb(58, 62, 84), rgb(228, 234, 246)
	b:ball(v(4, 2.1, 2.9), v(0, 1.7, 0.1), c)
	b:ball(v(3.3, 1.2, 2.3), v(0, 1.25, -0.2), rgb(255, 196, 160))
	b:mouth(1.4, -1.32, 0.7)
	for i, q in { { -1, 2.5 }, { 0, 2.7 }, { 1, 2.5 } } do
		b:ball(v(0.6, 0.3, 0.6), v(q[1], q[2], 0.5 + (i % 2) * 0.2), shade(c, -0.25))
	end
	for _, s in { -1, 1 } do
		b:bone(v(s * 0.55, 2.4, -0.7), v(s * 0.65, 3.2, -0.9), 0.26, c)
		b:ball(v(0.82, 0.9, 0.7), v(s * 0.66, 3.35, -0.95), WHITE, nil, "Eye")
		b:ball(v(0.46, 0.56, 0.3), v(s * 0.62, 3.33, -1.22), BLACK, nil, "Eye")
		b:ball(v(0.16, 0.18, 0.12), v(s * 0.62 - 0.1, 3.47, -1.37), WHITE, nil, "Eye")
		-- клешни — подковы магнита
		limbs(b, if s < 0 then "WingL" else "WingR", v(s * 1.6, 1.8, -0.8), function()
			b:bone(v(s * 1.6, 1.8, -0.7), v(s * 2.6, 2.1, -1.4), 0.6, dk, METAL)
			for i = 0, 6 do
				local a = math.rad(i * 30)
				b:ball(v(0.75, 0.75, 0.85), v(s * 2.7 + math.cos(a) * 0.72, 2.2, -2 + math.sin(a) * 0.72), c)
			end
			for _, k in { -1, 1 } do
				b:cyl(0.68, 0.7, cf(s * 2.7 + k * 0.72, 2.2, -2.3) * ang(90, 0, 0), c)
				b:cyl(0.72, 0.55, cf(s * 2.7 + k * 0.72, 2.2, -2.85) * ang(90, 0, 0), tip, METAL)
			end
		end)
		for k = 0, 2 do
			b:insect(if (k + s) % 2 == 0 then "Leg1" else "Leg2", v(s * 1.5, 1.4, k * 0.65 - 0.2), v(s * (2.6 - k * 0.1), 0.08, k * 0.95 - 0.1), 0.35, 0.34, c)
		end
	end
end

---------------------------------------------------------------- EPIC
function D.ToxicMonster(b)
	local c, g = rgb(80, 130, 50), rgb(150, 255, 50)
	b:ball(v(3.4, 3.8, 2.9), v(0, 2.9, 0), c)
	b:ball(v(2.2, 2, 1), v(0, 2.2, -1.1), g, NEON)
	b:ball(v(1, 1, 0.6), v(0, 3.9, -1.3), WHITE, nil, "Eye")
	b:ball(v(0.5, 0.6, 0.4), v(0, 3.9, -1.55), BLACK, nil, "Eye")
	b:spike(0.7, 1.2, cf(-0.9, 4.4, 0) * ang(0, 0, 28), rgb(230, 225, 180))
	b:spike(0.7, 1.2, cf(0.9, 4.4, 0) * ang(0, 0, -28), rgb(230, 225, 180))
	b:ball(v(1, 2.2, 1), cf(-2, 2.6, -0.2) * ang(0, 0, -18), c, nil, "WingL")
	b:ball(v(1, 2.2, 1), cf(2, 2.6, -0.2) * ang(0, 0, 18), c, nil, "WingR")
	b:feet(0.9, 1.3, rgb(60, 100, 40))
	b:orbit(3, 2.4, 4, 0.4, g, NEON)
end

function D.CyberSlime(b)
	local c = rgb(30, 45, 80)
	local n = rgb(0, 255, 230)
	b:box(v(3.2, 2.6, 3), v(0, 1.5, 0), c)
	b:box(v(3.7, 0.7, 3.5), v(0, 0.35, 0), c)
	b:box(v(2.7, 1.1, 0.2), v(0, 1.9, -1.5), BLACK)
	b:box(v(0.6, 0.6, 0.15), v(-0.7, 1.95, -1.62), n, NEON, "Eye")
	b:box(v(0.6, 0.6, 0.15), v(0.7, 1.95, -1.62), n, NEON, "Eye")
	b:box(v(3.3, 0.14, 3.1), v(0, 1, 0), n, NEON)
	b:box(v(0.14, 2.65, 3.1), v(1.1, 1.52, 0), rgb(255, 50, 200), NEON)
	b:box(v(0.7, 0.7, 0.7), v(-1.2, 3.3, 0.6), n, NEON, "Tail", 0.2)
	b:box(v(0.45, 0.45, 0.45), v(0.4, 3.7, 0.2), rgb(255, 50, 200), NEON, "Tail")
end

local function golem(b, rock, light, glow, spikes, eye)
	b:ball(v(3.4, 3.3, 3.1), v(0, 3.1, 0), glow, NEON)
	for _, q in {
		{ 0.6, 4.4, 0.4, 2.3, 1.2, 2.3, 10, 20, 12 }, { -0.8, 4.3, 0.5, 1.7, 1.1, 1.9, -4, 35, -16 }, { -1.3, 3.2, 0.5, 1.2, 1.9, 2, 0, 24, 8 }, { 1.4, 3, 0.5, 1.1, 1.8, 2, 0, -20, -8 },
		{ 0.6, 1.8, -0.7, 1.7, 0.95, 1.6, 0, 12, -8 }, { -0.8, 1.8, -0.5, 1.4, 1, 1.7, 0, -14, 10 }, { 0, 3.1, 1.3, 2, 2, 1, 6, 0, 45 },
	} do
		b:box(v(q[4], q[5], q[6]), cf(q[1], q[2], q[3]) * ang(q[7], q[8], q[9]), rock)
	end
	b:eyes(3.45, -1.5, 0.6, 0.66, eye)
	b:box(v(1.1, 0.24, 0.2), v(0, 2.72, -1.55), shade(rock, -0.5))
	for _, s in { -1, 1 } do
		b:box(v(0.95, 0.3, 0.4), cf(s * 0.62, 3.98, -1.5) * ang(0, 0, s * 14), rock)
		limbs(b, if s < 0 then "WingL" else "WingR", v(s * 1.7, 3.6, 0), function()
			b:ball(v(1.2, 1.2, 1.2), v(s * 2.05, 3.4, -0.1), glow, NEON)
			b:box(v(1.2, 1.1, 1.3), cf(s * 2.15, 3.8, -0.1) * ang(8, 20, s * 18), light)
			b:box(v(1.25, 1.4, 1.35), cf(s * 2.4, 2.1, -0.4) * ang(0, 15, s * 8), rock)
			b:box(v(1.3, 0.2, 1.4), cf(s * 2.35, 2.45, -0.4) * ang(0, 15, s * 8), glow, NEON)
		end)
		limbs(b, if s < 0 then "Leg1" else "Leg2", v(s * 0.85, 1.7, 0), function()
			b:ball(v(1, 1, 1), v(s * 0.85, 1.3, 0.1), glow, NEON)
			b:box(v(1.25, 1, 1.5), cf(s * 0.9, 0.52, -0.1) * ang(0, s * -8, 0), light)
		end)
	end
	for i = -1, 1 do
		b:spike(0.85, 1.9 - math.abs(i) * 0.55, cf(i * 0.85, 4.8, 0.2) * ang(8, 30, i * -22), spikes, NEON)
	end
end

function D.LavaCreature(b)
	golem(b, rgb(62, 46, 52), rgb(86, 64, 68), rgb(255, 108, 20), rgb(255, 195, 45), rgb(255, 245, 150))
end

function D.StormRay(b)
	local c = rgb(65, 95, 150)
	b:ball(v(2.6, 1.2, 3.6), v(0, 3, 0), c)
	b:ball(v(1.8, 0.6, 2.8), v(0, 2.6, 0), rgb(210, 230, 255))
	b:eyes(3.3, -1.5, 0.6, 0.5, rgb(255, 240, 90))
	b:wings(3, 0, 0.9, 2.4, c, nil, rgb(120, 200, 255))
	b:cyl(0.3, 3, cf(0, 3, 3) * ang(80, 0, 0), c, nil, "Tail")
	b:spike(0.5, 0.8, cf(0, 3.2, 4.3) * ang(70, 0, 0), rgb(255, 240, 90), NEON, "Tail")
	b:ball(v(2.2, 1, 1.6), v(0, 4.4, 0.4), rgb(230, 235, 250))
	b:box(v(0.25, 1, 0.25), cf(0.3, 3.8, 0) * ang(0, 0, 25), rgb(255, 240, 90), NEON)
end

function D.ClockworkOwl(b)
	local br, dk = rgb(205, 150, 70), rgb(100, 65, 45)
	b:ball(v(2.8, 3.6, 2.5), v(0, 2.4, 0), dk)
	b:ball(v(1.9, 2.2, 0.8), v(0, 1.8, -0.9), br, METAL)
	for _, s in { -1, 1 } do
		b:add("cyl", v(1.4, 0.4, 1.4), cf(s * 0.68, 3.3, -1.05) * ang(90, 0, 0), br, METAL)
		b:add("cyl", v(1, 0.45, 1), cf(s * 0.68, 3.3, -1.1) * ang(90, 0, 0), rgb(120, 255, 220), NEON, "Eye")
		b:box(v(0.12, 0.45, 0.1), cf(s * 0.68, 3.4, -1.38) * ang(0, 0, s * 25), BLACK, nil, "Eye")
		b:spike(0.6, 0.9, cf(s * 0.9, 3.9, 0) * ang(0, 0, s * -25), br, METAL)
		b:ball(v(0.6, 2.4, 1.7), v(s * 1.5, 2.2, 0.2), br, METAL, if s < 0 then "WingL" else "WingR")
	end
	b:spike(0.4, 0.6, cf(0, 2.9, -1.2) * ang(150, 0, 0), rgb(255, 200, 60))
	b:feet(0.6, 0.7, br)
	-- заводной ключ
	b:cyl(0.25, 1, cf(0, 2.6, 1.6) * ang(90, 0, 0), br, METAL)
	b:box(v(1.5, 0.6, 0.25), v(0, 2.6, 2.1), br, METAL, "Tail")
end

---------------------------------------------------------------- LEGENDARY
function D.PlasmaBeast(b)
	local c, p = rgb(60, 30, 100), rgb(255, 70, 230)
	b:ball(v(2.6, 2.4, 4), v(0, 2.6, 0.2), c)
	b:ball(v(1.7, 1.6, 4.4), v(0, 2.9, 0.2), p, NEON)
	b:head(0, 3, -1.2)
	b:ball(v(2.2, 1.9, 2.2), v(0, 3.5, -2.1), c)
	b:ball(v(1.5, 0.95, 1.5), v(0, 3.05, -3), c)
	b:ball(v(0.5, 0.34, 0.3), v(0, 3.35, -3.65), p, NEON)
	b:eyes(3.8, -3, 0.55, 0.55, rgb(120, 240, 255))
	b:body()
	for _, s in { -1, 1 } do
		b:spike(0.6, 1.7, cf(s * 0.8, 4.1, -1.8) * ang(30, 0, s * -20), p, NEON)
	end
	b:legs(0.9, 1.4, 0.8, 1.8, c)
	for i = 0, 2 do
		b:spike(0.6, 1.2 - i * 0.2, cf(0, 3.6, -0.3 + i) * ang(25, 0, 0), p, NEON)
	end
	b:cyl(0.5, 2.2, cf(0, 3.3, 2.8) * ang(50, 0, 0), p, NEON, "Tail")
end

function D.GoldenSpecimen(b)
	local g, d = rgb(255, 205, 50), rgb(215, 150, 20)
	b:ball(v(2.6, 3, 2.4), v(0, 2.4, 0), g, METAL)
	b:head(0, 3.4, 0)
	b:ball(v(2.4, 2.2, 2.2), v(0, 4.2, 0), g, METAL)
	b:eyes(4.3, -1, 0.5, 0.55, rgb(255, 255, 230))
	b:mouth(3.7, -1.05, 0.7, d)
	b:cyl(2, 0.5, v(0, 5.3, 0), d, METAL)
	b:body()
	for i = 1, 5 do
		local a = i / 5 * 360
		b:spike(0.55, 0.8, cf(0, 5.5, 0) * ang(0, a, 0) * cf(0, 0, -0.75), g, METAL)
		b:ball(v(0.3, 0.3, 0.3), cf(0, 5.35, 0) * ang(0, a + 36, 0) * cf(0, 0, -1), if i % 2 == 0 then rgb(255, 60, 90) else rgb(60, 180, 255), NEON)
	end
	b:ball(v(0.8, 1.7, 0.8), cf(-1.6, 2.7, 0) * ang(0, 0, -25), g, METAL, "WingL")
	b:ball(v(0.8, 1.7, 0.8), cf(1.6, 2.7, 0) * ang(0, 0, 25), g, METAL, "WingR")
	b:feet(0.7, 1.1, d)
end

function D.VoidMonster(b)
	local c, p = rgb(16, 10, 30), rgb(150, 60, 255)
	b:ball(v(3.4, 4.2, 3), v(0, 3.8, 0), c)
	b:spike(2.4, 2, cf(0, 2.2, 0) * ang(180, 0, 0), c)
	b:ball(v(1.5, 1.5, 0.6), v(0, 4.4, -1.35), p, NEON, "Eye")
	b:ball(v(0.5, 1.2, 0.4), v(0, 4.4, -1.6), c, nil, "Eye")
	b:box(v(1.8, 0.7, 0.3), v(0, 3, -1.45), p, NEON)
	for i = -1, 1 do
		b:spike(0.4, 0.5, cf(i * 0.55, 2.7, -1.65), c)
	end
	for _, s in { -1, 1 } do
		b:spike(0.8, 2.2, cf(s * 1.1, 5.2, 0) * ang(0, 0, s * -30), c)
		b:ball(v(0.8, 2.6, 0.8), cf(s * 2.2, 3.4, -0.4) * ang(0, 0, s * 25), c, nil, if s < 0 then "WingL" else "WingR")
	end
	b:orbit(5, 2.9, 3.8, 0.45, p, NEON, true)
end

local function drake(b, c, belly, glow, wing, mat)
	b:ball(v(2.4, 2.4, 3.8), v(0, 2.8, 0.3), c, mat)
	b:ball(v(1.7, 1.6, 2.8), v(0, 2.3, -0.1), belly)
	b:head(0, 3.5, -1.3)
	b:cyl(1.1, 1.7, cf(0, 4, -1.7) * ang(-30, 0, 0), c, mat)
	b:ball(v(1.7, 1.4, 2.2), v(0, 4.9, -2.4), c, mat)
	b:ball(v(1.25, 0.8, 1.3), v(0, 4.75, -3.3), c, mat)
	b:ball(v(1.1, 0.35, 1.2), v(0, 4.35, -3.15), belly)
	for _, s in { -1, 1 } do
		b:ball(v(0.14, 0.12, 0.12), v(s * 0.25, 4.98, -3.86), BLACK)
		b:ball(v(0.75, 0.25, 0.45), cf(s * 0.52, 5.52, -2.95) * ang(0, 0, s * 20), shade(c, -0.25), mat)
	end
	b:eyes(5.2, -3.05, 0.55, 0.42, glow)
	for _, s in { -1, 1 } do
		b:spike(0.45, 1.3, cf(s * 0.5, 5.4, -1.9) * ang(40, 0, s * -12), glow, NEON)
	end
	b:body()
	b:legs(0.8, 1.1, 0.75, 1.9, c, mat)
	b:ball(v(2.3, 2.5, 1.9), v(0, 3.1, -0.8), c, mat)
	for i = 0, 2 do
		b:ball(v(1.3, 0.7, 0.8), cf(0, 3.5 - i * 0.5, -1.55 + i * 0.12) * ang(-15 + i * 12, 0, 0), belly)
		b:spike(0.45, 0.8, cf(0, 3.9 - i * 0.1, 0.1 + i * 0.75) * ang(35, 0, 0), glow, NEON)
	end
	b:wings(3.9, 0.3, 0.8, 2.6, wing, nil, glow)
	b:cyl(0.7, 2.6, cf(0, 2.7, 3) * ang(70, 0, 0), c, mat, "Tail")
	b:spike(0.8, 1.1, cf(0, 3.1, 4.1) * ang(65, 0, 0), glow, NEON, "Tail")
end

function D.ThunderDrake(b)
	drake(b, rgb(45, 75, 160), rgb(200, 220, 255), rgb(255, 235, 70), rgb(80, 130, 230), nil)
end

---------------------------------------------------------------- MYTHICAL
function D.GalaxyCreature(b)
	local c = rgb(45, 25, 110)
	b:ball(v(3.6, 3.6, 3.6), v(0, 4, 0), c)
	b:ball(v(3.7, 1.1, 3.7), cf(0, 4.4, 0) * ang(15, 0, 20), rgb(210, 80, 220), nil, nil, 0.15)
	b:eyes(4.2, -1.75, 0.7, 0.7, rgb(170, 240, 255))
	-- кольцо планеты из сегментов
	for i = 1, 10 do
		b:box(v(1.9, 0.15, 0.8), cf(0, 4, 0) * ang(18, 0, 10) * ang(0, i * 36, 0) * cf(0, 0, -2.9), if i % 2 == 0 then rgb(255, 170, 230) else rgb(130, 160, 255), NEON, "Orbit")
	end
	b:ball(v(0.8, 0.8, 0.8), v(2.6, 6, 0), rgb(255, 230, 130), NEON, "Tail")
	b:ball(v(0.5, 0.5, 0.5), v(-2.3, 6.2, 0.6), rgb(130, 255, 230), NEON, "Tail")
	b:ball(v(1, 0.7, 1), v(0, 1.4, 0), rgb(130, 160, 255), NEON, "Tail")
end

function D.AncientEntity(b)
	local st, gl = rgb(120, 125, 110), rgb(80, 255, 200)
	b:box(v(2.8, 3.6, 2), v(0, 4.4, 0), st)
	b:box(v(3.5, 0.8, 2.6), v(0, 6.4, 0), rgb(145, 150, 130))
	b:box(v(2.2, 0.7, 1.7), v(0, 7.1, 0), st)
	b:box(v(0.7, 0.3, 0.2), v(-0.6, 5.2, -1), gl, NEON, "Eye")
	b:box(v(0.7, 0.3, 0.2), v(0.6, 5.2, -1), gl, NEON, "Eye")
	b:box(v(0.4, 1.3, 0.35), v(0, 4.4, -1.05), rgb(145, 150, 130))
	b:box(v(1.4, 0.25, 0.2), v(0, 3.3, -1), gl, NEON)
	b:box(v(1.5, 1, 1.3), v(0, 1.8, 0), st)
	b:box(v(1.1, 2.4, 1.2), v(-2.8, 4, -0.3), st, nil, "WingL")
	b:box(v(1.15, 0.3, 1.25), v(-2.8, 4.2, -0.3), gl, NEON, "WingL")
	b:box(v(1.1, 2.4, 1.2), v(2.8, 4, -0.3), st, nil, "WingR")
	b:box(v(1.15, 0.3, 1.25), v(2.8, 4.2, -0.3), gl, NEON, "WingR")
	b:orbit(4, 2.6, 1.4, 0.55, st, Enum.Material.SmoothPlastic, true)
	b:ball(v(0.7, 0.7, 0.7), v(0, 8, 0), gl, NEON, "Tail")
end

function D.PhoenixPrime(b)
	local r, o, y = rgb(235, 50, 40), rgb(255, 130, 30), rgb(255, 230, 90)
	b:ball(v(2.2, 2.8, 3), v(0, 3.4, 0), r)
	b:ball(v(1.5, 1.8, 1.2), v(0, 3.2, -1), o, NEON)
	b:head(0, 4.5, -0.6)
	b:ball(v(1.6, 1.6, 1.7), v(0, 5.2, -1), r)
	b:eyes(5.4, -1.75, 0.42, 0.42, y)
	b:spike(0.5, 0.9, cf(0, 5.1, -1.7) * ang(-95, 0, 0), y)
	b:body()
	for i = -1, 1 do
		b:spike(0.45, 1.5, cf(i * 0.35, 5.8, -0.8) * ang(20, 0, i * -20), y, NEON)
		b:box(v(0.6, 0.15, 3.4), cf(i * 0.7, 2.4, 2.8) * ang(20, i * 16, 0), if i == 0 then y else o, NEON, "Tail")
	end
	b:wings(3.9, 0, 0.8, 3, r, nil, o)
	for _, s in { -1, 1 } do
		b:box(v(2.2, 0.18, 0.7), cf(s * 3.4, 4.5, 1.2) * ang(0, s * -25, s * 25), y, NEON, if s < 0 then "WingL" else "WingR")
		b:cyl(0.25, 1.9, v(s * 0.5, 1, 0), y)
	end
	b:orbit(4, 2.6, 2, 0.35, y, NEON)
end

---------------------------------------------------------------- SECRET
function D.Unknown001(b)
	local k, r = rgb(12, 12, 16), rgb(255, 30, 50)
	b:box(v(2.4, 3.2, 1.6), v(0, 4, 0), k)
	b:head(0, 5.7, 0)
	b:box(v(2, 1.9, 1.9), cf(0.15, 6.7, 0) * ang(0, 0, 7), k)
	b:box(v(1.5, 0.35, 0.2), cf(0.15, 6.9, -1) * ang(0, 0, 7), r, NEON, "HeadEye")
	b:body()
	b:box(v(0.7, 3.6, 0.7), cf(-1.7, 3.6, -0.2) * ang(0, 0, -6), k, nil, "WingL")
	b:box(v(0.7, 3.6, 0.7), cf(1.7, 3.6, -0.2) * ang(0, 0, 6), k, nil, "WingR")
	b:box(v(0.8, 2.4, 0.8), v(-0.65, 1.2, 0), k, nil, "Leg1")
	b:box(v(0.8, 2.4, 0.8), v(0.65, 1.2, 0), k, nil, "Leg2")
	-- «сломанные пиксели»
	b:box(v(0.8, 0.4, 1.7), v(1.4, 4.9, 0), r, NEON, "Tail")
	b:box(v(0.6, 0.3, 1.7), v(-1.3, 3.2, 0.1), rgb(0, 255, 230), NEON, "Tail")
	b:box(v(0.9, 0.25, 2), v(-0.8, 6.2, 0), WHITE, NEON, "Tail")
	b:orbit(6, 2.6, 4.5, 0.4, k, Enum.Material.SmoothPlastic, true)
end

function D.TheObserver(b)
	local w, g = rgb(235, 235, 245), rgb(255, 195, 60)
	b:ball(v(3.8, 3.8, 3.8), v(0, 4.6, 0), w)
	b:ball(v(2.4, 2.4, 0.9), v(0, 4.6, -1.6), g, NEON, "Eye")
	b:ball(v(0.7, 2, 0.6), v(0, 4.6, -1.95), BLACK, nil, "Eye")
	b:add("wedge", v(4.1, 1.2, 2.2), cf(0, 6.2, -0.7), rgb(70, 60, 95))
	for i = 1, 6 do
		local at = cf(0, 4.6, 0.3) * ang(0, 0, i * 60 + 30) * cf(0, 3, 0)
		b:ball(v(0.9, 0.9, 0.9), at, w, nil, "Tail")
		b:ball(v(0.45, 0.45, 0.3), at * cf(0, 0, -0.38), rgb(255, 60, 70), NEON, "Tail")
	end
	for i = 1, 8 do
		b:box(v(1.6, 0.25, 0.25), cf(0, 1.8, 0) * ang(0, i * 45, 0) * cf(0, 0, -1.9), g, NEON, "Orbit")
	end
	b:spike(1.4, 2, cf(0, 2.8, 0) * ang(180, 0, 0), rgb(70, 60, 95))
end

---------------------------------------------------------------- ГИБРИДЫ
function D.ElectricBlob(b)
	local y = rgb(255, 235, 60)
	b:slime(3.5, 3.1, rgb(70, 160, 255), nil, 0.1)
	b:eyes(1.9, -1.5, 0.62, 0.75, y)
	b:mouth(1.1, -1.65, 0.8)
	for _, s in { -1, 1 } do
		b:box(v(0.3, 1.1, 0.25), cf(s * 0.7, 3.4, 0) * ang(0, 0, s * -35), y, NEON, "Tail")
		b:box(v(0.3, 1.1, 0.25), cf(s * 1, 4.2, 0) * ang(0, 0, s * 25), y, NEON, "Tail")
	end
	b:orbit(4, 2.4, 1.6, 0.35, y, NEON, true)
end

function D.CrystalShadow(b)
	cat(b, rgb(35, 28, 70), rgb(90, 235, 255), rgb(90, 235, 255), rgb(200, 130, 255))
	for i = 0, 2 do
		b:spike(0.7, 1.6 - i * 0.25, cf(0, 2.5, -0.3 + i * 0.8) * ang(18, 45, 0), if i == 1 then rgb(200, 130, 255) else rgb(90, 235, 255), NEON)
	end
end

function D.GlacierKraken(b)
	local c, i2 = rgb(84, 158, 230), rgb(205, 245, 255)
	b:ball(v(3.6, 3.9, 3.4), v(0, 4.5, 0), c)
	b:ball(v(3.7, 1.5, 3.5), v(0, 5.75, 0), i2)
	for i = 0, 6 do
		local a = i / 7 * math.pi * 2
		b:spike(0.42, 0.7, cf(math.cos(a) * 1.55, 5.45, math.sin(a) * 1.5) * ang(180, 0, 0), i2)
	end
	for i = 0, 4 do
		b:gem(0.8, 1.9 - math.abs(i - 2) * 0.35, cf((i - 2) * 0.62, 6.2 - math.abs(i - 2) * 0.16, 0) * ang(0, 45, 0) * ang(0, 0, (i - 2) * -13), if i % 2 == 0 then rgb(170, 235, 255) else i2, if i % 2 == 0 then GLASS else NEON)
	end
	b:eyes(4.5, -1.6, 0.78, 0.9, rgb(130, 240, 255))
	b:mouth(3.4, -1.55, 0.9)
	for _, s in { -1, 1 } do
		b:ball(v(1.1, 0.3, 0.35), cf(s * 0.8, 5.15, -1.6) * ang(0, 0, s * 16), i2)
	end
	b:tentacles(8, 1.05, 3.1, 2.9, 0.85, c, i2)
end

function D.ToxicShroom(b)
	local g = rgb(170, 255, 60)
	b:cyl(2.2, 2.6, v(0, 1.7, 0), rgb(205, 215, 170))
	b:ball(v(5, 2.6, 5), v(0, 3.7, 0), rgb(110, 50, 140))
	b:cyl(4.4, 0.3, v(0, 3, 0), g, NEON)
	for i = 1, 5 do
		local a = i / 5 * math.pi * 2
		b:ball(v(0.9, 0.9, 0.9), v(math.cos(a) * 1.8, 4.2, math.sin(a) * 1.8), g, NEON)
	end
	b:ball(v(1.2, 0.5, 1.2), v(0, 4.9, 0), g, NEON)
	b:eyes(2, -1.1, 0.5, 0.6, g)
	b:box(v(1, 0.25, 0.2), v(0, 1.3, -1.1), BLACK)
	b:feet(0.7, 0.9, rgb(170, 180, 130))
	b:orbit(4, 2.8, 2, 0.3, g, NEON)
end

function D.SlimeKing(b)
	local c = rgb(50, 225, 170)
	b:slime(4.6, 4, c, nil, 0.1)
	b:eyes(2.5, -2, 0.85, 0.9)
	b:mouth(1.5, -2.2, 1.3)
	b:cyl(2.2, 0.5, v(0, 4.1, 0), rgb(255, 200, 40), METAL)
	for i = 1, 5 do
		b:spike(0.6, 0.9, cf(0, 4.3, 0) * ang(0, i * 72, 0) * cf(0, 0, -0.85), rgb(255, 200, 40), METAL)
	end
	b:box(v(4.7, 0.16, 4.5), v(0, 1, 0), rgb(0, 255, 230), NEON, nil, 0.3)
	b:slime(1.3, 1.1, rgb(110, 230, 100))
	b:ball(v(1.3, 1, 1.3), v(2.7, 0.5, -0.6), rgb(110, 230, 100), nil, "Leg1")
	b:ball(v(1.1, 0.9, 1.1), v(-2.7, 0.45, -0.3), rgb(110, 230, 100), nil, "Leg2")
end

function D.BugByte(b)
	local m, m2, r, g = rgb(84, 96, 126), rgb(122, 134, 168), rgb(255, 80, 70), rgb(80, 255, 130)
	b:ball(v(2.6, 1.7, 3.4), v(0, 1.5, 0.3), shade(m, -0.3))
	for _, s in { -1, 1 } do
		limbs(b, if s < 0 then "WingL" else "WingR", v(s * 0.2, 2.2, -0.8), function()
			b:ball(v(1.6, 2, 3.4), cf(s * 0.72, 1.75, 0.5) * ang(0, s * -7, s * 8), m, METAL)
			for i = 0, 2 do
				b:ball(v(0.42, 0.2, 0.42), cf(s * (0.75 + i % 2 * 0.3), 2.68 - i % 2 * 0.12, -0.2 + i * 0.7) * ang(0, 0, s * -20), g, NEON)
			end
		end)
		for k = -1, 1 do
			b:insect(if (k + s) % 2 == 0 then "Leg1" else "Leg2", v(s * 1, 1.2, k * 0.9 + 0.2), v(s * 2.4, 0.08, k * 1.35 + 0.2), 0.4, 0.3, m2, r, METAL)
		end
	end
	b:ball(v(0.3, 0.3, 3.2), v(0, 2.6, 0.5), r, NEON)
	b:head(0, 1.5, -1.2)
	b:ball(v(2, 1.7, 1.6), v(0, 1.7, -1.8), m2, METAL)
	b:ball(v(1.6, 0.95, 0.7), v(0, 1.75, -2.35), BLACK)
	for _, s in { -1, 1 } do
		b:box(v(0.4, 0.46, 0.14), v(s * 0.38, 1.8, -2.7), g, NEON, "HeadEye")
		b:bone(v(s * 0.45, 2.4, -1.9), v(s * 0.95, 3.3, -2.3), 0.15, r, NEON)
		b:ball(v(0.36, 0.36, 0.36), v(s * 0.98, 3.4, -2.33), r, NEON)
		b:spike(0.28, 0.55, cf(s * 0.45, 1.1, -2.3) * ang(-110, s * -14, 0), r, NEON)
	end
	b:body()
end

function D.NightWatcher(b)
	b:ball(v(2.7, 2.7, 2.7), v(0, 3.4, 0), rgb(240, 230, 250))
	b:ball(v(1.6, 1.6, 0.6), v(0, 3.4, -1.15), rgb(190, 60, 255), NEON, "Eye")
	b:ball(v(0.4, 1.3, 0.4), v(0, 3.4, -1.4), BLACK, nil, "Eye")
	b:add("wedge", v(2.9, 0.9, 1.6), cf(0, 4.5, -0.5), rgb(70, 45, 120))
	b:spike(0.8, 1.4, cf(-0.9, 4.4, 0.1) * ang(0, 0, 20), rgb(70, 45, 120))
	b:spike(0.8, 1.4, cf(0.9, 4.4, 0.1) * ang(0, 0, -20), rgb(70, 45, 120))
	b:wings(3.6, 0.3, 1.1, 2.1, rgb(70, 45, 120), nil, rgb(150, 80, 230))
	b:cyl(0.25, 1.4, v(0, 1.6, 0.3), rgb(230, 110, 140), nil, "Tail")
end

function D.MechaCrab(b)
	local g, dk, m, red = rgb(228, 172, 62), rgb(66, 72, 100), rgb(110, 118, 150), rgb(255, 80, 60)
	b:ball(v(4.8, 2.1, 3.5), v(0, 2.2, 0), dk, METAL)
	b:box(v(4.1, 0.8, 2.9), v(0, 2.2, 0), m, METAL)
	b:add("cyl", v(2.7, 0.5, 2.7), v(0, 3.2, 0.2), g, METAL)
	b:add("cyl", v(2, 0.7, 2), v(0, 3.3, 0.2), dk, METAL)
	b:ball(v(1.6, 1.3, 1.6), v(0, 3.6, 0.2), rgb(120, 255, 220), NEON)
	b:box(v(2.6, 0.75, 0.3), v(0, 2.5, -1.6), BLACK)
	for _, s in { -1, 1 } do
		b:box(v(0.8, 0.4, 0.16), cf(s * 0.65, 2.5, -1.78) * ang(0, 0, s * 10), red, NEON, "Eye")
		limbs(b, if s < 0 then "WingL" else "WingR", v(s * 2, 2.4, -0.6), function()
			b:ball(v(1.1, 1.1, 1.1), v(s * 2.2, 2.4, -0.7), dk, METAL)
			b:bone(v(s * 2.2, 2.4, -0.7), v(s * 3.1, 2.8, -1.4), 0.8, g, METAL)
			b:ball(v(1.7, 1.5, 1.7), v(s * 3.2, 2.9, -1.8), g, METAL)
			b:ball(v(0.6, 0.6, 0.5), v(s * 3.2, 2.9, -2.6), red, NEON)
			for _, q in { -1, 1 } do
				b:bone(v(s * 3.2 + q * 0.55, 2.9, -2.1), v(s * 3.2 + q * 0.95, 2.9, -3), 0.6, dk, METAL)
				b:bone(v(s * 3.2 + q * 0.95, 2.9, -3), v(s * 3.2 + q * 0.3, 2.9, -3.8), 0.45, g, METAL)
			end
		end)
		for k = 0, 2 do
			b:insect(if (k + s) % 2 == 0 then "Leg1" else "Leg2", v(s * 1.8, 1.9, k * 0.8 - 0.4), v(s * 3.3, 0.1, k * 1.35 - 0.7), 0.6, 0.5, g, nil, METAL)
		end
		b:cyl(0.6, 1.3, cf(s * 1.4, 3.5, 1.1) * ang(24, 0, s * -14), dk, METAL)
		b:cyl(0.42, 0.24, cf(s * 1.54, 4.08, 1.38) * ang(24, 0, s * -14), rgb(255, 170, 60), NEON)
	end
end

function D.MagmaPlasma(b)
	golem(b, rgb(56, 36, 68), rgb(84, 54, 100), rgb(255, 104, 34), rgb(255, 60, 220), rgb(150, 245, 255))
	b:orbit(5, 3.2, 3.4, 0.5, rgb(255, 60, 220), NEON)
end

function D.GoldenDrake(b)
	drake(b, rgb(255, 200, 50), rgb(255, 240, 190), rgb(90, 220, 255), rgb(235, 160, 30), METAL)
	b:orbit(4, 3, 1.6, 0.5, rgb(255, 215, 80), METAL)
end

function D.CosmicHorror(b)
	local c, c2, m = rgb(34, 18, 74), rgb(84, 44, 164), rgb(214, 84, 230)
	b:ball(v(4.4, 4, 4.1), v(0, 5.1, 0), c)
	b:ball(v(3.5, 2.2, 3.4), v(0, 3.8, 0), c2)
	b:ball(v(1.7, 1.75, 0.8), v(0, 5.2, -1.85), rgb(120, 230, 255), NEON, "Eye")
	b:ball(v(0.5, 1.25, 0.5), v(0, 5.2, -2.15), BLACK, nil, "Eye")
	b:ball(v(0.3, 0.34, 0.2), v(-0.35, 5.7, -2.2), WHITE, nil, "Eye")
	for i, e in { v(-1.35, 6, -1.35), v(1.35, 6, -1.35), v(-1.5, 4.7, -1.35), v(1.5, 4.7, -1.35), v(0, 6.6, -1.3) } do
		b:ball(v(0.68, 0.7, 0.45), e, if i % 2 == 0 then rgb(255, 120, 230) else rgb(255, 225, 120), NEON, "Eye")
		b:ball(v(0.2, 0.44, 0.26), e + v(0, 0, -0.2), BLACK, nil, "Eye")
	end
	b:ball(v(1.9, 0.6, 0.6), v(0, 3.8, -1.55), rgb(14, 6, 30))
	for i = -2, 2 do
		b:spike(0.26, 0.5, cf(i * 0.34, 4.02, -1.78) * ang(180, 0, 0), WHITE)
	end
	for i, q in { { -1.6, 5.7, 1 }, { 1.2, 6.4, 0.9 }, { 0.3, 6.9, 0.3 }, { -1, 6.4, 0.8 }, { 1.9, 5.2, 0.6 } } do
		b:ball(v(0.24, 0.24, 0.24), v(q[1], q[2], q[3]), if i % 2 == 0 then WHITE else rgb(255, 230, 130), NEON)
	end
	b:tentacles(8, 1.2, 3.5, 3.2, 0.85, c2, c, m)
	for _, s in { -1, 1 } do
		b:spike(0.9, 1.4, cf(s * 1.4, 6.4, 0) * ang(0, 0, s * -36), c2)
		b:spike(0.6, 1.4, cf(s * 2.1, 7.2, 0) * ang(0, 0, s * -8), m, NEON)
	end
	b:orbit(6, 3.4, 5, 0.4, rgb(255, 230, 130), NEON)
end

function D.Singularity(b)
	local h = rgb(255, 150, 40)
	b:ball(v(3.4, 3.4, 3.4), v(0, 4.5, 0), rgb(4, 3, 8))
	b:ball(v(3.8, 3.8, 3.2), v(0, 4.5, 0.35), rgb(255, 225, 150), NEON)
	b:eyes(4.7, -1.6, 0.65, 0.5, WHITE)
	for i = 1, 12 do
		b:box(v(1.8, 0.14, 1.3), cf(0, 4.5, 0) * ang(12, 0, -14) * ang(0, i * 30, 0) * cf(0, 0, -3.1), if i % 3 == 0 then rgb(255, 235, 170) else h, NEON, "Orbit")
	end
	b:spike(0.9, 2.2, cf(0, 6.1, 0), rgb(80, 255, 200), NEON, "Tail")
	b:spike(0.9, 2.2, cf(0, 2.9, 0) * ang(180, 0, 0), rgb(80, 255, 200), NEON, "Tail")
end

---------------------------------------------------------------- ОБНОВЛЕНИЕ: НОВЫЕ ВИДЫ
function D.WiggleWorm(b)
	local a, k = rgb(255, 150, 170), rgb(255, 205, 120)
	for i = 0, 4 do
		local d = 1.7 - i * 0.18
		b:ball(v(d, d, d), v(math.sin(i * 1.3) * 0.6, d / 2 + (if i == 2 then 0.7 else 0), -0.4 + i * 1.05), if i % 2 == 0 then a else k, nil, if i == 4 then "Tail" elseif i % 2 == 0 then "Leg1" else "Leg2")
	end
	b:head(0, 1, -0.6)
	b:ball(v(2, 1.9, 1.8), v(0, 1.7, -1.4), a)
	b:eyes(2, -2.2, 0.45, 0.55)
	b:mouth(1.4, -2.25, 0.6)
	b:box(v(1.3, 0.12, 1.3), v(0, 2.75, -1.3), BLACK)
	b:cyl(0.95, 0.4, v(0, 2.6, -1.3), BLACK)
	b:box(v(0.1, 0.7, 0.1), v(0.6, 2.4, -1.75), rgb(255, 210, 60))
	b:body()
end

function D.WaxBuddy(b)
	local w = rgb(250, 240, 215)
	b:cyl(2.6, 0.3, v(0, 0.15, 0), rgb(200, 150, 70), METAL)
	b:cyl(1.9, 2.6, v(0, 1.5, 0), w)
	b:ball(v(1.9, 0.6, 1.9), v(0, 2.8, 0), rgb(255, 250, 230))
	for i, h in { 1.4, 0.9, 1.7, 1.1 } do
		local a = i * 1.7
		b:ball(v(0.45, h, 0.45), v(math.cos(a) * 0.92, 2.7 - h / 2, math.sin(a) * 0.92), rgb(255, 250, 230))
	end
	b:eyes(1.9, -0.92, 0.4, 0.5)
	b:mouth(1.3, -0.96, 0.45)
	b:cyl(0.12, 0.5, v(0, 3.2, 0), BLACK)
	b:ball(v(0.75, 1.3, 0.75), v(0, 3.9, 0), rgb(255, 150, 40), NEON, "Tail")
	b:ball(v(0.4, 0.7, 0.4), v(0, 3.7, -0.2), rgb(255, 245, 150), NEON, "Tail")
	b:add("cyl", v(1, 0.25, 1), cf(1.5, 0.7, 0) * ang(90, 0, 0), rgb(200, 150, 70), METAL)
end

function D.PixelChick(b)
	local y, o = rgb(255, 220, 60), rgb(255, 140, 40)
	b:box(v(2.2, 1.8, 2.4), v(0, 1.6, 0.2), y)
	b:box(v(0.8, 0.8, 0.8), v(0, 2.3, 1.6), rgb(255, 240, 140), nil, "Tail")
	for _, s in { -1, 1 } do
		b:box(v(0.35, 1.1, 1.4), v(s * 1.25, 1.6, 0.3), rgb(245, 190, 40), nil, if s < 0 then "WingL" else "WingR")
		b:box(v(0.3, 0.7, 0.3), v(s * 0.55, 0.4, 0.1), o, nil, if s < 0 then "Leg1" else "Leg2")
		b:box(v(0.7, 0.2, 0.9), v(s * 0.55, 0.1, -0.2), o, nil, if s < 0 then "Leg1" else "Leg2")
	end
	b:head(0, 2.4, -0.5)
	b:box(v(1.8, 1.6, 1.6), v(0, 3.1, -0.7), y)
	b:box(v(0.4, 0.5, 0.1), v(-0.5, 3.3, -1.54), BLACK, nil, "HeadEye")
	b:box(v(0.4, 0.5, 0.1), v(0.5, 3.3, -1.54), BLACK, nil, "HeadEye")
	b:box(v(0.7, 0.35, 0.6), v(0, 2.8, -1.7), o)
	for i = 0, 2 do
		b:box(v(0.35, 0.4 + i * 0.25, 0.35), v(0, 4.1 + i * 0.1, -0.9 + i * 0.35), rgb(255, 90, 80))
	end
	b:body()
end

function D.CactusCub(b)
	local c, d = rgb(90, 185, 95), rgb(60, 145, 75)
	b:cyl(2.4, 0.9, v(0, 0.45, 0), rgb(205, 115, 70))
	b:ball(v(2.3, 3.6, 2.2), v(0, 2.3, 0), c)
	for i = 0, 5 do
		b:box(v(0.16, 2.6, 0.16), cf(0, 2.3, 0) * ang(0, i * 60 + 30, 0) * cf(0, 0, -1.08), d)
	end
	b:eyes(2.8, -1, 0.45, 0.55)
	b:mouth(2.2, -1.08, 0.5)
	for _, s in { -1, 1 } do
		local n = if s < 0 then "WingL" else "WingR"
		b:ball(v(1.4, 0.8, 0.8), v(s * 1.5, 2.1, 0), c, nil, n)
		b:ball(v(0.8, 1.5, 0.8), v(s * 2, 2.7, 0), c, nil, n)
		b:ball(v(0.7, 0.5, 0.7), v(s * 2, 3.5, 0), rgb(255, 120, 170), nil, n)
	end
	for i = 1, 5 do
		b:ball(v(0.55, 0.3, 0.9), cf(0, 4.1, 0) * ang(-20, i * 72, 0) * cf(0, 0, -0.45), rgb(255, 90, 160))
	end
	b:ball(v(0.5, 0.5, 0.5), v(0, 4.25, 0), rgb(255, 220, 70))
end

function D.RocketDuck(b)
	local w, r = rgb(250, 250, 255), rgb(240, 70, 70)
	b:ball(v(2.2, 2, 3.2), v(0, 2.2, 0.1), w)
	b:spike(0.9, 0.9, cf(0, 2.6, 1.4) * ang(60, 0, 0), w, nil, "Tail")
	for _, s in { -1, 1 } do
		b:add("cyl", v(0.9, 2.2, 0.9), cf(s * 1.3, 2.4, 0.4) * ang(90, 0, 0), r, METAL)
		b:ball(v(0.9, 0.9, 1), v(s * 1.3, 2.4, -0.8), rgb(255, 215, 70), METAL)
		b:ball(v(0.75, 0.75, 1.6), v(s * 1.3, 2.4, 2), rgb(255, 160, 40), NEON, "Tail")
		b:ball(v(0.4, 0.4, 0.9), v(s * 1.3, 2.4, 2.1), rgb(255, 250, 180), NEON, "Tail")
		b:box(v(0.6, 0.2, 0.9), v(s * 0.5, 1, -0.2), rgb(255, 150, 40), nil, if s < 0 then "Leg1" else "Leg2")
	end
	b:head(0, 2.8, -1)
	b:ball(v(1.7, 1.7, 1.7), v(0, 3.6, -1.2), w)
	b:ball(v(0.9, 0.3, 1.2), v(0, 3.3, -2.3), rgb(255, 170, 40))
	b:eyes(3.9, -1.95, 0.42, 0.42)
	b:cyl(1.75, 0.35, cf(0, 4, -1.15) * ang(10, 0, 0), rgb(120, 80, 60))
	for _, s in { -1, 1 } do
		b:add("cyl", v(0.6, 0.25, 0.6), cf(s * 0.36, 4.3, -1.85) * ang(70, 0, 0), rgb(110, 230, 255), NEON)
	end
	b:body()
end

function D.BoomBot(b)
	local c, k = rgb(235, 70, 130), rgb(40, 42, 62)
	b:box(v(3.6, 2.2, 1.4), v(0, 2.1, 0), c)
	b:box(v(3.7, 0.3, 1.5), v(0, 3.1, 0), k)
	for _, s in { -1, 1 } do
		b:add("cyl", v(1.4, 0.3, 1.4), cf(s * 1.05, 1.9, -0.7) * ang(90, 0, 0), k)
		b:add("cyl", v(1.05, 0.36, 1.05), cf(s * 1.05, 1.9, -0.72) * ang(90, 0, 0), rgb(255, 220, 80), NEON, "Eye")
		b:add("cyl", v(0.5, 0.42, 0.5), cf(s * 1.05, 1.9, -0.75) * ang(90, 0, 0), BLACK, nil, "Eye")
		b:box(v(0.5, 1, 0.6), v(s * 0.9, 0.5, 0), k, nil, if s < 0 then "Leg1" else "Leg2")
		b:box(v(0.3, 1, 0.3), v(s * 1.5, 3.7, 0), k)
		b:ball(v(0.9, 0.9, 0.9), v(s * 2.2, 1.7, 0), k, nil, if s < 0 then "WingL" else "WingR")
	end
	b:box(v(3.3, 0.3, 0.3), v(0, 4.2, 0), k)
	for i = -1, 1 do
		b:box(v(0.18, 0.4 + (1 - math.abs(i)) * 0.4, 0.1), v(i * 0.25, 1.9, -0.72), rgb(90, 255, 230), NEON)
	end
	b:box(v(0.9, 0.18, 0.1), v(0, 1.25, -0.72), WHITE)
	b:cyl(0.1, 1.6, cf(1.2, 4.8, 0.3) * ang(0, 0, -20), rgb(200, 205, 225), METAL, "Tail")
	b:ball(v(0.35, 0.35, 0.35), v(1.5, 5.6, 0.3), rgb(255, 80, 80), NEON, "Tail")
end

function D.LavaTurtle(b)
	local rock, l, s2 = rgb(70, 50, 52), rgb(255, 105, 25), rgb(150, 85, 55)
	b:ball(v(4, 2.9, 4.4), v(0, 1.7, 0.2), rock)
	b:cyl(4.1, 0.35, v(0, 1.35, 0.2), l, NEON)
	for i = 0, 5 do
		b:box(v(1, 0.3, 1), cf(0, 1.7, 0.2) * ang(0, i * 60, 0) * cf(0, 0.85, -1.35) * ang(-38, 0, 0), l, NEON)
	end
	b:cyl(1.5, 1, v(0, 3.1, 0.2), rock)
	b:cyl(1, 0.3, v(0, 3.6, 0.2), l, NEON)
	b:ball(v(0.6, 0.8, 0.6), v(0.1, 4.1, 0.2), rgb(255, 200, 60), NEON, "Tail")
	for _, x in { -1, 1 } do
		b:ball(v(1.2, 1, 1.4), v(x * 1.7, 0.5, -1.2), s2, nil, if x < 0 then "Leg1" else "Leg2")
		b:ball(v(1.2, 1, 1.4), v(x * 1.7, 0.5, 1.5), s2, nil, if x < 0 then "Leg2" else "Leg1")
	end
	b:head(0, 1.4, -1.9)
	b:ball(v(1.7, 1.5, 1.8), v(0, 1.8, -2.7), s2)
	b:eyes(2.1, -3.45, 0.42, 0.45, rgb(255, 230, 90))
	b:box(v(0.9, 0.14, 0.2), v(0, 1.45, -3.5), BLACK)
	b:body()
end

function D.NeonSpider(b)
	local k, k2, a, p = rgb(32, 30, 56), rgb(56, 52, 96), rgb(0, 255, 200), rgb(255, 60, 200)
	b:ball(v(3, 2.8, 3.4), v(0, 2.6, 1.6), k)
	-- светящийся узор на брюшке
	for i = 0, 2 do
		b:ball(v(1.5 - i * 0.35, 0.32, 0.5), cf(0, 3.75 - i * i * 0.18, 0.9 + i * 0.8) * ang(i * 24, 0, 0), if i == 1 then p else a, NEON)
	end
	b:ball(v(2.1, 1.7, 2), v(0, 2, -0.6), k2)
	b:ball(v(1.7, 1.4, 1.2), v(0, 2.05, -1.2), k)
	for _, s in { -1, 1 } do
		b:ball(v(0.62, 0.7, 0.4), v(s * 0.36, 2.2, -1.72), p, NEON, "Eye")
		b:ball(v(0.18, 0.2, 0.12), v(s * 0.36 - 0.1, 2.36, -1.92), WHITE, nil, "Eye")
		b:ball(v(0.34, 0.36, 0.3), v(s * 0.72, 2.5, -1.45), p, NEON, "Eye")
		b:ball(v(0.24, 0.26, 0.24), v(s * 0.3, 2.66, -1.5), a, NEON, "Eye")
		b:spike(0.26, 0.6, cf(s * 0.28, 1.6, -1.6) * ang(186, 0, 0), a, NEON)
		for i = 0, 3 do
			b:insect(if (i + (if s < 0 then 0 else 1)) % 2 == 0 then "Leg1" else "Leg2", v(s * 0.85, 2.1, -1 + i * 0.4), v(s * 3.1, 0.08, -2.4 + i * 1.65), 1.35, 0.36, k2, a)
		end
	end
end

function D.TideSeahorse(b)
	local c, f = rgb(60, 200, 200), rgb(255, 150, 110)
	b:ball(v(1.9, 2.6, 1.9), v(0, 3, 0), c)
	b:ball(v(1.2, 2, 0.8), v(0, 2.9, -0.75), rgb(215, 250, 235))
	-- закрученный хвост
	for i = 0, 6 do
		local a = i * 0.62
		local d = 1.15 - i * 0.12
		b:ball(v(d, d, d), v(0, 1.7 - math.sin(a) * (1.1 - i * 0.05), 0.7 - math.cos(a) * 0.9), if i % 2 == 0 then c else rgb(45, 165, 175), nil, "Tail")
	end
	for _, s in { -1, 1 } do
		b:box(v(1.2, 1.1, 0.12), cf(s * 1.3, 3.3, 0.4) * ang(0, s * 25, s * 20), f, nil, if s < 0 then "WingL" else "WingR", 0.1)
	end
	b:head(0, 4, -0.1)
	b:ball(v(1.5, 1.6, 1.7), v(0, 4.8, -0.3), c)
	b:cyl(0.55, 1.2, cf(0, 4.6, -1.5) * ang(90, 0, 0), c)
	b:cyl(0.7, 0.2, cf(0, 4.6, -2.1) * ang(90, 0, 0), f)
	b:eyes(5, -0.95, 0.5, 0.5)
	for i = 0, 3 do
		b:spike(0.4, 0.9, cf(0, 5.5 - i * 0.5, -0.2 + i * 0.3) * ang(15 + i * 28, 0, 0), f)
	end
	b:body()
	b:ball(v(0.5, 0.5, 0.5), v(1.3, 5.3, 0), rgb(200, 245, 255), GLASS, "Orbit", 0.3)
	b:ball(v(0.35, 0.35, 0.35), v(-1.5, 4, 0.5), rgb(200, 245, 255), GLASS, "Orbit", 0.3)
end

function D.ThornRex(b)
	local g, d, r, belly = rgb(76, 172, 74), rgb(48, 120, 62), rgb(236, 52, 104), rgb(206, 230, 136)
	b:ball(v(2.5, 2.7, 3.6), v(0, 3, 0.4), g)
	b:ball(v(1.9, 2.1, 2.4), v(0, 2.8, -0.3), belly)
	for _, s in { -1, 1 } do
		limbs(b, if s < 0 then "Leg1" else "Leg2", v(s * 0.95, 2.8, 0.6), function()
			b:ball(v(1.3, 2.2, 1.9), v(s * 1.05, 2.1, 0.7), g)
			b:bone(v(s * 1.1, 1.4, 1), v(s * 1.1, 0.4, 0.4), 0.7, d)
			b:ball(v(1.05, 0.55, 1.7), v(s * 1.1, 0.26, 0), d)
			for i = -1, 1 do
				b:spike(0.26, 0.4, cf(s * 1.1 + i * 0.32, 0.2, -0.65) * ang(-100, 0, 0), rgb(255, 235, 200))
			end
		end)
		limbs(b, if s < 0 then "WingL" else "WingR", v(s * 0.9, 3.2, -1), function()
			b:bone(v(s * 0.9, 3.3, -1), v(s * 1.05, 2.8, -1.6), 0.4, g)
			b:bone(v(s * 1.05, 2.8, -1.6), v(s * 0.95, 3, -2.1), 0.3, d)
		end)
	end
	limbs(b, "Tail", v(0, 3, 1.8), function()
		for i = 0, 4 do
			b:ball(v(1, 1, 1.15) * (1.5 - i * 0.24), v(0, 2.9 + i * i * 0.06, 2 + i * 0.75), if i % 2 == 0 then g else d)
		end
		b:ball(v(1.5, 0.2, 1.7), cf(0, 4.05, 5.5) * ang(-30, 0, 0), g)
	end)
	for i = 0, 3 do
		b:spike(0.5, 1, cf(0, 4.1 - i * 0.12, -0.6 + i * 0.75) * ang(24, 0, 0), rgb(255, 235, 200))
	end
	b:head(0, 4, -1)
	b:bone(v(0, 3.6, -0.6), v(0, 5, -1.3), 1.3, g)
	-- голова — цветок-мухоловка
	b:ball(v(2.6, 1.3, 2.9), cf(0, 5.5, -2.1) * ang(12, 0, 0), r)
	b:ball(v(2.2, 0.7, 2.5), cf(0, 5.15, -2.2) * ang(12, 0, 0), rgb(130, 20, 60))
	b:ball(v(2.3, 0.95, 2.5), cf(0, 4.25, -2) * ang(-10, 0, 0), r)
	b:ball(v(1.1, 0.4, 1.9), cf(0, 4.62, -2.4) * ang(-6, 0, 0), rgb(255, 140, 170))
	for _, s in { -1, 1 } do
		for i = 0, 2 do
			b:spike(0.3, 0.6, cf(s * (1 - i * 0.3), 5.05, -2.5 - i * 0.42) * ang(180, 0, 0), WHITE)
			b:spike(0.26, 0.5, cf(s * (0.95 - i * 0.28), 4.5, -2.3 - i * 0.4), WHITE)
		end
		b:ball(v(1.7, 0.25, 1), cf(s * 1.3, 5, -0.5) * ang(0, s * 30, s * 25), d)
		b:ball(v(1.5, 0.25, 0.9), cf(s * 0.9, 5.7, -0.3) * ang(0, s * 50, s * 50), g)
		b:ball(v(0.42, 0.24, 0.42), v(s * 0.75, 6, -1.7), rgb(255, 190, 210))
	end
	b:eyes(6.15, -2.75, 0.55, 0.55, rgb(255, 240, 90))
	b:body()
end

function D.PharaohScarab(b)
	local bl, g, t = rgb(35, 70, 176), rgb(255, 200, 60), rgb(50, 220, 200)
	b:ball(v(3.5, 1.9, 4.2), v(0, 1.8, 0.4), shade(bl, -0.3))
	for _, s in { -1, 1 } do
		limbs(b, if s < 0 then "WingL" else "WingR", v(s * 0.3, 2.6, -0.8), function()
			b:ball(v(2, 1.8, 4), cf(s * 0.95, 2.15, 0.7) * ang(0, s * -6, s * 6), rgb(50, 98, 224), METAL)
			b:ball(v(0.2, 0.3, 3), cf(s * 1.05, 2.98, 0.75) * ang(4, s * -6, 0), g, METAL)
			b:ball(v(0.5, 0.25, 0.5), v(s * 1.45, 2.72, 1.5), t, NEON)
			b:ball(v(0.4, 0.25, 0.4), v(s * 1.55, 2.68, 0.4), t, NEON)
		end)
		for k = -1, 1 do
			b:insect(if (k + s) % 2 == 0 then "Leg1" else "Leg2", v(s * 1.4, 1.5, k * 1.05 + 0.3), v(s * 2.9, 0.08, k * 1.6 + 0.2), 0.45, 0.42, g, nil, METAL)
		end
	end
	b:ball(v(2.7, 1.6, 1.6), v(0, 2.1, -0.9), bl)
	b:add("cyl", v(1.5, 0.35, 1.5), cf(0, 2.95, -0.7) * ang(-8, 0, 0), g, METAL)
	b:ball(v(1.1, 0.7, 1.1), v(0, 3.1, -0.72), rgb(255, 70, 70), NEON)
	b:head(0, 1.9, -1.5)
	b:ball(v(2, 1.9, 1.7), v(0, 2.2, -2), g, METAL)
	-- головной убор фараона: полосатый платок
	b:ball(v(2.4, 1.1, 1.8), v(0, 3, -1.8), bl)
	b:ball(v(2.3, 0.3, 1.6), v(0, 2.78, -2.05), g, METAL)
	for _, s in { -1, 1 } do
		for i = 0, 3 do
			b:ball(v(0.8, 0.62, 1), v(s * (1.08 + i * 0.07), 2.6 - i * 0.45, -1.75), if i % 2 == 0 then bl else g, if i % 2 == 0 then nil else METAL)
		end
	end
	b:spike(0.4, 1, cf(0, 3.3, -2.5) * ang(-8, 0, 0), t, NEON)
	b:eyes(2.35, -2.78, 0.46, 0.5, t)
	b:mouth(1.72, -2.72, 0.5)
	b:cyl(0.3, 0.8, v(0, 1.05, -2.5), bl)
	b:body()
end

function D.PhantomKnight(b)
	local a, a2, k, g, gold = rgb(128, 140, 178), rgb(168, 180, 216), rgb(26, 24, 44), rgb(90, 255, 190), rgb(255, 200, 70)
	b:ball(v(2.6, 2.4, 1.8), v(0, 4.1, 0), a, METAL)
	b:ball(v(1.9, 1.7, 1), v(0, 4.3, -0.55), a2, METAL)
	b:ball(v(0.8, 0.8, 0.4), v(0, 4.3, -1), g, NEON)
	b:cyl(1.9, 0.4, v(0, 3, 0), gold, METAL)
	b:ball(v(1.8, 1.4, 1.4), v(0, 2.7, 0), k)
	-- призрачный шлейф вместо ног
	for i = 0, 4 do
		b:ball(v(1.7 - i * 0.3, 1, 1.3 - i * 0.2), v(math.sin(i) * 0.25, 2.1 - i * 0.48, 0.15 + i * 0.25), g, NEON, "Tail", 0.25 + i * 0.12)
	end
	limbs(b, "Tail", v(0, 5, 0.8), function()
		for i = -1, 1 do
			b:ball(v(1.15, 3.9, 0.3), cf(i * 0.8, 3.3 - math.abs(i) * 0.15, 1.2) * ang(12, 0, i * 7), if i == 0 then rgb(130, 48, 156) else rgb(102, 36, 124))
		end
	end)
	for _, s in { -1, 1 } do
		limbs(b, if s < 0 then "WingL" else "WingR", v(s * 1.5, 4.8, 0), function()
			b:ball(v(1.5, 1.2, 1.5), v(s * 1.65, 4.95, 0), a, METAL)
			b:ball(v(1.56, 0.35, 1.56), v(s * 1.68, 4.7, 0), gold, METAL)
			b:gem(0.4, 0.9, cf(s * 1.9, 5.35, 0) * ang(0, 0, s * -35), a2, METAL)
			b:bone(v(s * 1.75, 4.5, 0), v(s * 2, 3.3, -0.6), 0.7, k)
			b:ball(v(0.95, 1.1, 0.95), v(s * 2, 3.15, -0.7), a, METAL)
			if s > 0 then
				b:box(v(0.42, 3.9, 0.16), cf(2, 5, -1.7) * ang(-12, 0, 0), g, NEON)
				b:gem(0.42, 0.6, cf(2, 6.9, -2.1) * ang(-12, 90, 0), g, NEON)
				b:box(v(1.5, 0.28, 0.42), cf(2, 3.1, -1.28) * ang(-12, 0, 0), gold, METAL)
				b:cyl(0.26, 0.9, cf(2, 2.6, -1.18) * ang(-12, 0, 0), k)
				b:ball(v(0.42, 0.42, 0.42), v(2, 2.15, -1.08), gold, METAL)
			else
				b:ball(v(1.9, 2.4, 0.4), cf(-2.2, 3.2, -1.2) * ang(0, 14, 0), a, METAL)
				b:ball(v(1.3, 1.7, 0.3), cf(-2.25, 3.2, -1.36) * ang(0, 14, 0), rgb(130, 48, 156))
				b:gem(0.5, 0.7, cf(-2.25, 2.95, -1.5) * ang(0, 104, 0), g, NEON)
			end
		end)
	end
	b:head(0, 5, 0)
	b:ball(v(1.9, 2, 1.9), v(0, 6, 0), a, METAL)
	b:ball(v(1.5, 0.55, 0.6), v(0, 6, -0.72), k)
	b:cyl(1.75, 0.3, v(0, 5.25, 0), gold, METAL)
	for _, s in { -1, 1 } do
		b:ball(v(0.4, 0.3, 0.24), cf(s * 0.34, 6, -0.98) * ang(0, 0, s * 14), g, NEON, "HeadEye")
		b:spike(0.42, 1.1, cf(s * 0.85, 6.5, 0) * ang(0, 0, s * -32), gold, METAL)
	end
	for i = 0, 3 do
		b:ball(v(0.42, 1.1, 0.8), cf(0, 7.05 - i * i * 0.14, -0.35 + i * 0.5) * ang(25 + i * 22, 0, 0), rgb(214, 52, 96))
	end
	b:body()
end

function D.VoidCreature(b)
	local k, p, w = rgb(20, 12, 38), rgb(170, 60, 255), rgb(235, 230, 255)
	-- маска над текучим телом с множеством рук
	b:ball(v(3.4, 1.4, 3.4), v(0, 0.7, 0), k)
	b:ball(v(2.6, 2.6, 2.4), v(0, 2, 0.1), k)
	b:ball(v(1.8, 2.6, 1.7), v(0, 3.7, 0.2), k)
	b:cyl(3.6, 0.2, v(0, 0.35, 0), p, NEON)
	for i = 0, 3 do
		local s = if i % 2 == 0 then -1 else 1
		local y = 2.4 + (i // 2) * 1.2
		local n = if s < 0 then "WingL" else "WingR"
		b:box(v(1.8, 0.3, 0.3), cf(s * 1.8, y, 0) * ang(0, s * 15, s * 30), k, nil, n)
		b:box(v(0.3, 1.2, 0.3), cf(s * 2.6, y + 0.9, -0.3) * ang(-15, 0, s * -10), k, nil, n)
		b:ball(v(0.65, 0.65, 0.65), v(s * 2.7, y + 1.6, -0.5), p, NEON, n)
	end
	b:head(0, 4.6, 0)
	b:ball(v(2, 2.6, 0.8), v(0, 5.5, -0.6), w)
	b:ball(v(1.7, 2.3, 1.6), v(0, 5.4, 0.1), k)
	b:ball(v(0.5, 0.9, 0.3), cf(-0.45, 5.7, -0.95) * ang(0, 0, -18), p, NEON, "HeadEye")
	b:ball(v(0.5, 0.9, 0.3), cf(0.45, 5.7, -0.95) * ang(0, 0, 18), p, NEON, "HeadEye")
	b:box(v(0.1, 1.2, 0.2), cf(0.25, 4.9, -0.95) * ang(0, 0, 12), k)
	for i = -2, 2 do
		b:spike(0.35, 1.3 - math.abs(i) * 0.2, cf(i * 0.42, 6.4 - math.abs(i) * 0.25, 0) * ang(10, 0, i * -18), k)
	end
	b:body()
	b:orbit(4, 2.5, 1.4, 0.4, p, NEON)
end

function D.StormGolem(b)
	local r, l, w = rgb(80, 95, 125), rgb(255, 240, 90), rgb(225, 232, 250)
	b:box(v(3.4, 2.6, 2.2), cf(0, 4.2, 0) * ang(0, 0, 3), r)
	b:box(v(2, 1.2, 1.6), v(0, 2.5, 0), rgb(60, 72, 100))
	b:box(v(0.35, 1.3, 0.2), cf(-0.2, 4.6, -1.15) * ang(0, 0, -28), l, NEON)
	b:box(v(0.35, 1.3, 0.2), cf(0.2, 3.8, -1.15) * ang(0, 0, -28), l, NEON)
	for _, s in { -1, 1 } do
		local n = if s < 0 then "WingL" else "WingR"
		b:ball(v(2, 1.6, 2), v(s * 2.4, 5.4, 0), w, nil, n)
		b:box(v(1, 1.8, 1), v(s * 2.6, 3.9, 0), r, nil, n)
		b:box(v(1.05, 0.2, 1.05), v(s * 2.6, 3.4, 0), l, NEON, n)
		b:box(v(1.5, 1.5, 1.5), cf(s * 2.7, 2.3, -0.2) * ang(0, 12, 0), rgb(60, 72, 100), nil, n)
		b:box(v(1.2, 1.9, 1.3), v(s * 0.9, 0.95, 0), r, nil, if s < 0 then "Leg1" else "Leg2")
	end
	b:head(0, 5.4, 0)
	b:box(v(1.5, 1.2, 1.4), v(0, 6.1, -0.3), r)
	b:box(v(1.6, 0.35, 0.4), v(0, 6.5, -0.95), rgb(60, 72, 100))
	b:eyes(6.15, -1.05, 0.4, 0.4, l)
	-- грозовое облако вместо волос
	b:ball(v(1.9, 1.1, 1.7), v(-0.5, 7.2, 0.1), w)
	b:ball(v(1.8, 1.4, 1.8), v(0.5, 7.4, 0), w)
	b:spike(0.4, 0.9, cf(0.5, 8, 0) * ang(0, 0, -12), l, NEON)
	b:body()
	b:orbit(3, 3.2, 1.6, 0.35, l, NEON, true)
end

function D.CrystalSerpent(b)
	local c, d = rgb(90, 255, 220), rgb(120, 140, 255)
	-- кольца тела на земле, поднятая шея, капюшон
	for i = 0, 7 do
		local a = i / 8 * math.pi * 2
		b:ball(v(1.5, 1.2, 1.5), v(math.cos(a) * 1.7, 0.6, 0.4 + math.sin(a) * 1.5), if i % 2 == 0 then rgb(40, 130, 150) else rgb(55, 160, 175), nil, "Tail")
	end
	b:ball(v(1.4, 1.8, 1.4), v(0, 1.8, 0.4), rgb(40, 130, 150))
	b:ball(v(1.3, 1.9, 1.3), v(0, 3, 0.1), rgb(55, 160, 175))
	for i = 0, 2 do
		b:box(v(0.8, 0.2, 0.2), v(0, 1.6 + i * 0.7, -0.4 - i * 0.05), rgb(215, 255, 240))
	end
	for i = 0, 2 do
		b:spike(0.6, 1.2, cf(0, 2 + i * 0.9, 0.9 - i * 0.12) * ang(60 - i * 12, 45, 0), if i == 1 then d else c, NEON)
	end
	b:spike(0.5, 1.6, cf(2.2, 0.9, 1.4) * ang(0, 45, -35), c, NEON, "Tail")
	b:head(0, 3.8, 0)
	b:ball(v(1.7, 1.3, 2.1), v(0, 4.9, -0.6), rgb(55, 160, 175))
	for _, s in { -1, 1 } do
		b:spike(1, 1.9, cf(s * 0.7, 4.3, 0.1) * ang(10, 0, s * -50), d, GLASS)
		b:spike(0.35, 1.2, cf(s * 0.5, 5.3, -0.2) * ang(30, 45, s * -15), c, NEON)
		b:spike(0.16, 0.5, cf(s * 0.3, 4.5, -1.45) * ang(180, 0, 0), WHITE)
	end
	b:eyes(5.1, -1.4, 0.45, 0.42, rgb(255, 240, 110))
	b:box(v(0.12, 0.06, 0.9), cf(0, 4.6, -1.9) * ang(-10, 0, 0), rgb(255, 80, 110), NEON)
	b:body()
end

function D.GalaxyBeast(b)
	local k, p, c = rgb(35, 25, 95), rgb(255, 110, 220), rgb(120, 225, 255)
	b:ball(v(3, 2.8, 4.6), v(0, 3.4, 0.4), k)
	b:legs(1, 1.6, 0.95, 2.4, k)
	for _, s in { -1, 1 } do
		b:cyl(1.05, 0.25, v(s * 1, 0.5, -1.6), c, NEON, if s < 0 then "Leg1" else "Leg2")
		b:cyl(1.05, 0.25, v(s * 1, 0.5, 1.6), p, NEON, if s < 0 then "Leg2" else "Leg1")
	end
	-- звёзды на боках
	for i = 1, 6 do
		local s = if i % 2 == 0 then -1 else 1
		b:ball(v(0.35, 0.35, 0.35), v(s * 1.38, 3 + (i % 3) * 0.5, -0.8 + i * 0.4), WHITE, NEON)
	end
	-- планета с кольцом на спине
	b:ball(v(1.8, 1.8, 1.8), v(0, 5.3, 0.8), rgb(255, 170, 90), nil, "Tail")
	b:cyl(3, 0.14, cf(0, 5.3, 0.8) * ang(18, 0, 14), c, NEON, "Tail", 0.15)
	b:cyl(0.5, 2.4, cf(0, 4, 3.2) * ang(40, 0, 0), p, NEON, "Tail")
	b:ball(v(1.1, 1.1, 1.1), v(0, 5.1, 4), rgb(255, 240, 150), NEON, "Tail")
	b:head(0, 4.2, -1.6)
	b:ball(v(2.3, 2.1, 2.2), v(0, 4.9, -2.3), k)
	b:ball(v(1.3, 0.9, 1.3), v(0, 4.4, -3.2), rgb(65, 45, 145))
	b:eyes(5.2, -3.25, 0.6, 0.55, c)
	b:mouth(4.25, -3.85, 0.7, p)
	for _, s in { -1, 1 } do
		b:box(v(0.4, 1.5, 0.4), cf(s * 1.2, 6.1, -2) * ang(0, 0, s * -35), rgb(225, 215, 255))
		b:box(v(0.35, 1.2, 0.35), cf(s * 1.65, 7.1, -2) * ang(0, 0, s * 15), p, NEON)
	end
	b:body()
end

function D.AncientGuardian(b)
	local st, mo, gl = rgb(165, 150, 120), rgb(95, 150, 80), rgb(80, 220, 255)
	-- каменный страж со щитом, порос мхом
	b:box(v(3.4, 3, 2.4), v(0, 4.4, 0), st)
	b:box(v(3.6, 0.6, 2.6), v(0, 5.8, 0), rgb(140, 126, 100))
	b:box(v(1.8, 0.3, 2.65), v(-0.7, 6.1, 0), mo)
	b:add("cyl", v(1.3, 0.3, 1.3), cf(0, 4.5, -1.2) * ang(90, 0, 0), gl, NEON)
	b:add("cyl", v(0.7, 0.4, 0.7), cf(0, 4.5, -1.22) * ang(90, 0, 0), st)
	b:box(v(2.6, 0.9, 2), v(0, 2.6, 0), rgb(140, 126, 100))
	for _, s in { -1, 1 } do
		b:box(v(1.2, 2.2, 1.4), v(s * 0.95, 1.1, 0), st, nil, if s < 0 then "Leg1" else "Leg2")
		b:box(v(1.25, 0.2, 1.45), v(s * 0.95, 1.4, 0), gl, NEON, if s < 0 then "Leg1" else "Leg2")
		b:box(v(1.5, 1.1, 1.7), v(s * 2.4, 5.6, 0), rgb(140, 126, 100), nil, if s < 0 then "WingL" else "WingR")
		b:box(v(0.95, 2.6, 1), v(s * 2.5, 3.9, -0.2), st, nil, if s < 0 then "WingL" else "WingR")
	end
	b:box(v(0.5, 3.6, 2.6), cf(-3.3, 3.6, -0.5) * ang(0, 10, 0), rgb(200, 160, 70), METAL, "WingL")
	b:box(v(0.6, 1.2, 1.2), cf(-3.4, 3.7, -0.5) * ang(45, 10, 0), gl, NEON, "WingL")
	b:cyl(0.35, 6.4, v(2.8, 3.6, -1.1), rgb(120, 85, 60), nil, "WingR")
	b:spike(0.9, 1.5, cf(2.8, 6.8, -1.1), gl, NEON, "WingR")
	b:head(0, 6, 0)
	b:box(v(1.8, 1.8, 1.7), v(0, 7, -0.1), st)
	b:box(v(2.2, 0.5, 2), v(0, 8, -0.1), rgb(200, 160, 70), METAL)
	b:box(v(0.4, 1.4, 0.4), v(0, 6.8, -1), rgb(140, 126, 100))
	b:box(v(0.45, 0.28, 0.2), v(-0.5, 7.2, -0.95), gl, NEON, "HeadEye")
	b:box(v(0.45, 0.28, 0.2), v(0.5, 7.2, -0.95), gl, NEON, "HeadEye")
	b:spike(0.8, 1.2, cf(0, 8.2, -0.1), rgb(200, 160, 70), METAL)
	b:body()
end

function D.SolarLion(b)
	local g, o, y = rgb(245, 165, 50), rgb(255, 110, 30), rgb(255, 235, 110)
	b:ball(v(2.3, 2.3, 4), v(0, 3.1, 0.6), g)
	b:legs(0.75, 1.4, 0.75, 2.1, g)
	b:cyl(0.35, 2.4, cf(0, 4, 3) * ang(40, 0, 0), g, nil, "Tail")
	b:ball(v(1, 1.3, 1), v(0, 5.1, 3.9), y, NEON, "Tail")
	b:head(0, 3.8, -1.2)
	-- грива — солнечная корона
	b:cyl(3.6, 0.7, cf(0, 4.6, -1.5) * ang(90, 0, 0), o, NEON)
	for i = 0, 11 do
		b:spike(if i % 2 == 0 then 0.8 else 0.6, if i % 2 == 0 then 1.5 else 1, cf(0, 4.6, -1.4) * ang(0, 0, i * 30) * cf(0, 1.6, 0), if i % 2 == 0 then y else o, NEON)
	end
	b:ball(v(2.2, 2.1, 1.8), v(0, 4.6, -2.1), g)
	b:ball(v(1.2, 0.85, 0.9), v(0, 4.2, -2.95), rgb(255, 225, 170))
	b:ball(v(0.5, 0.35, 0.3), v(0, 4.5, -3.35), rgb(120, 50, 40))
	b:eyes(4.95, -2.9, 0.5, 0.42, WHITE)
	b:body()
end

function D.QuantumMonster(b)
	local k, a, m = rgb(30, 34, 70), rgb(60, 255, 230), rgb(255, 70, 200)
	-- куб в кубе: ядро, парящие грани и электронные орбиты
	b:box(v(2.2, 2.2, 2.2), cf(0, 4, 0) * ang(0, 0, 0), k)
	b:box(v(2.4, 0.18, 2.4), v(0, 4.5, 0), a, NEON)
	b:box(v(2.4, 0.18, 2.4), v(0, 3.4, 0), m, NEON)
	for _, x in { -1, 1 } do
		for _, y in { -1, 1 } do
			for _, z in { -1, 1 } do
				b:box(v(0.85, 0.85, 0.85), v(x * 1.7, 4 + y * 1.7, z * 1.7), if x * y * z > 0 then a else m, NEON, "Tail", 0.15)
			end
		end
	end
	b:ball(v(1.4, 1.4, 0.5), v(0, 4, -1.15), WHITE, nil, "Eye")
	b:ball(v(0.75, 0.75, 0.4), v(0, 4, -1.4), m, NEON, "Eye")
	b:ball(v(0.3, 0.3, 0.3), v(0, 4, -1.6), BLACK, nil, "Eye")
	for i = 0, 7 do
		b:box(v(1.7, 0.12, 0.12), cf(0, 4, 0) * ang(35, 0, 0) * ang(0, i * 45, 0) * cf(0, 0, -3), a, NEON, "Orbit")
	end
	b:ball(v(0.7, 0.7, 0.7), cf(0, 4, 0) * ang(35, 0, 0) * cf(3, 0, 0), m, NEON, "Orbit")
	b:spike(1, 1.3, cf(0, 2, 0) * ang(180, 45, 0), a, NEON, "Tail")
	for _, s in { -1, 1 } do
		b:box(v(0.5, 1.4, 0.5), cf(s * 2.7, 3.4, -0.5) * ang(0, 0, s * 20), k, nil, if s < 0 then "WingL" else "WingR")
	end
end

function D.Anomaly404(b)
	local k, w, r = rgb(14, 14, 22), rgb(230, 235, 245), rgb(255, 40, 70)
	-- старый монитор на паучьих проводах
	b:box(v(3.6, 3, 2.4), v(0, 4.8, 0), rgb(185, 180, 165))
	b:box(v(3, 2.3, 0.2), v(0, 4.9, -1.2), k)
	b:box(v(2.4, 1.8, 1), v(0, 4.8, 1.5), rgb(150, 146, 134))
	-- лицо «404»: два перечёркнутых глаза и полоса помех
	for _, s in { -1, 1 } do
		b:box(v(0.9, 0.2, 0.1), cf(s * 0.75, 5.3, -1.34) * ang(0, 0, 45), r, NEON, "Eye")
		b:box(v(0.9, 0.2, 0.1), cf(s * 0.75, 5.3, -1.34) * ang(0, 0, -45), r, NEON, "Eye")
	end
	b:box(v(1.8, 0.18, 0.1), v(0, 4.4, -1.34), w, NEON)
	b:box(v(0.4, 0.35, 0.1), v(-0.4, 4.2, -1.34), w, NEON)
	b:box(v(0.4, 0.35, 0.1), v(0.5, 4.2, -1.34), w, NEON)
	b:box(v(3.9, 0.3, 2.6), v(0.35, 5.6, 0), rgb(0, 255, 230), NEON, "Tail", 0.25)
	b:box(v(3.9, 0.22, 2.6), v(-0.35, 4, 0), r, NEON, "Tail", 0.25)
	for i = 0, 5 do
		local a = i / 6 * math.pi * 2 + 0.5
		local n = if i % 2 == 0 then "Leg1" else "Leg2"
		b:cyl(0.22, 2.4, cf(math.cos(a) * 1.6, 2.7, math.sin(a) * 1.4) * ang(math.sin(a) * 35, 0, math.cos(a) * -35), k, nil, n)
		b:cyl(0.2, 2.2, cf(math.cos(a) * 2.3, 1.05, math.sin(a) * 2) * ang(math.sin(a) * -8, 0, math.cos(a) * 8), if i % 3 == 0 then r else k, if i % 3 == 0 then NEON else nil, n)
	end
	for _, s in { -1, 1 } do
		b:cyl(0.12, 1.7, cf(s * 0.7, 7, 0) * ang(0, 0, s * -28), w, METAL, "Tail")
		b:ball(v(0.35, 0.35, 0.35), v(s * 1.1, 7.8, 0), r, NEON, "Tail")
	end
	b:orbit(5, 3, 5, 0.45, k, Enum.Material.SmoothPlastic, true)
end

function D.TimeKeeper(b)
	local g, w, c = rgb(255, 200, 80), rgb(245, 240, 225), rgb(120, 210, 255)
	-- песочные часы с циферблатом-лицом
	b:cyl(3.4, 0.5, v(0, 0.9, 0), g, METAL)
	b:cyl(3.4, 0.5, v(0, 5.1, 0), g, METAL)
	b:ball(v(2.7, 2.3, 2.7), v(0, 2.1, 0), c, GLASS, nil, 0.55)
	b:ball(v(2.7, 2.3, 2.7), v(0, 3.9, 0), c, GLASS, nil, 0.55)
	b:ball(v(1.9, 1, 1.9), v(0, 1.6, 0), rgb(255, 225, 120), NEON)
	b:ball(v(1.4, 0.8, 1.4), v(0, 3.7, 0), rgb(255, 225, 120), NEON)
	b:cyl(0.14, 1.6, v(0, 2.7, 0), rgb(255, 225, 120), NEON)
	for i = 0, 3 do
		b:cyl(0.25, 4, cf(0, 3, 0) * ang(0, i * 90 + 45, 0) * cf(0, 0, -1.55), g, METAL)
	end
	b:head(0, 5.3, 0)
	b:add("cyl", v(2.8, 0.6, 2.8), cf(0, 6.9, 0) * ang(90, 0, 0), g, METAL)
	b:add("cyl", v(2.4, 0.7, 2.4), cf(0, 6.9, -0.02) * ang(90, 0, 0), w)
	b:eyes(7.2, -0.42, 0.5, 0.5, c)
	b:box(v(0.14, 0.9, 0.12), cf(0, 7.2, -0.42) * ang(0, 0, 0), BLACK)
	b:box(v(0.7, 0.14, 0.12), v(0.3, 6.8, -0.42), BLACK)
	b:box(v(0.9, 0.14, 0.12), v(0, 6.2, -0.42), rgb(200, 90, 60))
	b:spike(0.5, 0.8, cf(0, 8.3, 0), g, METAL)
	b:body()
	-- шестерни-спутники
	for i = 0, 7 do
		b:box(v(1.2, 0.3, 0.7), cf(0, 3, 0) * ang(14, 0, 8) * ang(0, i * 45, 0) * cf(0, 0, -3), if i % 2 == 0 then g else c, if i % 2 == 0 then METAL else NEON, "Orbit")
	end
	b:wings(5.6, 0.6, 1.4, 1.7, g, METAL, c)
end

function D.OmegaPrototype(b)
	local w, k, o = rgb(238, 242, 250), rgb(34, 36, 56), rgb(255, 150, 30)
	-- боевой экзоскелет вокруг живого ядра
	b:ball(v(2, 2, 1.8), v(0, 4.8, 0), rgb(90, 255, 200), NEON)
	b:box(v(3.4, 0.9, 2.4), v(0, 6, 0), w)
	b:box(v(2.6, 0.9, 2), v(0, 3.5, 0), w)
	b:box(v(3.5, 0.2, 2.5), v(0, 5.6, 0), o, NEON)
	b:box(v(1.6, 0.8, 1.4), v(0, 2.8, 0), k)
	for _, s in { -1, 1 } do
		local n, l = if s < 0 then "WingL" else "WingR", if s < 0 then "Leg1" else "Leg2"
		b:box(v(0.4, 2.6, 0.5), v(s * 1.4, 4.7, -0.9), w)
		b:box(v(1.7, 1.5, 1.9), cf(s * 2.6, 6.1, 0) * ang(0, 0, s * -12), w, nil, n)
		b:box(v(1.75, 0.25, 1.95), cf(s * 2.6, 6.3, 0) * ang(0, 0, s * -12), o, NEON, n)
		b:box(v(0.8, 1.8, 0.9), v(s * 2.9, 4.5, 0), k, nil, n)
		b:box(v(1.2, 1.6, 1.4), v(s * 2.9, 3.1, -0.3), w, nil, n)
		b:cyl(0.7, 0.9, cf(s * 2.9, 3, -1.2) * ang(90, 0, 0), o, NEON, n)
		b:box(v(1, 1.6, 1.1), v(s * 1, 2, 0), w, nil, l)
		b:box(v(1.3, 1.2, 1.7), v(s * 1, 0.6, -0.2), k, nil, l)
		b:box(v(1.35, 0.18, 1.75), v(s * 1, 0.8, -0.2), o, NEON, l)
		b:spike(0.8, 2.4, cf(s * 0.9, 6.2, 1.2) * ang(35, 0, s * -30), k)
		b:ball(v(0.6, 1.3, 0.6), v(s * 0.8, 4.3, 1.5), rgb(90, 220, 255), NEON, "Tail")
	end
	b:head(0, 6.4, -0.2)
	b:box(v(1.4, 1.2, 1.5), v(0, 7.1, -0.3), w)
	b:box(v(1.2, 0.3, 0.2), v(0, 7.2, -1.05), rgb(90, 255, 200), NEON, "HeadEye")
	b:spike(0.35, 1.6, cf(-0.6, 7.6, -0.3) * ang(0, 0, 25), o, NEON)
	b:spike(0.35, 1.6, cf(0.6, 7.6, -0.3) * ang(0, 0, -25), o, NEON)
	b:body()
end

---------------------------------------------------------------- ШЕСТЬ ВИДОВ ПО ЛИСТАМ ХУДОЖНИКА (позы — SpecimenPoses)
function D.BubbleBlob(b)
	local c, l = rgb(95, 200, 250), rgb(150, 228, 255)
	local w, h, d, r = 3.5, 3.3, 2.9, 0.75
	local y0 = 0.6 + h / 2
	-- куб со скруглёнными рёбрами: три плиты, 12 рёбер, 8 углов
	b:box(v(w, h - r * 2, d - r * 2), v(0, y0, 0), c, nil, "Shell")
	b:box(v(w - r * 2, h, d - r * 2), v(0, y0, 0), c, nil, "Shell")
	b:box(v(w - r * 2, h - r * 2, d), v(0, y0, 0), c, nil, "Shell")
	local x, y, z = w / 2 - r, h / 2 - r, d / 2 - r
	for _, i in { -1, 1 } do
		for _, j in { -1, 1 } do
			b:cyl(r * 2, h - r * 2, v(i * x, y0, j * z), c, nil, "Shell")
			b:cyl(r * 2, w - r * 2, cf(0, y0 + i * y, j * z) * ang(0, 0, 90), c, nil, "Shell")
			b:cyl(r * 2, d - r * 2, cf(i * x, y0 + j * y, 0) * ang(90, 0, 0), c, nil, "Shell")
			for _, k in { -1, 1 } do
				b:ball(v(r * 2, r * 2, r * 2), v(i * x, y0 + j * y, k * z), c, nil, "Shell")
			end
		end
	end
	b:ball(v(1.5, 0.35, 0.2), cf(-0.6, 3.45, -1.4) * ang(-20, 0, 5), WHITE, nil, nil, 0.25)
	-- лицо
	for _, s in { -1, 1 } do
		b:ball(v(0.45, 0.8, 0.25), v(s * 0.72, 2.6, -1.45), rgb(30, 28, 60), nil, "Eye")
		b:ball(v(0.17, 0.24, 0.12), v(s * 0.72 - 0.08, 2.82, -1.57), WHITE, nil, "Eye")
		b:ball(v(0.6, 0.32, 0.15), v(s * 1.2, 2.1, -1.43), rgb(255, 150, 185))
		b:limb(if s < 0 then "ArmL" else "ArmR", v(s * 1.7, 2.3, 0))
		b:ball(v(0.95, 1.25, 1), cf(s * 2.05, 1.95, -0.1) * ang(0, 0, s * 35), l)
		b:limb(if s < 0 then "LegL" else "LegR", v(s * 0.8, 0.9, 0))
		b:ball(v(1.15, 0.95, 1.25), v(s * 0.8, 0.45, -0.05), l)
		b:body()
	end
	b:ball(v(0.85, 0.62, 0.22), v(0, 1.95, -1.43), rgb(45, 28, 66))
	b:ball(v(0.55, 0.3, 0.16), v(0, 1.8, -1.53), rgb(255, 130, 165))
	b:limb("Bubbles", v(0, 2, 0))
	for _, p in { { -1.05, 1.35, -1.4, 0.8 }, { -0.5, 1, -1.42, 0.4 }, { 1.1, 1.2, -1.42, 0.65 }, { -1.2, 3.1, -1.38, 0.45 } } do
		b:ball(v(p[4], p[4], p[4]), v(p[1], p[2], p[3]), rgb(215, 235, 255), GLASS, nil, 0.4)
	end
	b:body()
end

function D.ToxicFrog(b)
	local g, p, cream, y, k = rgb(140, 210, 40), rgb(155, 65, 225), rgb(240, 225, 175), rgb(205, 255, 30), rgb(75, 76, 96)
	b:ball(v(3.3, 2.4, 3.7), v(0, 1.95, 0.3), g)
	b:ball(v(2.8, 1.7, 2.6), v(0, 1.35, -0.45), cream)
	for _, q in { { -1.35, 2.3, 0.5, 0.7 }, { 1.38, 2.2, 0.9, 0.8 }, { -1.1, 2.5, 1.4, 0.6 }, { 0.6, 2.75, 1.3, 0.7 } } do
		b:ball(v(q[4], q[4], q[4]), v(q[1], q[2], q[3]), p)
	end
	-- ремень, колбы со слизью и шланг
	b:box(v(3.1, 0.35, 0.8), v(0, 2.98, 0.55), rgb(84, 58, 74))
	b:limb("Tail", v(0, 3, 0.5))
	for _, s in { -1, 1 } do
		local c = cf(s * 0.85, 3.1, 0.55) * ang(8, 0, s * -14)
		b:cyl(1.05, 0.4, c, k, METAL)
		b:cyl(0.7, 0.95, c * cf(0, 0.6, 0), y, NEON)
		b:cyl(0.9, 1.3, c * cf(0, 0.8, 0), rgb(220, 255, 200), GLASS, nil, 0.6)
		b:cyl(1.15, 0.45, c * cf(0, 1.55, 0), rgb(150, 152, 175), METAL)
		b:cyl(0.3, 0.75, cf(s * 0.33, 3.72, 0.95) * ang(0, 0, s * 62), p)
	end
	b:head(0, 2.3, 0)
	b:ball(v(3.3, 1.7, 2.5), v(0, 2.75, -1), g)
	b:ball(v(0.8, 0.3, 0.8), v(0.25, 3.5, -0.9), p)
	for _, s in { -1, 1 } do
		b:ball(v(1.3, 1.2, 1.25), v(s * 0.95, 3.4, -1.25), g)
		b:ball(v(0.6, 0.4, 0.7), v(s * 1.1, 3.9, -1.15), p)
		b:ball(v(1.05, 0.78, 0.4), cf(s * 0.98, 3.4, -1.75) * ang(0, s * -14, s * 16), BLACK, nil, "HeadEye")
		b:ball(v(0.4, 0.62, 0.3), v(s * 0.9, 3.38, -1.9), y, NEON, "HeadEye")
		b:box(v(1.15, 0.3, 0.45), cf(s * 0.92, 3.82, -1.72) * ang(0, s * -14, s * 20), g)
	end
	b:ball(v(2.6, 0.7, 0.8), v(0, 2.42, -1.75), rgb(90, 25, 50))
	b:limb("HeadJaw", v(0, 2.2, -0.4))
	b:ball(v(2.7, 0.9, 2.3), v(0, 1.98, -1.1), cream)
	b:ball(v(1.3, 0.35, 1), v(0, 2.38, -1.65), rgb(240, 110, 165))
	for _, s in { -1, 1 } do
		b:limb(if s < 0 then "LegFL" else "LegFR", v(s * 1.2, 1.7, -0.7))
		b:ball(v(0.95, 1.8, 1), cf(s * 1.4, 0.95, -1) * ang(0, 0, s * 10), g)
		for i = -1, 1 do
			b:ball(v(0.5, 0.4, 0.6), v(s * 1.55 + i * 0.42, 0.2, -1.5 + math.abs(i) * 0.18), p)
		end
		b:limb(if s < 0 then "LegBL" else "LegBR", v(s * 1.3, 1.5, 1.2))
		b:ball(v(1.1, 1.7, 2), cf(s * 1.6, 1, 1.4) * ang(18, 0, 0), g)
		for i = -1, 1, 2 do
			b:ball(v(0.5, 0.4, 0.6), v(s * 1.8 + i * 0.28, 0.2, 0.55), p)
		end
	end
	b:body()
end

function D.CrystalWolf(b)
	local w, w2, bl, c = rgb(244, 243, 252), rgb(212, 218, 244), rgb(72, 116, 226), rgb(85, 225, 255)
	b:ball(v(2.2, 2.1, 3.7), v(0, 2.75, 0.5), w)
	b:ball(v(2.6, 2.5, 2.1), v(0, 3.05, -0.75), w)
	b:ball(v(1.6, 1.1, 2.6), v(0, 2.05, 0.3), w2)
	-- пышная грива и манишка
	b:spike(1.2, 1.5, cf(0, 3.2, -1.35) * ang(158, 0, 0), w2)
	for _, s in { -1, 1 } do
		b:body()
		b:spike(1, 1.4, cf(s * 0.7, 3.4, -1.2) * ang(156, 0, s * -20), w)
		b:spike(1, 1.4, cf(s * 1, 3.9, -0.5) * ang(120, 0, s * -58), w)
		b:spike(0.9, 1.2, cf(s * 0.5, 4, 0.1) * ang(60, 0, s * -20), w2)
		b:limb(if s < 0 then "CrystalL" else "CrystalR", v(s * 0.8, 3.4, 0.2))
		b:gem(0.8, 2.3, cf(s * 0.75, 3.3, -0.1) * ang(42, 0, s * -48) * ang(0, 45, 0), c, NEON)
		b:gem(0.62, 1.8, cf(s * 0.7, 3.4, 0.6) * ang(50, 0, s * -24) * ang(0, 45, 0), rgb(165, 240, 255), GLASS)
		b:gem(0.55, 1.5, cf(s * 0.9, 2.9, 0.3) * ang(55, 0, s * -80) * ang(0, 45, 0), rgb(60, 170, 250), NEON)
		for _, q in { { "F", -0.95 }, { "B", 1.55 } } do
			local z = q[2] :: number
			b:limb("Leg" .. q[1] .. (if s < 0 then "L" else "R"), v(s * 0.75, 2.4, z))
			b:ball(v(1.05, 1.9, if z > 0 then 1.7 else 1.25), v(s * 0.82, 2.05, z), if z > 0 then w2 else w)
			b:cyl(0.72, 1.3, v(s * 0.82, 1, z), w)
			b:ball(v(1.05, 0.7, 1.35), v(s * 0.82, 0.34, z - 0.18), bl)
			for i = -1, 1 do
				b:ball(v(0.34, 0.36, 0.4), v(s * 0.82 + i * 0.28, 0.2, z - 0.76 + math.abs(i) * 0.08), rgb(105, 150, 245))
			end
		end
	end
	-- хвост-факел: мех, синяя полоса, кристалл
	b:limb("Tail", v(0, 3, 2))
	b:ball(v(1.1, 1.1, 1.8), cf(0, 3.1, 2.4) * ang(-35, 0, 0), w)
	b:ball(v(1.8, 2.5, 1.7), cf(0, 4, 3.2) * ang(28, 0, 0), w)
	b:ball(v(1.5, 2, 1.45), cf(0, 4.8, 3.65) * ang(20, 0, 0), bl)
	b:gem(1.1, 2.4, cf(0, 5, 3.6) * ang(14, 45, 0), c, NEON)
	b:gem(0.7, 1.7, cf(-0.5, 4.9, 3.5) * ang(10, 45, 26), rgb(165, 240, 255), GLASS)
	b:gem(0.7, 1.7, cf(0.5, 4.9, 3.5) * ang(10, 45, -26), rgb(165, 240, 255), GLASS)
	b:head(0, 3.8, -0.9)
	b:ball(v(2.6, 2.2, 2.2), v(0, 4.8, -1.4), w)
	b:ball(v(1.3, 0.85, 1.4), v(0, 4.45, -2.4), w)
	b:ball(v(0.46, 0.32, 0.32), v(0, 4.72, -3.03), rgb(30, 32, 60))
	b:gem(0.42, 0.5, cf(0, 5.35, -2.42) * FRONT, c, NEON)
	b:gem(0.42, 0.4, cf(0, 5.35, -2.42) * ang(180, 0, 0) * FRONT, c, NEON)
	for _, s in { -1, 1 } do
		b:spike(1.05, 1.6, cf(s * 0.8, 5.5, -1.2) * ang(6, 0, s * -16), w)
		b:spike(0.62, 1.15, cf(s * 0.8, 5.55, -1.5) * ang(6, 0, s * -16), bl)
		b:spike(0.8, 1.2, cf(s * 1.05, 4.65, -1.3) * ang(0, 0, s * -112), w)
		b:spike(0.7, 1, cf(s * 0.95, 4.2, -1.4) * ang(0, 0, s * -138), w2)
		b:ball(v(0.68, 0.66, 0.26), cf(s * 0.6, 4.95, -2.32) * ang(0, s * -16, s * 8), WHITE, nil, "HeadEye")
		b:ball(v(0.44, 0.56, 0.2), v(s * 0.56, 4.94, -2.44), rgb(40, 150, 255), NEON, "HeadEye")
		b:ball(v(0.22, 0.36, 0.14), v(s * 0.55, 4.94, -2.53), BLACK, nil, "HeadEye")
		b:ball(v(0.14, 0.16, 0.08), v(s * 0.55 - 0.1, 5.08, -2.59), WHITE, nil, "HeadEye")
		b:ball(v(0.8, 0.2, 0.25), cf(s * 0.62, 5.36, -2.3) * ang(0, 0, s * 18), bl)
		b:spike(0.14, 0.24, cf(s * 0.34, 4.2, -2.8) * ang(180, 0, 0), WHITE)
	end
	b:limb("HeadJaw", v(0, 4.15, -2))
	b:ball(v(0.95, 0.4, 1.1), v(0, 4.08, -2.35), w2)
	b:ball(v(0.55, 0.16, 0.8), v(0, 4.25, -2.42), rgb(255, 130, 150))
	b:body()
end

function D.CyberMonkey(b)
	local k, o, skin, g, y, c = rgb(54, 50, 64), rgb(250, 120, 35), rgb(255, 165, 95), rgb(170, 172, 194), rgb(255, 205, 45), rgb(60, 235, 235)
	b:ball(v(2, 2.3, 1.6), v(0, 2.35, 0), k)
	b:ball(v(1.35, 1.7, 0.6), v(0, 2.3, -0.62), o)
	-- ранец с молнией и неоновые кабели
	b:box(v(1.7, 1.7, 0.8), v(0, 2.7, 1.05), g, METAL)
	b:box(v(1.3, 1.3, 0.2), v(0, 2.65, 1.42), k)
	b:box(v(0.24, 0.65, 0.12), cf(0.1, 2.85, 1.53) * ang(0, 0, -28), y, NEON)
	b:box(v(0.24, 0.65, 0.12), cf(-0.1, 2.45, 1.53) * ang(0, 0, -28), y, NEON)
	for _, s in { -1, 1 } do
		b:body()
		b:cyl(0.24, 1.3, cf(s * 1.05, 2.5, 0.75) * ang(35, 0, s * 25), c, NEON)
		b:limb(if s < 0 then "LegL" else "LegR", v(s * 0.55, 1.6, 0))
		b:box(v(0.72, 1.1, 0.75), v(s * 0.6, 1.1, 0), k)
		b:cyl(1, 0.35, v(s * 0.6, 0.65, 0), o)
		b:ball(v(1.05, 0.6, 1.6), v(s * 0.65, 0.3, -0.3), skin)
		b:limb(if s < 0 then "ArmL" else "ArmR", v(s * 0.95, 3.1, 0))
		b:cyl(0.6, 1.2, cf(s * 1.3, 2.65, 0) * ang(0, 0, s * 28), k)
		b:cyl(0.85, 0.35, cf(s * 1.6, 2.1, 0) * ang(0, 0, s * 20), o)
		b:box(v(1, 0.8, 1), cf(s * 1.75, 1.65, 0) * ang(0, 0, s * 10), g, METAL)
		b:box(v(1.06, 0.2, 1.06), cf(s * 1.75, 1.6, 0) * ang(0, 0, s * 10), y, NEON)
		b:box(v(0.85, 0.55, 0.9), cf(s * 1.82, 1.05, 0) * ang(0, 0, s * 10), k)
	end
	-- хвост-мультитул
	b:limb("Tail", v(0, 1.8, 0.8))
	b:cyl(0.34, 1.5, cf(0, 1.75, 1.5) * ang(78, 0, 0), k)
	b:cyl(0.34, 1.4, cf(0, 2.2, 2.5) * ang(30, 0, 0), k)
	b:cyl(0.34, 1.2, cf(0, 3.3, 2.8) * ang(-8, 0, 0), k)
	b:cyl(0.7, 1, cf(0, 4.15, 2.6) * ang(-24, 0, 0), g, METAL)
	b:cyl(0.78, 0.4, cf(0, 4.15, 2.6) * ang(-24, 0, 0), y, NEON)
	b:head(0, 3.4, 0)
	b:ball(v(2.8, 2.4, 2.3), v(0, 4.5, 0), k)
	b:ball(v(2.1, 1.35, 1), v(0, 3.95, -0.85), skin)
	b:box(v(2.6, 0.95, 0.7), v(0, 4.7, -0.95), g, METAL)
	b:box(v(2.35, 0.75, 0.2), v(0, 4.7, -1.28), rgb(48, 28, 20))
	for _, s in { -1, 1 } do
		b:ball(v(0.45, 1.5, 1.4), v(s * 1.5, 4.4, 0.05), k)
		b:ball(v(0.4, 1.2, 1.1), v(s * 1.58, 4.4, -0.12), skin)
		-- глаза «^ ^»
		b:box(v(0.42, 0.14, 0.08), cf(s * 0.58 - 0.14, 4.7, -1.4) * ang(0, 0, 42), y, NEON, "HeadEye")
		b:box(v(0.42, 0.14, 0.08), cf(s * 0.58 + 0.14, 4.7, -1.4) * ang(0, 0, -42), y, NEON, "HeadEye")
	end
	for i, q in { { 0, 5.5, -0.5, -18, 1.3 }, { -0.5, 5.4, -0.1, 12, 1 }, { 0.45, 5.4, 0.2, 32, 0.95 } } do
		b:spike(0.8, q[5], cf(q[1], q[2], q[3]) * ang(q[4], 0, (i - 2) * -14) * ang(0, 90, 0), k)
	end
	b:limb("HeadJaw", v(0, 3.85, -0.9))
	b:ball(v(1, 0.55, 0.3), v(0, 3.68, -1.28), rgb(95, 30, 40))
	b:ball(v(0.6, 0.26, 0.2), v(0, 3.55, -1.4), rgb(240, 100, 100))
	b:body()
end

-- Язык плазмы: синее тело, голубая сердцевина, белый жар
local function plasma(b, w: number, len: number, at: CFrame)
	b:ball(v(w, len * 0.8, w), at * cf(0, len * 0.3, 0), rgb(50, 120, 255), NEON)
	b:ball(v(w * 0.55, len * 0.7, w * 0.55), at * cf(w * 0.14, len * 0.72, 0) * ang(0, 0, -14), rgb(50, 120, 255), NEON)
	b:ball(v(w * 0.72, len * 0.6, w * 0.72), at * cf(0, len * 0.26, -w * 0.22), rgb(95, 235, 255), NEON)
	b:ball(v(w * 0.34, len * 0.36, w * 0.34), at * cf(0, len * 0.2, -w * 0.46), rgb(225, 252, 255), NEON)
end

function D.PlasmaDragon(b)
	local u, d, belly, m, c, bone = rgb(104, 54, 190), rgb(66, 32, 134), rgb(190, 180, 216), rgb(176, 92, 246), rgb(95, 238, 255), rgb(238, 230, 238)
	b:ball(v(2.9, 2.7, 4), v(0, 2.7, 0.8), u)
	b:ball(v(3, 3, 2.5), v(0, 3.1, -0.7), u)
	for i = 0, 3 do
		b:ball(v(1.75 - i * 0.1, 0.95, 1), cf(0, 3.9 - i * 0.62, -1.5 + i * 0.14) * ang(-20 + i * 14, 0, 0), if i % 2 == 0 then belly else shade(belly, -0.1))
	end
	b:ball(v(1.7, 2, 1.8), cf(0, 4.5, -1) * ang(-18, 0, 0), u)
	for i = 0, 3 do
		b:spike(0.55, 1 - i * 0.12, cf(0, 4.5 - i * 0.24, -0.1 + i * 0.75) * ang(36, 0, 0), d)
	end
	for _, s in { -1, 1 } do
		local L = if s < 0 then "L" else "R"
		b:limb("LegF" .. L, v(s * 1.2, 2.9, -0.9))
		b:ball(v(1.5, 2.1, 1.7), v(s * 1.4, 2.3, -1), u)
		b:ball(v(1.15, 1.6, 1.25), v(s * 1.5, 1, -1.15), u)
		b:ball(v(1.5, 0.8, 1.9), v(s * 1.5, 0.4, -1.45), d)
		b:ball(v(0.22, 1.1, 0.2), cf(s * 1.3, 1.6, -1.78) * ang(-10, 0, 32), c, NEON)
		b:ball(v(0.2, 0.75, 0.2), cf(s * 1.68, 1.45, -1.76) * ang(-10, 0, -38), c, NEON)
		for i = -1, 1 do
			b:spike(0.36, 0.5, cf(s * 1.5 + i * 0.45, 0.28, -2.15) * ang(-100, 0, 0), bone)
		end
		b:limb("LegB" .. L, v(s * 1, 2.4, 1.7))
		b:ball(v(1.5, 2.3, 2.1), v(s * 1.25, 1.95, 1.8), u)
		b:ball(v(1.4, 0.85, 1.9), v(s * 1.35, 0.42, 1.4), d)
		for i = -1, 1, 2 do
			b:spike(0.34, 0.42, cf(s * 1.35 + i * 0.32, 0.26, 0.65) * ang(-100, 0, 0), bone)
		end
		-- крылья: кость, пальцы, перепонка
		b:limb("Wing" .. L, v(s * 0.9, 4.1, 0.3))
		b:ball(v(2.7, 0.42, 0.42), cf(s * 1.95, 4.85, 0.45) * ang(0, 0, s * 36), d)
		for i = 0, 2 do
			local at = cf(s * 2.9, 5.5, 0.5) * ang(0, 0, s * (-28 - i * 34))
			local len = 2.9 - i * 0.45
			b:ball(v(len, 0.26, 0.26), at * cf(s * len / 2, 0, 0), d)
			b:ball(v(len * 0.95, 1.15, 0.12), at * cf(s * len * 0.42, -0.5, 0.03), if i == 1 then shade(m, -0.12) else m)
		end
	end
	b:limb("Tail", v(0, 2.5, 2.1))
	for i = 0, 3 do
		local k = 1.6 - i * 0.28
		b:ball(v(k, k, 1.5), v(0, 2.4 + i * i * 0.13, 2.9 + i * 0.78), if i % 2 == 0 then u else shade(u, -0.12))
	end
	plasma(b, 1.5, 2.6, cf(0, 3.5, 5.5) * ang(28, 0, 0))
	b:head(0, 4.8, -0.9)
	b:ball(v(2.7, 2.1, 2.5), v(0, 5.75, -1.5), u)
	b:ball(v(1.9, 1.05, 1.9), v(0, 5.5, -2.75), u)
	for _, s in { -1, 1 } do
		b:ball(v(0.18, 0.14, 0.14), v(s * 0.32, 5.8, -3.6), BLACK)
		b:ball(v(1.15, 0.38, 0.7), cf(s * 0.72, 6.4, -2.3) * ang(0, 0, s * 22), d)
		b:ball(v(0.86, 0.72, 0.26), cf(s * 0.74, 6.02, -2.5) * ang(0, s * -14, s * 14), rgb(20, 14, 40), nil, "HeadEye")
		b:ball(v(0.7, 0.56, 0.24), cf(s * 0.74, 6, -2.57) * ang(0, s * -14, s * 14), c, NEON, "HeadEye")
		b:ball(v(0.2, 0.44, 0.14), v(s * 0.7, 6, -2.68), rgb(12, 40, 90), nil, "HeadEye")
		b:spike(0.8, 1.3, cf(s * 1.15, 5.7, -1) * ang(20, 0, s * -100), d)
		b:spike(0.6, 1, cf(s * 1.05, 5.15, -1.2) * ang(20, 0, s * -122), d)
		b:spike(0.2, 0.36, cf(s * 0.62, 5.16, -3.15) * ang(180, 0, 0), WHITE)
		b:ball(v(0.85, 1.2, 0.85), cf(s * 0.85, 6.75, -1.1) * ang(12, 0, s * -18), rgb(128, 108, 222))
		b:limb(if s < 0 then "HeadFlameL" else "HeadFlameR", v(s * 0.95, 7, -1))
		plasma(b, 0.95, 2.1, cf(s * 0.98, 7.05, -1) * ang(14, 0, s * -16))
		b:head(0, 4.8, -0.9)
	end
	b:limb("HeadJaw", v(0, 5, -1.7))
	b:ball(v(1.7, 0.6, 2.1), v(0, 4.95, -2.45), belly)
	b:ball(v(1.15, 0.2, 1.6), v(0, 5.2, -2.5), rgb(240, 120, 160))
	b:body()
end

function D.ExperimentZero(b)
	local k, p, l, c, g = rgb(28, 22, 42), rgb(98, 52, 178), rgb(150, 80, 240), rgb(90, 245, 255), rgb(150, 145, 172)
	b.aura = rgb(150, 80, 255)
	b:box(v(2.5, 2.5, 1.5), v(0, 3.7, 0), k)
	b:ball(v(1.2, 1.5, 0.7), v(-0.6, 2.8, -0.6), p)
	b:ball(v(1.6, 1.9, 0.8), v(0.4, 3.6, 0.6), p)
	-- треснувшее ядро в зажимах
	b:limb("Core", v(0, 4, -0.85))
	b:ball(v(1.1, 1.1, 0.6), v(0, 4, -0.95), rgb(190, 250, 255), NEON)
	for i = 0, 2 do
		b:box(v(1.65, 0.07, 0.1), cf(0, 4, -1.28) * ang(0, 0, 20 + i * 62), WHITE, NEON)
	end
	b:body()
	b:ball(v(1.9, 1.9, 1.1), v(0, 4, -0.8), c, GLASS, nil, 0.5)
	for _, a in { 45, 135, 225, 315 } do
		b:box(v(0.6, 0.38, 0.5), cf(0, 4, -0.95) * ang(0, 0, a) * cf(1, 0, 0), g, METAL)
	end
	for _, s in { -1, 1 } do
		b:body()
		b:cyl(0.34, 1.7, cf(s * 0.95, 4.75, 0) * ang(90, 0, 0), g, METAL)
		b:limb(if s < 0 then "LegL" else "LegR", v(s * 0.68, 2.5, 0))
		b:box(v(1.2, 1.5, 1.35), v(s * 0.68, 1.85, 0), k)
		b:box(v(1.35, 1.2, 1.5), v(s * 0.7, 0.6, 0), l)
		b:ball(v(0.8, 1.3, 0.4), v(s * 0.8, 1.25, -0.65), l)
		b:ball(v(0.42, 0.55, 0.2), v(s * 0.7, 0.75, -0.8), k)
		b:limb(if s < 0 then "ArmL" else "ArmR", v(s * 1.4, 4.7, 0))
		b:box(v(1.05, 1.4, 1.15), cf(s * 1.95, 4.2, 0) * ang(0, 0, s * 16), k)
		b:box(v(1.2, 1.6, 1.3), cf(s * 2.35, 2.95, 0) * ang(0, 0, s * 16), l)
		b:ball(v(0.42, 0.6, 0.2), cf(s * 2.35, 3.2, -0.68) * ang(0, 0, s * 16), k)
		b:box(v(0.85, 0.4, 0.95), cf(s * 2.6, 2.05, 0) * ang(0, 0, s * 16), k)
		b:ball(v(0.4, 1.2, 0.4), v(s * 2.95, 1.9, -0.3), l)
		-- парящий глаз
		b:limb(if s < 0 then "FloatL" else "FloatR", v(s * 3, 5.7, -0.4))
		b:ball(v(1.5, 0.8, 0.5), cf(s * 3, 5.7, -0.4) * ang(0, 0, s * 22), rgb(44, 28, 70))
		b:ball(v(0.6, 0.62, 0.3), v(s * 3, 5.7, -0.58), c, NEON)
		b:box(v(0.1, 0.42, 0.1), v(s * 3, 5.7, -0.75), BLACK)
	end
	b:head(0, 4.9, 0)
	b:ball(v(2.9, 2.7, 2.6), v(0, 6, 0.3), l)
	b:ball(v(2.1, 1.95, 1.7), v(0, 5.8, -0.55), rgb(14, 11, 20))
	b:ball(v(0.65, 0.3, 0.2), cf(-0.46, 5.9, -1.36) * ang(0, 0, -30), c, NEON, "HeadEye")
	b:ball(v(0.65, 0.3, 0.2), cf(0.46, 5.9, -1.36) * ang(0, 0, 30), c, NEON, "HeadEye")
	b:ball(v(0.6, 0.35, 0.6), v(-0.8, 7, -0.3), k)
	b:limb("HeadDrip", v(0, 6.8, 0))
	b:ball(v(0.55, 1, 0.45), v(0.15, 6.65, -1.05), l)
	for _, s in { -1, 1 } do
		b:ball(v(0.65, 1.7, 1), v(s * 1.2, 5.3, -0.25), p)
		b:cyl(0.42, 1.1, cf(s * 1.25, 7, 0.2) * ang(0, 0, s * -42), l)
		b:ball(v(0.62, 0.62, 0.62), v(s * 1.7, 7.45, 0.2), l)
	end
	b:body()
	for i = 0, 3 do
		b:spike(0.45, 0.6, cf(0, 2.6 + (i % 2) * 2, 0) * ang(0, i * 90 + 45, 0) * cf(0, 0, -3.1) * ang(30, i * 40, 20), if i % 2 == 0 then p else k, nil, "Orbit")
	end
end

---------------------------------------------------------------- ТОЛЬКО ИЗ ЯИЦ

-- Basic: малыши с фермы
function D.EggyChick(b)
	local y, s, o = rgb(255, 220, 80), rgb(250, 245, 235), rgb(255, 150, 50)
	b:ball(v(2.7, 2.3, 2.6), v(0, 1.35, 0), s)
	for i = 0, 6 do
		b:spike(0.95, 0.75, cf(0, 1.6, 0) * ang(0, i * 51.4, 0) * cf(0, 0, -1.15) * ang(6, 90, 0), s)
	end
	b:head(0, 2, 0)
	b:ball(v(2.2, 2.1, 2.1), v(0, 2.75, 0), y)
	b:eyes(3, -0.95, 0.45, 0.5)
	b:spike(0.6, 0.6, cf(0, 2.6, -0.95) * ang(-90, 0, 0), o)
	-- шапочка из скорлупы
	b:ball(v(1.5, 0.9, 1.5), cf(0.15, 3.65, 0.1) * ang(0, 0, -10), s)
	b:ball(v(0.4, 0.2, 0.4), v(-0.25, 3.98, -0.3), rgb(120, 200, 255))
	b:body()
	b:ball(v(0.35, 1.1, 0.9), cf(-1.25, 2.3, 0) * ang(0, 0, -35), y, nil, "WingL")
	b:ball(v(0.35, 1.1, 0.9), cf(1.25, 2.3, 0) * ang(0, 0, 35), y, nil, "WingR")
	b:ball(v(0.5, 0.5, 0.2), v(0.5, 1.2, -1.2), rgb(120, 200, 255))
	b:ball(v(0.6, 0.6, 0.2), v(-0.55, 0.95, -1.12), rgb(255, 170, 200))
	b:feet(0.55, 0.65, o)
end

function D.CloudLamb(b)
	local w, sky, skin = rgb(248, 250, 255), rgb(170, 215, 255), rgb(90, 80, 110)
	for _, p in { { 0, 2.2, 0.4, 2.5 }, { -0.9, 2.2, -0.3, 1.6 }, { 0.9, 2.2, -0.3, 1.6 }, { -0.9, 2.3, 1.2, 1.6 }, { 0.9, 2.3, 1.2, 1.6 }, { 0, 3, 0.7, 1.7 }, { 0, 1.5, 0.4, 1.9 } } do
		b:ball(v(p[4], p[4] * 0.9, p[4]), v(p[1], p[2], p[3]), if p[2] < 2 then sky else w)
	end
	b:head(0, 2.6, -0.8)
	b:ball(v(1.5, 1.5, 1.3), v(0, 2.8, -1.4), skin)
	b:ball(v(1.5, 0.9, 1.1), v(0, 3.6, -1.2), w)
	b:ball(v(0.7, 0.6, 0.6), v(-0.55, 3.45, -1.5), w)
	b:ball(v(0.7, 0.6, 0.6), v(0.55, 3.45, -1.5), w)
	b:eyes(2.95, -1.98, 0.36, 0.42)
	b:ball(v(0.4, 0.2, 0.2), v(0, 2.5, -2.02), rgb(255, 160, 190))
	for _, s in { -1, 1 } do
		b:ball(v(0.9, 0.35, 0.5), cf(s * 1, 2.95, -1.25) * ang(0, 0, s * -20), skin)
	end
	b:body()
	b:legs(0.6, 0.8, 0.45, 1.2, skin)
	b:ball(v(0.8, 0.8, 0.8), v(0, 2.7, 2.1), w, nil, "Tail")
end

function D.HoneyBee(b)
	local y, k = rgb(255, 200, 45), rgb(60, 42, 40)
	b:ball(v(2.5, 2.3, 3.1), v(0, 2.2, 0.5), y)
	b:ball(v(2.62, 2.42, 0.6), v(0, 2.2, 0.35), k)
	b:ball(v(2.35, 2.15, 0.55), v(0, 2.2, 1.2), k)
	b:spike(0.45, 0.9, cf(0, 2.2, 1.95) * ang(90, 0, 0), k, nil, "Tail")
	b:head(0, 2.4, -0.7)
	b:ball(v(2, 1.9, 1.7), v(0, 2.6, -1.3), y)
	b:eyes(2.8, -2.05, 0.48, 0.6)
	b:mouth(2.2, -2.08, 0.5)
	for _, s in { -1, 1 } do
		b:cyl(0.12, 0.9, cf(s * 0.45, 3.75, -1.3) * ang(0, 0, s * -20), k)
		b:ball(v(0.35, 0.35, 0.35), v(s * 0.62, 4.2, -1.3), rgb(255, 150, 40), NEON)
	end
	b:body()
	for _, s in { -1, 1 } do
		local n = if s < 0 then "WingL" else "WingR"
		b:ball(v(2.2, 0.15, 1.3), cf(s * 1.6, 3.6, 0.2) * ang(0, s * 12, s * 28), rgb(215, 240, 255), GLASS, n, 0.35)
		b:ball(v(1.5, 0.13, 0.9), cf(s * 1.4, 3.4, 1.2) * ang(0, s * -20, s * 22), rgb(215, 240, 255), GLASS, n, 0.35)
	end
	-- горшок мёда
	b:cyl(1.1, 0.9, v(0, 0.75, -0.3), rgb(200, 110, 60))
	b:cyl(1.25, 0.25, v(0, 1.2, -0.3), rgb(255, 170, 30), NEON)
	b:feet(0.6, 0.45, k)
end

function D.RainbowUnicorn(b)
	local w, gold = rgb(250, 244, 255), rgb(255, 205, 70)
	local hues = { rgb(255, 95, 130), rgb(255, 170, 60), rgb(255, 230, 90), rgb(100, 220, 140), rgb(90, 180, 255), rgb(180, 110, 255) }
	b:ball(v(2.1, 2, 3.3), v(0, 2.6, 0.4), w)
	b:head(0, 3.2, -0.8)
	b:ball(v(1.2, 2.1, 1.3), cf(0, 3.7, -1) * ang(-22, 0, 0), w)
	b:ball(v(1.6, 1.5, 1.7), v(0, 4.7, -1.5), w)
	b:ball(v(1.15, 0.95, 1.1), v(0, 4.35, -2.2), rgb(255, 205, 225))
	b:eyes(4.95, -2.15, 0.5, 0.45, rgb(150, 90, 255))
	b:spike(0.4, 1.5, cf(0, 5.3, -1.8) * ang(-18, 0, 0) * FRONT, gold, NEON)
	for _, s in { -1, 1 } do
		b:spike(0.4, 0.6, cf(s * 0.5, 5.3, -1.3) * ang(0, 0, s * -12) * FRONT, w)
	end
	for i, c in hues do
		b:ball(v(0.65, 0.75, 0.75), v(0, 5.45 - i * 0.42, -1 + i * 0.16), c)
	end
	b:body()
	b:legs(0.6, 1, 0.55, 1.9, w)
	for i, c in hues do
		b:ball(v(0.5, 0.6, 0.9), v((i % 2 - 0.5) * 0.3, 3.3 - i * 0.28, 2 + i * 0.2), c, nil, "Tail")
	end
	b:orbit(5, 2.5, 3.2, 0.28, rgb(255, 235, 140), NEON, true)
end

-- Rare: морские
function D.PenguinPete(b)
	local n, w, o = rgb(45, 62, 105), rgb(245, 248, 255), rgb(255, 160, 50)
	b:ball(v(2.4, 3.1, 2.2), v(0, 1.9, 0), n)
	b:ball(v(1.9, 2.4, 1), v(0, 1.65, -0.72), w)
	b:head(0, 2.9, 0)
	b:ball(v(2.1, 1.9, 1.9), v(0, 3.6, 0), n)
	b:ball(v(1.6, 1.2, 0.8), v(0, 3.45, -0.65), w)
	b:eyes(3.75, -0.98, 0.4, 0.42)
	b:spike(0.6, 0.65, cf(0, 3.3, -0.95) * ang(-90, 0, 0), o)
	-- шапка с помпоном
	b:cyl(2, 0.35, v(0, 4.25, 0), w)
	b:ball(v(1.8, 1.5, 1.8), v(0, 4.5, 0), rgb(235, 70, 80))
	b:ball(v(0.6, 0.6, 0.6), v(0, 5.35, 0), w)
	b:body()
	b:cyl(1.9, 0.4, v(0, 2.85, 0), rgb(235, 70, 80))
	b:box(v(0.5, 1.1, 0.25), v(0.5, 2.3, -1.15), rgb(235, 70, 80))
	b:ball(v(0.4, 1.8, 0.9), cf(-1.35, 2, 0) * ang(0, 0, -22), n, nil, "WingL")
	b:ball(v(0.4, 1.8, 0.9), cf(1.35, 2, 0) * ang(0, 0, 22), n, nil, "WingR")
	b:feet(0.55, 0.85, o)
end

function D.CoralAxolotl(b)
	local p, d, l = rgb(255, 165, 195), rgb(255, 90, 140), rgb(255, 215, 225)
	b:ball(v(2, 1.6, 3.4), v(0, 1.3, 0.6), p)
	b:ball(v(1.6, 1, 2.6), v(0, 0.95, 0.3), l)
	b:head(0, 1.6, -0.7)
	b:ball(v(2.8, 1.9, 2.1), v(0, 1.9, -1.5), p)
	b:eyes(2.2, -2.35, 0.85, 0.45)
	b:mouth(1.65, -2.5, 0.9, d)
	for _, s in { -1, 1 } do
		b:ball(v(0.45, 0.25, 0.15), v(s * 1.1, 1.75, -2.2), rgb(255, 120, 150))
		for i = -1, 1 do
			b:ball(v(1.5, 0.35, 0.4), cf(s * 1.75, 2.35 + i * 0.5, -1.1) * ang(0, s * -20, s * (20 + i * 28)), d)
			b:ball(v(0.4, 0.4, 0.4), v(s * 2.35, 2.6 + i * 0.85, -0.95), rgb(255, 205, 90), NEON)
		end
	end
	b:body()
	b:legs(1, 0.9, 0.4, 0.7, p)
	b:ball(v(0.5, 1.3, 2.6), v(0, 1.6, 2.7), p, nil, "Tail")
	b:ball(v(0.25, 1.9, 2.4), v(0, 1.75, 2.9), d, nil, "Tail")
end

function D.PearlClam(b)
	local s, r, m = rgb(110, 90, 200), rgb(165, 145, 255), rgb(255, 170, 200)
	b:ball(v(4, 1.5, 3.4), v(0, 0.9, 0), s)
	b:ball(v(3.5, 0.8, 2.9), v(0, 1.35, -0.1), m)
	for i = -2, 2 do
		b:ball(v(0.75, 0.7, 0.9), v(i * 0.8, 1.05, -1.5 + math.abs(i) * 0.3), r)
	end
	-- верхняя створка дышит вместе с головой
	b:head(0, 1.5, 1.4)
	b:ball(v(4, 3.2, 1.3), cf(0, 2.8, 1.1) * ang(-14, 0, 0), s)
	b:ball(v(3.4, 2.6, 0.9), cf(0, 2.75, 0.75) * ang(-14, 0, 0), m)
	for i = -2, 2 do
		b:ball(v(0.75, 0.75, 1), v(i * 0.8, 4.2 - math.abs(i) * 0.4, 1.25), r)
	end
	b:body()
	b:ball(v(1.8, 1.8, 1.8), v(0, 2.2, -0.3), rgb(255, 250, 240), NEON)
	b:eyes(2.35, -1.1, 0.4, 0.45)
	b:mouth(1.9, -1.15, 0.4)
	b:orbit(4, 2.5, 2.4, 0.35, rgb(200, 240, 255), GLASS)
end

function D.StormShark(b)
	local c, w, z = rgb(60, 95, 160), rgb(225, 235, 250), rgb(255, 235, 80)
	b:ball(v(2.6, 2.5, 5), v(0, 2.5, 0.4), c)
	b:ball(v(2.1, 1.7, 4.3), v(0, 2.05, 0.1), w)
	b:spike(1.5, 1.8, cf(0, 3.5, 0.5) * ang(28, 0, 0), c)
	b:spike(0.6, 1.2, cf(0, 3.7, -0.1) * ang(28, 0, 0), z, NEON)
	b:head(0, 2.6, -1)
	b:ball(v(2.2, 1.6, 2.4), v(0, 2.9, -1.8), c)
	b:ball(v(1.8, 0.9, 1.6), v(0, 2.2, -1.9), rgb(120, 30, 50))
	for i = -2, 2 do
		b:spike(0.3, 0.42, cf(i * 0.34, 2.55, -2.65 + math.abs(i) * 0.12) * ang(180, 0, 0) * FRONT, WHITE)
	end
	b:eyes(3.15, -2.45, 0.8, 0.42, z)
	b:body()
	for _, s in { -1, 1 } do
		b:box(v(2.1, 0.25, 1), cf(s * 1.9, 2, 0) * ang(0, s * -25, s * -20), c, nil, if s < 0 then "WingL" else "WingR")
		for i = 0, 2 do
			b:box(v(0.1, 0.8, 0.13), cf(s * 1.27, 2.7, -0.4 + i * 0.35) * ang(0, 0, s * 8), z, NEON)
		end
	end
	b:ball(v(0.9, 1, 1.6), v(0, 2.6, 3), c, nil, "Tail")
	b:spike(1, 1.7, cf(0, 2.7, 3.5) * ang(32, 0, 0), c, nil, "Tail")
	b:spike(0.8, 1.2, cf(0, 2.5, 3.5) * ang(140, 0, 0), c, nil, "Tail")
	b:orbit(4, 3, 2.6, 0.4, z, NEON, true)
end

-- Epic: сладости
function D.GummyBear(b)
	local c, l = rgb(255, 80, 110), rgb(255, 150, 165)
	b:ball(v(2.6, 2.8, 2.2), v(0, 1.9, 0), c)
	b:ball(v(1.7, 1.8, 0.7), v(0, 1.8, -0.9), l)
	b:head(0, 2.9, 0)
	b:ball(v(2.4, 2.2, 2.1), v(0, 3.8, 0), c)
	b:ball(v(1.1, 0.8, 0.7), v(0, 3.45, -0.95), l)
	b:ball(v(0.4, 0.28, 0.25), v(0, 3.65, -1.3), rgb(130, 20, 50))
	b:eyes(4.1, -0.95, 0.5, 0.42)
	b:ball(v(0.5, 0.3, 0.2), cf(-0.5, 4.65, -0.65) * ang(0, 0, 25), WHITE, nil, nil, 0.3)
	for _, s in { -1, 1 } do
		b:ball(v(0.95, 0.95, 0.6), v(s * 0.9, 4.75, 0), c)
		b:ball(v(0.5, 0.5, 0.3), v(s * 0.9, 4.75, -0.25), l)
	end
	b:body()
	b:ball(v(0.85, 1.4, 0.9), cf(-1.4, 2.3, -0.3) * ang(-30, 0, -30), c, nil, "WingL")
	b:ball(v(0.85, 1.4, 0.9), cf(1.4, 2.3, -0.3) * ang(-30, 0, 30), c, nil, "WingR")
	b:feet(0.75, 1.15, c)
end

function D.DonutPug(b)
	local f, k, pink = rgb(225, 180, 125), rgb(70, 50, 50), rgb(255, 130, 185)
	-- пончик вместо туловища: кольцо из шаров с глазурью
	for i = 0, 7 do
		local at = cf(0, 2.3, 0.6) * ang(0, 0, i * 45) * cf(0, 1.05, 0)
		b:ball(v(1.35, 1.2, 1.9), at, f)
		b:ball(v(1.3, 1.1, 1.2), at * cf(0, 0.05, -0.45), pink)
		b:box(v(0.12, 0.4, 0.12), at * cf(0, 0.1, -1.05) * ang(0, 0, i * 70), if i % 3 == 0 then rgb(110, 220, 255) elseif i % 3 == 1 then rgb(255, 230, 90) else WHITE)
	end
	b:head(0, 2.6, -0.6)
	b:ball(v(2.1, 1.9, 1.7), v(0, 3, -1.5), f)
	b:ball(v(1.2, 0.85, 0.7), v(0, 2.65, -2.2), k)
	b:eyes(3.2, -2.2, 0.6, 0.55)
	b:ball(v(0.4, 0.5, 0.15), v(0, 2.25, -2.45), rgb(255, 110, 140))
	for _, s in { -1, 1 } do
		b:ball(v(0.4, 0.9, 0.7), cf(s * 1, 3.45, -1.3) * ang(0, 0, s * 25), k)
	end
	b:body()
	b:legs(0.75, 0.75, 0.5, 1.2, f)
	b:ball(v(0.6, 0.6, 0.6), v(0, 3.3, 1.8), f, nil, "Tail")
end

function D.SundaeGolem(b)
	local cone, van, st, ch = rgb(215, 155, 85), rgb(255, 245, 220), rgb(255, 150, 185), rgb(105, 62, 45)
	b:cyl(2.6, 0.8, v(0, 1.6, 0), cone)
	b:cyl(3.1, 0.9, v(0, 2.3, 0), cone)
	for i = 0, 5 do
		b:box(v(0.12, 1.5, 0.12), cf(0, 2, 0) * ang(0, i * 60, 0) * cf(0, 0, -1.52) * ang(0, 0, 20), rgb(170, 110, 55))
	end
	b:ball(v(3.7, 2.4, 3.3), v(0, 3.5, 0), van)
	b:eyes(3.8, -1.5, 0.62, 0.65)
	b:mouth(3, -1.65, 0.9, ch)
	b:head(0, 4.4, 0)
	b:ball(v(3, 2.1, 2.8), v(0, 5, 0), st)
	b:ball(v(2.2, 1.7, 2.1), v(0, 6.2, 0), ch)
	b:ball(v(0.75, 0.75, 0.75), v(0, 7.25, 0), rgb(235, 30, 60), NEON)
	b:cyl(0.12, 0.6, cf(0.1, 7.8, 0) * ang(0, 0, -20), rgb(80, 150, 60))
	b:cyl(0.45, 2.4, cf(1, 6.9, 0.3) * ang(0, 0, -28), cone)
	for i = 0, 4 do
		b:box(v(0.14, 0.45, 0.14), cf(0, 5.4, 0) * ang(0, i * 72, 0) * cf(0, 0, -1.33) * ang(0, 0, i * 50), ({ rgb(110, 220, 255), rgb(255, 230, 90), rgb(140, 235, 120) })[i % 3 + 1])
	end
	b:body()
	for _, s in { -1, 1 } do
		local n = if s < 0 then "WingL" else "WingR"
		b:ball(v(1.3, 1.9, 1.3), cf(s * 2.2, 3.2, 0) * ang(0, 0, s * 22), van, nil, n)
		b:ball(v(1.5, 1.4, 1.5), v(s * 2.7, 2, -0.2), st, nil, n)
		b:box(v(1.1, 1.3, 1.2), v(s * 0.75, 0.65, 0), cone, nil, if s < 0 then "Leg1" else "Leg2")
	end
end

function D.CandyDragon(b)
	local mint, pink, w = rgb(120, 235, 205), rgb(255, 110, 175), rgb(255, 250, 250)
	drake(b, pink, rgb(255, 225, 235), rgb(255, 245, 120), mint, nil)
	-- карамельные полосы, леденец на хвосте, мармелад на спине
	for i = 0, 3 do
		b:cyl(2.5 - math.abs(i - 1.5) * 0.35, 0.22, cf(0, 2.85, -0.9 + i * 0.8) * ang(90, 0, 0), if i % 2 == 0 then w else mint)
	end
	b:cyl(1.9, 0.5, cf(0, 4.4, 4.6) * ang(90, 0, 0), rgb(255, 80, 110), nil, "Tail")
	b:cyl(1.3, 0.56, cf(0, 4.4, 4.6) * ang(90, 0, 0), w, nil, "Tail")
	b:cyl(0.7, 0.62, cf(0, 4.4, 4.6) * ang(90, 0, 0), rgb(255, 80, 110), nil, "Tail")
	b:orbit(6, 3.2, 3.2, 0.42, rgb(255, 230, 120), NEON)
end

-- Legendary: легенды востока и сокровища
function D.SamuraiPanda(b)
	local w, k, r, g = rgb(245, 245, 240), rgb(48, 44, 56), rgb(205, 45, 55), rgb(255, 200, 60)
	b:ball(v(2.9, 2.9, 2.4), v(0, 2.2, 0), w)
	b:box(v(2.6, 1.4, 0.4), v(0, 2.5, -1.05), r)
	b:box(v(2.7, 0.22, 0.46), v(0, 2.9, -1.08), g, METAL)
	b:box(v(2.7, 0.22, 0.46), v(0, 2.2, -1.08), g, METAL)
	b:head(0, 3.3, 0)
	b:ball(v(2.7, 2.3, 2.2), v(0, 4.2, -0.1), w)
	b:ball(v(0.8, 0.95, 0.3), cf(-0.6, 4.3, -1.08) * ang(0, 0, -25), k)
	b:ball(v(0.8, 0.95, 0.3), cf(0.6, 4.3, -1.08) * ang(0, 0, 25), k)
	b:eyes(4.35, -1.22, 0.55, 0.3, g)
	b:ball(v(0.4, 0.28, 0.25), v(0, 3.85, -1.22), k)
	b:cyl(2.9, 0.4, v(0, 4.95, 0), r)
	b:ball(v(2.4, 1.6, 2.2), v(0, 5.2, 0), r)
	for _, s in { -1, 1 } do
		b:ball(v(0.85, 0.85, 0.5), v(s * 1.2, 5.1, 0.2), k)
		b:spike(0.5, 1.5, cf(s * 0.35, 5.6, -0.95) * ang(0, 0, s * -32) * FRONT, g, METAL)
	end
	b:body()
	for _, s in { -1, 1 } do
		local n = if s < 0 then "WingL" else "WingR"
		b:ball(v(0.95, 1.8, 1), cf(s * 1.6, 2.4, -0.2) * ang(0, 0, s * 25), k, nil, n)
		b:box(v(1.2, 0.5, 1.3), cf(s * 1.6, 3.2, 0) * ang(0, 0, s * -25), r, nil, n)
	end
	b:box(v(0.16, 3, 0.32), cf(2.1, 3, -0.9) * ang(-15, 0, 0), rgb(225, 235, 250), METAL, "WingR")
	b:box(v(0.7, 0.14, 0.7), cf(2.1, 1.6, -0.55) * ang(-15, 0, 0), g, METAL, "WingR")
	b:feet(0.8, 1.15, k)
end

function D.MimicChest(b)
	local wood, dark, g = rgb(150, 88, 48), rgb(95, 52, 34), rgb(255, 205, 60)
	b:box(v(4, 1.9, 2.8), v(0, 1.4, 0), wood)
	b:box(v(4.1, 0.3, 2.9), v(0, 0.55, 0), g, METAL)
	b:box(v(3.5, 0.3, 2.3), v(0, 2.35, 0), g, NEON)
	for i = 0, 4 do
		b:ball(v(0.7, 0.35, 0.7), v(-1.4 + i * 0.7, 2.55, -0.2 + (i % 2) * 0.6), g, METAL)
		b:spike(0.55, 0.65, cf(-1.5 + i * 0.75, 2.3, -1.3) * FRONT, WHITE)
	end
	b:box(v(1.1, 0.2, 1.8), cf(0.4, 2.35, -1.8) * ang(-18, 0, 0), rgb(230, 70, 110), nil, "Tail")
	b:head(0, 2.4, 1.4)
	local lid = cf(0, 2.4, 1.4) * ang(28, 0, 0)
	b:box(v(4, 1, 2.8), lid * cf(0, 0.6, -1.4), wood)
	b:box(v(3.6, 0.5, 2.4), lid * cf(0, 1.25, -1.4), dark)
	b:box(v(0.45, 1.6, 2.9), lid * cf(-1.4, 0.75, -1.4), g, METAL)
	b:box(v(0.45, 1.6, 2.9), lid * cf(1.4, 0.75, -1.4), g, METAL)
	for i = 0, 4 do
		b:spike(0.55, 0.65, lid * cf(-1.5 + i * 0.75, 0.15, -2.65) * ang(180, 0, 0) * FRONT, WHITE)
	end
	for _, s in { -1, 1 } do
		b:ball(v(0.75, 0.6, 0.3), lid * cf(s * 0.75, 0.75, -2.85) * ang(0, 0, s * 18), rgb(255, 60, 60), NEON, "HeadEye")
	end
	b:body()
	for _, s in { -1, 1 } do
		b:box(v(0.7, 0.5, 0.9), v(s * 1.4, 0.25, -0.9), dark, nil, if s < 0 then "Leg1" else "Leg2")
	end
end

function D.Kitsune(b)
	local c, w, f = rgb(255, 135, 50), rgb(255, 246, 235), rgb(90, 190, 255)
	b:ball(v(1.9, 1.9, 3), v(0, 2.3, 0), c)
	b:ball(v(1.4, 1.5, 1.2), v(0, 2.3, -1.1), w)
	b:head(0, 3, -0.9)
	b:ball(v(2.2, 1.8, 1.8), v(0, 3.6, -1.5), c)
	b:ball(v(1.6, 0.9, 1.1), v(0, 3.25, -1.95), w)
	b:spike(0.6, 0.8, cf(0, 3.35, -2.35) * ang(-90, 0, 0), w)
	b:ball(v(0.25, 0.22, 0.22), v(0, 3.38, -3.1), BLACK)
	b:eyes(3.85, -2.25, 0.5, 0.42, f)
	b:box(v(0.18, 0.5, 0.15), v(0, 4.3, -2.2), rgb(230, 40, 60), NEON)
	for _, s in { -1, 1 } do
		b:spike(0.85, 1.4, cf(s * 0.7, 4.1, -1.3) * ang(0, 0, s * -14) * FRONT, c)
		b:spike(0.45, 0.8, cf(s * 0.7, 4.2, -1.6) * ang(0, 0, s * -14) * FRONT, w)
	end
	b:body()
	b:legs(0.55, 0.95, 0.5, 1.6, c)
	-- девять хвостов веером, на концах синее пламя
	for i = -4, 4 do
		local at = cf(0, 2.5, 1.2) * ang(0, 0, i * -21) * ang(28, 0, 0)
		b:ball(v(0.75, 2.8, 0.75), at * cf(0, 1.6, 0), c, nil, "Tail")
		b:ball(v(0.6, 0.95, 0.6), at * cf(0, 3, 0), if i % 2 == 0 then f else w, if i % 2 == 0 then NEON else nil, "Tail")
	end
end

function D.JadeEmperor(b)
	local j, d, g, r = rgb(50, 190, 130), rgb(25, 120, 90), rgb(255, 210, 70), rgb(230, 55, 60)
	b.aura = g
	-- тело кольцами
	for i = 0, 8 do
		local a = i * 0.85
		local s = 1.9 - i * 0.09
		b:ball(v(s, s, s), v(math.cos(a) * 1.5, 0.95 + i * 0.42, math.sin(a) * 1.3 + 0.6), if i % 2 == 0 then j else d)
	end
	for i = 0, 3 do
		b:ball(v(1.5, 1.3, 1.4), v(0, 4.6 + i * 0.5, 0.5 - i * 0.35), if i % 2 == 0 then j else d)
	end
	b:head(0, 6.2, -0.6)
	b:ball(v(2.1, 1.7, 2.1), v(0, 6.9, -1.1), j)
	b:box(v(1.4, 0.7, 1.4), v(0, 6.6, -2.3), j)
	b:box(v(1.2, 0.25, 1.2), v(0, 6.15, -2.1), r)
	b:eyes(7.25, -1.95, 0.6, 0.5, g)
	b:ball(v(1, 0.8, 1), v(0, 5.95, -1.2), g)
	-- корона императора
	b:cyl(1.7, 0.5, v(0, 7.8, -0.8), g, METAL)
	for i = -1, 1 do
		b:spike(0.6, 0.9 - math.abs(i) * 0.2, cf(i * 0.55, 8, -1.2) * FRONT, g, METAL)
	end
	for _, s in { -1, 1 } do
		b:cyl(0.2, 1.8, cf(s * 0.9, 8.2, -0.2) * ang(35, 0, s * -30), g, METAL)
		b:cyl(0.12, 2.2, cf(s * 1.5, 6.5, -2.4) * ang(20, 0, s * 65), g, NEON)
	end
	b:body()
	b:ball(v(1.2, 1.2, 1.2), v(0, 3.4, -2.2), rgb(255, 250, 200), NEON, "Tail")
	b:spike(0.9, 1.4, cf(2, 0.8, 0.5) * ang(0, 0, -75) * FRONT, g, nil, "Tail")
	b:orbit(5, 3.1, 4, 0.5, r, NEON)
end

-- Secret: кошмары
function D.LittleReaper(b)
	local k, p, bone = rgb(42, 36, 62), rgb(75, 55, 120), rgb(240, 235, 220)
	b:cyl(2.1, 1.6, v(0, 2.9, 0), k)
	b:ball(v(3, 2.4, 2.7), v(0, 2, 0), k)
	for i = 0, 5 do
		b:spike(1.1, 1.4, cf(0, 1.6, 0) * ang(0, i * 60, 0) * cf(0, 0, -0.9) * ang(170, 90, 0), if i % 2 == 0 then k else p)
	end
	b:head(0, 3.6, 0)
	b:ball(v(2.6, 2.5, 2.4), v(0, 4.6, 0.15), k)
	b:spike(1.2, 1.2, cf(0, 5.4, 0.6) * ang(35, 0, 0), k)
	b:ball(v(1.8, 1.7, 1), v(0, 4.45, -0.75), bone)
	b:ball(v(0.6, 0.7, 0.25), v(-0.4, 4.55, -1.18), BLACK)
	b:ball(v(0.6, 0.7, 0.25), v(0.4, 4.55, -1.18), BLACK)
	b:eyes(4.55, -1.3, 0.4, 0.28, rgb(120, 255, 170))
	b:box(v(0.9, 0.12, 0.15), v(0, 3.95, -1.18), BLACK)
	b:body()
	b:ball(v(0.8, 1.7, 0.8), cf(-1.5, 2.9, -0.3) * ang(0, 0, -35), k, nil, "WingL")
	b:ball(v(0.8, 1.7, 0.8), cf(1.5, 2.9, -0.3) * ang(0, 0, 35), k, nil, "WingR")
	-- коса
	b:cyl(0.2, 5.6, v(2.1, 3.2, -0.6), rgb(130, 90, 60), nil, "WingR")
	b:box(v(1.6, 0.5, 0.12), cf(1.4, 5.9, -0.6) * ang(0, 0, 14), rgb(120, 255, 170), NEON, "WingR")
	b:spike(0.5, 1.4, cf(0.7, 5.7, -0.6) * ang(0, 0, 112) * FRONT, rgb(120, 255, 170), NEON, "WingR")
	b:orbit(3, 2.4, 2.8, 0.45, rgb(120, 255, 170), NEON)
end

function D.PumpkinKing(b)
	local o, d, g, f = rgb(255, 130, 35), rgb(215, 90, 20), rgb(80, 140, 60), rgb(255, 225, 90)
	for _, s in { -1, 1 } do
		b:cyl(0.4, 1.4, v(s * 0.5, 0.75, 0), g, nil, if s < 0 then "Leg1" else "Leg2")
		b:cyl(0.35, 1.9, cf(s * 1.4, 2.5, 0) * ang(0, 0, s * 55), g, nil, if s < 0 then "WingL" else "WingR")
		b:ball(v(0.8, 0.8, 0.8), v(s * 2.2, 1.95, 0), d, nil, if s < 0 then "WingL" else "WingR")
	end
	b:feet(0.5, 0.8, rgb(70, 45, 90))
	b:ball(v(1.8, 2, 1.5), v(0, 2.2, 0), rgb(70, 45, 90))
	b:spike(3, 2.6, cf(0, 1.1, 0.8) * ang(-8, 90, 0), rgb(120, 40, 150))
	b:head(0, 3.1, 0)
	for i = 0, 5 do
		b:ball(v(2, 2.9, 2.2), cf(0, 4.5, 0) * ang(0, i * 60, 0) * cf(0, 0, -0.75), if i % 2 == 0 then o else d)
	end
	for _, s in { -1, 1 } do
		b:spike(0.8, 0.75, cf(s * 0.65, 4.65, -1.75) * ang(0, 0, s * 14) * FRONT, f, NEON, "HeadEye")
	end
	for i = -2, 2 do
		b:box(v(0.42, 0.42, 0.35), cf(i * 0.4, 3.85 + math.abs(i) * 0.14, -1.72 + math.abs(i) * 0.14) * ang(0, 0, 45), f, NEON)
	end
	b:cyl(1.5, 0.45, v(0, 6.05, 0), rgb(255, 205, 60), METAL)
	for i = 0, 4 do
		b:spike(0.55, 0.8, cf(0, 6.2, 0) * ang(0, i * 72, 0) * cf(0, 0, -0.62) * FRONT, rgb(255, 205, 60), METAL)
	end
	b:body()
	b:orbit(4, 3, 3.6, 0.5, f, NEON)
end

function D.Cerberus(b)
	local c, d, f, y = rgb(70, 38, 44), rgb(42, 24, 32), rgb(255, 100, 30), rgb(255, 215, 80)
	b:ball(v(3, 2.5, 4), v(0, 2.7, 0.5), c)
	b:ball(v(3.3, 2.2, 1.8), v(0, 2.9, -0.8), d)
	b:legs(1, 1.3, 0.85, 2, c)
	b:head(0, 3.2, -0.9)
	for i = -1, 1 do
		local h = cf(i * 1.7, 4.2 + (if i == 0 then 0.7 else 0), -1.7 + math.abs(i) * 0.35) * ang(0, i * -22, 0)
		b:cyl(0.95, 1.5, h * cf(-i * 0.35, -0.9, 0.5) * ang(-25, 0, i * -20), c)
		b:ball(v(1.6, 1.5, 1.6), h, c)
		b:box(v(0.9, 0.5, 0.9), h * cf(0, -0.1, -0.95), c)
		b:box(v(0.8, 0.2, 0.8), h * cf(0, -0.52, -0.85) * ang(14, 0, 0), f, NEON)
		for _, s in { -1, 1 } do
			b:ball(v(0.35, 0.28, 0.2), h * cf(s * 0.4, 0.28, -0.72), y, NEON, "HeadEye")
			b:spike(0.5, 0.9, h * cf(s * 0.5, 0.55, 0.1) * ang(0, 0, s * -15) * FRONT, d)
		end
	end
	b:body()
	b:spike(0.8, 2, cf(0, 3.2, 2.3) * ang(40, 0, 0), f, NEON, "Tail")
	b:cyl(1.3, 0.3, cf(0, 3.35, -1.15) * ang(65, 0, 0), y, METAL)
end

function D.EclipseTitan(b)
	local k, s, c = rgb(30, 26, 48), rgb(58, 50, 88), rgb(255, 170, 50)
	b.aura = c
	b:box(v(3.6, 2.6, 2), v(0, 4.6, 0), k)
	b:box(v(2.4, 1.2, 1.7), v(0, 2.9, 0), s)
	-- затмение в груди
	b:cyl(2.2, 0.2, cf(0, 4.7, -1.05) * ang(90, 0, 0), c, NEON)
	b:cyl(1.7, 0.3, cf(0.12, 4.75, -1.08) * ang(90, 0, 0), rgb(10, 8, 18))
	for _, q in { -1, 1 } do
		local n = if q < 0 then "WingL" else "WingR"
		b:ball(v(1.9, 1.7, 1.9), v(q * 2.4, 5.6, 0), s, nil, n)
		b:spike(0.8, 1.3, cf(q * 2.6, 6.2, 0) * ang(0, 0, q * -25) * FRONT, c, NEON, n)
		b:box(v(1, 2, 1.1), v(q * 2.6, 4, 0), k, nil, n)
		b:box(v(1.4, 1.5, 1.5), v(q * 2.7, 2.5, -0.1), s, nil, n)
		b:box(v(1.45, 0.2, 1.55), v(q * 2.7, 2.9, -0.1), c, NEON, n)
		b:box(v(1.2, 2.3, 1.4), v(q * 0.85, 1.15, 0), k, nil, if q < 0 then "Leg1" else "Leg2")
	end
	b:head(0, 5.9, 0)
	b:box(v(1.6, 1.5, 1.5), v(0, 6.8, 0), k)
	b:box(v(1.3, 0.25, 0.15), v(0, 6.9, -0.78), c, NEON, "HeadEye")
	for _, q in { -1, 1 } do
		b:spike(0.5, 1.5, cf(q * 0.75, 7.2, 0) * ang(0, 0, q * -28) * FRONT, s)
	end
	b:body()
	-- корона солнца за спиной
	for i = 0, 9 do
		b:spike(0.5, 1.3, cf(0, 5.6, 1.3) * ang(0, 0, i * 36) * cf(0, 2.2, 0) * FRONT, c, NEON)
	end
end

-- Quantum: будущее
function D.NeonRaptor(b)
	local k, g, p = rgb(36, 40, 66), rgb(70, 255, 190), rgb(255, 70, 180)
	b:ball(v(2, 2.2, 3.4), cf(0, 3.3, 0.3) * ang(-12, 0, 0), k)
	b:ball(v(1.5, 1.2, 2.4), v(0, 2.8, -0.1), rgb(75, 85, 125))
	b:head(0, 4.2, -1)
	b:cyl(1, 1.6, cf(0, 4.5, -1.3) * ang(-30, 0, 0), k)
	b:ball(v(1.7, 1.5, 2), v(0, 5.4, -1.9), k)
	b:ball(v(1.15, 0.8, 2.1), v(0, 5.35, -2.9), k)
	b:box(v(0.9, 0.2, 1.4), cf(0, 4.8, -2.8) * ang(12, 0, 0), g, NEON)
	b:box(v(1.4, 0.35, 0.7), v(0, 5.65, -2.4), p, NEON, "HeadEye")
	for i = 0, 2 do
		b:spike(0.35, 1.1 - i * 0.15, cf(0, 5.9, -1.8 + i * 0.45) * ang(35 + i * 12, 0, 0), g, NEON)
	end
	b:body()
	for i = 0, 3 do
		b:box(v(0.2, 0.5, 0.25), cf(0, 4.35 - i * 0.1, -0.4 + i * 0.7) * ang(30, 0, 0), g, NEON)
	end
	for _, s in { -1, 1 } do
		local n = if s < 0 then "Leg1" else "Leg2"
		b:ball(v(1, 1.7, 1.5), v(s * 1, 2.5, 0.4), k, nil, n)
		b:box(v(0.45, 1.5, 0.5), v(s * 1, 1, 0.5), rgb(75, 85, 125), METAL, n)
		b:box(v(0.8, 0.3, 1.4), v(s * 1, 0.15, 0.1), k, nil, n)
		b:spike(0.3, 0.6, cf(s * 1, 0.35, -0.5) * ang(-50, 0, 0), p, NEON, n)
		b:box(v(0.3, 0.9, 0.3), cf(s * 0.9, 3, -1.4) * ang(50, 0, 0), k, nil, if s < 0 then "WingL" else "WingR")
	end
	b:cyl(1, 1.8, cf(0, 3.4, 2.4) * ang(82, 0, 0), k, nil, "Tail")
	b:cyl(0.65, 1.8, cf(0, 3.6, 3.9) * ang(76, 0, 0), k, nil, "Tail")
	b:spike(0.6, 1.3, cf(0, 3.8, 4.7) * ang(75, 0, 0), g, NEON, "Tail")
end

function D.HoloWhale(b)
	local c, l, w = rgb(70, 150, 255), rgb(130, 255, 245), rgb(220, 245, 255)
	b:ball(v(3.8, 3.2, 5.6), v(0, 2.8, 0.2), c)
	b:ball(v(3.1, 2, 4.6), v(0, 2, -0.1), w)
	-- линии голограммы
	for i = 0, 3 do
		b:cyl(3.75 - math.abs(i - 1.3) * 0.5, 0.1, cf(0, 2.85, -1.2 + i * 1) * ang(90, 0, 0), l, NEON, nil, 0.35)
	end
	b:eyes(3, -2.05, 1.15, 0.5)
	b:mouth(2.2, -2.4, 1.1, rgb(40, 80, 160))
	for _, s in { -1, 1 } do
		b:ball(v(2.2, 0.35, 1.2), cf(s * 2.3, 1.9, -0.2) * ang(0, s * -20, s * -22), c, nil, if s < 0 then "WingL" else "WingR")
		b:ball(v(1.8, 0.3, 1.1), cf(s * 0.85, 3.7, 3.9) * ang(0, s * 25, s * 15), l, NEON, "Tail")
	end
	b:ball(v(1.1, 1.1, 2.2), cf(0, 3.2, 3) * ang(-18, 0, 0), c, nil, "Tail")
	-- фонтан из данных
	for i = 0, 5 do
		b:box(v(0.32, 0.32, 0.32), cf(math.sin(i * 2.2) * 0.3 * i * 0.5, 4.7 + i * 0.4, -0.6 + math.cos(i * 2.2) * 0.12 * i) * ang(i * 30, i * 40, 0), l, NEON, "Tail", i * 0.1)
	end
	b:orbit(6, 3.7, 2.8, 0.3, l, NEON, true)
end

function D.StarWalker(b)
	local w, g, sky, c = rgb(238, 242, 255), rgb(130, 138, 170), rgb(38, 26, 84), rgb(110, 225, 255)
	b.aura = rgb(150, 190, 255)
	b:box(v(2.4, 2.4, 1.6), v(0, 3.1, 0), w)
	b:box(v(1.4, 0.8, 0.3), v(0, 3.1, -0.85), g, METAL)
	for i, q in { rgb(255, 80, 90), rgb(255, 215, 80), rgb(100, 255, 150) } do
		b:ball(v(0.28, 0.28, 0.2), v(-0.8 + i * 0.4, 3.1, -1.02), q, NEON)
	end
	b:box(v(2.1, 2.3, 0.9), v(0, 3.3, 1.2), g, METAL)
	b:head(0, 4.3, 0)
	b:ball(v(2.9, 2.8, 2.7), v(0, 5.4, 0), w)
	-- в шлеме целая галактика
	b:ball(v(2.4, 2, 1.5), v(0, 5.4, -0.8), sky)
	b:ball(v(1.5, 0.35, 0.3), cf(0.1, 5.3, -1.5) * ang(0, 0, 28), rgb(190, 120, 255), NEON)
	for i, q in { { -0.7, 5.8 }, { 0.6, 5.9 }, { -0.3, 4.85 }, { 0.75, 5.05 }, { 0, 6 } } do
		b:ball(v(0.16, 0.16, 0.14), v(q[1], q[2], -1.42 - (i % 2) * 0.04), WHITE, NEON)
	end
	b:cyl(0.14, 0.9, v(1.2, 6.9, 0), g)
	b:ball(v(0.4, 0.4, 0.4), v(1.2, 7.4, 0), c, NEON)
	b:body()
	for _, s in { -1, 1 } do
		local n = if s < 0 then "WingL" else "WingR"
		b:cyl(0.95, 1.8, cf(s * 1.75, 3, 0) * ang(0, 0, s * 25), w, nil, n)
		b:cyl(1.05, 0.25, cf(s * 1.95, 2.55, 0) * ang(0, 0, s * 25), c, NEON, n)
		b:ball(v(1, 1, 1), v(s * 2.2, 2, 0), g, nil, n)
		b:box(v(1, 1.7, 1.1), v(s * 0.65, 1.1, 0), w, nil, if s < 0 then "Leg1" else "Leg2")
		b:box(v(1.15, 0.5, 1.4), v(s * 0.65, 0.25, -0.1), g, nil, if s < 0 then "Leg1" else "Leg2")
		b:spike(0.7, 1, cf(s * 0.55, 2.1, 1.3) * ang(180, 0, 0), c, NEON)
	end
	b:orbit(5, 3.2, 4, 0.5, rgb(255, 225, 130), NEON, true)
end

function D.CosmicEgg(b)
	local k, p, g, c = rgb(34, 22, 74), rgb(130, 70, 230), rgb(255, 215, 90), rgb(110, 240, 255)
	b.aura = g
	b:ball(v(4.4, 5.6, 4.4), v(0, 4, 0), k)
	b:ball(v(3.6, 2.2, 3.6), v(0, 2.6, 0), p, nil, nil)
	-- золотые трещины светятся изнутри
	for i = 0, 7 do
		local at = cf(0, 5.5, 0) * ang(0, i * 45, 0) * cf(0, 0, -1.86)
		b:box(v(1.1, 0.16, 0.16), at * ang(0, 0, 38), g, NEON)
		b:box(v(1.1, 0.16, 0.16), at * ang(0, 22, -38) * cf(0.75, 0, 0.16), g, NEON)
	end
	b:ball(v(1.1, 0.8, 0.3), cf(-0.8, 4.4, -2) * ang(0, 0, -16), c, NEON, "Eye")
	b:ball(v(1.1, 0.8, 0.3), cf(0.8, 4.4, -2) * ang(0, 0, 16), c, NEON, "Eye")
	b:ball(v(0.3, 0.6, 0.2), v(-0.72, 4.4, -2.17), BLACK, nil, "Eye")
	b:ball(v(0.3, 0.6, 0.2), v(0.72, 4.4, -2.17), BLACK, nil, "Eye")
	for i = -1, 1 do
		b:spike(0.6, 1.3 - math.abs(i) * 0.3, cf(i * 0.8, 6.7 - math.abs(i) * 0.25, 0) * ang(0, 0, i * -18) * FRONT, g, METAL, "Tail")
	end
	-- кольцо планет
	for i = 0, 9 do
		b:box(v(1.9, 0.12, 0.4), cf(0, 2.6, 0) * ang(14, 0, 12) * ang(0, i * 36, 0) * cf(0, 0, -3.1), if i % 2 == 0 then g else c, NEON, "Orbit")
	end
	for i, q in { rgb(255, 120, 90), rgb(110, 200, 255), rgb(190, 255, 130) } do
		b:ball(v(0.9, 0.9, 0.9), cf(0, 4 + (i - 2) * 1.2, 0) * ang(0, i * 120, 0) * cf(0, 0, -3.6), q, nil, "Orbit")
	end
end

---------------------------------------------------------------- ТОЛЬКО ЗА ROBUX
function D.StarPegasus(b)
	local w, s, gold = rgb(255, 250, 255), rgb(232, 218, 250), rgb(255, 210, 80)
	local bow = { rgb(255, 95, 110), rgb(255, 165, 70), rgb(255, 228, 90), rgb(95, 225, 130), rgb(90, 180, 255), rgb(185, 115, 255) }
	b.aura = rgb(255, 170, 235)
	b:ball(v(2.3, 2.3, 3.7), v(0, 2.9, 0.4), w)
	b:ball(v(1.8, 1.4, 2.8), v(0, 2.4, 0.2), s)
	b:legs(0.72, 1.2, 0.62, 2.1, w)
	b:bone(v(0, 3.3, -0.9), v(0, 5, -1.8), 1.3, w)
	for i = 1, 6 do
		b:ball(v(0.5, 0.85, 0.95), cf(0, 3.5 + i * 0.42, 0.05 - i * 0.24) * ang(-28, 0, 0), bow[i])
		b:bone(v((i - 3.5) * 0.17, 3.4, 2), v((i - 3.5) * 0.36, 1.5 + math.abs(i - 3.5) * 0.2, 3.5), 0.4, bow[i], nil, "Tail")
	end
	b:wings(3.9, 0.3, 0.8, 1.9, w, nil, rgb(255, 160, 225))
	b:head(0, 4.8, -1.7)
	b:ball(v(1.8, 1.75, 1.9), v(0, 5.5, -2), w)
	b:ball(v(1.25, 1.05, 1.4), v(0, 5.1, -2.9), s)
	b:eyes(5.75, -2.8, 0.5, 0.56, rgb(190, 100, 255))
	b:mouth(4.85, -3.5, 0.36)
	b:gem(0.55, 2.2, cf(0, 6.3, -2.3) * ang(-28, 0, 0), gold, NEON)
	for _, k in { -1, 1 } do
		b:ball(v(0.12, 0.14, 0.12), v(k * 0.25, 5.2, -3.55), rgb(200, 150, 190))
		b:ball(v(0.42, 0.28, 0.2), v(k * 0.68, 5.25, -2.75), rgb(255, 170, 205))
		b:spike(0.5, 0.9, cf(k * 0.62, 6.2, -1.7) * ang(0, 0, k * -16), w)
	end
	for i = 1, 3 do
		b:ball(v(0.6, 0.55, 0.6), v((i - 2) * 0.42, 6.35, -1.75), bow[i * 2])
	end
	b:body()
	b:orbit(6, 3.2, 3.4, 0.3, rgb(255, 235, 140))
end

function D.RoyalGriffin(b)
	local f, br, gold, red = rgb(222, 168, 92), rgb(255, 246, 228), rgb(255, 205, 70), rgb(205, 45, 70)
	b.aura = gold
	b:ball(v(2.7, 2.6, 4), v(0, 2.9, 0.6), f)
	b:ball(v(2.6, 2.8, 2.1), v(0, 3.4, -0.9), br)
	for i = 0, 2 do
		b:ball(v(1.9 - i * 0.3, 0.8, 0.7), cf(0, 3.9 - i * 0.6, -1.75 + i * 0.1) * ang(-14, 0, 0), if i == 1 then rgb(240, 222, 190) else br)
	end
	b:legs(0.9, 1.3, 0.8, 2, f)
	b:ball(v(2.8, 1, 2.2), v(0, 3.95, 0.9), red)
	b:ball(v(2.84, 0.34, 2.3), v(0, 3.7, 0.9), gold, METAL)
	b:wings(4.4, 0.2, 0.9, 2.9, rgb(196, 128, 62), nil, gold)
	b:bone(v(0, 3, 2.4), v(0, 4.1, 4), 0.42, f, nil, "Tail")
	b:ball(v(0.95, 1.1, 0.95), v(0, 4.4, 4.2), rgb(150, 88, 48), nil, "Tail")
	b:head(0, 4.5, -1.1)
	b:ball(v(2.3, 2.2, 2.2), v(0, 5.5, -1.5), br)
	b:eyes(5.75, -2.42, 0.55, 0.54, gold)
	b:ball(v(1, 0.8, 1.1), v(0, 5.35, -2.65), gold)
	b:spike(0.62, 0.9, cf(0, 5.1, -3.1) * ang(-160, 0, 0), rgb(240, 165, 45))
	for _, k in { -1, 1 } do
		b:ball(v(1, 0.28, 0.5), cf(k * 0.6, 6.15, -2.2) * ang(0, 0, k * 22), rgb(196, 128, 62))
		b:spike(0.6, 1.2, cf(k * 0.95, 6.1, -1) * ang(20, 0, k * -28), br)
	end
	b:cyl(1.7, 0.5, v(0, 6.7, -1.4), gold, METAL)
	for i = 0, 4 do
		b:gem(0.42, 0.9, cf(0, 6.8, -1.4) * ang(0, i * 72, 0) * cf(0, 0, -0.68), gold, METAL)
		b:ball(v(0.26, 0.26, 0.26), (cf(0, 6.72, -1.4) * ang(0, i * 72 + 36, 0) * cf(0, 0, -0.86)).Position, if i % 2 == 0 then red else rgb(80, 170, 255), NEON)
	end
	b:body()
	b:orbit(4, 3.8, 3.6, 0.32, gold)
end

function D.DiamondDragon(b)
	local ice, deep, n = rgb(150, 230, 255), rgb(70, 150, 235), rgb(225, 252, 255)
	b.aura = rgb(150, 235, 255)
	drake(b, ice, n, rgb(90, 245, 255), deep, Enum.Material.Glass)
	for _, k in { -1, 1 } do
		b:gem(0.9, 2, cf(k * 1.05, 4, -0.6) * ang(-10, 0, k * -38), n, NEON)
	end
	b:gem(1.1, 1.3, cf(0, 2.8, -1.95) * ang(-10, 0, 0), rgb(90, 245, 255), NEON)
	b:head(0, 3.5, -1.3)
	for i = -1, 1 do
		b:gem(0.5, 1.3 - math.abs(i) * 0.35, cf(i * 0.42, 5.7, -2.3) * ang(-6, 0, i * -20), n, NEON)
	end
	b:body()
	b:orbit(5, 3.8, 3.4, 0.5, rgb(200, 248, 255), Enum.Material.Glass, true)
end

---------------------------------------------------------------- НОВОГОДНЕЕ ЯЙЦО
function D.SnowPal(b)
	local w, s, red = rgb(245, 250, 255), rgb(205, 228, 250), rgb(235, 62, 74)
	b:ball(v(3.2, 2.7, 3.1), v(0, 1.4, 0), w)
	b:ball(v(3.3, 0.7, 3.2), v(0, 0.4, 0), s)
	for i = 0, 1 do
		b:ball(v(0.34, 0.34, 0.24), v(0, 1.3 + i * 0.75, -1.5 + i * 0.12), rgb(50, 46, 66))
	end
	b:cyl(2.1, 0.45, v(0, 2.7, 0), red)
	b:box(v(0.55, 1.2, 0.3), cf(0.75, 2.15, -1.2) * ang(-12, 0, 8), red)
	b:box(v(0.55, 0.25, 0.32), cf(0.83, 1.62, -1.32) * ang(-12, 0, 8), WHITE)
	for _, k in { -1, 1 } do
		limbs(b, if k < 0 then "WingL" else "WingR", v(k * 1.3, 2, 0), function()
			b:bone(v(k * 1.3, 2, 0), v(k * 2.5, 2.7, -0.2), 0.2, rgb(130, 86, 56))
			b:ball(v(0.75, 0.75, 0.75), v(k * 2.55, 2.75, -0.2), rgb(70, 190, 120))
			b:ball(v(0.3, 0.45, 0.3), v(k * 2.3, 3.05, -0.35), rgb(70, 190, 120))
		end)
	end
	b:head(0, 2.8, 0)
	b:ball(v(2.4, 2.2, 2.3), v(0, 3.7, 0), w)
	b:eyes(3.95, -1.02, 0.48, 0.5)
	b:spike(0.42, 1.15, cf(0, 3.6, -1.05) * ang(-90, 0, 0), rgb(255, 145, 50))
	b:mouth(3.12, -1.03, 0.5)
	for _, k in { -1, 1 } do
		b:ball(v(0.42, 0.26, 0.2), v(k * 0.82, 3.45, -0.86), rgb(255, 160, 175))
	end
	b:cyl(2.5, 0.2, v(0, 4.55, 0), rgb(52, 48, 72))
	b:cyl(1.6, 1.3, v(0, 5.2, 0), rgb(52, 48, 72))
	b:cyl(1.66, 0.35, v(0, 4.82, 0), red)
	b:ball(v(0.4, 0.4, 0.3), v(0.45, 4.95, -0.75), rgb(255, 215, 80), NEON)
	b:body()
end

function D.GingerGuy(b)
	local g, ic, red, gr = rgb(196, 124, 66), rgb(255, 248, 240), rgb(240, 70, 80), rgb(80, 200, 110)
	b:ball(v(2.5, 2.7, 1.4), v(0, 2.3, 0), g)
	for i = 0, 2 do
		b:ball(v(0.42, 0.42, 0.3), v(0, 1.5 + i * 0.65, -0.68), if i == 1 then gr else red)
	end
	for i = -3, 3 do
		b:ball(v(0.42, 0.22, 0.2), v(i * 0.33, 1.02 + (i % 2) * 0.13, -0.56 + math.abs(i) * 0.05), ic)
	end
	for _, k in { -1, 1 } do
		limbs(b, if k < 0 then "WingL" else "WingR", v(k * 1.05, 3, 0), function()
			b:ball(v(1.9, 1, 1.1), cf(k * 1.65, 2.7, 0) * ang(0, 0, k * -24), g)
			for j = -1, 1 do
				b:ball(v(0.24, 0.42, 0.24), v(k * 2.12, 2.52 + (if j == 0 then 0.08 else 0), j * 0.36 - 0.12), ic)
			end
		end)
		limbs(b, if k < 0 then "Leg1" else "Leg2", v(k * 0.6, 1.3, 0), function()
			b:ball(v(1.1, 1.7, 1.2), v(k * 0.65, 0.8, 0), g)
			for j = -1, 1 do
				b:ball(v(0.36, 0.22, 0.24), v(k * 0.65 + j * 0.3, 0.5, -0.55), ic)
			end
		end)
	end
	b:head(0, 3.4, 0)
	b:ball(v(3.1, 2.8, 1.6), v(0, 4.6, 0), g)
	b:eyes(4.8, -0.72, 0.62, 0.6)
	b:mouth(4.05, -0.72, 0.75)
	for _, k in { -1, 1 } do
		b:ball(v(0.5, 0.36, 0.2), v(k * 1.05, 4.25, -0.6), rgb(255, 140, 140))
	end
	for i = 0, 6 do
		local a = rad(25 + i * 21.7)
		b:ball(v(0.5, 0.42, 0.34), v(math.cos(a) * 1.32, 4.65 + math.sin(a) * 1.12, -0.42), ic)
	end
	b:body()
	for _, k in { -1, 1 } do
		b:ball(v(0.85, 0.55, 0.4), cf(k * 0.45, 3.32, -0.75) * ang(0, 0, k * 18), red)
	end
	b:ball(v(0.36, 0.36, 0.36), v(0, 3.32, -0.9), rgb(255, 215, 80))
	-- леденец за спиной
	for i = 0, 5 do
		b:cyl(0.42, 0.62, cf(1.2, 1.6 + i * 0.6, 1) * ang(0, 0, -14), if i % 2 == 0 then red else ic, nil, "Tail")
	end
end

function D.ReindeerRudy(b)
	local f, l, h, gold = rgb(168, 108, 66), rgb(238, 208, 170), rgb(112, 74, 52), rgb(255, 205, 70)
	b:ball(v(2.5, 2.3, 3.7), v(0, 2.7, 0.4), f)
	b:ball(v(1.9, 1.5, 3), v(0, 2.2, 0.1), l)
	b:legs(0.75, 1.2, 0.55, 1.9, f)
	b:ball(v(0.9, 1.1, 0.8), cf(0, 3.3, 2.3) * ang(35, 0, 0), l, nil, "Tail")
	-- попона и ошейник с бубенцами
	b:ball(v(2.62, 1.6, 2), v(0, 3.15, 0.6), rgb(225, 55, 68))
	for i = -2, 2 do
		b:ball(v(0.34, 0.34, 0.34), v(i * 0.6, 2.72 - math.abs(i) * -0.12, -0.42), gold, METAL)
	end
	b:bone(v(0, 3.1, -0.9), v(0, 4.4, -1.7), 1.35, f)
	b:cyl(1.65, 0.34, cf(0, 3.65, -1.2) * ang(-32, 0, 0), rgb(225, 55, 68))
	b:ball(v(0.55, 0.55, 0.55), v(0, 3.3, -1.95), gold, METAL)
	b:head(0, 4.2, -1.5)
	b:ball(v(1.9, 1.8, 2), v(0, 4.9, -1.9), f)
	b:ball(v(1.35, 1.1, 1.3), v(0, 4.55, -2.75), l)
	b:ball(v(0.7, 0.62, 0.6), v(0, 4.85, -3.35), rgb(255, 50, 60), NEON)
	b:eyes(5.2, -2.72, 0.5, 0.52)
	b:mouth(4.22, -3.25, 0.45)
	for _, k in { -1, 1 } do
		b:ball(v(1.1, 0.5, 0.4), cf(k * 1.2, 5.35, -1.6) * ang(0, k * 20, k * 20), f)
		local p = { v(k * 0.45, 5.6, -1.6), v(k * 1.05, 6.5, -1.4), v(k * 1.7, 7.4, -1.7), v(k * 1.75, 6.6, -2.1), v(k * 0.75, 7.3, -1.6) }
		b:bone(p[1], p[2], 0.34, h)
		b:bone(p[2], p[3], 0.28, h)
		b:bone(p[2], p[5], 0.24, h)
		b:bone(p[2], p[4], 0.24, h)
		-- гирлянда на рогах
		for i, q in { p[3], p[4], p[5] } do
			b:ball(v(0.34, 0.42, 0.34), q, ({ rgb(255, 90, 90), rgb(90, 230, 130), rgb(90, 190, 255) })[i], NEON)
		end
	end
	b:body()
	b:orbit(5, 2.9, 3.2, 0.24, rgb(255, 240, 170))
end

function D.YetiKing(b)
	local w, s, skin, ice = rgb(238, 247, 255), rgb(190, 220, 245), rgb(110, 165, 215), rgb(130, 225, 255)
	b.aura = ice
	b:ball(v(4.6, 4.2, 3.6), v(0, 3.4, 0), w)
	b:ball(v(3, 2.8, 1.4), v(0, 3.1, -1.25), s)
	for i = 0, 5 do
		b:ball(v(1.3, 1.5, 0.95), cf(0, 1.75, 0) * ang(0, i * 60, 0) * cf(0, 0, -1.6), if i % 2 == 0 then w else s)
	end
	b:feet(1.15, 1.5, skin)
	for _, k in { -1, 1 } do
		limbs(b, if k < 0 then "WingL" else "WingR", v(k * 2, 4.6, 0), function()
			b:ball(v(1.9, 2.1, 1.9), v(k * 2.4, 4.5, 0), w)
			b:bone(v(k * 2.5, 4.3, 0), v(k * 3.1, 2.4, -0.4), 1.5, w)
			b:ball(v(1.5, 1.3, 1.4), v(k * 3.15, 1.7, -0.5), skin)
			for j = -1, 1, 2 do
				b:ball(v(0.56, 0.6, 0.42), v(k * 3.15 + j * 0.32, 1.15, -0.85), skin)
			end
			for j = -1, 1, 2 do
				b:gem(0.7, 1.4, cf(k * 2.5 + j * 0.45, 5.2, 0.1) * ang(0, 0, j * -22 - k * 12), ice, NEON)
			end
		end)
	end
	b:head(0, 5, -0.4)
	b:ball(v(3, 2.6, 2.5), v(0, 6, -0.6), w)
	b:ball(v(2.2, 1.6, 1), v(0, 5.8, -1.55), skin)
	b:eyes(6.2, -2.05, 0.5, 0.5, rgb(120, 240, 255))
	b:ball(v(2.2, 0.45, 0.5), v(0, 6.65, -1.8), w)
	b:ball(v(1.3, 0.6, 0.35), v(0, 5.35, -2), rgb(50, 60, 100))
	for _, k in { -1, 1 } do
		b:spike(0.34, 0.65, cf(k * 0.42, 5.18, -2.12), WHITE)
		b:bone(v(k * 1.2, 6.7, -0.4), v(k * 2.1, 7.3, -0.5), 0.55, rgb(120, 130, 165))
		b:spike(0.5, 1.2, cf(k * 2.15, 7.25, -0.5) * ang(0, 0, k * -8), rgb(160, 170, 205))
	end
	-- ледяная корона
	b:cyl(1.8, 0.4, v(0, 7.3, -0.5), rgb(255, 210, 80), METAL)
	for i = 0, 4 do
		b:gem(0.55, if i % 2 == 0 then 1.3 else 0.9, cf(0, 7.4, -0.5) * ang(0, i * 72, 0) * cf(0, 0, -0.75) * ang(-10, 0, 0), ice, NEON)
	end
	b:body()
	b:orbit(3, 4.1, 3.4, 0.45, rgb(210, 245, 255), GLASS, true)
end

---------------------------------------------------------------- ЛУННОЕ ЯЙЦО
function D.MoonBunny(b)
	local w, p, vis, steel = rgb(238, 240, 252), rgb(255, 175, 205), rgb(120, 215, 255), rgb(150, 156, 190)
	b:ball(v(2.4, 2.3, 2.2), v(0, 1.8, 0.2), w)
	b:cyl(2.25, 0.35, v(0, 1.45, 0.2), rgb(110, 120, 230))
	b:box(v(1, 0.7, 0.3), v(0, 1.95, -0.92), steel)
	for i = -1, 1 do
		b:ball(v(0.2, 0.2, 0.16), v(i * 0.27, 1.95, -1.1), ({ rgb(255, 90, 100), rgb(255, 215, 80), rgb(90, 235, 140) })[i + 2], NEON)
	end
	b:box(v(1.5, 1.6, 0.8), v(0, 2.1, 1.35), steel)
	b:ball(v(0.75, 0.75, 0.75), v(0, 1.15, 1.6), WHITE, nil, "Tail")
	b:feet(0.65, 1, rgb(110, 120, 230))
	for _, k in { -1, 1 } do
		limbs(b, if k < 0 then "WingL" else "WingR", v(k * 1.05, 2.4, 0), function()
			b:bone(v(k * 1.1, 2.3, 0), v(k * 1.7, 1.5, -0.5), 0.62, w)
			b:ball(v(0.72, 0.66, 0.72), v(k * 1.75, 1.4, -0.55), rgb(110, 120, 230))
		end)
	end
	b:head(0, 2.9, 0)
	b:ball(v(2.3, 2, 2), v(0, 3.7, 0), w)
	b:eyes(3.8, -0.95, 0.5, 0.56)
	b:ball(v(0.3, 0.22, 0.2), v(0, 3.45, -1.05), p)
	b:mouth(3.18, -0.98, 0.36)
	b:ball(v(3.1, 2.8, 2.9), v(0, 3.75, 0), vis, GLASS, nil, 0.72)
	b:cyl(2.4, 0.35, v(0, 2.72, 0), steel)
	for _, k in { -1, 1 } do
		b:ball(v(0.75, 2.5, 0.5), cf(k * 0.7, 5.8, 0.1) * ang(0, 0, k * -12), w)
		b:ball(v(0.42, 1.8, 0.3), cf(k * 0.7, 5.8, -0.12) * ang(0, 0, k * -12), p)
	end
	b:body()
end

function D.UfoPal(b)
	local m, d, g, n = rgb(178, 186, 215), rgb(84, 88, 124), rgb(120, 235, 120), rgb(110, 255, 235)
	b:ball(v(5.6, 1.5, 5.6), v(0, 2.5, 0), m)
	b:ball(v(4.4, 1.7, 4.4), v(0, 2.25, 0), d)
	b:cyl(3.1, 0.3, v(0, 3.15, 0), d)
	for i = 0, 9 do
		b:ball(v(0.5, 0.42, 0.5), cf(0, 2.5, 0) * ang(0, i * 36, 0) * cf(0, 0, -2.62), if i % 2 == 0 then n else rgb(255, 130, 220), NEON)
	end
	b:cyl(1.9, 0.3, v(0, 1.4, 0), n, NEON)
	b:cyl(1.5, 1.2, v(0, 0.75, 0), n, NEON, nil, 0.72)
	for i = 0, 2 do
		b:bone((ang(0, i * 120, 0) * cf(0, 1.8, -1.5)).Position, (ang(0, i * 120, 0) * cf(0, 0.35, -2.2)).Position, 0.3, m, nil)
		b:ball(v(0.7, 0.3, 0.7), (ang(0, i * 120, 0) * cf(0, 0.2, -2.25)).Position, d)
	end
	b:head(0, 3.1, 0)
	b:ball(v(1.4, 1.4, 1.2), v(0, 3.5, 0), g)
	b:ball(v(2, 1.8, 1.7), v(0, 4.4, 0), g)
	b:eyes(4.45, -0.8, 0.45, 0.66)
	b:mouth(3.8, -0.75, 0.42)
	for _, k in { -1, 1 } do
		b:bone(v(k * 0.45, 5.1, 0), v(k * 0.75, 5.75, 0), 0.14, g)
		b:ball(v(0.38, 0.38, 0.38), v(k * 0.78, 5.85, 0), rgb(255, 230, 90), NEON)
	end
	b:body()
	b:ball(v(3.3, 3.8, 3.3), v(0, 4.4, 0), rgb(160, 235, 255), GLASS, nil, 0.75)
end

function D.MeteorGolem(b)
	local r, l, hot, y = rgb(82, 74, 98), rgb(112, 102, 130), rgb(255, 110, 40), rgb(255, 200, 80)
	b.aura = hot
	b:box(v(3.4, 2.6, 2.6), cf(0, 3.9, 0) * ang(0, 0, 4), r)
	b:box(v(2.4, 1.5, 2), cf(0, 2.2, 0) * ang(0, 14, -4), l)
	b:ball(v(1.6, 1.6, 0.9), v(0, 4, -1.15), hot, NEON)
	b:ball(v(0.85, 0.85, 0.7), v(0, 4, -1.42), y, NEON)
	for i = 0, 4 do
		b:box(v(0.18, 1.1, 0.14), cf(0, 4, -1.34) * ang(0, 0, i * 72 + 20) * cf(0, 1.15, 0) * ang(0, 0, 16), hot, NEON)
	end
	for _, k in { -1, 1 } do
		limbs(b, if k < 0 then "WingL" else "WingR", v(k * 2, 4.9, 0), function()
			b:box(v(1.7, 1.6, 1.7), cf(k * 2.5, 4.9, 0) * ang(12, 20, k * 16), l)
			b:ball(v(0.85, 0.85, 0.85), v(k * 2.75, 3.75, -0.1), hot, NEON)
			b:box(v(1.5, 2, 1.5), cf(k * 2.95, 2.6, -0.3) * ang(-8, k * 14, k * 4), r)
			b:box(v(0.2, 1.3, 0.2), cf(k * 2.95, 2.6, -1.08) * ang(0, 0, k * 24), hot, NEON)
		end)
		limbs(b, if k < 0 then "Leg1" else "Leg2", v(k * 0.9, 1.7, 0), function()
			b:box(v(1.35, 1.6, 1.6), cf(k * 0.95, 0.8, -0.1) * ang(0, k * -8, 0), r)
			b:box(v(1.38, 0.2, 1.64), cf(k * 0.95, 1.1, -0.1) * ang(0, k * -8, 0), hot, NEON)
		end)
		b:gem(0.9, 1.7, cf(k * 1.1, 4.9, 0.9) * ang(38, 0, k * -20), hot, NEON)
	end
	b:head(0, 5.2, -0.3)
	b:box(v(1.9, 1.4, 1.7), cf(0, 5.9, -0.5) * ang(0, 0, -5), l)
	b:box(v(2.1, 0.5, 0.6), cf(0, 6.35, -1.2) * ang(0, 0, -5), r)
	b:eyes(5.95, -1.4, 0.45, 0.42, y)
	b:box(v(1, 0.18, 0.2), cf(0, 5.45, -1.35), hot, NEON)
	for i = -1, 1 do
		b:spike(0.6, 1.5 - math.abs(i) * 0.4, cf(i * 0.55, 6.5, -0.3) * ang(14, 0, i * -18), if i == 0 then y else hot, NEON)
	end
	b:body()
	b:orbit(5, 3.9, 4.2, 0.7, l, Enum.Material.Slate, true)
end

function D.SaturnCat(b)
	local c, st, r1, r2, star = rgb(74, 52, 140), rgb(130, 96, 214), rgb(255, 205, 120), rgb(255, 150, 190), rgb(255, 240, 170)
	b.aura = rgb(190, 140, 255)
	b:ball(v(3.5, 3.4, 3.5), v(0, 3, 0.3), c)
	for i = -1, 1 do
		b:ball(v(3.54 - math.abs(i) * 0.36, 0.42, 3.54 - math.abs(i) * 0.36), cf(0, 3 + i * 0.95, 0.3) * ang(8, 0, 6), if i == 0 then st else rgb(98, 70, 176))
	end
	-- кольца планеты
	for i = 0, 11 do
		local a = i * 30
		b:box(v(1.62, 0.1, 0.62), cf(0, 3, 0.3) * ang(14, 0, 12) * ang(0, a, 0) * cf(0, 0, -2.75), r1, NEON)
		b:box(v(1.92, 0.12, 0.42), cf(0, 3, 0.3) * ang(14, 0, 12) * ang(0, a, 0) * cf(0, 0, -3.35), r2)
	end
	b:legs(0.8, 0.85, 0.62, 1.4, c)
	b:head(0, 4.2, -0.9)
	b:ball(v(2.6, 2.2, 2.2), v(0, 5.1, -1.2), c)
	b:ball(v(1.2, 0.8, 0.7), v(0, 4.65, -2.05), st)
	b:eyes(5.25, -2.12, 0.56, 0.62, star)
	b:ball(v(0.3, 0.2, 0.2), v(0, 4.85, -2.4), r2, NEON)
	b:mouth(4.52, -2.35, 0.32)
	for _, k in { -1, 1 } do
		b:spike(0.95, 1.2, cf(k * 0.8, 5.8, -1.1) * ang(0, 0, k * -16), c)
		b:spike(0.5, 0.75, cf(k * 0.8, 5.9, -1.35) * ang(0, 0, k * -16), r2, NEON)
		for j = -1, 1, 2 do
			b:bone(v(k * 0.55, 4.7 + j * 0.06, -2.2), v(k * 1.6, 4.72 + j * 0.24, -2.1), 0.07, WHITE)
		end
	end
	for i = 0, 1 do
		b:gem(0.4, 0.5, cf(0, 5.75, -1.95) * ang(0, 0, i * 90), star, NEON)
	end
	b:body()
	limbs(b, "Tail", v(0, 3.6, 1.9), function()
		b:bone(v(0, 3.6, 1.8), v(0.3, 4.9, 2.8), 0.55, c)
		b:bone(v(0.3, 4.9, 2.8), v(0, 6.2, 2.7), 0.48, st)
		b:ball(v(1.1, 1.1, 1.1), v(0, 6.6, 2.6), star, NEON)
	end)
	b:orbit(4, 4.4, 3.6, 0.3, star)
end

---------------------------------------------------------------- ЧЕРТЫ

local function particles(parent: Instance, color: Color3, rate: number)
	local e = Instance.new("ParticleEmitter")
	e.Name = "Aura"
	e.Color = ColorSequence.new(color)
	e.LightEmission = 0.7
	e.Rate = rate
	e.Lifetime = NumberRange.new(0.8, 1.6)
	e.Speed = NumberRange.new(1, 3)
	e.SpreadAngle = Vector2.new(180, 180)
	e.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.5), NumberSequenceKeypoint.new(1, 0) })
	e.Parent = parent
	return e
end

local function applyTrait(b, trait: string)
	local color = Mutations.traits[trait].color
	for i, p in b.model:GetChildren() do
		if p ~= b.root and p:IsA("BasePart") then
			-- глаза и рот (чёрные и белые детали) не трогаем, чтобы лицо читалось
			local h, s, val = p.Color:ToHSV()
			local face = (s < 0.12 and val > 0.95) or val < 0.13
			if not face then
				if trait == "Golden" then
					p.Material = METAL
					p.Color = Color3.fromHSV(0.12, 0.8, math.clamp(0.55 + val * 0.45, 0, 1))
				elseif trait == "Frozen" then
					p.Material = if p.Material == NEON then NEON else Enum.Material.Ice
					p.Color = p.Color:Lerp(color, 0.7)
				elseif trait == "Toxic" then
					p.Color = p.Color:Lerp(color, 0.6)
				elseif trait == "Rainbow" then
					p.Color = Color3.fromHSV((h + i * 0.13) % 1, 0.75, 1)
					p:SetAttribute("Hue", (h + i * 0.13) % 1)
				elseif trait == "Void" then
					p.Color = if p.Material == NEON then color else rgb(24, 12, 44)
				end
			end
		end
	end
	-- у каждой черты есть и своя деталь, не только цвет
	local top = b.height
	if trait == "Toxic" then
		for i = 1, 3 do
			b:ball(v(0.5, 0.5, 0.5), v(math.cos(i * 2.1) * 1.3, top + 0.3 * i, math.sin(i * 2.1) * 1.3), color, NEON, "Tail", 0.2)
		end
	elseif trait == "Frozen" then
		for i = 1, 5 do
			local a = i / 5 * 360
			b:spike(0.6, 1.4, cf(0, 0, 0) * ang(0, a, 0) * cf(0, 0, -2) * ang(-25, 0, 0), rgb(200, 245, 255), GLASS)
		end
	elseif trait == "Golden" then
		b:add("cyl", v(1.6, 0.2, 1.6), v(0, top + 0.7, 0), rgb(255, 225, 90), NEON, "Tail")
	elseif trait == "Rainbow" then
		for i = 0, 5 do
			b:ball(v(0.5, 0.5, 0.5), cf(0, 0.6, 0) * ang(0, i * 60, 0) * cf(0, 0, -2.7), Color3.fromHSV(i / 6, 0.8, 1), NEON, "Orbit")
		end
	elseif trait == "Void" then
		for i = 1, 8 do
			b:box(v(1.5, 0.12, 0.4), cf(0, top * 0.5, 0) * ang(20, 0, 15) * ang(0, i * 45, 0) * cf(0, 0, -2.9), color, NEON, "Orbit")
		end
	end
	particles(b.root, color, if trait == "Void" or trait == "Rainbow" then 14 else 7)
end

local TRAIT_LABEL = Mutations.traits

function SpecimenModels.displayName(id: string, trait: string?): string
	local name = Specimens.byId[id].name
	return if trait then TRAIT_LABEL[trait].name .. " " .. name else name
end

-- Виды, у которых шипы — это кристаллы, лёд или техника: им нужны грани
local FACET = {}
for _, id in { "CrystalBeast", "CrystalShadow", "CrystalSerpent", "GlacierKraken", "NeonRaptor", "EclipseTitan", "MechaCrab", "OmegaPrototype", "PumpkinKing", "QuantumMonster", "SaturnCat" } do
	FACET[id] = true
end

-- Высота верхней точки модели (для таблички и кнопки)
local heights: { [string]: number } = {}

function SpecimenModels.build(id: string, trait: string?): Model
	local info = Specimens.byId[id]
	local model = Instance.new("Model")
	model.Name = id
	local root = Instance.new("Part")
	root.Name = "Root"
	root.Size = v(1, 1, 1)
	root.Transparency = 1
	root.CanCollide = false
	root.CanTouch = false
	root.CanQuery = false
	root.Massless = true
	root.Anchored = true
	root.CFrame = CFrame.identity
	root.Parent = model
	model.PrimaryPart = root

	local b = setmetatable({ model = model, root = root, height = 0 }, Builder) :: any
	b.facet = FACET[id]
	b.square = id == "PixelChick" -- пиксельному цыплёнку углы к лицу
	D[id](b)
	b:body()
	local h = heights[id]
	if not h then
		h = 0
		for _, p in model:GetChildren() do
			if p:IsA("BasePart") and p ~= root then
				local _, _, _, _, _, _, r10, r11, r12 = p.CFrame:GetComponents()
				local half = (math.abs(r10) * p.Size.X + math.abs(r11) * p.Size.Y + math.abs(r12) * p.Size.Z) / 2
				h = math.max(h, p.CFrame.Y + half)
			end
		end
		heights[id] = h
	end
	b.height = h
	if trait then
		applyTrait(b, trait)
	elseif info.rarity == "Mythical" or info.rarity == "Secret" then
		particles(root, b.aura or if info.rarity == "Secret" then rgb(255, 60, 60) else rgb(255, 120, 200), 8)
	end
	model:SetAttribute("SpeciesId", id)
	model:SetAttribute("Trait", trait)
	model:SetAttribute("Height", h)
	return model
end

-- Увеличивает собранную модель вместе со сваркой и точками вращения; at — куда поставить
function SpecimenModels.scale(model: Model, k: number, at: CFrame?): Model
	for _, d in model:GetChildren() do
		if d:IsA("BasePart") then
			local c = d.CFrame
			d.Size = d.Size * k
			d.CFrame = (at or CFrame.identity) * (cf(c.Position * k) * c.Rotation)
			local w = d:FindFirstChildOfClass("Weld")
			if w then
				w.C0 = cf(w.C0.Position * k) * w.C0.Rotation
			end
			local pivot = d:GetAttribute("Pivot") :: any
			if pivot then
				d:SetAttribute("Pivot", pivot * k)
			end
		end
	end
	model:SetAttribute("Height", (model:GetAttribute("Height") :: number) * k)
	local neck = model:GetAttribute("Neck") :: any
	if neck then
		model:SetAttribute("Neck", neck * k)
	end
	return model
end

SpecimenModels.builders = D

return SpecimenModels
