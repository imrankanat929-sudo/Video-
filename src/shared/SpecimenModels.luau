--[[
	Модели всех существ собираются из примитивов кодом.
	Координаты: ноги на y = 0, лицо смотрит в -Z.
	Имена деталей, которые двигает клиентский аниматор:
	  WingL / WingR — крылья, Orbit — вращение вокруг тела, Tail — хвост,
	  Leg1 / Leg2 — ноги в противофазе, Pulse — пульсация размера не нужна, только покачивание.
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
	p.Name = name or "Part"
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
	return self:add("box", size, at, color, material, name, t)
end

function Builder.cyl(self, d: number, h: number, at, color, material: Enum.Material?, name: string?, t: number?)
	return self:add("cyl", v(d, h, d), at, color, material, name, t)
end

-- Острый шип: два клина спина к спине. at — центр основания, шип растёт вдоль +Y.
function Builder.spike(self, w: number, len: number, at: CFrame, color, material: Enum.Material?, name: string?)
	self:add("wedge", v(w, len, w / 2), at * cf(0, len / 2, -w / 4), color, material, name)
	self:add("wedge", v(w, len, w / 2), at * cf(0, len / 2, w / 4) * ang(0, 180, 0), color, material, name)
end

-- Пара глаз на высоте y, на поверхности z (лицо в -Z)
function Builder.eyes(self, y: number, z: number, gap: number, d: number, iris: Color3?)
	for _, s in { -1, 1 } do
		if iris then
			self:ball(v(d, d, d * 0.5), v(s * gap, y, z), iris, NEON)
		else
			self:ball(v(d, d * 1.15, d * 0.5), v(s * gap, y, z), WHITE)
			self:ball(v(d * 0.5, d * 0.6, d * 0.3), v(s * gap * 0.9, y, z - d * 0.2), BLACK)
		end
	end
end

function Builder.mouth(self, y: number, z: number, w: number, color: Color3?)
	self:ball(v(w, w * 0.4, 0.25), v(0, y, z), color or BLACK)
end

-- Четыре ноги: диагональные пары шагают в противофазе
function Builder.legs(self, dx: number, dz: number, w: number, h: number, color, material: Enum.Material?)
	self:box(v(w, h, w), v(-dx, h / 2, -dz), color, material, "Leg1")
	self:box(v(w, h, w), v(dx, h / 2, dz), color, material, "Leg1")
	self:box(v(w, h, w), v(dx, h / 2, -dz), color, material, "Leg2")
	self:box(v(w, h, w), v(-dx, h / 2, dz), color, material, "Leg2")
end

function Builder.feet(self, dx: number, d: number, color)
	self:ball(v(d, d * 0.6, d * 1.3), v(-dx, d * 0.3, -d * 0.2), color, nil, "Leg1")
	self:ball(v(d, d * 0.6, d * 1.3), v(dx, d * 0.3, -d * 0.2), color, nil, "Leg2")
end

-- Крыло из двух пластин с каждой стороны
function Builder.wings(self, y: number, z: number, x: number, span: number, color, material: Enum.Material?, tip: Color3?)
	for _, s in { -1, 1 } do
		local n = if s < 0 then "WingL" else "WingR"
		self:box(v(span, 0.2, span * 0.6), cf(s * (x + span / 2), y, z) * ang(0, 0, s * 18), color, material, n)
		self:box(v(span * 0.6, 0.18, span * 0.4), cf(s * (x + span * 1.15), y + span * 0.32, z + span * 0.12) * ang(0, s * -20, s * 30), tip or color, material, n)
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
	local shell, dark = rgb(240, 70, 60), rgb(45, 35, 50)
	b:ball(v(2.4, 1.8, 2.8), v(0, 1.2, 0.3), shell)
	b:box(v(0.12, 1.75, 2.6), v(0, 1.25, 0.35), dark)
	b:ball(v(1.5, 1.3, 1.2), v(0, 1, -1.3), dark)
	b:eyes(1.3, -1.8, 0.35, 0.4)
	for _, s in { -1, 1 } do
		b:ball(v(0.6, 0.6, 0.6), v(s * 0.75, 1.75, 0.6), dark)
		b:cyl(0.12, 1, cf(s * 0.4, 2, -1.6) * ang(-30, 0, s * -20), dark, nil, "Tail")
		b:box(v(1.1, 0.2, 0.2), v(s * 1.3, 0.35, -0.5), dark, nil, "Leg1")
		b:box(v(1.1, 0.2, 0.2), v(s * 1.3, 0.35, 0.9), dark, nil, "Leg2")
	end
end

function D.Eyeball(b)
	b:ball(v(3, 3, 3), v(0, 2.3, 0), rgb(250, 245, 240))
	b:ball(v(1.8, 1.8, 0.7), v(0, 2.3, -1.25), rgb(60, 170, 255))
	b:ball(v(0.9, 0.9, 0.5), v(0, 2.3, -1.5), BLACK)
	b:ball(v(0.3, 0.3, 0.2), v(-0.3, 2.65, -1.72), WHITE, NEON)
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
	local c = rgb(255, 130, 200)
	b:ball(v(3.2, 2.4, 3.2), v(0, 3.6, 0), c, nil, nil, 0.2)
	b:ball(v(1.5, 1.2, 1.5), v(0, 3.7, 0), rgb(255, 220, 120), NEON)
	b:cyl(3, 0.35, v(0, 3, 0), rgb(255, 175, 220))
	b:eyes(3.4, -1.5, 0.5, 0.5)
	for i = 1, 5 do
		local a = i / 5 * math.pi * 2
		b:cyl(0.28, 1.9, v(math.cos(a) * 0.95, 1.9, math.sin(a) * 0.95), rgb(255, 160, 215), nil, "Tail")
	end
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
	local m = rgb(150, 165, 190)
	b:box(v(1.4, 0.8, 4), v(0, 0.4, 0), m, METAL)
	b:add("cyl", v(2.8, 1.3, 2.8), cf(0, 1.9, 0.5) * ang(0, 0, 90), rgb(255, 140, 50))
	b:add("cyl", v(1.9, 1.45, 1.9), cf(0, 1.9, 0.5) * ang(0, 0, 90), rgb(70, 80, 105))
	b:add("cyl", v(0.9, 1.6, 0.9), cf(0, 1.9, 0.5) * ang(0, 0, 90), rgb(80, 230, 255), NEON)
	b:box(v(1.3, 1, 1), v(0, 1.1, -1.7), m, METAL)
	for _, s in { -1, 1 } do
		b:cyl(0.15, 1, v(s * 0.4, 2.1, -1.8), rgb(70, 80, 105), nil, "Tail")
		b:ball(v(0.55, 0.55, 0.55), v(s * 0.4, 2.7, -1.8), rgb(80, 230, 255), NEON, "Tail")
	end
end

---------------------------------------------------------------- RARE
local function cat(b, c, inner, eye, tailTip)
	b:ball(v(1.9, 1.9, 3.2), v(0, 1.8, 0.4), c)
	b:ball(v(2.2, 1.9, 1.9), v(0, 2.9, -1.4), c)
	for _, s in { -1, 1 } do
		b:spike(0.8, 1.1, cf(s * 0.7, 3.5, -1.3) * ang(0, 0, s * -12), c)
		b:spike(0.4, 0.6, cf(s * 0.7, 3.55, -1.6) * ang(0, 0, s * -12), inner)
	end
	b:eyes(3, -2.25, 0.48, 0.55, eye)
	b:legs(0.6, 1, 0.55, 1.2, c)
	b:cyl(0.45, 1.8, cf(0, 2.7, 2.2) * ang(25, 0, 0), c, nil, "Tail")
	b:ball(v(0.75, 0.9, 0.75), v(0, 3.7, 2.65), tailTip, NEON, "Tail")
end

function D.ShadowCat(b)
	cat(b, rgb(40, 34, 62), rgb(150, 80, 230), rgb(255, 225, 70), rgb(150, 80, 230))
end

function D.ElectricFrog(b)
	local c, y = rgb(60, 190, 120), rgb(255, 235, 60)
	b:ball(v(3.2, 2, 3), v(0, 1.4, 0), c)
	b:ball(v(2.6, 1.2, 1.4), v(0, 1.1, -1), rgb(225, 250, 190))
	for _, s in { -1, 1 } do
		b:ball(v(1.1, 1.1, 1.1), v(s * 0.85, 2.4, -0.7), c)
		b:ball(v(0.8, 0.8, 0.5), v(s * 0.85, 2.5, -1.1), y, NEON)
		b:ball(v(0.35, 0.5, 0.3), v(s * 0.85, 2.5, -1.3), BLACK)
		b:ball(v(1.1, 1.2, 1.9), v(s * 1.6, 0.7, 0.7), c, nil, if s < 0 then "Leg1" else "Leg2")
		-- молния на спине
		b:box(v(0.3, 0.2, 1), cf(s * 0.35, 2.4, 0.5) * ang(-20, s * 35, 0), y, NEON)
	end
	b:box(v(1.8, 0.14, 0.2), v(0, 1.35, -1.65), BLACK)
	b:orbit(3, 2.3, 2, 0.3, y, NEON, true)
end

function D.CrystalBeast(b)
	local rock, cr = rgb(95, 90, 130), rgb(90, 235, 255)
	b:box(v(2.8, 2, 3.4), v(0, 2, 0), rock)
	b:box(v(2, 1.6, 1.5), v(0, 2.7, -2.1), rgb(115, 110, 155))
	b:eyes(2.9, -2.9, 0.5, 0.5, cr)
	b:legs(0.95, 1.2, 0.95, 1.2, rock)
	b:spike(1.1, 2.4, cf(0, 2.8, 0) * ang(5, 45, 0), cr, NEON)
	b:spike(0.9, 1.8, cf(-0.8, 2.7, 0.7) * ang(10, 20, 22), rgb(150, 160, 255), NEON)
	b:spike(0.9, 1.8, cf(0.8, 2.7, 0.7) * ang(10, -20, -22), rgb(200, 140, 255), NEON)
	b:spike(0.6, 1, cf(0, 3.4, -2) * ang(-15, 45, 0), cr, NEON)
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
	local c = rgb(70, 60, 170)
	b:ball(v(2.4, 3.4, 2.3), v(0, 4, 0), c)
	b:spike(2.6, 1.3, cf(0, 5, 0), rgb(95, 85, 215))
	b:eyes(3.4, -1, 0.7, 0.9)
	for i = 1, 6 do
		local a = i / 6 * math.pi * 2
		b:cyl(0.42, 2.1, cf(math.cos(a) * 0.95, 1.7, math.sin(a) * 0.95) * ang(math.sin(a) * -14, 0, math.cos(a) * 14), rgb(95, 85, 215), nil, "Tail")
	end
	b:orbit(3, 2.2, 3, 0.45, rgb(30, 25, 70), Enum.Material.SmoothPlastic)
end

function D.MagnetCrab(b)
	local c = rgb(235, 75, 65)
	b:ball(v(3.8, 1.8, 2.6), v(0, 1.6, 0), c)
	for _, s in { -1, 1 } do
		b:cyl(0.2, 0.8, v(s * 0.6, 2.6, -0.6), c)
		b:ball(v(0.6, 0.6, 0.6), v(s * 0.6, 3.1, -0.6), WHITE)
		b:ball(v(0.3, 0.35, 0.25), v(s * 0.6, 3.1, -0.85), BLACK)
		-- клешни-магниты
		local n = if s < 0 then "WingL" else "WingR"
		b:box(v(1.5, 0.5, 0.6), v(s * 2.4, 1.9, -1.3), rgb(60, 65, 85), METAL, n)
		for _, k in { -1, 1 } do
			b:box(v(0.45, 0.5, 1), v(s * 2.4 + k * 0.52, 1.9, -2), c, nil, n)
			b:box(v(0.45, 0.52, 0.5), v(s * 2.4 + k * 0.52, 1.9, -2.7), rgb(225, 230, 240), METAL, n)
		end
		b:box(v(1.2, 0.25, 0.25), cf(s * 1.9, 0.6, 0.1) * ang(0, 0, s * -35), c, nil, "Leg1")
		b:box(v(1.2, 0.25, 0.25), cf(s * 1.8, 0.6, 0.8) * ang(0, 0, s * -35), c, nil, "Leg2")
	end
end

---------------------------------------------------------------- EPIC
function D.ToxicMonster(b)
	local c, g = rgb(80, 130, 50), rgb(150, 255, 50)
	b:ball(v(3.4, 3.8, 2.9), v(0, 2.9, 0), c)
	b:ball(v(2.2, 2, 1), v(0, 2.2, -1.1), g, NEON)
	b:ball(v(1, 1, 0.6), v(0, 3.9, -1.3), WHITE)
	b:ball(v(0.5, 0.6, 0.4), v(0, 3.9, -1.55), BLACK)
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
	b:box(v(0.6, 0.6, 0.15), v(-0.7, 1.95, -1.62), n, NEON)
	b:box(v(0.6, 0.6, 0.15), v(0.7, 1.95, -1.62), n, NEON)
	b:box(v(3.3, 0.14, 3.1), v(0, 1, 0), n, NEON)
	b:box(v(0.14, 2.65, 3.1), v(1.1, 1.52, 0), rgb(255, 50, 200), NEON)
	b:box(v(0.7, 0.7, 0.7), v(-1.2, 3.3, 0.6), n, NEON, "Tail", 0.2)
	b:box(v(0.45, 0.45, 0.45), v(0.4, 3.7, 0.2), rgb(255, 50, 200), NEON, "Tail")
end

function D.LavaCreature(b)
	local rock, l = rgb(55, 40, 45), rgb(255, 110, 20)
	b:ball(v(3.4, 3.4, 3), v(0, 2.8, 0), l, NEON)
	b:box(v(2.2, 1.5, 2.2), cf(0.6, 3.9, 0.3) * ang(10, 20, 12), rock)
	b:box(v(1.6, 1.8, 1.8), cf(-1.1, 2.9, 0.6) * ang(0, 30, 10), rock)
	b:box(v(1.9, 1.1, 1.6), cf(0.5, 1.6, -0.6) * ang(0, 15, -8), rock)
	b:eyes(3.1, -1.5, 0.6, 0.6, rgb(255, 245, 150))
	b:box(v(1, 1.9, 1), cf(-2.1, 1.9, -0.2) * ang(0, 0, -12), rock, nil, "WingL")
	b:box(v(1, 1.9, 1), cf(2.1, 1.9, -0.2) * ang(0, 0, 12), rock, nil, "WingR")
	b:box(v(1.1, 1.2, 1.2), v(-0.8, 0.6, 0), rock, nil, "Leg1")
	b:box(v(1.1, 1.2, 1.2), v(0.8, 0.6, 0), rock, nil, "Leg2")
	b:spike(0.9, 1.3, cf(0, 4.5, 0.2) * ang(0, 30, 8), rgb(255, 190, 40), NEON)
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
		b:add("cyl", v(1, 0.45, 1), cf(s * 0.68, 3.3, -1.1) * ang(90, 0, 0), rgb(120, 255, 220), NEON)
		b:box(v(0.12, 0.45, 0.1), cf(s * 0.68, 3.4, -1.38) * ang(0, 0, s * 25), BLACK)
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
	b:ball(v(2.2, 1.9, 2.2), v(0, 3.5, -2.1), c)
	b:box(v(1.6, 0.6, 1.2), v(0, 2.9, -3), c)
	b:eyes(3.8, -3, 0.55, 0.55, rgb(120, 240, 255))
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
	b:ball(v(2.4, 2.2, 2.2), v(0, 4.2, 0), g, METAL)
	b:eyes(4.3, -1, 0.5, 0.55, rgb(255, 255, 230))
	b:mouth(3.7, -1.05, 0.7, d)
	b:cyl(2, 0.5, v(0, 5.3, 0), d, METAL)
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
	b:ball(v(1.5, 1.5, 0.6), v(0, 4.4, -1.35), p, NEON)
	b:ball(v(0.5, 1.2, 0.4), v(0, 4.4, -1.6), c)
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
	b:cyl(1.1, 1.7, cf(0, 4, -1.7) * ang(-30, 0, 0), c, mat)
	b:ball(v(1.7, 1.4, 2.2), v(0, 4.9, -2.4), c, mat)
	b:eyes(5.2, -3, 0.5, 0.45, glow)
	for _, s in { -1, 1 } do
		b:spike(0.45, 1.3, cf(s * 0.5, 5.4, -1.9) * ang(40, 0, s * -12), glow, NEON)
	end
	b:legs(0.8, 1.1, 0.75, 1.9, c, mat)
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
	b:box(v(0.7, 0.3, 0.2), v(-0.6, 5.2, -1), gl, NEON)
	b:box(v(0.7, 0.3, 0.2), v(0.6, 5.2, -1), gl, NEON)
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
	b:ball(v(1.6, 1.6, 1.7), v(0, 5.2, -1), r)
	b:eyes(5.4, -1.75, 0.42, 0.42, y)
	b:spike(0.5, 0.9, cf(0, 5.1, -1.7) * ang(-95, 0, 0), y)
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
	b:box(v(2, 1.9, 1.9), cf(0.15, 6.7, 0) * ang(0, 0, 7), k)
	b:box(v(1.5, 0.35, 0.2), cf(0.15, 6.9, -1) * ang(0, 0, 7), r, NEON)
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
	b:ball(v(2.4, 2.4, 0.9), v(0, 4.6, -1.6), g, NEON)
	b:ball(v(0.7, 2, 0.6), v(0, 4.6, -1.95), BLACK)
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

function D.ExperimentZero(b)
	local s, g = rgb(215, 225, 235), rgb(90, 255, 120)
	-- капсула с существом внутри
	b:cyl(4, 0.8, v(0, 0.6, 0), rgb(50, 55, 75), METAL)
	b:cyl(3.6, 5, v(0, 3.4, 0), rgb(160, 255, 200), GLASS, nil, 0.7)
	b:cyl(4, 0.8, v(0, 6.3, 0), rgb(50, 55, 75), METAL)
	b:cyl(4.1, 0.2, v(0, 1.05, 0), g, NEON)
	b:cyl(4.1, 0.2, v(0, 5.85, 0), g, NEON)
	b:ball(v(1.9, 2.1, 1.8), v(0, 4.2, 0), s)
	b:ball(v(1.2, 1.7, 1), v(0, 2.6, 0), s)
	b:ball(v(0.6, 0.9, 0.3), cf(-0.42, 4.2, -0.8) * ang(0, 0, -25), BLACK)
	b:ball(v(0.6, 0.9, 0.3), cf(0.42, 4.2, -0.8) * ang(0, 0, 25), BLACK)
	b:ball(v(0.2, 0.2, 0.2), v(-0.4, 4.35, -1), g, NEON)
	b:ball(v(0.2, 0.2, 0.2), v(0.4, 4.35, -1), g, NEON)
	b:cyl(0.3, 1.4, cf(-2, 6.6, 0.4) * ang(0, 0, 40), rgb(90, 95, 120), nil, "WingL")
	b:cyl(0.3, 1.4, cf(2, 6.6, 0.4) * ang(0, 0, -40), rgb(90, 95, 120), nil, "WingR")
	b:ball(v(1, 1, 1), v(0, 7.1, 0), rgb(255, 60, 60), NEON, "Tail")
	b:orbit(4, 2.8, 3.4, 0.45, g, NEON)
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
	local c, i2 = rgb(90, 160, 225), rgb(205, 245, 255)
	b:ball(v(3.2, 3.6, 3), v(0, 4.3, 0), c)
	b:ball(v(3.3, 1.6, 3.1), v(0, 5.4, 0), i2)
	for i = -1, 1 do
		b:spike(0.8, 1.7 - math.abs(i) * 0.5, cf(i * 0.9, 5.9, 0) * ang(0, 0, i * -20), i2, GLASS)
	end
	b:eyes(4.1, -1.4, 0.75, 0.75, rgb(255, 255, 255))
	for k = 1, 7 do
		local a = k / 7 * math.pi * 2
		b:cyl(0.6, 2.4, cf(math.cos(a) * 1.4, 1.6, math.sin(a) * 1.4) * ang(math.sin(a) * -22, 0, math.cos(a) * 22), if k % 2 == 0 then c else i2, nil, "Tail")
	end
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
	local m, r = rgb(75, 85, 110), rgb(255, 80, 70)
	b:ball(v(2.8, 2, 3.4), v(0, 1.6, 0.3), m, METAL)
	b:box(v(0.2, 1.95, 3.1), v(0, 1.75, 0.4), r, NEON)
	b:box(v(1.5, 1.1, 1.1), v(0, 1.4, -1.8), rgb(110, 120, 150), METAL)
	b:box(v(1.2, 0.4, 0.15), v(0, 1.5, -2.38), rgb(80, 255, 130), NEON)
	for _, s in { -1, 1 } do
		b:box(v(0.8, 0.12, 0.8), v(s * 0.85, 2.4, 0.4), rgb(80, 255, 130), NEON)
		for k = -1, 1 do
			b:box(v(1.4, 0.22, 0.22), cf(s * 1.7, 0.65, k * 1.1 + 0.2) * ang(0, 0, s * -30), r, nil, if k == 0 then "Leg1" else "Leg2")
		end
		b:cyl(0.12, 1.2, cf(s * 0.5, 2.4, -2) * ang(-25, 0, s * -20), r, NEON, "Tail")
	end
end

function D.NightWatcher(b)
	b:ball(v(2.7, 2.7, 2.7), v(0, 3.4, 0), rgb(240, 230, 250))
	b:ball(v(1.6, 1.6, 0.6), v(0, 3.4, -1.15), rgb(190, 60, 255), NEON)
	b:ball(v(0.4, 1.3, 0.4), v(0, 3.4, -1.4), BLACK)
	b:add("wedge", v(2.9, 0.9, 1.6), cf(0, 4.5, -0.5), rgb(70, 45, 120))
	b:spike(0.8, 1.4, cf(-0.9, 4.4, 0.1) * ang(0, 0, 20), rgb(70, 45, 120))
	b:spike(0.8, 1.4, cf(0.9, 4.4, 0.1) * ang(0, 0, -20), rgb(70, 45, 120))
	b:wings(3.6, 0.3, 1.1, 2.1, rgb(70, 45, 120), nil, rgb(150, 80, 230))
	b:cyl(0.25, 1.4, v(0, 1.6, 0.3), rgb(230, 110, 140), nil, "Tail")
end

function D.MechaCrab(b)
	local g, dk = rgb(215, 165, 60), rgb(60, 65, 90)
	b:box(v(4.2, 1.6, 3), v(0, 2.2, 0), dk, METAL)
	b:add("cyl", v(2.4, 0.5, 2.4), v(0, 3.2, 0.2), g, METAL)
	b:add("cyl", v(1.5, 0.7, 1.5), v(0, 3.3, 0.2), rgb(120, 255, 220), NEON)
	b:box(v(2.4, 0.5, 0.2), v(0, 2.4, -1.55), rgb(255, 80, 60), NEON)
	for _, s in { -1, 1 } do
		local n = if s < 0 then "WingL" else "WingR"
		b:box(v(1.6, 0.9, 0.9), v(s * 2.8, 2.6, -1.2), g, METAL, n)
		b:box(v(0.5, 1, 1.9), v(s * 3.3, 2.6, -2.5), dk, METAL, n)
		b:box(v(0.5, 1, 1.9), v(s * 2.3, 2.6, -2.5), dk, METAL, n)
		b:box(v(0.4, 0.4, 0.5), v(s * 2.8, 2.6, -1.9), rgb(255, 80, 60), NEON, n)
		for k = -1, 1 do
			b:box(v(1.6, 0.4, 0.4), cf(s * 2.5, 1.2, k * 1 + 0.3) * ang(0, 0, s * -42), g, METAL, if k == 0 then "Leg1" else "Leg2")
		end
		b:cyl(0.5, 1.4, cf(s * 1.2, 3.6, 1.2) * ang(20, 0, 0), dk, METAL)
	end
end

function D.MagmaPlasma(b)
	local rock, l, p = rgb(50, 32, 60), rgb(255, 100, 30), rgb(255, 60, 220)
	b:ball(v(3.8, 3.6, 3.6), v(0, 3.2, 0), l, NEON)
	b:box(v(2.6, 1.6, 2.6), cf(0.5, 4.5, 0.5) * ang(12, 25, 10), rock)
	b:box(v(1.8, 2.2, 2.2), cf(-1.4, 3.2, 0.6) * ang(0, 25, 8), rock)
	b:box(v(2.4, 1.2, 2), cf(0.7, 1.8, -0.5) * ang(0, 10, -8), rock)
	b:eyes(3.5, -1.8, 0.7, 0.7, rgb(150, 245, 255))
	for i = -1, 1 do
		b:spike(0.8, 2 - math.abs(i) * 0.5, cf(i * 1, 4.9, 0.3) * ang(10, 30, i * -22), p, NEON)
	end
	b:box(v(1.2, 2.2, 1.2), cf(-2.6, 2.2, -0.3) * ang(0, 0, -14), rock, nil, "WingL")
	b:box(v(1.2, 2.2, 1.2), cf(2.6, 2.2, -0.3) * ang(0, 0, 14), rock, nil, "WingR")
	b:box(v(1.2, 1.4, 1.4), v(-0.9, 0.7, 0), rock, nil, "Leg1")
	b:box(v(1.2, 1.4, 1.4), v(0.9, 0.7, 0), rock, nil, "Leg2")
	b:orbit(5, 3.2, 3.4, 0.5, p, NEON)
end

function D.GoldenDrake(b)
	drake(b, rgb(255, 200, 50), rgb(255, 240, 190), rgb(90, 220, 255), rgb(235, 160, 30), METAL)
	b:orbit(4, 3, 1.6, 0.5, rgb(255, 215, 80), METAL)
end

function D.CosmicHorror(b)
	local c = rgb(28, 14, 60)
	b:ball(v(4, 3.6, 3.8), v(0, 5, 0), c)
	for i, e in { v(-0.9, 5.6, -1.6), v(0.8, 5.9, -1.5), v(0, 4.7, -1.9), v(-1.2, 4.4, -1.5), v(1.3, 4.6, -1.45) } do
		local d = if i == 3 then 1.1 else 0.65
		b:ball(v(d, d, d * 0.6), e, if i % 2 == 0 then rgb(255, 120, 230) else rgb(120, 230, 255), NEON)
		b:ball(v(d * 0.4, d * 0.5, d * 0.4), e + v(0, 0, -d * 0.22), BLACK)
	end
	for i = 1, 8 do
		local a = i / 8 * math.pi * 2
		b:cyl(0.6, 3.2, cf(math.cos(a) * 1.6, 2.2, math.sin(a) * 1.6) * ang(math.sin(a) * -24, 0, math.cos(a) * 24), if i % 2 == 0 then rgb(70, 35, 140) else c, nil, "Tail")
	end
	b:spike(0.8, 1.8, cf(-1.2, 6.3, 0) * ang(0, 0, 25), rgb(210, 80, 220), NEON)
	b:spike(0.8, 1.8, cf(1.2, 6.3, 0) * ang(0, 0, -25), rgb(210, 80, 220), NEON)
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
	D[id](b)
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
		particles(root, if info.rarity == "Secret" then rgb(255, 60, 60) else rgb(255, 120, 200), 8)
	end
	model:SetAttribute("SpeciesId", id)
	model:SetAttribute("Trait", trait)
	model:SetAttribute("Height", h)
	return model
end

SpecimenModels.builders = D

return SpecimenModels
