--[[
	Строит карту. Запускается при сборке (tools/bake_map.luau), результат лежит в assets/Map.rbxm.
	В самой игре этого кода нет — только готовые детали.
	Локальные координаты зон: фасад смотрит в +Z.
]]
local Shared = game:GetService("ReplicatedStorage").Shared
local SpecimenModels = require(Shared.SpecimenModels)
local EggModel = require(Shared.EggModel)
local Eggs = require(Shared.Config.Eggs)

local rgb = Color3.fromRGB
local v = Vector3.new
local cf = CFrame.new
local function ang(x, y, z)
	return CFrame.Angles(math.rad(x), math.rad(y), math.rad(z))
end

local C = {
	grass = rgb(86, 190, 72), grassDark = rgb(66, 160, 62), road = rgb(140, 138, 168), road2 = rgb(154, 152, 182),
	white = rgb(245, 246, 255), wall = rgb(70, 72, 104), wallDark = rgb(44, 45, 68), wallLight = rgb(104, 106, 142),
	black = rgb(26, 27, 42), blue = rgb(70, 190, 255), cyan = rgb(110, 235, 255), purple = rgb(200, 80, 255),
	yellow = rgb(255, 205, 50), red = rgb(255, 50, 60), green = rgb(60, 230, 140), pink = rgb(255, 95, 180), wood = rgb(150, 92, 58),
	rock = rgb(142, 140, 160), trunk = rgb(125, 80, 55),
}
local NEON, GLASS = Enum.Material.Neon, Enum.Material.Glass
local PLASTIC = Enum.Material.SmoothPlastic

-- Фактура по назначению: трава, камень, дерево и бетон вместо гладкого пластика
local M = Enum.Material
local BY_COLOR = {
	{ C.grass, M.Grass }, { C.grassDark, M.Grass }, { C.road, M.Concrete }, { C.road2, M.Concrete }, { C.wood, M.WoodPlanks }, { C.trunk, M.Wood }, { C.rock, M.Slate },
}
local BY_NAME = {
	Cliff = M.Slate, Ledge = M.Slate, Mountain = M.Slate, FallCliff = M.Slate, Rock = M.Slate, IslandRock = M.Slate, CrystalRock = M.Slate, PoolRim = M.Slate, PoolRock = M.Slate,
	Top = M.Grass, LedgeTop = M.Grass, MountainTop = M.Grass, FallTop = M.Grass, Moss = M.Grass, Sidewalk = M.Concrete, Lot = M.Concrete, Curb = M.Concrete,
	Crate = M.WoodPlanks, LiftCrate = M.WoodPlanks, BenchSeat = M.WoodPlanks, BenchBack = M.WoodPlanks, Shelf = M.WoodPlanks, Barrel = M.Metal, Truss = M.Metal, TrussTop = M.Metal, Pipe = M.Metal, Rail = M.Metal,
}
local function texture(name, color)
	if BY_NAME[name] then
		return BY_NAME[name]
	end
	for _, q in BY_COLOR do
		if q[1] == color then
			return q[2]
		end
	end
	return PLASTIC
end

-- Мелочь, которую MapController убирает на телефонах
local DETAIL = {}
for _, name in { "Berry", "Pollen", "Fruit", "Blade", "Rib", "Buttress", "BeamBolt", "Plank", "DaisSeam", "RailPost", "FloorSeam", "MushDot", "BarrelRim", "CrateEdge", "JarLid", "TowerRib", "TowerShopSill", "RoofRib", "LampBand", "Mown" } do
	DETAIL[name] = true
end

local rng = Random.new(7)

local function part(parent, name, size, at, color, material: any?, opts: any?)
	local class = opts and opts.class or "Part"
	local p = Instance.new(class)
	p.Name = name
	if class == "Part" and opts and opts.shape == "cyl" then
		p.Shape = Enum.PartType.Cylinder
		size = v(size.Y, size.X, size.X)
		at = at * ang(0, 0, 90)
	elseif class == "Part" and opts and opts.shape == "ball" then
		p.Shape = Enum.PartType.Ball
	elseif opts and opts.shape == "egg" then
		-- эллипсоид произвольных пропорций
		local mesh = Instance.new("SpecialMesh")
		mesh.MeshType = Enum.MeshType.Sphere
		mesh.Parent = p
	end
	p.Size = size
	p.CFrame = at
	p.Color = color
	p.Material = material or texture(name, color)
	p.Anchored = true
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Transparency = opts and opts.t or 0
	p.CanCollide = not (opts and opts.ghost)
	p.CastShadow = not (material == NEON or material == GLASS or (opts and opts.noShadow))
	p.CanTouch = false
	if DETAIL[name] then
		p:AddTag("Detail")
	end
	p.Parent = parent
	return p
end

local function cyl(parent, name, d, h, at, color, material: any?, opts: any?)
	opts = opts or {}
	opts.shape = "cyl"
	return part(parent, name, v(d, h, d), at, color, material, opts)
end

-- Эллипсоид: листва, камни, купола
local function blob(parent, name, size, at, color, material: any?, opts: any?)
	opts = opts or {}
	opts.shape = "egg"
	return part(parent, name, size, at, color, material, opts)
end

local function folder(parent, name)
	local f = Instance.new("Folder")
	f.Name = name
	f.Parent = parent
	return f
end

local function light(p, color, range, brightness)
	local l = Instance.new("PointLight")
	l.Color = color
	l.Range = range
	l.Brightness = brightness
	l.Shadows = false
	l.Parent = p
end

-- Вывеска: тёмный щит, рамка и текст с двух сторон. lines = { {текст, цвет}, ... }
local function sign(parent, name, w, h, at, lines, frame)
	part(parent, name .. "Frame", v(w + 0.8, h + 0.8, 0.6), at, frame or C.wallDark, nil, { ghost = true })
	local board = part(parent, name, v(w, h, 0.9), at, C.black, nil, { ghost = true })
	for _, face in { Enum.NormalId.Back, Enum.NormalId.Front } do
		local g = Instance.new("SurfaceGui")
		g.Name = face.Name
		g.Face = face
		g.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
		-- Roblox не рисует TextScaled крупнее 100 px: плотность подбираем под высоту строки
		g.PixelsPerStud = math.min(30, 100 / (h * 0.9 / #lines))
		g.LightInfluence = 0
		g.Parent = board
		for i, line in lines do
			local t = Instance.new("TextLabel")
			t.Name = "Line" .. i
			t.BackgroundTransparency = 1
			t.Size = UDim2.fromScale(0.94, 0.9 / #lines)
			t.Position = UDim2.fromScale(0.03, 0.05 + (i - 1) * 0.9 / #lines)
			t.Font = Enum.Font.LuckiestGuy
			t.Text = line[1]
			t.TextColor3 = line[2]
			t.TextScaled = true
			t.Parent = g
			local s = Instance.new("UIStroke")
			s.Thickness = 4
			s.Color = rgb(12, 12, 22)
			s.Parent = t
		end
	end
	return board
end

-- Объёмные буквы: ломаные линии на сетке шириной w и высотой 6
local GLYPHS = {
	S = { w = 3.4, { { 3.4, 5.2 }, { 2.5, 6 }, { 0.9, 6 }, { 0, 5.1 }, { 0, 4 }, { 0.8, 3.2 }, { 2.6, 2.8 }, { 3.4, 2 }, { 3.4, 0.9 }, { 2.5, 0 }, { 0.9, 0 }, { 0, 0.8 } } },
	T = { w = 3.6, { { 0, 6 }, { 3.6, 6 } }, { { 1.8, 6 }, { 1.8, 0 } } },
	E = { w = 2.9, { { 2.9, 6 }, { 0, 6 }, { 0, 0 }, { 2.9, 0 } }, { { 0, 3 }, { 2.4, 3 } } },
	A = { w = 3.8, { { 0, 0 }, { 1.5, 6 }, { 2.3, 6 }, { 3.8, 0 } }, { { 0.7, 1.9 }, { 3.1, 1.9 } } },
	L = { w = 2.8, { { 0, 6 }, { 0, 0 }, { 2.8, 0 } } },
	P = { w = 3.3, { { 0, 0 }, { 0, 6 }, { 2.3, 6 }, { 3.3, 5.2 }, { 3.3, 3.5 }, { 2.3, 2.6 }, { 0, 2.6 } } },
	C = { w = 3.3, { { 3.3, 5 }, { 2.4, 6 }, { 1, 6 }, { 0, 5 }, { 0, 1 }, { 1, 0 }, { 2.4, 0 }, { 3.3, 1 } } },
	I = { w = 0, { { 0, 0 }, { 0, 6 } } },
	M = { w = 4.4, { { 0, 0 }, { 0.3, 6 }, { 2.2, 2.4 }, { 4.1, 6 }, { 4.4, 0 } } },
	N = { w = 3.4, { { 0, 0 }, { 0, 6 }, { 3.4, 0 }, { 3.4, 6 } } },
}
local STROKE, GAP, SPACE = 1.5, 2.35, 2.6

--[[
	Надпись из деталей: светящееся лицо и тёмный толстый контур. Читается издалека на любой графике,
	потому что это не текст интерфейса. at: середина строки, лицо в +Z; h: высота буквы; tone(i, n): цвет.
]]
local function letters(parent, text, h, at, tone, edge)
	local k = h / (6 + STROKE)
	local total = -GAP
	for ch in text:gmatch(".") do
		total += if ch == " " then SPACE else GLYPHS[ch].w + GAP
	end
	local quiet = function()
		return { ghost = true, noShadow = true }
	end
	local x, n = -total / 2, 0
	local count = #text:gsub(" ", "")
	for ch in text:gmatch(".") do
		if ch == " " then
			x += SPACE
			continue
		end
		local g = GLYPHS[ch]
		n += 1
		-- буквы слегка пляшут
		local wave = if n % 2 == 0 then 1 else -1
		local base = at * cf((x + g.w / 2) * k, wave * 0.16 * k, 0) * ang(0, 0, wave * -2)
		local color = tone(n, count)
		for _, line in g do
			if type(line) ~= "table" then
				continue
			end
			for i, p in line do
				local a = v((p[1] - g.w / 2) * k, (p[2] - 3) * k, 0)
				local function layer(name, d, depth, z, c, material)
					cyl(parent, name, d, depth, base * cf(a.X, a.Y, z) * ang(90, 0, 0), c, material, quiet())
					local q = line[i + 1]
					if q then
						local b = v((q[1] - g.w / 2) * k, (q[2] - 3) * k, 0)
						local mid, dir = (a + b) / 2, b - a
						part(parent, name, v(dir.Magnitude, d, depth), base * cf(mid.X, mid.Y, z) * CFrame.Angles(0, 0, math.atan2(dir.Y, dir.X)), c, material, quiet())
					end
				end
				layer("Letter", STROKE * k, 1.6 * k, 0.9 * k, color, NEON)
				layer("LetterEdge", (STROKE + 1.15) * k, 1.8 * k, 0, edge, PLASTIC)
			end
		end
		x += g.w + GAP
	end
	return total * k
end

local function prompt(p, name, action, object, hold: number?)
	local pr = Instance.new("ProximityPrompt")
	pr.Name = name
	pr.ActionText = action
	pr.ObjectText = object
	pr.HoldDuration = hold or 0
	pr.MaxActivationDistance = 12
	pr.RequiresLineOfSight = false
	pr.Parent = p
	return pr
end

-- Невидимая точка с кнопкой, открывающей панель интерфейса
local function panelPoint(parent, at, panel, object, arg: string?)
	local p = part(parent, "PanelPoint", v(1, 1, 1), at, C.white, nil, { t = 1, ghost = true })
	p:SetAttribute("Panel", panel)
	p:SetAttribute("Arg", arg)
	p:AddTag("PanelPoint")
	prompt(p, "Prompt", "Open", object)
end

-- Существо на витрине. Остаётся собранным на сварке: клиент оживляет его как обычное (метка Display)
local function display(parent, id, at, scale: number?)
	local m = SpecimenModels.scale(SpecimenModels.build(id), scale or 1, at)
	m.Name = "Display_" .. id
	m:AddTag("Display")
	m.Parent = parent
	return m
end

-- Уже занятые места: { x, z, радиус }. Нужны, чтобы декор не вставал друг в друга
local taken: { { number } } = {}

local function leaf(parent, d, at, color, shadow: boolean?)
	part(parent, "Leaves", v(d, d, d), at, color, nil, { shape = "ball", ghost = true, noShadow = not shadow })
end

-- far = дерево на скалах: меньше деталей и без тени
local function tree(parent, x, z, s, y: number?, far: boolean?)
	y = y or 0
	table.insert(taken, { x, z, 4 * s })
	local base = cf(x, y, z) * ang(0, rng:NextNumber(0, 360), 0)
	local kind = rng:NextNumber()
	local quiet = { ghost = true, noShadow = true }
	local function crown(size, at, color, shadow)
		blob(parent, "Leaves", size * s, base * at, color, nil, { ghost = true, noShadow = far or not shadow })
	end
	if kind < 0.3 then
		-- ёлка: пухлые ярусы, у каждого светлая кромка
		local g = rgb(34, 128, 80):Lerp(rgb(58, 160, 92), rng:NextNumber())
		cyl(parent, "Trunk", 1.4 * s, 4 * s, base * cf(0, 2 * s, 0), C.trunk, nil, { noShadow = far })
		for i = 0, if far then 2 else 4 do
			local w = (8.6 - i * (if far then 2.3 else 1.6)) * s
			local h = (4 + i * (if far then 2.7 else 1.9)) * s
			blob(parent, "Pine", v(w, 3.4 * s, w), base * cf(0, h, 0) * ang(0, i * 40, 4), g:Lerp(C.white, i * 0.045), nil, { ghost = true, noShadow = far })
		end
		blob(parent, "Pine", v(1.3, 4, 1.3) * s, base * cf(0, (if far then 11.4 else 13.4) * s, 0), g:Lerp(C.white, 0.22), nil, quiet)
		return
	end
	local g = if kind < 0.65 then rgb(66, 178, 70) elseif kind < 0.94 then rgb(96, 206, 84) else rgb(255, 150, 200)
	local dark = g:Lerp(rgb(20, 80, 60), 0.22)
	cyl(parent, "Trunk", 1.7 * s, 7 * s, base * cf(0, 3.5 * s, 0) * ang(0, 0, 3), C.trunk, nil, { noShadow = far })
	crown(v(8.4, 6.4, 8), cf(0, 9 * s, 0), g, true)
	crown(v(6, 4.6, 5.8), cf(3 * s, 7.6 * s, 1 * s), dark, true)
	crown(v(5.6, 4.6, 5.6), cf(-2.8 * s, 8 * s, -1.2 * s), g:Lerp(C.white, 0.07), false)
	if far then
		return
	end
	crown(v(5.4, 4.2, 5.4), cf(0.4 * s, 11.8 * s, 0.3 * s), g:Lerp(C.white, 0.15), false)
	crown(v(4.8, 3.8, 4.8), cf(-0.8 * s, 7.4 * s, 2.9 * s), dark, false)
	crown(v(3, 2.2, 3), cf(-1.8 * s, 12.2 * s, 1.4 * s), g:Lerp(C.white, 0.25), false)
	-- корни и ветка
	for i = 0, 2 do
		blob(parent, "Trunk", v(1.3, 1.1, 2.8) * s, base * ang(0, i * 120, 0) * cf(0, 0.35 * s, 1 * s) * ang(16, 0, 0), C.trunk, nil, quiet)
	end
	cyl(parent, "Trunk", 0.8 * s, 3.4 * s, base * cf(1.3 * s, 5.6 * s, 0.4 * s) * ang(0, 0, -48), C.trunk, nil, quiet)
	-- плоды или цветы
	local fruit = if kind > 0.94 then C.white elseif kind < 0.65 then rgb(255, 92, 84) else rgb(255, 214, 90)
	for i = 0, 2 do
		part(parent, "Fruit", v(0.8, 0.8, 0.8) * s, base * ang(0, 40 + i * 118, 0) * cf(0, (8.4 + i * 0.7) * s, 3.9 * s), fruit, nil, { shape = "ball", ghost = true, noShadow = true })
	end
end

local function rock(parent, x, z, s)
	table.insert(taken, { x, z, 6 * s })
	local turn = rng:NextNumber(0, 360)
	local at = cf(x, 0, z) * ang(0, turn, 0)
	local pale = rgb(168, 166, 188)
	part(parent, "Rock", v(6, 4, 5) * s, at * cf(0, 1.2 * s, 0) * ang(12, 0, 8), C.rock)
	part(parent, "Rock", v(4.4, 3.6, 5.6) * s, at * cf(-0.6 * s, 1.5 * s, 0.4 * s) * ang(-6, 42, -14), pale, nil, { noShadow = true })
	part(parent, "Rock", v(3.6, 2.6, 4) * s, at * cf(4 * s, 0.8 * s, 1.5 * s) * ang(-8, 30, 14), rgb(122, 120, 144))
	part(parent, "Rock", v(1.8, 1.4, 1.6) * s, at * cf(-3.8 * s, 0.4 * s, 2.4 * s) * ang(20, 60, 10), pale, nil, { ghost = true, noShadow = true })
	blob(parent, "Moss", v(3.8, 0.9, 3.4) * s, at * cf(-0.2 * s, 3.2 * s, 0.2 * s) * ang(10, 0, 4), C.grass, nil, { ghost = true, noShadow = true })
end

-- Газон с белым бордюром
local function lawn(parent, x, z, w, d, rot: number?)
	local at = cf(x, 0, z) * ang(0, rot or 0, 0)
	part(parent, "Curb", v(w + 2, 0.9, d + 2), at * cf(0, 0.1, 0), C.white)
	part(parent, "Lawn", v(w, 1, d), at * cf(0, 0.25, 0), C.grass)
	-- скошенные полосы
	for i = 0, math.floor(w / 12) - 1 do
		part(parent, "Mown", v(6, 0.04, d - 1), at * cf(-w / 2 + 6 + i * 12, 0.76, 0), rgb(104, 206, 86), M.Grass, { ghost = true, noShadow = true })
	end
	for _, sx in { -1, 1 } do
		for _, sz in { -1, 1 } do
			cyl(parent, "CurbPost", 1.6, 1.5, at * cf(sx * (w / 2 + 0.4), 0.7, sz * (d / 2 + 0.4)), C.wallDark)
			part(parent, "CurbLight", v(1.1, 1.1, 1.1), at * cf(sx * (w / 2 + 0.4), 1.6, sz * (d / 2 + 0.4)), rgb(255, 240, 190), NEON, { shape = "ball", ghost = true })
		end
	end
end

local function lamp(parent, at, color)
	cyl(parent, "LampBase", 2.8, 0.6, at * cf(0, 0.3, 0), C.wallDark)
	cyl(parent, "LampBase", 2, 0.8, at * cf(0, 0.9, 0), C.wallLight)
	cyl(parent, "LampPole", 0.8, 5, at * cf(0, 3.4, 0), C.wallDark)
	for _, y in { 2.2, 4.6 } do
		cyl(parent, "LampBand", 1.05, 0.3, at * cf(0, y, 0), rgb(255, 205, 90), M.Metal, { ghost = true, noShadow = true })
	end
	cyl(parent, "LampCup", 2.2, 0.6, at * cf(0, 6, 0), C.wallDark)
	cyl(parent, "LampGlow", 1.4, 2.4, at * cf(0, 7.4, 0), color, NEON)
	cyl(parent, "LampGlass", 2, 2.5, at * cf(0, 7.4, 0), rgb(220, 240, 255), GLASS, { t = 0.65, ghost = true })
	cyl(parent, "LampCap", 2.6, 0.5, at * cf(0, 8.8, 0), C.wallDark)
	blob(parent, "LampTop", v(1.8, 1.2, 1.8), at * cf(0, 9.1, 0), C.wallLight, nil, { ghost = true, noShadow = true })
end

-- Отделка круглой площадки: борт, швы плит, огоньки по краю. gap — на каких углах огоньков нет (вход)
local function dais(f, at, d, y, color, spokes: number?)
	local r = d / 2
	for i = 0, 23 do
		-- борт из коротких плит
		part(f, "DaisRim", v(r * 0.262, 0.35, 1.4), at * ang(0, i * 15, 0) * cf(0, y + 0.1, r - 0.9), if i % 2 == 0 then C.wallLight else C.wall, nil, { ghost = true, noShadow = true })
	end
	for i = 0, (spokes or 12) - 1 do
		local c = at * ang(0, i * 360 / (spokes or 12), 0)
		part(f, "DaisSeam", v(0.22, 0.06, r * 0.5), c * cf(0, y + 0.03, r * 0.68), C.wallLight, nil, { ghost = true, noShadow = true })
		part(f, "DaisLight", v(1, 0.3, 0.5), c * ang(0, 180 / (spokes or 12), 0) * cf(0, y + 0.22, r - 0.9), color, NEON, { ghost = true })
	end
	local ring = 16
	for i = 0, ring - 1 do
		part(f, "DaisInner", v(r * 0.86 * math.pi / ring * 0.86, 0.07, 0.4), at * ang(0, i * 360 / ring, 0) * cf(0, y + 0.04, r * 0.43), color, NEON, { ghost = true })
	end
end

-- Деталь, которую оживляет клиент (MapController). anim: spin, bob, blink, orbit
local function moving(p, anim: string, speed: number?)
	p:SetAttribute("Anim", anim)
	p:SetAttribute("Speed", speed or 1)
	p:AddTag("MapAnim")
	return p
end

------------------------------------------------------------------------ ЛАБОРАТОРНЫЕ ПРЕДМЕТЫ
-- Стол с двумя мониторами; экраны смотрят в +Z
local function computer(f, at, color)
	part(f, "Desk", v(5.4, 0.4, 2.4), at * cf(0, 2.6, 0), C.wallLight)
	part(f, "DeskLeg", v(4.8, 2.4, 1.6), at * cf(0, 1.2, -0.2), C.wallDark)
	for _, s in { -1, 1 } do
		part(f, "Monitor", v(2.4, 1.7, 0.25), at * cf(s * 1.3, 4, -0.5) * ang(0, s * -14, 0), C.black, nil, { ghost = true })
		part(f, "MonitorGlow", v(2.1, 1.4, 0.1), at * cf(s * 1.3, 4, -0.5) * ang(0, s * -14, 0) * cf(0, 0, 0.15), color, NEON, { ghost = true })
	end
	part(f, "Keys", v(2.6, 0.15, 0.9), at * cf(0, 2.88, 0.6), rgb(210, 215, 235), nil, { ghost = true, noShadow = true })
end

-- Генератор: корпус, кольца и крутящееся ядро
local function generator(f, at, color)
	cyl(f, "GenBase", 4.6, 1, at * cf(0, 0.5, 0), C.wallDark)
	cyl(f, "GenRing", 4.9, 0.35, at * cf(0, 1, 0), color, NEON, { ghost = true })
	cyl(f, "GenGlass", 3, 4, at * cf(0, 3, 0), rgb(200, 240, 255), GLASS, { t = 0.6 })
	moving(part(f, "GenCore", v(1.3, 2.6, 1.3), at * cf(0, 3, 0), color, NEON, { ghost = true }), "spin", 2)
	cyl(f, "GenCap", 4, 0.9, at * cf(0, 5.4, 0), C.wallDark)
	cyl(f, "GenCoil", 1.2, 1.2, at * cf(0, 6.4, 0), color, NEON, { ghost = true })
end

-- Капсула со светящейся жидкостью и пузырями
local function capsule(f, at, color, id: string?)
	cyl(f, "CapBase", 4.6, 1.2, at * cf(0, 0.6, 0), C.wallDark)
	cyl(f, "CapGlow", 4.8, 0.35, at * cf(0, 1.2, 0), color, NEON, { ghost = true })
	cyl(f, "CapGlass", 3.9, 6, at * cf(0, 4.2, 0), color:Lerp(C.white, 0.4), GLASS, { t = 0.6 })
	cyl(f, "CapTop", 4.6, 1, at * cf(0, 7.6, 0), C.wallDark)
	if id then
		display(f, id, at * cf(0, 1.4, 0), 0.62)
	else
		for i = 1, 3 do
			moving(part(f, "Bubble", v(0.9, 0.9, 0.9) * (1.2 - i * 0.2), at * cf(math.sin(i * 2) * 0.8, 1.4 + i * 1.4, math.cos(i * 2) * 0.8), color, NEON, { shape = "ball", ghost = true }), "bob", 0.6 + i * 0.3)
		end
	end
end

-- Труба по точкам, в стыках — муфты
local function pipe(f, points: { CFrame }, d, color)
	for i = 1, #points - 1 do
		local a, b = points[i].Position, points[i + 1].Position
		local length = (b - a).Magnitude
		local dir = (b - a).Unit
		local up = if math.abs(dir.Y) > 0.9 then v(1, 0, 0) else v(0, 1, 0)
		local side = dir:Cross(up).Unit
		-- ось Y детали вдоль трубы
		part(f, "Pipe", v(d, length, d), CFrame.fromMatrix((a + b) / 2, side, dir, side:Cross(dir)), color, nil, { ghost = true, noShadow = true })
		if i > 1 then
			part(f, "PipeJoint", v(d * 1.5, d * 1.5, d * 1.5), points[i], C.wallDark, nil, { ghost = true, noShadow = true })
		end
	end
end

------------------------------------------------------------------------ ТРАНСПОРТ (перед смотрит в +Z)
local function wheels(f, at, x, z, d)
	for _, sx in { -1, 1 } do
		for _, sz in { -1, 1 } do
			local c = at * cf(sx * x, d / 2, sz * z) * ang(0, 0, 90)
			cyl(f, "Wheel", d, 0.9, c, C.black)
			cyl(f, "Hub", d * 0.5, 1, c, rgb(200, 205, 225), nil, { ghost = true, noShadow = true })
		end
	end
end

local VEHICLES = {
	car = function(f, at, color)
		part(f, "CarBody", v(6, 1.8, 12), at * cf(0, 2, 0), color)
		part(f, "CarCabin", v(5.2, 1.9, 6), at * cf(0, 3.7, -0.8), rgb(120, 200, 240), GLASS, { t = 0.25 })
		part(f, "CarRoof", v(5, 0.35, 4.6), at * cf(0, 4.75, -0.9), color)
		part(f, "CarLights", v(5, 0.5, 0.2), at * cf(0, 2.3, 6.05), rgb(255, 250, 200), NEON, { ghost = true })
		part(f, "CarTail", v(5, 0.4, 0.2), at * cf(0, 2.4, -6.05), C.red, NEON, { ghost = true })
		wheels(f, at, 2.8, 3.8, 2.2)
	end,
	tanker = function(f, at, color)
		part(f, "TruckCab", v(6.6, 6, 5), at * cf(0, 4.2, 8), color)
		part(f, "TruckGlass", v(5.6, 2.2, 0.3), at * cf(0, 5.5, 10.6), rgb(120, 200, 240), GLASS, { t = 0.2 })
		part(f, "TruckLights", v(5.6, 0.6, 0.2), at * cf(0, 2.6, 10.6), rgb(255, 250, 200), NEON, { ghost = true })
		part(f, "TruckBed", v(6, 1, 15), at * cf(0, 2, -2), C.wallDark)
		cyl(f, "Tank", 5.6, 13, at * cf(0, 5.2, -2.4) * ang(90, 0, 0), rgb(220, 226, 245))
		for _, z in { -7, -2.4, 2.2 } do
			cyl(f, "TankBand", 5.8, 0.8, at * cf(0, 5.2, z) * ang(90, 0, 0), rgb(130, 255, 80), NEON, { ghost = true })
		end
		wheels(f, at, 3, 6.4, 2.8)
	end,
	van = function(f, at, color)
		part(f, "VanBody", v(6.4, 5.6, 13), at * cf(0, 4.2, -0.6), C.white)
		part(f, "VanStripe", v(6.5, 0.9, 13.1), at * cf(0, 3.6, -0.6), color, NEON, { ghost = true })
		part(f, "VanNose", v(6.2, 2.6, 2.6), at * cf(0, 2.7, 6.8), C.white)
		part(f, "VanGlass", v(5.6, 2.2, 0.3), at * cf(0, 5.4, 6) * ang(-12, 0, 0), rgb(110, 190, 235), GLASS, { t = 0.2 })
		part(f, "VanLights", v(5.4, 0.5, 0.2), at * cf(0, 2.6, 8.15), rgb(255, 250, 200), NEON, { ghost = true })
		moving(part(f, "VanBeacon", v(3, 0.7, 1), at * cf(0, 7.4, 3), color, NEON, { ghost = true }), "blink", 2)
		wheels(f, at, 3, 4.6, 2.4)
	end,
	forklift = function(f, at, color)
		part(f, "LiftBody", v(4.2, 2.2, 6), at * cf(0, 2, -0.6), color)
		for _, s in { -1, 1 } do
			part(f, "LiftPost", v(0.35, 4, 0.35), at * cf(s * 1.8, 5, -2.8), C.black)
			part(f, "LiftMast", v(0.4, 7.4, 0.5), at * cf(s * 1.3, 4.4, 2.8), C.wallDark)
			part(f, "LiftFork", v(0.6, 0.3, 4), at * cf(s * 1.1, 1.2, 4.8), rgb(180, 185, 205))
		end
		part(f, "LiftRoof", v(4.2, 0.3, 4), at * cf(0, 7, -1.2), color)
		part(f, "LiftCrate", v(3.4, 3, 3.4), at * cf(0, 2.9, 5), rgb(188, 128, 76))
		part(f, "LiftCrateBand", v(3.5, 0.5, 3.5), at * cf(0, 2.9, 5), C.cyan, NEON)
		wheels(f, at, 1.9, 2.1, 1.8)
	end,
	drone = function(f, at, color)
		part(f, "Drone", v(3, 1.2, 3), at, C.wallLight, nil, { ghost = true })
		part(f, "DroneEye", v(1.4, 0.7, 0.3), at * cf(0, 0, 1.6), color, NEON, { ghost = true })
		for i = 0, 3 do
			local c = at * ang(0, 45 + i * 90, 0) * cf(0, 0.4, 2.6)
			part(f, "DroneArm", v(0.4, 0.3, 2), c * cf(0, 0, -0.8), C.wallDark, nil, { ghost = true })
			moving(part(f, "Rotor", v(2.6, 0.12, 0.35), c * cf(0, 0.35, 0), color, NEON, { ghost = true, t = 0.2 }), "spin", 14)
		end
	end,
}

------------------------------------------------------------------------ ДОМА (фасад в +Z)
-- Стеклянный корпус: светящиеся окна-ленты, тёмные перекрытия, крыша с оборудованием
local function tower(f, at, w, d, h, color, title: string?)
	part(f, "TowerCore", v(w - 2, h, d - 2), at * cf(0, h / 2, 0), C.wall)
	part(f, "TowerGlass", v(w, h - 9, d), at * cf(0, h / 2 + 3.5, 0), rgb(120, 200, 245), GLASS, { t = 0.35 })
	part(f, "TowerFoot", v(w + 1.4, 8, d + 1.4), at * cf(0, 4, 0), C.wallLight)
	part(f, "TowerFootBand", v(w + 1.8, 0.6, d + 1.8), at * cf(0, 8.2, 0), color, NEON)
	local floors = math.floor((h - 9) / 8)
	for i = 1, floors do
		part(f, "TowerFloor", v(w + 0.8, 0.9, d + 0.8), at * cf(0, 8 + i * 8, 0), C.wallDark, nil, { noShadow = true })
	end
	for _, s in { -1, 1 } do
		part(f, "TowerEdge", v(1, h - 8, 1), at * cf(s * w / 2, h / 2 + 4, d / 2), color, NEON)
	end
	part(f, "TowerRoof", v(w + 2, 1.4, d + 2), at * cf(0, h + 0.4, 0), C.wallDark)
	part(f, "TowerVent", v(w * 0.3, 3.4, d * 0.35), at * cf(-w * 0.2, h + 2.8, 0), C.wallLight)
	cyl(f, "TowerMast", 0.7, 12, at * cf(w * 0.25, h + 7, 0), C.wallDark)
	moving(part(f, "TowerBeacon", v(1.6, 1.6, 1.6), at * cf(w * 0.25, h + 13, 0), C.red, NEON, { shape = "ball", ghost = true }), "blink", 1)
	for _, s in { -1, 1 } do
		-- простенки, кондиционеры и ниша подъезда
		for _, x in { 0.17, 0.33 } do
			part(f, "TowerRib", v(0.7, h - 9, 0.5), at * cf(s * w * x, h / 2 + 3.5, d / 2 + 0.1), C.wallDark, nil, { ghost = true, noShadow = true })
		end
		part(f, "TowerJamb", v(1.2, 7, 1.4), at * cf(s * 3.8, 3.6, d / 2 + 1.2), C.wallDark)
		part(f, "TowerShop", v(w * 0.24, 3.6, 0.4), at * cf(s * w * 0.34, 4.6, d / 2 + 0.7), rgb(255, 226, 160), NEON, { ghost = true, t = 0.1 })
		part(f, "TowerShopSill", v(w * 0.27, 0.5, 1), at * cf(s * w * 0.34, 2.6, d / 2 + 0.9), C.wallDark, nil, { ghost = true, noShadow = true })
		part(f, "RoofEdge", v(0.8, 1.6, d + 2), at * cf(s * (w / 2 + 0.6), h + 1.6, 0), C.wallLight, nil, { noShadow = true })
	end
	part(f, "RoofEdge", v(w + 2, 1.6, 0.8), at * cf(0, h + 1.6, d / 2 + 0.6), C.wallLight, nil, { noShadow = true })
	cyl(f, "RoofTank", w * 0.2, 4, at * cf(w * 0.05, h + 3, -d * 0.2), rgb(150, 156, 184), M.Metal, { noShadow = true })
	part(f, "TowerDoor", v(6, 6, 0.5), at * cf(0, 3.4, d / 2 + 0.8), rgb(130, 220, 255), NEON)
	part(f, "TowerDoorTop", v(9, 0.7, 3.4), at * cf(0, 7, d / 2 + 2), color, NEON, { ghost = true })
	if title then
		sign(f, "TowerSign", w - 4, 4.4, at * cf(0, 13, d / 2 + 0.8), { { title, color:Lerp(C.white, 0.35) } }, color)
	end
	table.insert(taken, { at.X, at.Z, math.max(w, d) * 0.72 })
end

-- Оранжерея: стеклянный зал со светящимися растениями
local function greenhouse(f, at)
	part(f, "GhFloor", v(28, 1, 18), at * cf(0, 0.4, 0), C.wallLight)
	part(f, "GhGlass", v(27, 9, 17), at * cf(0, 5.4, 0), rgb(170, 255, 215), GLASS, { t = 0.72 })
	for _, s in { -1, 1 } do
		part(f, "GhRoof", v(28, 0.4, 10.4), at * cf(0, 12.2, s * 4.4) * ang(s * 28, 0, 0), rgb(170, 255, 215), GLASS, { t = 0.6 })
		for k = -1, 1 do
			part(f, "GhPost", v(0.7, 9.6, 0.7), at * cf(k * 13.4, 5.4, s * 8.5), C.white)
		end
		part(f, "GhBeam", v(28, 0.7, 0.7), at * cf(0, 10, s * 8.6), C.white)
	end
	part(f, "GhRidge", v(29, 0.8, 0.8), at * cf(0, 14.7, 0), C.green, NEON)
	for i = -2, 2 do
		local c = at * cf(i * 5.2, 1, if i % 2 == 0 then -3 else 3)
		cyl(f, "GhPot", 2.6, 1.6, c * cf(0, 0.8, 0), C.wallDark)
		cyl(f, "GhStem", 0.5, 4, c * cf(0, 3.4, 0), rgb(50, 160, 80))
		part(f, "GhBloom", v(2.4, 2.4, 2.4), c * cf(0, 5.8, 0), ({ C.purple, C.cyan, C.yellow })[(i + 2) % 3 + 1], NEON, { shape = "ball", ghost = true })
	end
	table.insert(taken, { at.X, at.Z, 18 })
end

local MapBuilder = {}

------------------------------------------------------------------------ БАЗА
local function buildBase(parent, index, at: CFrame)
	local base = Instance.new("Model")
	base.Name = "Base" .. index
	base:SetAttribute("Index", index)
	base:AddTag("Base")

	local W, L, H = 52, 56, 14
	local origin = part(base, "Origin", v(1, 1, 1), at * cf(0, 1, 0), C.white, nil, { t = 1, ghost = true })
	base.PrimaryPart = origin
	part(base, "Floor", v(W, 1, L), at * cf(0, 0.5, 0), C.wallLight)
	part(base, "Aisle", v(11, 0.1, L - 4), at * cf(0, 1.03, 0), C.road2, nil, { ghost = true })

	local accents = folder(base, "Accents")
	local walls = folder(base, "Walls")
	local function accent(size, c)
		return part(accents, "Accent", size, at * c, C.blue, NEON, { ghost = true })
	end

	-- боковые стены: цоколь, стекло, балка
	for _, s in { -1, 1 } do
		local x = s * (W / 2 - 0.5)
		part(walls, "WallLow", v(1, 3, L), at * cf(x, 2.5, 0), C.wall)
		part(walls, "Glass", v(0.5, H - 5, L - 2), at * cf(x, 4 + (H - 5) / 2, 0), rgb(150, 215, 255), GLASS, { t = 0.65 })
		part(walls, "WallTop", v(1.6, 2, L), at * cf(x, H, 0), C.wallDark)
		accent(v(0.3, 0.4, L - 2), cf(x - s * 0.7, 4.1, 0))
		accent(v(0.3, 0.4, L), cf(x + s * 0.75, H, 0))
		for k = -1, 1 do
			part(walls, "Pillar", v(1.4, H, 1.4), at * cf(x, 1 + H / 2, k * (L / 2 - 1)), C.wallDark)
		end
		-- стекло по бокам от входа
		part(walls, "FrontLow", v(13, 3, 1), at * cf(s * 19, 2.5, L / 2 - 0.5), C.wall)
		part(walls, "FrontGlass", v(13, H - 5, 0.5), at * cf(s * 19, 4 + (H - 5) / 2, L / 2 - 0.5), rgb(150, 215, 255), GLASS, { t = 0.65 })
		part(walls, "Gate", v(2, H, 2), at * cf(s * 12.6, 1 + H / 2, L / 2 - 0.5), C.wallDark)
		accent(v(0.5, H - 3, 0.4), cf(s * 12.6, H / 2 + 0.5, L / 2 + 0.6))
	end
	for _, s in { -1, 1 } do
		-- фасад: ребристый цоколь, стойки, фонари у входа, козырёк
		for k = 0, 4 do
			part(walls, "Rib", v(0.5, 2.6, 0.3), at * cf(s * (14.4 + k * 2.4), 2.4, L / 2 + 0.12), C.wallLight, nil, { ghost = true, noShadow = true })
		end
		part(walls, "Mullion", v(0.5, H - 5, 0.8), at * cf(s * 19, 4 + (H - 5) / 2, L / 2 - 0.5), C.wallDark, nil, { ghost = true, noShadow = true })
		part(walls, "Sill", v(13.4, 0.5, 1.6), at * cf(s * 19, 4.1, L / 2 - 0.3), C.wallLight, nil, { ghost = true, noShadow = true })
		part(walls, "GateFoot", v(2.8, 1.2, 2.8), at * cf(s * 12.6, 1.5, L / 2 - 0.5), C.wallLight)
		part(walls, "GateHead", v(2.8, 1, 2.8), at * cf(s * 12.6, H - 1.4, L / 2 - 0.5), C.wallLight)
		part(walls, "Sconce", v(0.9, 1.8, 0.7), at * cf(s * 14.6, 7.4, L / 2 + 0.3), rgb(255, 236, 180), NEON, { ghost = true })
		for k = -2, 2 do
			-- боковые стены снаружи: контрфорсы
			part(walls, "Buttress", v(0.7, 3.4, 1.2), at * cf(s * (W / 2 + 0.2), 2.6, k * 13), C.wallLight, nil, { ghost = true, noShadow = true })
		end
	end
	for k = -3, 3 do
		part(walls, "BeamBolt", v(0.7, 0.7, 0.3), at * cf(k * 7.6, H + 0.2, L / 2 + 0.78), C.wallLight, M.Metal, { ghost = true, noShadow = true })
		part(walls, "Mat", v(3, 0.08, 3), at * cf(k * 3.2, 1.05, L / 2 - 2.2), if k % 2 == 0 then rgb(255, 205, 60) else C.wallDark, nil, { ghost = true, noShadow = true })
	end
	part(walls, "Threshold", v(24, 0.7, 2.6), at * cf(0, 0.35, L / 2 + 1.2), C.wallLight)
	part(walls, "WallBack", v(W, H, 1), at * cf(0, 1 + H / 2, -L / 2 + 0.5), C.wall)
	part(walls, "Beam", v(W + 0.6, 2.4, 2.4), at * cf(0, H + 0.2, L / 2 - 0.5), C.wallDark)
	part(walls, "BeamBack", v(W + 0.6, 2, 1.6), at * cf(0, H, -L / 2 + 0.5), C.wallDark)
	for i = -1, 1 do
		accent(v(10, 0.5, 0.3), cf(i * 16, 10, -L / 2 + 1.1))
		part(walls, "Screen", v(9, 4.6, 0.3), at * cf(i * 16, 6.5, -L / 2 + 1.1), rgb(40, 60, 110), nil, { ghost = true })
		part(walls, "ScreenGlow", v(7.6, 3.2, 0.2), at * cf(i * 16, 6.5, -L / 2 + 1.35), rgb(90, 190, 255), NEON, { ghost = true, t = 0.25 })
	end

	-- пол: плитка у платформ и жёлоб света вдоль прохода
	for _, s in { -1, 1 } do
		for _, z in { -14.5, 7.5 } do
			part(base, "FloorPanel", v(18.6, 0.08, 20.4), at * cf(s * 15.5, 1.02, z), rgb(88, 92, 134), nil, { ghost = true, noShadow = true })
		end
		accent(v(0.35, 0.12, L - 6), cf(s * 5.7, 1.06, 0))
	end
	-- оборудование есть у каждой базы с самого начала
	local gear = folder(base, "Gear")
	computer(gear, at * cf(0, 1, -25), C.cyan)
	capsule(gear, at * cf(-24, 1, -14.5) * cf(1.6, 0, 0), C.green)
	capsule(gear, at * cf(24, 1, -14.5) * cf(-1.6, 0, 0), C.purple)

	------------------------------------------------ уровни лаборатории: включает BaseService
	-- детали с именем Accent красятся в цвет уровня
	local stages = folder(base, "Stages")
	local function glow(stage, size, c, t: number?)
		return part(stage, "Accent", size, at * c, C.blue, NEON, { ghost = true, t = t })
	end

	-- 1: вторая линия компьютеров, подсветка стен и пола
	local s1 = folder(stages, "Lab1")
	for _, s in { -1, 1 } do
		computer(s1, at * cf(s * 24, 1, 7.5) * ang(0, s * -90, 0), C.green)
		for k = -2, 2 do
			glow(s1, v(0.3, 9, 0.5), cf(s * 25, 6, k * 11))
		end
		glow(s1, v(16, 0.1, 0.4), cf(s * 15.5, 1.1, -3.5))
		glow(s1, v(16, 0.1, 0.4), cf(s * 15.5, 1.1, 18))
	end

	-- 2: генераторы и трубы
	local s2 = folder(stages, "Lab2")
	for _, s in { -1, 1 } do
		generator(s2, at * cf(s * 15, 1, -24.6), C.yellow)
		pipe(s2, { at * cf(s * 15, 7.4, -24.6), at * cf(s * 15, 12.4, -24.6), at * cf(s * 24.4, 12.4, -24.6), at * cf(s * 24.4, 12.4, 24) }, 0.8, rgb(235, 140, 70))
		pipe(s2, { at * cf(s * 24.6, 11.2, -25), at * cf(s * 24.6, 11.2, 24) }, 0.5, rgb(110, 210, 255))
		for k = -1, 1 do
			glow(s2, v(1.2, 0.5, 1.2), cf(s * 24.4, 12.4, k * 14))
		end
	end

	-- 3: неон на фасаде и капсулы у входа (вместе с ним открывается и второй этаж)
	local s3 = folder(stages, "Lab3")
	for _, s in { -1, 1 } do
		capsule(s3, at * cf(s * 9.6, 0, L / 2 + 4), if s < 0 then C.cyan else C.purple)
		for k = 0, 2 do
			glow(s3, v(11 - k * 3, 0.5, 0.4), cf(s * 19, 6 + k * 3, L / 2 + 0.2))
		end
		glow(s3, v(0.5, H + 9, 0.5), cf(s * 14, H + 5, L / 2 - 0.4))
	end
	glow(s3, v(28, 0.5, 0.5), cf(0, H + 9.9, L / 2 - 0.4))

	-- 4: световые арки над вторым этажом
	local s4 = folder(stages, "Lab4")
	for _, z in { -22, -6, 10 } do
		for _, s in { -1, 1 } do
			part(s4, "ArchPost", v(1.2, 13, 1.2), at * cf(s * 25.4, H + 7, z), C.white)
			part(s4, "ArchArm", v(18, 1.2, 1.2), at * cf(s * 17.2, H + 16.4, z) * ang(0, 0, s * -20), C.white, nil, { ghost = true })
			glow(s4, v(17, 0.4, 1.4), cf(s * 17.2, H + 15.7, z) * ang(0, 0, s * -20))
		end
		part(s4, "ArchTop", v(18, 1.2, 1.2), at * cf(0, H + 19.4, z), C.white, nil, { ghost = true })
		glow(s4, v(17, 0.4, 1.4), cf(0, H + 18.7, z))
	end
	part(s4, "RoofGlass", v(17, 0.4, 34), at * cf(0, H + 20.2, -6), rgb(170, 225, 255), GLASS, { t = 0.6, ghost = true })

	-- 5: реактор на крыше и золотая отделка
	local s5 = folder(stages, "Lab5")
	local gold = rgb(255, 200, 70)
	cyl(s5, "ReactorBase", 9, 1.6, at * cf(0, H + 21.2, -6), gold, Enum.Material.Metal, { ghost = true })
	local core = moving(part(s5, "Accent", v(6, 6, 6), at * cf(0, H + 26.6, -6), C.blue, NEON, { shape = "ball", ghost = true }), "bob", 1)
	light(core, rgb(255, 90, 130), 40, 1.6)
	for i = 0, 5 do
		local r = part(s5, "ReactorRing", v(5.6, 0.8, 0.8), at * cf(0, H + 26.6, -6) * ang(18, i * 60, 0) * cf(0, 0, -5), gold, Enum.Material.Metal, { ghost = true })
		r:SetAttribute("Center", (at * cf(0, H + 26.6, -6)).Position)
		moving(r, "orbit", 0.8)
	end
	for _, s in { -1, 1 } do
		part(s5, "GoldBeam", v(1.9, 0.6, L + 0.4), at * cf(s * 25.5, H + 1.2, 0), gold, Enum.Material.Metal, { ghost = true })
		cyl(s5, "GoldPillar", 2.6, H + 8, at * cf(s * 25.6, H / 2 + 4, L / 2), gold, Enum.Material.Metal)
		part(s5, "Accent", v(3.4, 3.4, 3.4), at * cf(s * 25.6, H + 9.6, L / 2), C.blue, NEON, { shape = "ball", ghost = true })
	end

	-- второй этаж: стеклянные крылья, мост и пандус в правом переднем углу
	local f2 = folder(stages, "Floor2")
	local Y = 15
	for _, s in { -1, 1 } do
		part(f2, "Slab", v(20, 0.6, 44), at * cf(s * 15.5, Y, -5), rgb(150, 205, 250), GLASS, { t = 0.45 })
		part(f2, "SlabEdge", v(0.8, 1, 44), at * cf(s * 5.7, Y, -5), C.wallDark)
		glow(f2, v(0.3, 0.4, 44), cf(s * 5.2, Y, -5))
		for _, z in { -14, -2, 8 } do
			part(f2, "SlabBeam", v(20, 0.8, 0.8), at * cf(s * 15.5, Y - 0.4, z), C.wallDark, nil, { ghost = true })
		end
		-- перила вдоль проёма; у моста разрыв
		part(f2, "Rail", v(0.3, 3, 31), at * cf(s * 5.7, Y + 1.8, 1.5), rgb(170, 225, 255), GLASS, { t = 0.6 })
		glow(f2, v(0.4, 0.3, 31), cf(s * 5.7, Y + 3.4, 1.5))
		-- наружное остекление
		part(f2, "SideGlass", v(0.4, 9, L - 1), at * cf(s * 25.5, Y + 4.6, 0), rgb(150, 215, 255), GLASS, { t = 0.65 })
		part(f2, "SideTop", v(1.2, 0.8, L), at * cf(s * 25.5, Y + 9.4, 0), C.wallDark)
	end
	part(f2, "BackGlass", v(W, 9, 0.4), at * cf(0, Y + 4.6, -L / 2 + 0.5), rgb(150, 215, 255), GLASS, { t = 0.65 })
	part(f2, "BackTop", v(W, 0.8, 1.2), at * cf(0, Y + 9.4, -L / 2 + 0.5), C.wallDark)
	part(f2, "Bridge", v(11, 0.6, 12), at * cf(0, Y, -21), rgb(150, 205, 250), GLASS, { t = 0.45 })
	part(f2, "BridgeRail", v(11, 3, 0.3), at * cf(0, Y + 1.8, -14.8), rgb(170, 225, 255), GLASS, { t = 0.6 })
	glow(f2, v(11, 0.3, 0.4), cf(0, Y + 3.4, -14.8))
	part(f2, "LeftRail", v(20, 3, 0.3), at * cf(-15.5, Y + 1.8, 17), rgb(170, 225, 255), GLASS, { t = 0.6 })
	-- пандус: от (7, пол) до (21, второй этаж)
	local a, b = v(6.6, 0.9, 20), v(21, Y + 0.05, 20)
	local slope = math.deg(math.atan2(b.Y - a.Y, b.X - a.X))
	local mid = (a + b) / 2
	part(f2, "Ramp", v((b - a).Magnitude + 0.6, 0.5, 5), at * cf(mid) * ang(0, 0, slope), C.wallLight)
	for i = 1, 6 do
		local p = a:Lerp(b, i / 7)
		glow(f2, v(0.4, 0.15, 5), cf(p + v(0, 0.3, 0)) * ang(0, 0, slope))
	end
	part(f2, "RampRail", v((b - a).Magnitude, 0.3, 0.3), at * cf(mid + v(0, 2.6, 2.6)) * ang(0, 0, slope), C.blue, NEON, { ghost = true }).Name = "Accent"
	part(f2, "Landing", v(5, 0.6, 7), at * cf(23, Y, 20), rgb(150, 205, 250), GLASS, { t = 0.45 })
	part(f2, "LandingRail", v(5, 3, 0.3), at * cf(23, Y + 1.8, 23.4), rgb(170, 225, 255), GLASS, { t = 0.6 })

	local s = sign(base, "Sign", 26, 8, at * cf(0, H + 5.6, L / 2 - 0.5), { { "PLAYER", C.white }, { "BASE", C.green } })
	s.Name = "Sign"

	-- платформы: 4 ряда по 4 внизу и 2 ряда на втором этаже, проход посередине; сначала открываются дальние от входа
	local pads = folder(base, "Pads")
	local n = 0
	for _, row in { { 0, -20 }, { 0, -9 }, { 0, 2 }, { 0, 13 }, { 14.3, -21 }, { 14.3, -4 } } do
		local y, z = row[1], row[2]
		for _, x in { -10, 10, -20, 20 } do
			n += 1
			local p = cyl(pads, "Pad" .. n, 7, 0.8, at * cf(x, 1.4 + y, z), C.wallDark)
			p:SetAttribute("Slot", n)
			local ring = cyl(p, "Ring", 7.6, 0.4, at * cf(x, 1.3 + y, z), C.blue, NEON)
			ring.CanCollide = false
			-- точка установки: поверхность платформы, лицом ко входу
			local top = part(p, "Top", v(1, 0.2, 1), at * cf(x, 1.8 + y, z) * ang(0, 180, 0), C.white, nil, { t = 1, ghost = true })
			local pr = prompt(top, "UnlockPrompt", "Unlock", "Platform")
			pr.Enabled = false
		end
	end

	-- сбор денег
	local col = cyl(base, "Collector", 9, 0.4, at * cf(0, 1.2, 21), C.green, NEON, { ghost = true })
	cyl(base, "CollectorRim", 10, 0.3, at * cf(0, 1.12, 21), C.white, nil, { ghost = true })
	light(col, C.green, 14, 1)

	-- пульт щита
	part(base, "ConsoleBase", v(3, 3, 2), at * cf(-20, 2.5, 23), C.wallDark)
	local console = part(base, "ShieldConsole", v(3, 0.4, 2.2), at * cf(-20, 4.2, 23) * ang(-20, 0, 0), C.cyan, NEON)
	prompt(console, "ShieldPrompt", "Activate Shield", "Base Protection")

	local shield = part(base, "Shield", v(23.4, H - 1, 0.6), at * cf(0, H / 2 + 0.5, L / 2 - 0.5), C.cyan, Enum.Material.ForceField, { t = 1, ghost = true })
	shield.CastShadow = false

	base.Parent = parent
end

------------------------------------------------------------------------ ЗОНЫ
local function buildHQ(map)
	local f = folder(map, "HQ")
	local at = cf(0, 0, -158)
	part(f, "Floor", v(130, 1, 56), at * cf(0, 0.4, 0), C.wallLight)
	-- зал с тремя пьедесталами, вход спереди
	part(f, "Back", v(130, 40, 4), at * cf(0, 20, -26), C.wall)
	for _, s in { -1, 1 } do
		part(f, "Wing", v(42, 30, 50), at * cf(s * 44, 15, -1), C.wall)
		part(f, "WingTop", v(45, 3, 53), at * cf(s * 44, 31, -1), C.wallDark)
		part(f, "WingBand", v(43, 1.2, 51), at * cf(s * 44, 22, -1), C.blue, NEON)
		for k = 0, 2 do
			part(f, "Window", v(6, 12, 0.6), at * cf(s * (31 + k * 13), 11, 24.3), rgb(120, 220, 255), NEON)
			part(f, "WindowFrame", v(7.4, 13.4, 0.5), at * cf(s * (31 + k * 13), 11, 24.1), C.wallDark)
		end
		part(f, "Tower", v(9, 58, 9), at * cf(s * 27, 29, 21), C.wallLight)
		part(f, "TowerGlow", v(2.4, 46, 0.5), at * cf(s * 27, 30, 25.7), C.cyan, NEON)
		part(f, "TowerCap", v(11, 3, 11), at * cf(s * 27, 59, 21), C.wallDark)
		part(f, "GatePillar", v(5, 20, 6), at * cf(s * 12.5, 10, 25), C.wallDark)
		part(f, "GateGlow", v(1, 17, 0.4), at * cf(s * 11, 9.5, 28.2), C.blue, NEON)
		part(f, "FrontWall", v(9, 20, 3), at * cf(s * 19, 10, 23), C.wall)
		part(f, "Spire", v(7, 74, 7), at * cf(s * 28, 84, -18), C.wallLight)
		part(f, "SpireGlow", v(3, 34, 0.6), at * cf(s * 28, 101, -14.3), C.cyan, NEON)
	end
	for _, s in { -1, 1 } do
		for k = 0, 3 do
			-- пилястры крыльев и карнизы окон
			part(f, "Pilaster", v(2, 30, 1.6), at * cf(s * (24.6 + k * 13), 15, 24.4), C.wallLight)
			part(f, "PilasterCap", v(3, 1.4, 2.6), at * cf(s * (24.6 + k * 13), 28.6, 24.4), C.wallDark, nil, { noShadow = true })
		end
		for k = 0, 2 do
			local x = s * (31 + k * 13)
			part(f, "WindowBar", v(0.5, 12, 0.5), at * cf(x, 11, 24.7), C.wallDark, nil, { ghost = true, noShadow = true })
			part(f, "WindowBar", v(6, 0.5, 0.5), at * cf(x, 11, 24.7), C.wallDark, nil, { ghost = true, noShadow = true })
			part(f, "WindowHood", v(8.4, 0.8, 1.8), at * cf(x, 18.2, 24.8), C.wallLight, nil, { ghost = true, noShadow = true })
			part(f, "Window", v(6, 3, 0.6), at * cf(x, 25.4, 24.3), rgb(120, 220, 255), NEON)
		end
		for y = 6, 54, 8 do
			part(f, "TowerCourse", v(9.6, 0.7, 9.6), at * cf(s * 27, y, 21), C.wall, nil, { noShadow = true })
		end
		for k = 0, 4 do
			part(f, "UpperRib", v(1.2, 34, 1), at * cf(s * (16.6 + k * 4.9), 62, 5.4), C.wallLight, nil, { noShadow = true })
		end
		part(f, "RailTop", v(42, 0.5, 0.5), at * cf(s * 44, 35, 24), C.wallLight, M.Metal, { ghost = true, noShadow = true })
		for k = 0, 6 do
			part(f, "RailPost", v(0.4, 2.6, 0.4), at * cf(s * (24 + k * 6.6), 33.7, 24), C.wallLight, M.Metal, { ghost = true, noShadow = true })
		end
		for k = 0, 2 do
			part(f, "EntryLight", v(0.6, 0.6, 3), at * cf(s * 9.4, 1.1, 14 - k * 9), C.cyan, NEON, { ghost = true })
		end
	end
	for k = 0, 2 do
		part(f, "Step", v(26 + k * 3, 0.9 - k * 0.3, 2), at * cf(0, 0.45 - k * 0.15, 29 + k * 2), C.wallLight)
	end
	part(f, "Carpet", v(10, 0.1, 40), at * cf(0, 0.96, 8), rgb(122, 60, 190), M.Fabric, { ghost = true, noShadow = true })
	part(f, "Front", v(48, 26, 4), at * cf(0, 33, 22), C.wall)
	part(f, "FrontBand", v(34, 2.4, 0.6), at * cf(0, 22.8, 24.5), C.cyan, NEON)
	part(f, "Roof", v(48, 3, 48), at * cf(0, 46.5, -1), C.wallDark)
	part(f, "HallCeiling", v(46, 1.5, 46), at * cf(0, 21, -1), C.wallDark)
	part(f, "HallGlow", v(20, 0.4, 20), at * cf(0, 20, -2), rgb(200, 235, 255), NEON)
	light(part(f, "HallLight", v(1, 1, 1), at * cf(0, 16, 0), C.white, nil, { t = 1, ghost = true }), rgb(200, 225, 255), 45, 1.4)

	-- верхние ярусы: здание заметно со всей карты
	part(f, "Upper", v(74, 34, 30), at * cf(0, 62, -10), C.wall)
	part(f, "UpperCap", v(78, 3, 34), at * cf(0, 80, -10), C.wallDark)
	part(f, "UpperBand", v(75, 1.4, 31), at * cf(0, 73, -10), C.blue, NEON)
	part(f, "Crown", v(40, 18, 22), at * cf(0, 90, -11), C.wallLight)
	part(f, "CrownCap", v(43, 2.4, 25), at * cf(0, 100, -11), C.wallDark)
	part(f, "CrownBand", v(41, 1.4, 23), at * cf(0, 94, -11), C.purple, NEON)
	-- название над башней: видно с любой точки карты
	local ink = rgb(16, 6, 36)
	local function gold(i, n)
		return rgb(255, 226, 70):Lerp(rgb(255, 150, 30), (i - 1) / (n - 1))
	end
	local function candy(i, n)
		return rgb(255, 80, 190):Lerp(rgb(90, 220, 255), (i - 1) / (n - 1))
	end
	letters(f, "STEAL A", 29, at * cf(0, 151, -3), gold, ink)
	letters(f, "SPECIMEN", 29, at * cf(0, 119, -3), candy, ink)
	for _, s in { -1, 1 } do
		part(f, "SkyPost", v(3, 62, 3), at * cf(s * 17, 131, -9), C.wallDark)
		part(f, "SkyRail", v(150, 2.4, 2.4), at * cf(0, 135 + s * 16, -8), C.wallDark, nil, { ghost = true })
	end
	cyl(f, "Mast", 2, 14, at * cf(0, 174, -9), C.wallDark)
	part(f, "MastGlow", v(5, 5, 5), at * cf(0, 182, -9), C.cyan, NEON, { shape = "ball" })
	for _, s in { -1, 1 } do
		for k = 0, 2 do
			part(f, "UpperWindow", v(4, 14, 0.6), at * cf(s * (20 + k * 6.5), 62, 5.2), C.cyan, NEON)
		end
		local x = s * 56
		part(f, "SideTower", v(14, 62, 14), at * cf(x, 31, -12), C.wallLight)
		part(f, "SideTowerCap", v(17, 3, 17), at * cf(x, 63, -12), C.wallDark)
		part(f, "SideTowerDome", v(12, 12, 12), at * cf(x, 65, -12), C.blue, NEON, { shape = "ball" })
		for _, y in { 40, 50 } do
			part(f, "SideTowerBand", v(14.5, 1.2, 14.5), at * cf(x, y, -12), C.purple, NEON)
		end
		cyl(f, "Dish", 9, 1, at * cf(s * 40, 38, 8) * ang(50, 0, 0), C.white)
		cyl(f, "DishPole", 1.2, 6, at * cf(s * 40, 35, 7), C.wallDark)
		-- вазоны и знамёна у входа
		for k = 0, 2 do
			part(f, "Planter", v(9, 2.6, 4), at * cf(s * (31 + k * 13), 1.9, 29), C.wallDark)
			for j = -1, 1 do
				part(f, "PlanterBush", v(3.6, 3.6, 3.6), at * cf(s * (31 + k * 13) + j * 2.6, 4, 29), rgb(70, 190, 90), nil, { shape = "ball", ghost = true, noShadow = true })
			end
		end
		part(f, "Banner", v(6, 15, 0.4), at * cf(s * 19, 11, 24.8), C.purple, nil, { ghost = true })
		part(f, "BannerMark", v(3, 3, 0.5), at * cf(s * 19, 13, 25) * ang(0, 0, 45), C.white, NEON, { ghost = true })
	end

	-- колба над названием
	cyl(f, "FlaskNeck", 4, 8, at * cf(0, 85.5, 24), rgb(150, 235, 255), GLASS, { t = 0.3 })
	cyl(f, "FlaskRim", 5.4, 1.4, at * cf(0, 90, 24), C.white)
	part(f, "FlaskBody", v(12, 12, 12), at * cf(0, 77.5, 24), rgb(60, 180, 255), NEON, { shape = "ball" })
	part(f, "FlaskGlass", v(13.6, 13.6, 13.6), at * cf(0, 77.5, 24), rgb(200, 240, 255), GLASS, { shape = "ball", t = 0.6 })
-- вывеска на фасаде: объёмные буквы на щите с бегущими лампочками
	part(f, "TitleGlow", v(112, 39, 0.8), at * cf(0, 51.5, 26.6), C.pink, NEON, { ghost = true })
	part(f, "TitleBoard", v(110, 37, 1.4), at * cf(0, 51.5, 26.8), rgb(38, 18, 84), nil, { ghost = true })
	letters(f, "STEAL A", 15, at * cf(0, 59.6, 28.6), gold, rgb(10, 4, 24))
	letters(f, "SPECIMEN", 15, at * cf(0, 43.6, 28.6), candy, rgb(10, 4, 24))
	for i = 0, 10 do
		for _, s in { -1, 1 } do
			part(f, "TitleBulb", v(1.8, 1.8, 1.8), at * cf(-52.5 + i * 10.5, 51.5 + s * 17.2, 27.8), if i % 2 == 0 then C.yellow else C.cyan, NEON, { shape = "ball", ghost = true })
		end
	end

	-- Хранилище: редкие существа, ассортимент меняется
	local vault = folder(map, "Vault")
	for i = 1, 3 do
		local x = (i - 2) * 14
		cyl(vault, "Base" .. i, 10, 1.2, at * cf(x, 1.5, -12), C.wallDark)
		cyl(vault, "Ring" .. i, 10.6, 0.5, at * cf(x, 1.4, -12), C.red, NEON)
		part(vault, "Spot" .. i, v(1, 0.2, 1), at * cf(x, 2.1, -12) * ang(0, 180, 0), C.white, nil, { t = 1, ghost = true })
	end
	sign(vault, "VaultSign", 26, 5, at * cf(0, 16.5, -23.4), { { "RARE SPECIMEN VAULT", C.yellow } })
	sign(vault, "Timer", 14, 3, at * cf(0, 12, -23.4), { { "RESTOCK", C.white } })
end

local function buildPlaza(map)
	local f = folder(map, "Plaza")
	local at = cf(0, 0, 0)
	cyl(f, "Disc", 84, 0.7, at * cf(0, 0.3, 0), C.road2)
	cyl(f, "Dark", 46, 1.2, at * cf(0, 0.6, 0), C.wallDark)
	cyl(f, "GlowOuter", 48, 0.9, at * cf(0, 0.5, 0), C.blue, NEON)
	cyl(f, "GlowInner", 30, 1.35, at * cf(0, 0.65, 0), C.cyan, NEON)
	cyl(f, "Inner", 27, 1.5, at * cf(0, 0.7, 0), C.black)
	cyl(f, "Pedestal", 18, 2.4, at * cf(0, 2, 0), C.wallLight)
	cyl(f, "Pedestal2", 15, 1.6, at * cf(0, 4, 0), C.wallDark)
	cyl(f, "Tube", 13, 17, at * cf(0, 13.3, 0), rgb(130, 225, 255), GLASS, { t = 0.65 })
	cyl(f, "TubeCap", 15, 2, at * cf(0, 22.6, 0), C.wallDark)
	part(f, "Dome", v(12, 12, 12), at * cf(0, 23, 0), rgb(130, 225, 255), NEON, { shape = "ball", t = 0.3 })
	for i = 0, 7 do
		-- рёбра колбы, кабели и пульты вокруг
		local c = at * ang(0, i * 45 + 22.5, 0)
		part(f, "TubeRib", v(0.7, 17.4, 0.7), c * cf(0, 13.4, 6.7), C.wallLight, M.Metal, { noShadow = true })
		blob(f, "TubeFoot", v(2.4, 2.4, 3.4), c * cf(0, 5.2, 7.6), C.wallDark, nil, { ghost = true, noShadow = true })
		part(f, "PlazaCable", v(0.8, 0.5, 9), c * cf(0, 1.5, 18), if i % 2 == 0 then C.cyan else C.purple, NEON, { ghost = true })
		cyl(f, "PlazaPost", 2, 2.4, c * cf(0, 1.8, 23.2), C.wallLight)
		part(f, "PlazaPostTop", v(1.5, 1.5, 1.5), c * cf(0, 3.4, 23.2), if i % 2 == 0 then C.cyan else C.purple, NEON, { shape = "ball", ghost = true })
	end
	for i = 0, 31 do
		-- мостовая: два кольца плит
		local c = at * ang(0, i * 11.25, 0)
		part(f, "Paver", v(5.6, 0.12, 5), c * cf(0, 0.7, 37), if i % 2 == 0 then C.road else rgb(176, 174, 204), M.Concrete, { ghost = true, noShadow = true })
		if i % 2 == 0 then
			part(f, "Paver", v(8, 0.12, 4.4), c * cf(0, 0.7, 30.6), if i % 4 == 0 then rgb(176, 174, 204) else C.road, M.Concrete, { ghost = true, noShadow = true })
		end
	end
	light(cyl(f, "TubeGlow", 13.4, 0.5, at * cf(0, 5, 0), C.cyan, NEON), C.cyan, 40, 1.5)
	display(f, "VoidMonster", at * cf(0, 6, 0) * ang(0, 180, 0), 1.7)
	for _, a in { 45, 135, 225, 315 } do
		lamp(f, at * ang(0, a, 0) * cf(0, 0.6, 29), C.blue)
	end
end

local function buildShop(map)
	local f = folder(map, "Shop")
	local at = cf(0, 0.6, 84)
	lawn(f, 0, 84, 92, 56)
	part(f, "Floor", v(64, 0.8, 30), at * cf(0, 0.4, 0), rgb(222, 150, 90))
	for _, sx in { -1, 1 } do
		for _, sz in { -1, 1 } do
			part(f, "Post", v(2, 15, 2), at * cf(sx * 30, 8, sz * 13), C.wood)
			part(f, "Post", v(1.6, 15, 1.6), at * cf(sx * 11, 8, sz * 13), C.wood)
		end
		part(f, "SideWall", v(1.4, 9, 24), at * cf(sx * 31, 5, 0), C.wood)
	end
	part(f, "Roof", v(68, 1.6, 32), at * cf(0, 16, 0), C.wallLight)
	part(f, "RoofTop", v(56, 1.4, 24), at * cf(0, 17.4, 0), C.wall)
	-- полосатые навесы с двух сторон
	for _, s in { -1, 1 } do
		for i = 0, 15 do
			part(f, "Awning", v(4.1, 0.5, 6), at * cf(-30.75 + i * 4.1, 13.8, s * 18) * ang(s * 24, 0, 0), if i % 2 == 0 then rgb(235, 60, 65) else C.white, nil, { ghost = true })
		end
		sign(f, "ShopSign", 26, 9, at * cf(0, 20.5, s * 16.4), { { "SPECIMEN", C.white }, { "SHOP", C.yellow } }, C.wood)
	end
	part(f, "Counter", v(26, 3.6, 4), at * cf(0, 2.6, 0), C.wood)
	part(f, "CounterTop", v(27, 0.6, 5), at * cf(0, 4.6, 0), rgb(215, 150, 100))
	for i, id in { "Blob", "Eyeball", "MiniSlime" } do
		display(f, id, at * cf((i - 2) * 8, 4.9, 0) * ang(0, 180, 0), 0.8)
	end
	for i, id in { "ShadowCat", "ElectricFrog", "CrystalBeast", "Shroomie" } do
		local x = ({ -24, -16.5, 16.5, 24 })[i]
		part(f, "CaseBase", v(6.4, 2.4, 6.4), at * cf(x, 2, 0), C.wallDark)
		part(f, "CaseGlow", v(6.6, 0.4, 6.6), at * cf(x, 3.3, 0), if i % 2 == 0 then C.green else C.purple, NEON)
		part(f, "CaseGlass", v(6, 7, 6), at * cf(x, 7, 0), rgb(200, 170, 255), GLASS, { t = 0.75 })
		display(f, id, at * cf(x, 3.6, 0) * ang(0, 180, 0), 0.95)
	end
	-- доски пола, балки, полки с товаром, фонарики, ящики
	for i = -7, 7 do
		part(f, "Plank", v(0.18, 0.06, 29.6), at * cf(i * 4.2, 0.84, 0), rgb(160, 98, 58), nil, { ghost = true, noShadow = true })
	end
	for _, s in { -1, 1 } do
		part(f, "RoofRidge", v(58, 1, 1.4), at * cf(0, 18.4, s * 11.4), C.wood)
		part(f, "RoofBeam", v(64, 1.2, 1.2), at * cf(0, 14.6, s * 13), C.wood, nil, { noShadow = true })
		for i = 0, 15 do
			-- фестоны навеса
			blob(f, "Scallop", v(4.1, 2.2, 0.5), at * cf(-30.75 + i * 4.1, 12.5, s * 20.8), if i % 2 == 0 then rgb(235, 60, 65) else C.white, nil, { ghost = true, noShadow = true })
		end
		for _, x in { -21, -7, 7, 21 } do
			part(f, "LanternRod", v(0.15, 1.8, 0.15), at * cf(x, 13.2, s * 12), C.wallDark, nil, { ghost = true, noShadow = true })
			blob(f, "Lantern", v(1.7, 2, 1.7), at * cf(x, 11.6, s * 12), rgb(255, 214, 120), NEON, { ghost = true })
		end
		for _, y in { 3.4, 6.2 } do
			part(f, "Shelf", v(1.8, 0.35, 20), at * cf(s * 29.6, y, 0), rgb(190, 122, 74), nil, { ghost = true, noShadow = true })
			for k = -3, 3 do
				local color = ({ C.cyan, C.pink, C.green, C.yellow, C.purple })[(k + 3 + (if y > 4 then 2 else 0)) % 5 + 1]
				cyl(f, "Jar", 1.1, 1.3, at * cf(s * 29.6, y + 0.85, k * 2.8), color, NEON, { ghost = true, t = 0.15 })
				cyl(f, "JarLid", 0.8, 0.4, at * cf(s * 29.6, y + 1.7, k * 2.8), C.white, nil, { ghost = true, noShadow = true })
			end
		end
		part(f, "Crate", v(3, 3, 3), at * cf(s * 34.4, 1.7, 9) * ang(0, s * 12, 0), rgb(188, 128, 76))
		part(f, "Crate", v(2.4, 2.4, 2.4), at * cf(s * 34.6, 4.4, 9) * ang(0, s * 30, 0), rgb(206, 146, 92))
	end
	part(f, "CounterTrim", v(26.6, 0.4, 4.4), at * cf(0, 1.2, 0), rgb(255, 205, 80), M.Metal, { ghost = true, noShadow = true })
	part(f, "Till", v(2.6, 1.6, 2), at * cf(11, 5.7, 0), C.wallDark)
	part(f, "TillScreen", v(2, 0.8, 0.2), at * cf(11, 6, 1.05), C.green, NEON, { ghost = true })
	panelPoint(f, at * cf(0, 3.5, 5.5), "Shop", "Specimen Shop")
	panelPoint(f, at * cf(0, 3.5, -5.5), "Shop", "Specimen Shop")
	tree(f, -41, 66, 0.8, 0.7)
	tree(f, 41, 102, 1, 0.7)
	rock(f, 40, 68, 0.9)
	rock(f, -42, 100, 0.9)
	for _, s in { -1, 1 } do
		lamp(f, cf(s * 24, 0.3, 50), C.purple)
	end
end

local function buildLab(map)
	local f = folder(map, "MutationLab")
	local at = cf(-76, 0, -66) * ang(0, 25, 0)
	cyl(f, "Disc", 56, 1.2, at * cf(0, 0.4, 0), C.wallDark)
	cyl(f, "Glow", 58, 0.8, at * cf(0, 0.3, 0), C.purple, NEON)
	dais(f, at, 56, 1, C.purple)
	for _, s in { -1, 1 } do
		-- стойки с кабелями и колбы
		part(f, "BackPost", v(3, 18, 4.6), at * cf(s * 23, 8, -17), C.wallLight)
		part(f, "BackPostGlow", v(0.8, 12, 0.3), at * cf(s * 23, 8.6, -14.6), C.pink, NEON, { ghost = true })
		pipe(f, { at * cf(s * 14, 15.2, -6), at * cf(s * 14, 17.4, -6), at * cf(s * 14, 17.4, -14), at * cf(s * 22, 17.4, -16) }, 1, rgb(176, 110, 220))
		computer(f, at * cf(s * 21, 1, 3) * ang(0, s * -60, 0), C.purple)
		for k = 0, 2 do
			cyl(f, "Flask", 1.5 - k * 0.2, 1.6 + k * 0.5, at * cf(s * (18.4 + k * 1.7), 1.9 + k * 0.25, -10), ({ C.green, C.cyan, C.pink })[k + 1], NEON, { ghost = true, t = 0.1 })
			cyl(f, "FlaskNeck", 0.6, 1.2, at * cf(s * (18.4 + k * 1.7), 3.2 + k * 0.5, -10), C.white, GLASS, { ghost = true, t = 0.3 })
		end
	end
	for k = -3, 3 do
		part(f, "BackPanel", v(5.4, 9, 0.3), at * cf(k * 6.2, 7, -15.4), if k % 2 == 0 then C.wallDark else rgb(84, 70, 122), nil, { ghost = true, noShadow = true })
	end
	part(f, "Back", v(46, 14, 3), at * cf(0, 7.6, -17), C.wall)
	part(f, "BackTop", v(48, 2, 4), at * cf(0, 15, -17), C.wallDark)
	part(f, "BackGlow", v(46, 0.8, 0.4), at * cf(0, 13, -15.3), C.purple, NEON)
	for _, x in { -14, 0, 14 } do
		local mid = x == 0
		cyl(f, "PodBase", 11, 2.4, at * cf(x, 2, -6), C.wallLight)
		cyl(f, "PodRing", 11.6, 0.6, at * cf(x, 2.6, -6), if mid then C.blue else C.purple, NEON)
		local g = cyl(f, if mid then "PodOutput" else "PodInput", 8.6, 11, at * cf(x, 8.6, -6), if mid then rgb(110, 200, 255) else rgb(235, 120, 255), GLASS, { t = 0.6 })
		cyl(f, "PodCap", 10, 1.6, at * cf(x, 14.6, -6), C.wallDark)
		if x ~= 0 then
			part(f, "Pipe", v(6, 1, 1), at * cf(x / 2, 3.4, -6), rgb(255, 120, 240), NEON)
		end
		light(g, if mid then C.blue else C.purple, 18, 1.2)
	end
	display(f, "ElectricFrog", at * cf(-14, 3.3, -6) * ang(0, 180, 0), 1.1)
	display(f, "Blob", at * cf(14, 3.3, -6) * ang(0, 180, 0), 1.1)
	display(f, "ElectricBlob", at * cf(0, 3.3, -6) * ang(0, 180, 0), 1.2)
	sign(f, "LabSign", 28, 10, at * cf(4, 21, -16), { { "MUTATION", rgb(235, 100, 255) }, { "LAB", C.white } }, C.purple)
	-- спираль ДНК
	for i = 0, 9 do
		local a = i * 36
		local y = 15 + i * 1.35
		local c = at * cf(-16, y, -16) * ang(0, a, 0)
		part(f, "DNA", v(1.3, 1.3, 1.3), c * cf(2, 0, 0), rgb(235, 100, 255), NEON, { shape = "ball", ghost = true })
		part(f, "DNA", v(1.3, 1.3, 1.3), c * cf(-2, 0, 0), C.cyan, NEON, { shape = "ball", ghost = true })
		part(f, "DNABar", v(3.6, 0.35, 0.35), c, C.white, nil, { ghost = true })
	end
	panelPoint(f, at * cf(0, 4, 4), "Mutation", "Mutation Lab")
end

local function buildEggs(map)
	local f = folder(map, "Eggs")
	local at = cf(76, 0, -66) * ang(0, -25, 0)
	cyl(f, "Disc", 60, 1.2, at * cf(0, 0.4, 0), C.wallDark)
	cyl(f, "Glow", 62, 0.8, at * cf(0, 0.3, 0), C.yellow, NEON)
	dais(f, at, 60, 1, C.yellow)
	for k = -4, 4 do
		-- стена-витрина: панели с силуэтами яиц
		part(f, "BackPanel", v(5.2, 9, 0.3), at * cf(k * 5.9, 7, -17.4), if k % 2 == 0 then C.wallDark else rgb(92, 78, 110), nil, { ghost = true, noShadow = true })
		blob(f, "EggMark", v(2.2, 2.9, 0.5), at * cf(k * 5.9, 7.2, -17.2), if k % 2 == 0 then rgb(255, 214, 110) else C.wallLight, if k % 2 == 0 then NEON else nil, { ghost = true, noShadow = true })
	end
	for _, s in { -1, 1 } do
		cyl(f, "HeatPost", 1.2, 16, at * cf(s * 26, 8.6, -14), C.wallLight, M.Metal)
		part(f, "HeatOrb", v(3, 3, 3), at * cf(s * 26, 17.4, -14), rgb(255, 170, 70), NEON, { shape = "ball", ghost = true })
	end
	part(f, "Back", v(54, 14, 3), at * cf(0, 7.6, -19), C.wall)
	part(f, "BackTop", v(56, 2, 4), at * cf(0, 15, -19), C.yellow, NEON)
	sign(f, "EggSign", 28, 7, at * cf(0, 20, -18), { { "EGGS", C.yellow } }, C.yellow)
	for i, egg in Eggs.list do
		if egg.rebirths or egg.place then
			continue -- это яйцо стоит в секретной лаборатории
		end
		local x = (i - 3) * 11
		local z = -8 + math.abs(i - 3) * 2.2
		local c = at * cf(x, 0, z)
		cyl(f, "Nest", 9, 1.6, c * cf(0, 1.6, 0), C.wallLight)
		cyl(f, "NestRing", 9.6, 0.5, c * cf(0, 2, 0), egg.color, NEON)
		cyl(f, "NestTop", 6.4, 1.2, c * cf(0, 2.8, 0), C.wallDark)
		for k = 0, 11 do
			-- гнездо из соломы вокруг яйца
			blob(f, "Straw", v(3, 0.9, 1), c * ang(0, k * 30, 0) * cf(0, 3.6 + (k % 3) * 0.16, 2.5) * ang(k % 2 * 14 - 7, 18, 8), if k % 2 == 0 then rgb(232, 190, 104) else rgb(206, 158, 78), nil, { ghost = true, noShadow = true })
		end
		for k = 0, 3 do
			local q = c * ang(0, 45 + k * 90, 0)
			blob(f, "NestClaw", v(0.9, 3.4, 1.2), q * cf(0, 2.4, 4.3) * ang(-16, 0, 0), C.wallLight, M.Metal, { ghost = true, noShadow = true })
		end
		local m = EggModel.build(egg, 7)
		for _, p in m:GetChildren() do
			p.CFrame = c * cf(0, 3.3, 0) * p.CFrame
		end
		m.Parent = f
		panelPoint(f, c * cf(0, 4, 5.5), "Eggs", egg.name, egg.id)
	end
end

local function buildUpgrades(map)
	local f = folder(map, "Upgrades")
	local at = cf(84, 0, 34) * ang(0, -60, 0)
	part(f, "Floor", v(44, 1.4, 22), at * cf(0, 0.5, 0), C.wallDark)
	part(f, "FloorGlow", v(45, 0.8, 23), at * cf(0, 0.4, 0), C.blue, NEON)
	part(f, "Back", v(44, 11, 2), at * cf(0, 6.4, -10), C.wall)
	for k = -5, 5 do
		part(f, "BackPanel", v(3.4, 8, 0.3), at * cf(k * 3.9, 6, -8.9), if k % 2 == 0 then C.wallDark else rgb(62, 86, 116), nil, { ghost = true, noShadow = true })
		part(f, "FloorSeam", v(0.16, 0.06, 21), at * cf(k * 4, 1.23, 0), C.wallLight, nil, { ghost = true, noShadow = true })
	end
	part(f, "BackTop", v(45, 1.2, 3), at * cf(0, 12.2, -10), C.wallDark)
	part(f, "BackGlow", v(43, 0.5, 0.3), at * cf(0, 10.8, -8.8), C.green, NEON, { ghost = true })
	for _, s in { -1, 1 } do
		generator(f, at * cf(s * 19.4, 1.2, -5.4), C.green)
	end
	for i, c in { rgb(150, 255, 60), C.cyan, rgb(80, 255, 200) } do
		local x = (i - 2) * 13
		part(f, "Stand", v(8, 2, 8), at * cf(x, 2, -2), C.wallLight)
		part(f, "StandGlow", v(8.4, 0.4, 8.4), at * cf(x, 3, -2), c, NEON)
		for k = 0, 3 do
			local q = at * cf(x, 0, -2) * ang(0, k * 90, 0)
			part(f, "StandCorner", v(1.2, 2.6, 1.2), q * cf(3.7, 2.1, 3.7), C.wallDark, nil, { ghost = true, noShadow = true })
			part(f, "StandLight", v(3, 0.4, 0.2), q * cf(0, 1.9, 4.05), c, NEON, { ghost = true })
		end
		part(f, "Holo", v(6, 6.5, 6), at * cf(x, 6.4, -2), c, GLASS, { t = 0.75, ghost = true })
		part(f, "ArrowStem", v(1.4, 2.6, 0.8), at * cf(x, 5.2, -2), c, NEON, { ghost = true })
		for _, s in { -1, 1 } do
			part(f, "ArrowHead", v(0.8, 2.2, 1.7), at * cf(x + s * 0.85, 7.4, -2) * ang(0, s * -90, 0), c, NEON, { class = "WedgePart", ghost = true })
		end
	end
	sign(f, "UpgradeSign", 26, 7, at * cf(0, 17, -9), { { "UPGRADES", C.white } }, C.green)
	panelPoint(f, at * cf(0, 4, 5), "Upgrades", "Upgrades")

	-- доска лидеров
	local b = cf(92, 0, 78) * ang(0, -50, 0)
	for _, s in { -1, 1 } do
		part(f, "BoardLeg", v(2, 24, 2), b * cf(s * 14, 12, 0), C.wallDark)
	end
	local board = part(map, "Leaderboard", v(27, 19, 1), b * cf(0, 13.5, 0), C.black)
	for _, face in { Enum.NormalId.Back, Enum.NormalId.Front } do
		local g = Instance.new("SurfaceGui")
		g.Name = face.Name
		g.Face = face
		g.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
		g.PixelsPerStud = 30
		g.LightInfluence = 0
		g.Parent = board
		local function label(name, text, y, h, color, x, w, align)
			local t = Instance.new("TextLabel")
			t.Name = name
			t.BackgroundTransparency = 1
			t.Position = UDim2.fromScale(x, y)
			t.Size = UDim2.fromScale(w, h)
			t.Font = Enum.Font.FredokaOne
			t.Text = text
			t.TextColor3 = color
			t.TextScaled = true
			t.TextXAlignment = align
			t.Parent = g
		end
		label("Header", "🏆 TOP PLAYERS", 0.04, 0.16, C.yellow, 0.05, 0.9, Enum.TextXAlignment.Center)
		for i = 1, 5 do
			label("Name" .. i, i .. ".", 0.24 + (i - 1) * 0.145, 0.11, C.white, 0.06, 0.58, Enum.TextXAlignment.Left)
			label("Value" .. i, "", 0.24 + (i - 1) * 0.145, 0.11, C.green, 0.66, 0.28, Enum.TextXAlignment.Right)
		end
	end
end

local function buildStealZone(map)
	local f = folder(map, "StealZone")
	local at = cf(-86, 0, 58) * ang(0, 60, 0)
	part(f, "Floor", v(52, 1, 40), at * cf(0, 0.35, 0), rgb(52, 48, 66))
	part(f, "FloorGlow", v(53.4, 0.7, 41.4), at * cf(0, 0.3, 0), C.red, NEON)
	part(f, "Back", v(40, 15, 2), at * cf(0, 8, -16), C.wallDark)
	for k = -8, 8 do
		-- чёрно-жёлтая кромка площадки
		part(f, "Hazard", v(1.5, 0.08, 1.6), at * cf(k * 3, 0.9, 18.6) * ang(0, 28, 0), if k % 2 == 0 then C.yellow else C.black, nil, { ghost = true, noShadow = true })
	end
	for _, s in { -1, 1 } do
		for k = 0, 2 do
			-- лазерная сетка по бокам и решётка
			part(f, "Laser", v(0.2, 0.2, 14), at * cf(s * 17.6, 3 + k * 2.6, -6), C.red, NEON, { ghost = true, t = 0.25 })
			cyl(f, "Bar", 0.6, 13, at * cf(s * (12 + k * 1.8), 8, -13.6), rgb(150, 154, 178), M.Metal, { ghost = true, noShadow = true })
		end
		part(f, "Crate", v(3.2, 3.2, 3.2), at * cf(s * 22.4, 2.4, 11) * ang(0, s * 15, 0), rgb(96, 88, 104))
		part(f, "CrateMark", v(3.3, 0.6, 3.3), at * cf(s * 22.4, 2.4, 11) * ang(0, s * 15, 0), C.red, NEON, { ghost = true })
		moving(part(f, "Siren", v(2, 1.6, 2), at * cf(s * 18, 18.4, 0), C.red, NEON, { ghost = true }), "blink", 2)
	end
	for k = -4, 4 do
		part(f, "RoofRib", v(0.8, 0.6, 20.4), at * cf(k * 5, 17.7, -8), C.wallDark, nil, { ghost = true, noShadow = true })
	end
	part(f, "BackGlow", v(32, 9, 0.4), at * cf(0, 8, -14.8), rgb(200, 30, 45), NEON)
	part(f, "Roof", v(44, 2.4, 20), at * cf(0, 16.4, -8), C.black)
	for _, s in { -1, 1 } do
		part(f, "Side", v(3, 15, 18), at * cf(s * 20, 8, -8), C.wallDark)
		part(f, "SideGlow", v(0.6, 11, 1.6), at * cf(s * 21.7, 8, -1), C.red, NEON)
		part(f, "Strip", v(1, 0.3, 16), at * cf(s * 12, 0.95, 9) * ang(0, s * 12, 0), C.red, NEON, { ghost = true })
	end
	sign(f, "StealSign", 32, 9, at * cf(0, 22.4, 1.5), { { "STEAL", C.red }, { "ZONE", C.white } }, C.red)
	cyl(f, "WildPad", 12, 1, at * cf(0, 1.2, -5), C.black)
	light(cyl(f, "WildRing", 13, 0.6, at * cf(0, 1.1, -5), C.red, NEON), C.red, 26, 1.5)
	part(f, "WildSpot", v(1, 0.2, 1), at * cf(0, 1.8, -5) * ang(0, 180, 0), C.white, nil, { t = 1, ghost = true })
	sign(f, "WildTimer", 18, 3.4, at * cf(0, 10.4, -14.2), { { "NEXT WILD", C.yellow } })
end

------------------------------------------------------------------------ НОВЫЙ РАЙОН НА ЮГЕ
local function buildRebirthZone(map)
	local f = folder(map, "RebirthZone")
	local at = cf(-118, 0, 222) * ang(0, 90, 0)
	cyl(f, "Disc", 62, 1.2, at * cf(0, 0.4, 0), rgb(58, 34, 66))
	cyl(f, "Glow", 64, 0.8, at * cf(0, 0.3, 0), C.pink, NEON)
	dais(f, at, 62, 1, rgb(255, 200, 90))
	cyl(f, "Step1", 34, 1, at * cf(0, 1.5, -4), rgb(92, 60, 108))
	cyl(f, "Step2", 27, 1, at * cf(0, 2.4, -4), rgb(120, 78, 138))
	cyl(f, "StepGlow", 28, 0.6, at * cf(0, 2.3, -4), rgb(255, 200, 90), NEON)
	-- портал: кольцо из блоков, внутри светящаяся гладь
	local center = at * cf(0, 13.5, -8)
	for i = 0, 15 do
		part(f, "GateStone", v(4.4, 2.6, 3), center * ang(0, 0, i * 22.5) * cf(0, 10, 0), if i % 2 == 0 then rgb(150, 100, 170) else rgb(255, 200, 90), if i % 2 == 0 then nil else Enum.Material.Metal)
	end
	cyl(f, "Portal", 18, 0.6, center * ang(90, 0, 0), rgb(255, 110, 200), NEON, { t = 0.25, ghost = true })
	cyl(f, "PortalCore", 11, 0.9, center * ang(90, 0, 0), rgb(255, 225, 160), NEON, { t = 0.15, ghost = true })
	for i = 0, 5 do
		moving(part(f, "PortalRay", v(1, 7, 0.3), center * cf(0, 0, 0.8) * ang(0, 0, i * 60) * cf(0, 4.4, 0), C.white, NEON, { ghost = true, t = 0.35 }), "blink", 0.6 + i * 0.15)
	end
	light(part(f, "PortalLight", v(1, 1, 1), center * cf(0, 0, 4), C.white, nil, { t = 1, ghost = true }), C.pink, 45, 2)
	-- парящие кристаллы и колонны по кругу
	for i = 0, 6 do
		local c = at * ang(0, 60 + i * 40, 0) * cf(0, 0, 26)
		cyl(f, "Column", 3, 12, c * cf(0, 6.6, 0), rgb(235, 225, 245))
		cyl(f, "ColumnCap", 4.4, 1.2, c * cf(0, 13, 0), rgb(255, 200, 90), Enum.Material.Metal)
		moving(part(f, "ColumnGem", v(2, 3.4, 2), c * cf(0, 17, 0) * ang(0, 45, 0), if i % 2 == 0 then C.pink else rgb(255, 215, 110), NEON, { ghost = true }), "spin", 1)
	end
	display(f, "PhoenixPrime", at * cf(-13, 1, 12) * ang(0, 160, 0), 0.9)
	display(f, "SolarLion", at * cf(13, 1, 12) * ang(0, 200, 0), 0.9)
	sign(f, "RebirthSign", 30, 8, at * cf(0, 30, -8), { { "REBIRTH", C.white } }, C.pink)
	panelPoint(f, at * cf(0, 5, 6), "Rebirth", "Rebirth Altar")
end

local function buildSecretLab(map)
	local f = folder(map, "SecretLab")
	local at = cf(120, 0, 222) * ang(0, -90, 0)
	local steel, dark, acid = rgb(66, 70, 88), rgb(26, 28, 40), rgb(90, 255, 230)
	part(f, "Floor", v(58, 1.2, 46), at * cf(0, 0.4, 0), dark)
	part(f, "FloorGlow", v(59.4, 0.7, 47.4), at * cf(0, 0.3, 0), acid, NEON)
	part(f, "Back", v(58, 18, 2), at * cf(0, 9.6, -22), steel)
	for _, s in { -1, 1 } do
		part(f, "Side", v(2, 18, 44), at * cf(s * 28, 9.6, 0), steel)
		part(f, "SideBand", v(2.4, 0.8, 44.4), at * cf(s * 28, 13, 0), acid, NEON)
		part(f, "Front", v(19, 18, 2), at * cf(s * 19.5, 9.6, 22), steel)
		-- раздвинутые створки со знаком опасности
		part(f, "Door", v(5, 13, 1), at * cf(s * 8.6, 7.4, 22.8), rgb(110, 114, 136))
		for k = 0, 4 do
			part(f, "Hazard", v(4.4, 1, 0.3), at * cf(s * 8.6, 2.6 + k * 2.4, 23.4) * ang(0, 0, s * 24), if k % 2 == 0 then C.yellow else C.black, nil, { ghost = true })
		end
		-- окна сбоку от входа: видно капсулы внутри
		part(f, "FrontGlow", v(10, 5, 0.4), at * cf(s * 20.5, 11, 23.1), acid, NEON, { t = 0.2, ghost = true })
		moving(part(f, "Siren", v(2.4, 1.6, 1.6), at * cf(s * 11, 19.4, 22.6), C.red, NEON, { ghost = true }), "blink", 2)
	end
	part(f, "Lintel", v(20, 4, 2), at * cf(0, 16.6, 22), steel)
	part(f, "RoofGlass", v(56, 0.6, 43), at * cf(0, 18.8, 0), rgb(110, 230, 225), GLASS, { t = 0.6 })
	for k = -2, 2 do
		part(f, "RoofBeam", v(57, 1.4, 1.2), at * cf(0, 19, k * 10), dark)
	end
	sign(f, "SecretSign", 34, 8, at * cf(0, 24, 22), { { "SECRET LAB", acid } }, C.red)
	sign(f, "SecretNote", 17, 2.6, at * cf(0, 17, 23.6), { { "EGG UNLOCKS AT REBIRTH 2", C.yellow } })

	-- Эксперимент в главном резервуаре
	local tank = at * cf(0, 1, -14)
	cyl(f, "TankBase", 15, 2, tank * cf(0, 1, 0), steel)
	cyl(f, "TankRing", 15.6, 0.6, tank * cf(0, 2, 0), C.red, NEON)
	cyl(f, "TankGlass", 12.4, 12, tank * cf(0, 8, 0), acid, GLASS, { t = 0.7 })
	cyl(f, "TankCap", 14, 2, tank * cf(0, 14.8, 0), steel)
	display(f, "OmegaPrototype", tank * cf(0, 2.2, 0) * ang(0, 180, 0), 1.1)
	light(part(f, "TankLight", v(1, 1, 1), tank * cf(0, 8, 9), C.white, nil, { t = 1, ghost = true }), acid, 45, 1.6)
	for _, s in { -1, 1 } do
		capsule(f, at * cf(s * 21, 1, -16), C.red, if s < 0 then "Anomaly404" else "QuantumMonster")
		capsule(f, at * cf(s * 21, 1, -5), acid)
		generator(f, at * cf(s * 13, 1, -17.6), C.red)
		computer(f, at * cf(s * 24, 1, 6) * ang(0, s * -90, 0), acid)
		computer(f, at * cf(s * 24, 1, 14) * ang(0, s * -90, 0), C.red)
		pipe(f, { tank * cf(s * 5, 15.6, 0), tank * cf(s * 5, 17, 0), tank * cf(s * 26, 17, 0), tank * cf(s * 26, 2, 0) }, 1, rgb(120, 126, 150))
	end
	-- квантовое яйцо в центре зала
	for _, egg in Eggs.list do
		if egg.rebirths and not egg.place then
			local c = at * cf(0, 0.4, 4)
			cyl(f, "Nest", 9, 1.6, c * cf(0, 1.4, 0), steel)
			cyl(f, "NestRing", 9.6, 0.5, c * cf(0, 1.8, 0), acid, NEON)
			local m = EggModel.build(egg, 7)
			for _, p in m:GetChildren() do
				p.CFrame = c * cf(0, 2.6, 0) * p.CFrame
			end
			m.Parent = f
			panelPoint(f, c * cf(0, 4, 6), "Eggs", egg.name, egg.id)
		end
	end
end

local function buildEventZone(map)
	local f = folder(map, "EventZone")
	local at = cf(0, 0, 222)
	part(f, "Center", v(1, 1, 1), at * cf(0, 0.6, 0), C.white, nil, { t = 1, ghost = true })
	cyl(f, "Disc", 84, 0.9, at * cf(0, 0.3, 0), C.wallDark)
	cyl(f, "GlowOuter", 86, 0.6, at * cf(0, 0.25, 0), C.cyan, NEON)
	cyl(f, "RingA", 60, 1, at * cf(0, 0.32, 0), C.purple, NEON)
	cyl(f, "InnerA", 58.4, 1.1, at * cf(0, 0.33, 0), rgb(54, 52, 92))
	cyl(f, "RingB", 26, 1.2, at * cf(0, 0.34, 0), C.yellow, NEON)
	cyl(f, "InnerB", 24.6, 1.3, at * cf(0, 0.35, 0), C.black)
	dais(f, at, 84, 0.8, C.cyan, 16)
	-- центральный маяк событий
	cyl(f, "BeaconBase", 9, 2, at * cf(0, 1.8, 0), C.wallLight)
	cyl(f, "BeaconRing", 9.6, 0.5, at * cf(0, 2.4, 0), C.cyan, NEON)
	moving(part(f, "BeaconCore", v(4, 8, 4), at * cf(0, 8.6, 0) * ang(0, 45, 0), C.cyan, NEON), "spin", 0.8)
	for i = 0, 7 do
		local r = part(f, "BeaconOrbit", v(5, 0.6, 0.6), at * cf(0, 9, 0) * ang(12, i * 45, 0) * cf(0, 0, -7), if i % 2 == 0 then C.purple else C.yellow, NEON, { ghost = true })
		r:SetAttribute("Center", (at * cf(0, 9, 0)).Position)
		moving(r, "orbit", 1)
	end
	light(part(f, "BeaconLight", v(1, 1, 1), at * cf(0, 9, 0), C.white, nil, { t = 1, ghost = true }), C.cyan, 50, 1.6)
	-- прожекторы по кругу, на дорогах проходы
	for i = 0, 11 do
		if i % 3 ~= 0 then
			local c = at * ang(0, i * 30, 0) * cf(0, 0, 39)
			part(f, "SpotBase", v(3, 1.6, 3), c * cf(0, 1.2, 0), C.wallLight)
			cyl(f, "SpotHead", 2.2, 2.6, c * cf(0, 3, 0) * ang(-28, 0, 0), C.wallDark)
			local color = ({ C.cyan, C.purple, C.yellow, C.pink })[i % 4 + 1]
			cyl(f, "SpotBeam", 2, 34, c * cf(0, 3, 0) * ang(-28, 0, 0) * cf(0, 18, 0), color, NEON, { ghost = true, t = 0.78 })
		end
	end
	-- сцена на южной стороне и табло
	local stage = at * cf(0, 0, 48)
	part(f, "Stage", v(46, 3, 16), stage * cf(0, 1.4, 0), C.wallDark)
	part(f, "StageGlow", v(47, 0.6, 17), stage * cf(0, 2.4, 0), C.pink, NEON)
	part(f, "StageTop", v(45, 0.4, 15), stage * cf(0, 3, 0), rgb(84, 80, 130))
	for i = 0, 1 do
		part(f, "StageStep", v(12, 1.5 - i * 0.7, 2), stage * cf(0, 0.75 - i * 0.35, -9 - i * 2), C.wallLight)
	end
	for _, s in { -1, 1 } do
		part(f, "Truss", v(2, 24, 2), stage * cf(s * 21, 14, 5), rgb(190, 195, 215))
		part(f, "Speaker", v(5, 9, 4), stage * cf(s * 17, 7.6, 2), C.black)
		for _, y in { 5.6, 9.4 } do
			cyl(f, "SpeakerCone", 3.2, 0.4, stage * cf(s * 17, y, -0.2) * ang(90, 0, 0), C.purple, NEON, { ghost = true })
		end
		display(f, if s < 0 then "BoomBot" else "PixelChick", stage * cf(s * 7.5, 3.2, 0), 1.1)
	end
	part(f, "TrussTop", v(46, 2, 2), stage * cf(0, 26, 5), rgb(190, 195, 215))
	for i = -3, 3 do
		moving(part(f, "StageLamp", v(2, 2, 2), stage * cf(i * 6, 24.4, 4.6), ({ C.cyan, C.pink, C.yellow, C.green })[(i + 3) % 4 + 1], NEON, { shape = "ball", ghost = true }), "blink", 1 + (i % 2) * 0.4)
	end
	sign(f, "EventBoard", 36, 13, stage * cf(0, 16.6, 5), { { "NEXT EVENT", C.yellow }, { "4:00", C.white } }, C.cyan)
	sign(f, "EventSign", 26, 5, stage * cf(0, 30, 5), { { "EVENT ZONE", C.white } }, C.purple)
	panelPoint(f, at * cf(0, 4, -8), "Events", "Server Events")

	-- доска заданий у точки появления
	local q = folder(map, "QuestBoard")
	local b = cf(-24, 0.8, 177) * ang(0, 180, 0)
	for _, s in { -1, 1 } do
		part(q, "Leg", v(1.4, 11, 1.4), b * cf(s * 7.4, 5.5, 0), C.wood)
	end
	part(q, "Roof", v(19, 0.8, 4), b * cf(0, 11.6, 0), rgb(235, 60, 65))
	sign(q, "Board", 13, 6.6, b * cf(0, 6.8, 0), { { "DAILY", C.yellow }, { "QUESTS", C.white } }, C.wood)
	panelPoint(q, b * cf(0, 3.5, 3.4), "Quests", "Daily Quests")
end

------------------------------------------------------------------------ СТАРТОВАЯ ПЛОЩАДЬ
-- Щит с текстом для чтения: заголовок и строки слева. rows = { {текст, цвет, крупная?}, ... }. Лицо в +Z.
local function infoBoard(parent, name, w, h, at, title, accent, rows)
	for _, s in { -1, 1 } do
		part(parent, "BoardLeg", v(1.4, h + 3.6, 1.4), at * cf(s * (w / 2 + 0.2), h / 2 + 1.8, -0.1), C.wallDark)
		blob(parent, "BoardFoot", v(3.4, 1.4, 3.4), at * cf(s * (w / 2 + 0.2), 0.5, -0.1), C.wallLight, nil, { ghost = true, noShadow = true })
		part(parent, "BoardLamp", v(1.7, 1.7, 1.7), at * cf(s * (w / 2 + 0.2), h + 4.2, -0.1), accent, NEON, { shape = "ball", ghost = true })
	end
	local mid = at * cf(0, h / 2 + 2.6, 0)
	part(parent, "BoardFrame", v(w + 1, h + 1, 0.7), mid, accent, NEON, { ghost = true })
	part(parent, "BoardRoof", v(w + 3, 0.7, 3), at * cf(0, h + 3.6, 0.3) * ang(8, 0, 0), C.wallDark, nil, { ghost = true })
	local board = part(parent, name, v(w, h, 1), mid, rgb(24, 25, 42), nil, { ghost = true })
	local g = Instance.new("SurfaceGui")
	g.Name = "Back"
	g.Face = Enum.NormalId.Back
	g.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	g.PixelsPerStud = 40
	g.LightInfluence = 0
	g.Parent = board
	local function label(id, text, color, x, y, lw, lh, align, font)
		local t = Instance.new("TextLabel")
		t.Name = id
		t.BackgroundTransparency = 1
		t.Position = UDim2.fromScale(x, y)
		t.Size = UDim2.fromScale(lw, lh)
		t.Font = font or Enum.Font.FredokaOne
		t.Text = text
		t.TextColor3 = color
		t.TextScaled = true
		t.TextXAlignment = align
		t.Parent = g
	end
	label("Header", title, accent:Lerp(C.white, 0.25), 0.04, 0.03, 0.92, 0.14, Enum.TextXAlignment.Center, Enum.Font.LuckiestGuy)
	-- крупная строка выше мелкой в полтора раза
	local total = 0
	for _, r in rows do
		total += if r[3] then 1.45 else 1
	end
	local y, unit = 0.2, 0.77 / total
	for i, r in rows do
		local lh = unit * (if r[3] then 1.45 else 1)
		label("Row" .. i, r[1], r[2], 0.05, y, 0.9, lh * 0.94, Enum.TextXAlignment.Left)
		y += lh
	end
	return board
end

-- Таблица лидеров; строки Name1..5 и Value1..5 заполняет LeaderboardService
local function topBoard(map, name, at, title, accent)
	local board = part(map, name, v(17, 13, 1), at * cf(0, 9.1, 0), rgb(24, 25, 42), nil, { ghost = true })
	local g = Instance.new("SurfaceGui")
	g.Name = "Back"
	g.Face = Enum.NormalId.Back
	g.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	g.PixelsPerStud = 40
	g.LightInfluence = 0
	g.Parent = board
	local function label(id, text, y, h, color, x, w, align)
		local t = Instance.new("TextLabel")
		t.Name = id
		t.BackgroundTransparency = 1
		t.Position = UDim2.fromScale(x, y)
		t.Size = UDim2.fromScale(w, h)
		t.Font = Enum.Font.FredokaOne
		t.Text = text
		t.TextColor3 = color
		t.TextScaled = true
		t.TextXAlignment = align
		t.Parent = g
	end
	label("Header", title, 0.03, 0.17, accent, 0.05, 0.9, Enum.TextXAlignment.Center)
	for i = 1, 5 do
		local tone = if i == 1 then C.yellow elseif i == 2 then rgb(214, 222, 240) elseif i == 3 then rgb(255, 160, 90) else C.white
		label("Name" .. i, i .. ".", 0.23 + (i - 1) * 0.15, 0.12, tone, 0.06, 0.6, Enum.TextXAlignment.Left)
		label("Value" .. i, "", 0.23 + (i - 1) * 0.15, 0.12, C.green, 0.68, 0.27, Enum.TextXAlignment.Right)
	end
	return board
end

local START_Z = 163
local function buildStart(map)
	local f = folder(map, "Start")
	local at = cf(0, 0, START_Z)
	part(f, "StartRim", v(94, 0.7, 37), at * cf(0, 0.3, 0), C.cyan, NEON)
	part(f, "StartFloor", v(92.6, 1, 35.6), at * cf(0, 0.4, 0), rgb(84, 88, 128), M.Concrete)
	for ix = -7, 7 do
		for iz = -2, 2 do
			if (ix + iz) % 2 == 0 then
				part(f, "StartTile", v(5.7, 0.06, 6.5), at * cf(ix * 6, 0.94, iz * 6.8), rgb(104, 108, 152), M.Concrete, { ghost = true, noShadow = true })
			end
		end
	end
	-- круг появления и дорожка из стрелок к арке
	cyl(f, "SpawnGlow", 19, 0.16, at * cf(0, 0.92, 5), C.cyan, NEON, { ghost = true })
	cyl(f, "SpawnDisc", 17.6, 0.2, at * cf(0, 0.94, 5), rgb(40, 42, 66), nil, { ghost = true, noShadow = true })
	for k = 0, 2 do
		for _, s in { -1, 1 } do
			moving(part(f, "Chevron", v(3.4, 0.14, 0.9), at * cf(s * 1.25, 1, -6.4 - k * 3) * ang(0, s * -35, 0), C.yellow, NEON, { ghost = true }), "blink", 1.2 + k * 0.1)
		end
	end
	-- арка выхода на карту
	local gate = at * cf(0, 0, -17)
	for _, s in { -1, 1 } do
		part(f, "GateFoot", v(5, 2, 5), gate * cf(s * 15, 1.6, 0), C.wallLight)
		part(f, "GatePost", v(3, 19, 3), gate * cf(s * 15, 10, 0), C.wallDark)
		part(f, "GateGlow", v(0.8, 15, 0.4), gate * cf(s * 15, 10.4, 1.6), if s < 0 then C.cyan else C.pink, NEON, { ghost = true })
		part(f, "GateCap", v(4.4, 1.2, 4.4), gate * cf(s * 15, 20, 0), C.wallLight)
		moving(part(f, "GateOrb", v(3, 3, 3), gate * cf(s * 18.5, 27.8, 2.2), if s < 0 then C.cyan else C.pink, NEON, { shape = "ball", ghost = true }), "bob", 1)
	end
	part(f, "GateBeam", v(30, 1.6, 2.4), gate * cf(0, 13.8, 0), C.wallDark)
	sign(f, "StartSign", 37, 11, gate * cf(0, 20.4, 2.2), { { "STEAL A", C.white }, { "SPECIMEN", rgb(255, 214, 70) } }, C.purple)
	sign(f, "StartNote", 26, 1.9, gate * cf(0, 13.6, 1.4), { { "THE GAME STARTS HERE", C.white } }, C.purple)

	-- доски полукругом: читаются прямо с точки появления
	local dim = rgb(214, 220, 245)
	infoBoard(f, "HowTo", 19, 17, cf(-25.5, 0.8, START_Z - 10) * ang(0, 28, 0), "HOW TO PLAY", C.green, {
		{ "1. FIND YOUR BASE", C.green, true }, { "Follow the arrows to the sign with your name", dim },
		{ "2. BUY SPECIMENS", C.yellow, true }, { "They stand in your base and earn cash", dim },
		{ "3. COLLECT CASH", C.cyan, true }, { "Step on the green pad inside your base", dim },
		{ "4. UPGRADE", rgb(255, 150, 70), true }, { "More platforms, bigger Lab, second floor", dim },
		{ "5. HATCH, MUTATE, STEAL", C.pink, true }, { "Eggs hide creatures no shop can sell", dim },
		{ "6. REBIRTH", rgb(214, 130, 255), true }, { "Start over with a permanent income boost", dim },
	})
	infoBoard(f, "Rules", 17, 13, cf(-41, 0.8, START_Z + 5) * ang(0, 72, 0), "RULES", C.red, {
		{ "1. Be kind: no insults, no spam", C.white }, { "2. No exploits, scripts or bug abuse", C.white }, { "3. Stealing is part of the game", C.white },
		{ "4. Robbed? Hit the thief with your baton", C.white }, { "5. Turn on the shield before you leave", C.white }, { "6. Never share your password", C.white },
	})
	for i, b in { { "TopMoney", cf(25.5, 0.8, START_Z - 10) * ang(0, -28, 0), "RICHEST PLAYERS", C.yellow }, { "TopSteals", cf(41, 0.8, START_Z + 5) * ang(0, -72, 0), "BEST THIEVES", C.red } } do
		local c = b[2]
		topBoard(map, b[1], c, b[3], b[4])
		part(f, "BoardFrame", v(18, 14, 0.7), c * cf(0, 9.1, 0), b[4], NEON, { ghost = true })
		part(f, "BoardRoof", v(20, 0.7, 3), c * cf(0, 16.6, 0.3) * ang(8, 0, 0), C.wallDark, nil, { ghost = true })
		for _, s in { -1, 1 } do
			part(f, "BoardLeg", v(1.4, 16.6, 1.4), c * cf(s * 8.7, 8.3, -0.1), C.wallDark)
			blob(f, "BoardFoot", v(3.4, 1.4, 3.4), c * cf(s * 8.7, 0.5, -0.1), C.wallLight, nil, { ghost = true, noShadow = true })
			part(f, "BoardLamp", v(1.7, 1.7, 1.7), c * cf(s * 8.7, 17.6, -0.1), b[4], NEON, { shape = "ball", ghost = true })
		end
	end

	-- телепорт к своей базе
	local pad = at * cf(27, 0.9, 12.5)
	cyl(f, "PortalBase", 9, 0.8, pad * cf(0, 0.3, 0), C.wallDark)
	cyl(f, "PortalRing", 9.6, 0.4, pad * cf(0, 0.3, 0), C.green, NEON, { ghost = true })
	cyl(f, "PortalBeam", 6.4, 9, pad * cf(0, 5, 0), C.green, NEON, { ghost = true, t = 0.8 })
	for i = 0, 3 do
		local r = part(f, "PortalSpark", v(1.6, 0.35, 0.35), pad * cf(0, 2.4 + i * 1.8, 0) * ang(0, i * 90, 0) * cf(0, 0, -4), C.green, NEON, { ghost = true })
		r:SetAttribute("Center", (pad * cf(0, 2.4 + i * 1.8, 0)).Position)
		moving(r, "orbit", 1.4)
	end
	sign(f, "PortalSign", 10, 2.6, pad * cf(0, 10.6, 0) * ang(0, 160, 0), { { "MY BASE", C.green } }, C.wallDark)
	local spot = part(f, "HomePortal", v(1, 1, 1), pad * cf(0, 3, 0), C.white, nil, { t = 1, ghost = true })
	prompt(spot, "HomePrompt", "Teleport", "My Base")

	-- клумбы, лампы
	for _, s in { -1, 1 } do
		lamp(f, at * cf(s * 13, 0.9, 15), if s < 0 then C.cyan else C.pink)
		for k = 0, 1 do
			local c = at * cf(s * (31 + k * 9), 0.9, 15.4)
			part(f, "Planter", v(7, 1.6, 3), c * cf(0, 0.8, 0), C.wallDark)
			for j = -1, 1 do
				blob(f, "Leaves", v(3, 2.6, 2.8), c * cf(j * 2, 2.2, 0), rgb(80, 196, 92), nil, { ghost = true, noShadow = true })
				blob(f, "Petals", v(1.1, 1, 1.1), c * cf(j * 2, 3.5, 0.4), ({ C.pink, C.yellow, C.cyan })[j + 2], nil, { ghost = true, noShadow = true })
			end
		end
	end
end

------------------------------------------------------------------------ НОВЫЙ ГОД И ЛУНА
local function eggNest(f, egg, c, base, straw)
	cyl(f, "Nest", 9, 1.6, c * cf(0, 0.8, 0), base)
	cyl(f, "NestRing", 9.6, 0.5, c * cf(0, 1.2, 0), egg.spots, NEON)
	cyl(f, "NestTop", 6.4, 1.2, c * cf(0, 2, 0), C.wallDark)
	for k = 0, 11 do
		blob(f, "Straw", v(3, 0.9, 1), c * ang(0, k * 30, 0) * cf(0, 2.8 + (k % 3) * 0.16, 2.5) * ang(k % 2 * 14 - 7, 18, 8), straw[k % 2 + 1], nil, { ghost = true, noShadow = true })
	end
	local m = EggModel.build(egg, 7)
	for _, p in m:GetChildren() do
		p.CFrame = c * cf(0, 2.5, 0) * p.CFrame
	end
	m.Parent = f
	panelPoint(f, c * cf(0, 3.4, 5.5), "Eggs", egg.name, egg.id)
end

-- Сезонная площадка; вне сезона её убирает MoonService
local function buildWinter(map)
	local f = folder(map, "Winter")
	local at = cf(-76, 0, 191)
	local snow, gold, red = rgb(242, 248, 255), rgb(255, 208, 80), rgb(232, 58, 70)
	cyl(f, "SnowRim", 25, 0.7, at * cf(0, 0.3, 0), rgb(150, 215, 255), NEON)
	cyl(f, "SnowFloor", 24, 1, at * cf(0, 0.4, 0), snow, M.Sand)
	for i = 0, 13 do
		blob(f, "Drift", v(4 + i % 3, 1.6 + (i % 2) * 0.7, 3), at * ang(0, i * 25.7, 0) * cf(0, 0.6, 11), if i % 2 == 0 then snow else rgb(222, 236, 252), nil, { ghost = true, noShadow = true })
	end
	-- ёлка: ярусы лап со снегом, гирлянда, шары, звезда
	local tr = at * cf(-4.6, 0.8, 3.6)
	cyl(f, "Trunk", 1.8, 4, tr * cf(0, 1.6, 0), C.wood)
	for i = 0, 4 do
		local w, y = 12 - i * 2.2, 3.6 + i * 2.9
		cyl(f, "FirRing", w * 0.62, 2.4, tr * cf(0, y + 0.9, 0), rgb(34, 116, 74))
		for k = 0, 9 - i do
			local q = tr * ang(0, k * 360 / (10 - i) + i * 17, 0)
			blob(f, "Fir", v(w * 0.32, 1.5, w * 0.46), q * cf(0, y, -w * 0.28) * ang(-20, 0, 0), if k % 2 == 0 then rgb(46, 146, 88) else rgb(38, 128, 78))
			if k % 2 == 0 then
				blob(f, "FirSnow", v(w * 0.24, 0.5, w * 0.24), q * cf(0, y + 0.72, -w * 0.3) * ang(-20, 0, 0), snow, nil, { ghost = true, noShadow = true })
			else
				blob(f, "Bauble", v(0.9, 0.9, 0.9), q * cf(0, y - 0.75, -w * 0.47), ({ red, gold, C.cyan, C.pink })[(i + k) % 4 + 1], M.Metal, { ghost = true, noShadow = true })
			end
			moving(part(f, "Garland", v(0.5, 0.5, 0.5), q * ang(0, 14, 0) * cf(0, y - 0.35 + k * 0.1, -w * 0.45), ({ gold, C.green, C.pink })[k % 3 + 1], NEON, { shape = "ball", ghost = true }), "blink", 1 + (k % 3) * 0.3)
		end
	end
	for i = 0, 4 do
		moving(part(f, "TreeStar", v(1.5, 2.4, 0.6), tr * cf(0, 19.6, 0) * ang(0, 0, i * 72) * cf(0, 0.9, 0), gold, NEON, { ghost = true }), "blink", 0.8)
	end
	light(part(f, "TreeLight", v(1, 1, 1), tr * cf(0, 9, -6), C.white, nil, { t = 1, ghost = true }), rgb(255, 214, 150), 30, 1.4)
	-- подарки
	for i, g in { { -9, 1, 2.4, red, gold }, { -7, -2.4, 1.8, C.cyan, C.white }, { 0.4, 7, 2.2, C.green, red }, { 2.8, 8.6, 1.6, C.pink, gold }, { -9.4, 5.6, 1.9, C.purple, gold } } do
		local c = at * cf(g[1], 0.9 + g[3] / 2, g[2]) * ang(0, i * 31, 0)
		part(f, "Gift", v(g[3], g[3], g[3]), c, g[4])
		part(f, "Ribbon", v(g[3] + 0.06, g[3] + 0.06, 0.45), c, g[5], nil, { ghost = true, noShadow = true })
		part(f, "Ribbon", v(0.45, g[3] + 0.06, g[3] + 0.06), c, g[5], nil, { ghost = true, noShadow = true })
		for _, s in { -1, 1 } do
			blob(f, "Bow", v(0.9, 0.5, 0.5), c * cf(s * 0.45, g[3] / 2 + 0.25, 0) * ang(0, 0, s * 24), g[5], nil, { ghost = true, noShadow = true })
		end
	end
	eggNest(f, Eggs.byId.Winter, at * cf(4.6, 0.9, -1.5) * ang(0, 180, 0), rgb(176, 206, 236), { snow, rgb(205, 226, 248) })
	-- леденцы по бокам и вывеска
	for _, s in { -1, 1 } do
		local c = at * cf(s * 9.6, 0.8, -7)
		for i = 0, 11 do
			cyl(f, "Candy", 1.1, 1.3, c * cf(0, 0.6 + i * 1.25, 0), if i % 2 == 0 then red else snow)
		end
		blob(f, "CandyTop", v(2.2, 2.2, 2.2), c * cf(0, 15.8, 0), gold, M.Metal)
	end
	sign(f, "WinterSign", 17, 4, at * cf(0, 14, -7) * ang(0, 180, 0), { { "WINTER EGG", C.white }, { "ONLY UNTIL JANUARY 15", gold } }, red)
end

-- Кольцо портала; дно на y = 0, проход вдоль Z
local function moonRing(f, at)
	for i = 0, 13 do
		part(f, "RingStone", v(3.4, 1.9, 2.4), at * cf(0, 7.4, 0) * ang(0, 0, i * 360 / 14) * cf(0, 6.6, 0), if i % 2 == 0 then rgb(150, 158, 196) else rgb(96, 102, 146), if i % 2 == 0 then M.Slate else M.Metal)
		if i % 2 == 0 then
			moving(part(f, "RingRune", v(1.2, 1, 2.6), at * cf(0, 7.4, 0) * ang(0, 0, i * 360 / 14) * cf(0, 6.6, 0), rgb(120, 255, 240), NEON, { ghost = true }), "blink", 0.7 + i * 0.05)
		end
	end
	cyl(f, "RingSky", 11.8, 0.4, at * cf(0, 7.4, 0) * ang(90, 0, 0), rgb(44, 36, 96), NEON, { ghost = true, t = 0.15 })
	cyl(f, "RingGlow", 8, 0.6, at * cf(0, 7.4, 0) * ang(90, 0, 0), rgb(110, 220, 255), NEON, { ghost = true, t = 0.35 })
	part(f, "RingMoon", v(4, 4, 4), at * cf(0, 7.4, 0), rgb(240, 242, 255), NEON, { shape = "ball", ghost = true })
	light(part(f, "RingLight", v(1, 1, 1), at * cf(0, 7, 4), C.white, nil, { t = 1, ghost = true }), rgb(120, 220, 255), 26, 1.6)
	prompt(part(f, "Gate", v(1, 1, 1), at * cf(0, 4, 0), C.white, nil, { t = 1, ghost = true }), "MoonPrompt", "Travel", "Moon Portal")
end

local function buildMoonGate(map)
	local f = folder(map, "MoonGate")
	local at = cf(76, 0, 191) * ang(0, 180, 0)
	cyl(f, "GateRim", 21, 0.7, at * cf(0, 0.3, 0), rgb(120, 220, 255), NEON)
	cyl(f, "GateFloor", 20, 1, at * cf(0, 0.4, 0), rgb(62, 64, 98))
	cyl(f, "GateStep", 13, 0.8, at * cf(0, 1.2, 0), rgb(96, 102, 146), M.Slate)
	moonRing(f, at * cf(0, 1.4, 0))
	for i = 0, 5 do
		local c = at * ang(0, 30 + i * 60, 0) * cf(0, 0, 8.6)
		blob(f, "MoonRock", v(2.4, 1.8, 2.2), c * cf(0, 1.3, 0), rgb(168, 174, 205), M.Slate)
		part(f, "MoonCrystal", v(0.8, 2.8 + i % 2, 0.8), c * cf(0.6, 2.4, 0) * ang(12, 45, 14), rgb(120, 255, 240), NEON, { ghost = true })
	end
	sign(f, "MoonSign", 15, 4.4, at * cf(0, 18.4, 0), { { "MOON", rgb(160, 235, 255) }, { "OPENS AT REBIRTH 1", C.yellow } }, C.purple)
	part(f, "Exit", v(1, 1, 1), at * cf(0, 4, 11), C.white, nil, { t = 1, ghost = true })
end

-- Вторая карта: высоко и далеко, чтобы с одной карты не было видно другую
local function buildMoon(map)
	local f = folder(map, "Moon")
	local at = cf(0, 3000, 5000)
	local r = Random.new(77)
	local dust, dark, pale, teal = rgb(176, 182, 210), rgb(126, 132, 168), rgb(206, 210, 232), rgb(120, 255, 240)
	part(f, "Center", v(1, 1, 1), at, C.white, nil, { t = 1, ghost = true })
	cyl(f, "MoonTop", 160, 6, at * cf(0, -3, 0), dust, M.Slate)
	cyl(f, "MoonRock", 142, 14, at * cf(0, -12, 0), dark, M.Slate, { noShadow = true })
	cyl(f, "MoonRock", 104, 16, at * cf(2, -26, 0), rgb(104, 110, 146), M.Slate, { noShadow = true })
	cyl(f, "MoonRock", 56, 18, at * cf(-2, -42, 3), dark, M.Slate, { noShadow = true })
	cyl(f, "MoonEdge", 163, 1, at * cf(0, -1.4, 0), teal, NEON)
	-- край из скал и невидимая стена: с Луны не упасть
	for i = 0, 29 do
		local q = at * ang(0, i * 12, 0)
		blob(f, "EdgeRock", v(18, 7 + r:NextNumber(0, 9), 11), q * cf(0, 1.6, -77) * ang(0, r:NextNumber(-20, 20), 0), if i % 3 == 0 then dark else dust, M.Slate)
		part(f, "Barrier", v(18, 90, 2), q * cf(0, 44, -76), C.white, nil, { t = 1 })
	end
	-- кратеры: вал из камней и тёмное дно
	for _, c in { { -34, -30, 11 }, { 38, -26, 9 }, { 44, 26, 12 }, { -46, 18, 8 }, { 14, 52, 9 }, { -22, 48, 7 } } do
		local q = at * cf(c[1], 0, c[2])
		cyl(f, "CraterFloor", c[3] * 1.7, 0.16, q * cf(0, 0.06, 0), rgb(110, 116, 152), M.Slate, { ghost = true })
		for i = 0, 11 do
			blob(f, "CraterRim", v(c[3] * 0.62, 1.5 + (i % 3) * 0.3, 2.4), q * ang(0, i * 30, 0) * cf(0, 0.2, -c[3]), if i % 2 == 0 then pale else dust, M.Slate, { ghost = true })
		end
	end
	for i = 1, 26 do
		local a, d = r:NextNumber(0, 360), r:NextNumber(28, 68)
		local q = at * ang(0, a, 0) * cf(0, 0, -d)
		if i % 3 == 0 then
			for k = 0, 2 do
				part(f, "MoonCrystal", v(1.2, 5 - k * 1.3, 1.2), q * cf(k * 1.2, 1.6, k * 0.5) * ang(k * 10, 45, 12 - k * 18), if i % 2 == 0 then teal else C.purple, NEON, { ghost = true })
			end
		else
			blob(f, "MoonStone", v(r:NextNumber(1.6, 4.4), r:NextNumber(1.2, 2.8), r:NextNumber(1.6, 3.6)), q * cf(0, 0.5, 0), if i % 2 == 0 then pale else dark, M.Slate)
		end
	end
	-- портал домой
	local gate = at * cf(0, 0, 30)
	cyl(f, "GateStep", 15, 0.8, gate * cf(0, 0.4, 0), rgb(96, 102, 146), M.Metal)
	moonRing(f, gate * cf(0, 0.8, 0))
	sign(f, "HomeSign", 12, 3, gate * cf(0, 17.6, 0), { { "BACK TO THE LAB", C.white } }, C.cyan)
	part(f, "Arrival", v(1, 1, 1), gate * cf(0, 4, -10), C.white, nil, { t = 1, ghost = true })
	-- яйцо под куполом-полусферой
	local dome = at * cf(0, 0, -26)
	cyl(f, "DomeFloor", 32, 0.7, dome * cf(0, 0.3, 0), rgb(62, 64, 98), M.Metal)
	cyl(f, "DomeRing", 33, 0.5, dome * cf(0, 0.2, 0), teal, NEON)
	for i = 0, 7 do
		local q = dome * ang(0, i * 45 + 22.5, 0)
		for k = 0, 3 do
			local a = k * 24
			local rad_, y = math.cos(math.rad(a + 12)) * 16, math.sin(math.rad(a + 12)) * 16
			part(f, "DomeRib", v(0.7, 7, 0.9), q * cf(0, y, -rad_) * ang(a + 12, 0, 0), C.wallLight, M.Metal, { ghost = true })
		end
	end
	cyl(f, "DomeCap", 5, 1, dome * cf(0, 16.2, 0), C.wallLight, M.Metal, { ghost = true })
	eggNest(f, Eggs.byId.Lunar, dome * cf(0, 0.7, 0), rgb(150, 158, 196), { teal, rgb(150, 160, 220) })
	sign(f, "LunarSign", 18, 4, dome * cf(0, 21, 4), { { "LUNAR EGG", teal } }, C.purple)
	-- флаг, луноход, ракета и витрины
	local flag = at * cf(-20, 0, 8)
	cyl(f, "FlagPole", 0.4, 11, flag * cf(0, 5.5, 0), C.white, M.Metal)
	part(f, "Flag", v(5.4, 3.2, 0.2), flag * cf(2.8, 9.2, 0), C.pink, nil, { ghost = true })
	blob(f, "FlagLogo", v(1.6, 2, 0.3), flag * cf(2.8, 9.2, 0), C.yellow, nil, { ghost = true, noShadow = true })
	local rover = at * cf(26, 0, 6) * ang(0, 40, 0)
	part(f, "RoverBody", v(6, 1.6, 9), rover * cf(0, 2.6, 0), C.white)
	part(f, "RoverSeat", v(4.4, 2, 2), rover * cf(0, 4.2, 1.6), rgb(80, 88, 130))
	part(f, "RoverPanel", v(7.6, 0.3, 4), rover * cf(0, 6.6, 3) * ang(14, 0, 0), rgb(50, 90, 200), M.Glass)
	cyl(f, "RoverMast", 0.5, 4, rover * cf(0, 5, 3.4), C.wallDark)
	for _, x in { -1, 1 } do
		for z = -1, 1 do
			cyl(f, "RoverWheel", 2.8, 1.2, rover * cf(x * 3.5, 1.4, z * 3.2) * ang(0, 0, 90), rgb(56, 58, 82))
			cyl(f, "RoverHub", 1.2, 1.3, rover * cf(x * 3.5, 1.4, z * 3.2) * ang(0, 0, 90), C.yellow, NEON)
		end
	end
	local rocket = at * cf(-52, 0, -14)
	cyl(f, "RocketBody", 9, 20, rocket * cf(0, 15, 0), C.white)
	blob(f, "RocketNose", v(9, 15, 9), rocket * cf(0, 25, 0), C.red)
	cyl(f, "RocketBand", 9.2, 1.6, rocket * cf(0, 19, 0), C.red)
	cyl(f, "RocketNozzle", 6, 3, rocket * cf(0, 3.8, 0), rgb(70, 74, 104), M.Metal)
	blob(f, "RocketWindow", v(4, 4, 1.2), rocket * cf(0, 21.6, 4.2), C.cyan, NEON)
	for i = 0, 3 do
		part(f, "RocketFin", v(1, 9, 5), rocket * ang(0, i * 90 + 45, 0) * cf(0, 5.6, -6) * ang(-16, 0, 0), C.red)
	end
	display(f, "MoonBunny", at * cf(-13, 0, 18) * ang(0, 150, 0), 1.1)
	display(f, "UfoPal", at * cf(15, 0, 18) * ang(0, 210, 0), 1.1)
	-- Земля на небе и звёзды
	blob(f, "Earth", v(120, 120, 120), at * cf(-190, 150, -330), rgb(60, 140, 235), nil, { ghost = true, noShadow = true })
	for i = 0, 8 do
		local q = at * cf(-190, 150, -330) * CFrame.Angles(r:NextNumber(-1, 1), r:NextNumber(2.4, 5.2), 0)
		blob(f, "EarthLand", v(r:NextNumber(30, 58), r:NextNumber(20, 44), 14), q * cf(0, 0, -55), if i % 3 == 0 then C.white else rgb(90, 200, 110), nil, { ghost = true, noShadow = true })
	end
end

------------------------------------------------------------------------ ГОРОД
local function buildCity(map)
	local f = folder(map, "City")
	-- южная улица, лицом к карте
	for _, t in {
		{ -172, 284, 30, 22, 58, C.cyan, "BIO CORP" }, { -128, 288, 26, 20, 40, C.pink, "GENE CAFE" }, { -86, 286, 28, 22, 74, C.purple, "NEO TOWER" }, { -47, 290, 22, 16, 34, C.yellow, "PET BANK" },
		{ 47, 290, 22, 16, 34, C.green, "SLIME BAR" }, { 86, 286, 28, 22, 66, C.cyan, "DNA PLAZA" }, { 128, 288, 26, 20, 46, C.red, "ARCADE" }, { 172, 284, 30, 22, 80, C.yellow, "OMEGA INC" },
	} do
		tower(f, cf(t[1], 0, t[2]) * ang(0, 180, 0), t[3], t[4], t[5], t[6], t[7])
	end
	-- вдоль края за зонами и в северных углах
	for _, s in { -1, 1 } do
		tower(f, cf(s * 192, 0, 238) * ang(0, s * -90, 0), 28, 22, if s < 0 then 50 else 62, if s < 0 then C.green else C.purple, if s < 0 then "MUTANT GYM" else "CLONE HOTEL")
		tower(f, cf(s * 192, 0, 196) * ang(0, s * -90, 0), 26, 22, if s < 0 then 66 else 44, if s < 0 then C.yellow else C.cyan)
		tower(f, cf(s * 186, 0, -152), 28, 22, if s < 0 then 54 else 48, if s < 0 then C.purple else C.green, if s < 0 then "RESEARCH" else "STORAGE")
		greenhouse(f, cf(s * 184, 0, 156) * ang(0, 180, 0))
	end

	-- стоянки у южной дороги
	local COLORS = { rgb(255, 90, 90), rgb(80, 170, 255), rgb(255, 205, 60), rgb(90, 220, 140), rgb(190, 110, 255) }
	for _, s in { -1, 1 } do
		local at = cf(s * 78, 0, 164)
		part(f, "Lot", v(56, 0.5, 26), at * cf(0, 0.12, 0), rgb(92, 92, 122))
		for i = -2, 3 do
			part(f, "LotLine", v(0.5, 0.1, 13), at * cf(i * 10 - 5, 0.42, 5), C.white, nil, { ghost = true, noShadow = true })
		end
		table.insert(taken, { s * 66, 164, 17 })
		table.insert(taken, { s * 92, 164, 17 })
		local order = if s < 0 then { "car", "van", "car", "tanker" } else { "tanker", "car", "forklift", "van" }
		for i, kind in order do
			VEHICLES[kind](f, at * cf(-20 + (i - 1) * 10 + (if i > 2 then 10 else 0), 0.35, 4) * ang(0, 180, 0), COLORS[(i + (if s < 0 then 0 else 2)) % #COLORS + 1])
		end
	end
	-- машины у обочин и погрузчики возле зданий
	VEHICLES.van(f, cf(-106, 0.2, -122) * ang(0, 90, 0), C.purple)
	VEHICLES.car(f, cf(104, 0.2, -122) * ang(0, -90, 0), rgb(255, 130, 60))
	VEHICLES.tanker(f, cf(62, 0.2, 240) * ang(0, 90, 0), rgb(80, 170, 255))
	VEHICLES.forklift(f, cf(-52, 0.2, 252) * ang(0, 60, 0), C.yellow)
	VEHICLES.forklift(f, cf(66, 0.2, -122) * ang(0, 100, 0), rgb(255, 130, 60))
	for _, t in { { -106, -122 }, { 104, -122 }, { 62, 240 }, { -52, 252 }, { 66, -122 } } do
		table.insert(taken, { t[1], t[2], 11 })
	end
	-- дроны над площадями
	for i, p in { v(-34, 22, 24), v(38, 26, -30), v(-24, 24, 196), v(30, 20, 246), v(0, 30, -100), v(-110, 24, 130) } do
		VEHICLES.drone(f, cf(p) * ang(0, i * 70, 0), if i % 2 == 0 then C.red else C.cyan)
	end
	-- лаборатория под открытым небом рядом со входом в главное здание
	for _, s in { -1, 1 } do
		capsule(f, cf(s * 88, 0, -146), if s < 0 then C.green else C.purple)
		generator(f, cf(s * 96, 0, -146), C.cyan)
		capsule(f, cf(s * 104, 0, -146), if s < 0 then C.cyan else C.yellow)
		table.insert(taken, { s * 96, -146, 13 })
	end
	-- хранилище и холл: рабочие места учёных
	for _, s in { -1, 1 } do
		computer(f, cf(s * 20, 0.9, -146) * ang(0, s * -90, 0), C.cyan)
		computer(f, cf(s * 20, 0.9, -156) * ang(0, s * -90, 0), C.purple)
		capsule(f, cf(s * 20, 0.9, -178), if s < 0 then C.cyan else C.green)
	end
end

------------------------------------------------------------------------ ЛАНДШАФТ
local function buildTerrain(map)
	local g = folder(map, "Ground")
	part(g, "Grass", v(820, 8, 900), cf(0, -4, 66), C.grass)
	-- дороги чуть выше травы
	part(g, "RoadNS", v(34, 0.4, 350), cf(0, 0.1, 65), C.road)
	part(g, "RoadEW", v(300, 0.4, 30), cf(0, 0.12, 0), C.road)
	for _, s in { -1, 1 } do
		part(g, "RoadSide", v(26, 0.4, 384), cf(s * 134, 0.14, 47), C.road)
		part(g, "RoadCross", v(270, 0.4, 24), cf(0, 0.16, s * 128 - (if s < 0 then -8 else 0)), C.road)
		part(g, "EdgeOut", v(1.4, 0.7, 384), cf(s * 147.4, 0.2, 47), C.white)
		part(g, "Diag", v(110, 0.4, 22), cf(s * 62, 0.13, -48) * ang(0, s * 40, 0), C.road)
		part(g, "Diag", v(110, 0.4, 20), cf(s * 60, 0.13, 40) * ang(0, s * -35, 0), C.road)
	end
	part(g, "RoadSouth", v(268, 0.4, 26), cf(0, 0.12, 222), C.road)
	-- тротуары и разметка
	local walk = rgb(206, 208, 226)
	for _, s in { -1, 1 } do
		for _, t in {
			-- { x, z, ширина, длина }
			{ 19.5, -82, 5, 70 }, { 118.5, -62, 5, 88 }, { 118.5, 66, 5, 98 }, { 118.5, 170, 5, 56 }, { 70, 142.5, 94, 5 }, { 80, -106.5, 74, 5 }, { 63, 207, 40, 4 }, { 63, 237, 40, 4 },
		} do
			part(g, "Sidewalk", v(t[3], 0.6, t[4]), cf(s * t[1], 0.12, t[2]), walk)
		end
		for z = -126, 230, 16 do
			part(g, "Dash", v(0.7, 0.1, 6), cf(s * 134, 0.38, z), rgb(255, 235, 150), nil, { ghost = true, noShadow = true })
		end
		for x = 56, 112, 14 do
			part(g, "Dash", v(6, 0.1, 0.7), cf(s * x, 0.36, 0), rgb(255, 235, 150), nil, { ghost = true, noShadow = true })
			part(g, "Dash", v(6, 0.1, 0.7), cf(s * x, 0.36, 222), rgb(255, 235, 150), nil, { ghost = true, noShadow = true })
		end
	end
	-- «зебры» у точки появления и у площади событий
	for _, z in { 140 } do
		for i = -4, 4 do
			part(g, "Zebra", v(2, 0.1, 6), cf(i * 3.6, 0.36, z), C.white, nil, { ghost = true, noShadow = true })
		end
	end
	-- плитка: редкие светлые квадраты
	for _ = 1, 70 do
		local side = rng:NextInteger(1, 3)
		local x, z
		if side == 1 then
			x, z = rng:NextNumber(-13, 13), rng:NextNumber(-98, 178)
		else
			x, z = (if side == 2 then -1 else 1) * rng:NextNumber(124, 144), rng:NextNumber(-138, 138)
		end
		part(g, "Tile", v(5, 0.12, 5), cf(math.round(x / 5) * 5, 0.34, math.round(z / 5) * 5), C.road2, nil, { ghost = true })
	end
	lawn(g, -42, -104, 46, 16)
	lawn(g, 42, -104, 46, 16)

	local nature = folder(map, "Nature")
	for _, t in {
		{ -58, -104, 1 }, { -34, -106, 0.8 }, { 58, -104, 1 }, { 34, -106, 0.8 },
		{ -113, -104, 1.1 }, { 113, -104, 1.1 }, { -112, -24, 0.9 }, { 114, -22, 0.9 }, { -114, 104, 1.2 }, { 114, 108, 1.2 },
		{ -70, 104, 1 }, { 66, 110, 1 }, { -90, 112, 0.8 }, { -150, 262, 1 }, { 150, 262, 1.1 }, { -58, 262, 0.9 }, { 58, 262, 0.9 },
		{ -108, 20, 0.8 }, { -40, -30, 0.6 }, { 40, -30, 0.6 },
	} do
		tree(nature, t[1], t[2], t[3])
	end
	for _, r in { { -100, 104, 1.3 }, { 100, 116, 1 }, { -112, -40, 1 }, { 110, -40, 1.1 }, { -104, 10, 0.7 } } do
		rock(nature, r[1], r[2], r[3])
	end
	-- деревья между базами
	for _, s in { -1, 1 } do
		for _, z in { -64, 0, 64 } do
			tree(nature, s * 190, z, 0.9)
		end
	end

	-- Скалы тремя рядами. Дальний ряд сплошной и выше самой высокой камеры: за карту не заглянуть
	local hills = folder(map, "Hills")
	local function cliff(x, z, w, h, d, trees)
		local rot = rng:NextNumber(-8, 8)
		local tone = rgb(112, 108, 136):Lerp(rgb(150, 145, 172), rng:NextNumber())
		local at = cf(x, 0, z) * ang(0, rot, 0)
		part(hills, "Cliff", v(w, h, d), at * cf(0, h / 2 - 1, 0), tone, nil, { noShadow = true })
		part(hills, "Ledge", v(w * 0.72, h * 0.55, d + 7), at * cf(rng:NextNumber(-6, 6), h * 0.27 - 1, 0), tone:Lerp(C.black, 0.12), nil, { noShadow = true })
		part(hills, "LedgeTop", v(w * 0.74, 1.6, d + 8.5), at * cf(0, h * 0.55 - 1, 0), C.grassDark, nil, { noShadow = true })
		part(hills, "Top", v(w + 2, 4, d + 2), at * cf(0, h, 0), C.grassDark:Lerp(C.grass, rng:NextNumber()), nil, { noShadow = true })
		if math.abs(x) < 262 and z > -240 and z < 345 then
			-- ближний ряд: свисающая зелень, трещины-уступы
			local face = if math.abs(x) > 215 then -math.sign(x) else 0
			local out = if face ~= 0 then v(face, 0, 0) else v(0, 0, if z < 0 then 1 else -1)
			local side = v(out.Z, 0, out.X)
			for k = -1, 1, 2 do
				local e = v(x, h + 0.6, z) + out * ((if face ~= 0 then w else d) / 2 + 0.4) + side * (k * 11 + rng:NextNumber(-6, 6))
				blob(hills, "Moss", v(9, rng:NextNumber(5, 9), 9), cf(e), C.grassDark:Lerp(C.grass, 0.3 + k * 0.3), nil, { ghost = true, noShadow = true })
				local q = v(x, h * rng:NextNumber(0.5, 0.85), z) + out * ((if face ~= 0 then w else d) / 2) + side * (k * 14)
				part(hills, "Rock", v(9, h * 0.22, 7), cf(q) * ang(rng:NextNumber(-10, 10), rng:NextNumber(0, 60), rng:NextNumber(-8, 8)), tone:Lerp(C.white, 0.08), nil, { ghost = true, noShadow = true })
			end
		end
		for _ = 1, trees do
			tree(hills, x + rng:NextNumber(-w / 3, w / 3), z + rng:NextNumber(-d / 3, d / 3), rng:NextNumber(1.3, 2.2), h + 2, true)
		end
	end
	local function wall(x, z, w, h, d)
		part(hills, "Mountain", v(w, h, d), cf(x, h / 2 - 4, z), rgb(104, 104, 140):Lerp(rgb(132, 130, 164), rng:NextNumber()), nil, { noShadow = true })
		part(hills, "MountainTop", v(w + 3, 5, d + 3), cf(x, h - 3, z), rgb(70, 158, 88):Lerp(rgb(92, 184, 100), rng:NextNumber()), nil, { noShadow = true })
	end
	for _, s in { -1, 1 } do
		for z = -230, 378, 38 do
			cliff(s * (238 + rng:NextNumber(-3, 5)), z, 50, rng:NextNumber(26, 46), 44, rng:NextInteger(0, 1))
			cliff(s * (284 + rng:NextNumber(-5, 5)), z + 15, 56, rng:NextNumber(66, 92), 52, rng:NextInteger(1, 2))
		end
		-- соседние блоки перекрываются на 14 стадов, щелей нет
		for z = -330, 462, 44 do
			wall(s * 342, z, 60, rng:NextNumber(118, 158), 58)
		end
		for x = -342, 342, 44 do
			wall(x, if s > 0 then 450 else -318, 58, rng:NextNumber(118, 158), 60)
		end
		for x = -200, 200, 40 do
			cliff(x, if s > 0 then 335 + rng:NextNumber(0, 4) else -222 + rng:NextNumber(-4, 2), 46, if s > 0 then rng:NextNumber(18, 32) else rng:NextNumber(38, 62), 40, rng:NextInteger(0, 1))
			cliff(x + 14, if s > 0 then 388 else -256, 52, rng:NextNumber(66, 92), 50, rng:NextInteger(1, 2))
		end
	end
	-- водопады по бокам от главного здания
	for _, s in { -1, 1 } do
		local at = cf(s * 116, 0, -188)
		part(hills, "FallCliff", v(44, 58, 14), at * cf(0, 28, -6), rgb(126, 122, 148), nil, { noShadow = true })
		part(hills, "FallTop", v(46, 4, 18), at * cf(0, 58, -6), C.grass, nil, { noShadow = true })
		part(hills, "Water", v(14, 58, 1.6), at * cf(0, 30, 1.6), rgb(90, 195, 255), GLASS, { t = 0.2, ghost = true })
		for k = -1, 1 do
			part(hills, "WaterFoam", v(1.2, 56, 0.6), at * cf(k * 4.4, 29, 2.5), rgb(215, 245, 255), nil, { t = 0.3, ghost = true, noShadow = true })
		end
		cyl(hills, "PoolRim", 36, 1.4, at * cf(0, 0.4, 16), C.rock)
		cyl(hills, "Pool", 32, 1.5, at * cf(0, 0.45, 16), rgb(80, 190, 250), GLASS, { t = 0.15 })
		local mist = part(hills, "Mist", v(16, 1, 4), at * cf(0, 1.6, 4), C.white, nil, { t = 1, ghost = true })
		local e = Instance.new("ParticleEmitter")
		e.Color = ColorSequence.new(rgb(225, 245, 255))
		e.Rate = 10
		e.Lifetime = NumberRange.new(1, 2)
		e.Speed = NumberRange.new(2, 5)
		e.SpreadAngle = Vector2.new(40, 40)
		e.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 2), NumberSequenceKeypoint.new(1, 0) })
		e.Parent = mist
		for k = 0, 6 do
			local a = math.rad(20 + k * 23)
			part(hills, "PoolRock", v(4, 3, 3.4), at * cf(math.cos(a) * 18, 0.8, 16 + math.sin(a) * 18) * ang(k * 13, k * 50, 9), C.rock)
		end
		table.insert(taken, { s * 116, -172, 23 })
	end
	-- облака
	local clouds = folder(map, "Clouds")
	for i = 1, 9 do
		local a = i / 9 * math.pi * 2
		local c = cf(math.cos(a) * 330, 205 + (i % 3) * 22, 66 + math.sin(a) * 390)
		for k = -1, 1 do
			local d = 46 - math.abs(k) * 14
			part(clouds, "Cloud", v(d, d, d), c * cf(k * 26, math.abs(k) * -5, k * 6), C.white, nil, { shape = "ball", ghost = true, noShadow = true })
		end
	end
	-- невидимая граница
	local walls = folder(map, "Bounds")
	for _, s in { -1, 1 } do
		part(walls, "Wall", v(2, 160, 510), cf(s * 212, 78, 58), C.white, nil, { t = 1, noShadow = true })
		part(walls, "Wall", v(430, 160, 2), cf(0, 78, if s < 0 then -190 else 308), C.white, nil, { t = 1, noShadow = true })
	end
end

------------------------------------------------------------------------ ДЕКОР

-- Свободно ли место: не дорога, не здание, не база и не другой декор
local ZONES = {
	-- { x, z, радиус }
	{ 0, 0, 46 }, { -76, -66, 33 }, { 76, -66, 35 }, { 84, 34, 27 }, { 92, 78, 17 }, { -86, 58, 35 },
	{ 0, 222, 45 }, { -118, 222, 35 }, { 120, 222, 36 }, { 0, 272, 25 }, { -76, 191, 14 }, { 76, 191, 13 },
}
local RECTS = {
	-- { x0, x1, z0, z1 }
	{ -22, 22, -134, 240 }, { -150, 150, -17, 17 }, { -149, -116, -146, 240 }, { 116, 149, -146, 240 }, { -150, 150, 205, 239 }, { -150, 150, 114, 146 },
	{ -150, 150, -134, -106 }, { -49, 49, 53, 115 }, { -50, 50, 140, 186 }, { -76, 76, -190, -124 }, { -206, -146, -124, -4 }, { 146, 206, -124, -4 }, { -206, -146, 4, 124 }, { 146, 206, 4, 124 },
}
local DIAGONALS = { { -62, -48, -40 }, { 62, -48, 40 }, { -60, 40, 35 }, { 60, 40, -35 } }

local function free(x, z, r)
	for _, t in taken do
		if (Vector3.new(x - t[1], 0, z - t[2])).Magnitude < r + t[3] then
			return false
		end
	end
	for _, t in ZONES do
		if (Vector3.new(x - t[1], 0, z - t[2])).Magnitude < r + t[3] then
			return false
		end
	end
	for _, q in RECTS do
		if x > q[1] - r and x < q[2] + r and z > q[3] - r and z < q[4] + r then
			return false
		end
	end
	for _, d in DIAGONALS do
		local p = (cf(d[1], 0, d[2]) * ang(0, d[3], 0)):PointToObjectSpace(v(x, 0, z))
		if math.abs(p.X) < 56 + r and math.abs(p.Z) < 12 + r then
			return false
		end
	end
	return true
end

local FLOWERS = { rgb(255, 95, 130), rgb(255, 215, 70), rgb(190, 110, 255), rgb(255, 255, 255), rgb(90, 200, 255), rgb(255, 150, 60) }

local DECOR = {
	bush = { 3.2, function(f, at)
		local g = rgb(58, 168, 70):Lerp(rgb(100, 210, 90), rng:NextNumber())
		local quiet = { ghost = true, noShadow = true }
		blob(f, "Leaves", v(4.8, 3.8, 4.4), at * cf(0, 1.4, 0), g, nil, { ghost = true, noShadow = true })
		blob(f, "Leaves", v(3.6, 2.9, 3.4), at * cf(2, 1, 0.6), g:Lerp(C.white, 0.1), nil, { ghost = true, noShadow = true })
		blob(f, "Leaves", v(3.2, 2.6, 3), at * cf(-1.8, 0.9, 0.8), g:Lerp(C.black, 0.12), nil, { ghost = true, noShadow = true })
		blob(f, "Leaves", v(2.4, 1.8, 2.4), at * cf(0.3, 3, -0.2), g:Lerp(C.white, 0.2), nil, quiet)
		local berry = FLOWERS[rng:NextInteger(1, #FLOWERS)]
		for i = 0, 2 do
			blob(f, "Berry", v(0.6, 0.6, 0.6), at * ang(0, i * 85, 0) * cf(0, 2 + i % 2 * 0.7, 1.9 - i % 2 * 0.3), berry, nil, { ghost = true, noShadow = true })
		end
	end },
	flowers = { 2.4, function(f, at)
		local color = FLOWERS[rng:NextInteger(1, #FLOWERS)]
		for i = 0, 2 do
			local c = at * ang(0, i * 120 + rng:NextNumber(0, 50), 0) * cf(rng:NextNumber(0.6, 1.9), 0, 0)
			local h = rng:NextNumber(1, 1.8)
			part(f, "Stem", v(0.2, h, 0.2), c * cf(0, h / 2, 0), rgb(50, 150, 60), nil, { ghost = true, noShadow = true })
			local top = c * cf(0, h, 0) * ang(14, i * 30, 0)
			blob(f, "Petals", v(1.5, 0.35, 1.5), top, color, nil, { ghost = true, noShadow = true })
			blob(f, "Pollen", v(0.5, 0.45, 0.5), top * cf(0, 0.1, 0), rgb(255, 214, 80), nil, { ghost = true, noShadow = true })
		end
	end },
	grass = { 1.6, function(f, at)
		for i = 0, 2 do
			part(f, "Blade", v(0.3, 1.8, 0.7), at * ang(0, i * 80, 0) * cf(0.5, 0.7, 0) * ang(0, 0, -16), rgb(70, 178, 66), nil, { class = "WedgePart", ghost = true, noShadow = true })
		end
	end },
	mushrooms = { 2.4, function(f, at)
		for i, h in { 2.4, 1.5, 1.1 } do
			local c = at * ang(0, i * 120, 0) * cf(1.1, 0, 0)
			cyl(f, "MushStem", h * 0.3, h, c * cf(0, h / 2, 0), rgb(250, 235, 215), nil, { ghost = true, noShadow = true })
			blob(f, "MushCap", v(h * 1.15, h * 0.75, h * 1.15), c * cf(0, h * 1.02, 0), rgb(140, 104, 255), nil, { ghost = true })
			cyl(f, "MushGlow", h * 1.02, h * 0.1, c * cf(0, h * 0.88, 0), rgb(200, 180, 255), NEON, { ghost = true })
			blob(f, "MushDot", v(h * 0.3, h * 0.2, h * 0.3), c * cf(h * 0.2, h * 1.34, h * 0.1), C.white, nil, { ghost = true, noShadow = true })
		end
	end },
	crystals = { 3, function(f, at)
		local color = ({ C.cyan, C.purple, C.green })[rng:NextInteger(1, 3)]
		for i, h in { 5, 3.4, 2.6 } do
			part(f, "Crystal", v(1.1, h, 1.1), at * ang(0, i * 120, 0) * cf(0.8, h * 0.4, 0) * ang(0, 45, -14), color:Lerp(C.white, i * 0.08), NEON)
		end
		part(f, "CrystalRock", v(4, 1.4, 3.6), at * cf(0, 0.4, 0) * ang(4, 20, 5), C.rock)
	end },
	barrels = { 3.4, function(f, at)
		for i = 0, 2 do
			local c = at * ang(0, i * 120, 0) * cf(1.6, 0, 0)
			cyl(f, "Barrel", 2.6, 3.6, c * cf(0, 1.8, 0), if i == 0 then rgb(245, 190, 40) else rgb(70, 78, 110))
			cyl(f, "BarrelGlow", 2.75, 0.5, c * cf(0, 1.8, 0), rgb(130, 255, 80), NEON)
			for _, y in { 0.2, 3.4 } do
				cyl(f, "BarrelRim", 2.8, 0.3, c * cf(0, y, 0), C.wallDark, nil, { ghost = true, noShadow = true })
			end
		end
	end },
	crates = { 3.6, function(f, at)
		for i, c in { cf(-1.6, 1.6, 0), cf(1.8, 1.6, 0.4) * ang(0, 14, 0), cf(0, 4.7, 0.2) * ang(0, -9, 0) } do
			part(f, "Crate", v(3.1, 3.1, 3.1), at * c, if i == 2 then rgb(90, 98, 138) else rgb(188, 128, 76))
			for _, s in { -1, 1 } do
				part(f, "CrateEdge", v(0.5, 3.24, 3.24), at * c * cf(s * 1.38, 0, 0), if i == 2 then C.wallDark else rgb(146, 94, 56), nil, { ghost = true, noShadow = true })
			end
			part(f, "CrateBand", v(3.25, 0.5, 3.25), at * c, if i == 2 then C.cyan else rgb(120, 76, 48), if i == 2 then NEON else nil)
		end
	end },
}

local function scatter(f, kind, count, x0, x1, z0, z1)
	local radius, build = DECOR[kind][1] :: number, DECOR[kind][2] :: any
	local made = 0
	for _ = 1, count * 25 do
		if made >= count then
			break
		end
		local x, z = rng:NextNumber(x0, x1), rng:NextNumber(z0, z1)
		if free(x, z, radius) then
			made += 1
			table.insert(taken, { x, z, radius })
			build(f, cf(x, 0, z) * ang(0, rng:NextNumber(0, 360), 0))
		end
	end
end

local function bench(f, at)
	part(f, "BenchSeat", v(7, 0.5, 2), at * cf(0, 1.8, 0), rgb(200, 138, 84))
	part(f, "BenchBack", v(7, 2, 0.4), at * cf(0, 3.2, -1) * ang(-10, 0, 0), rgb(200, 138, 84))
	for _, s in { -1, 1 } do
		part(f, "BenchLeg", v(0.6, 1.8, 2), at * cf(s * 2.8, 0.9, 0), C.wallDark)
	end
end

local function streetLamp(f, at, color)
	cyl(f, "StreetBase", 2.2, 0.8, at * cf(0, 0.6, 0), C.wallLight)
	cyl(f, "StreetPole", 1, 3, at * cf(0, 2.2, 0), C.wallDark)
	cyl(f, "StreetPole", 0.6, 11, at * cf(0, 8, 0), C.wallDark)
	cyl(f, "StreetBand", 1.1, 0.35, at * cf(0, 3.8, 0), color, NEON, { ghost = true })
	part(f, "StreetArm", v(0.5, 0.5, 2.6), at * cf(0, 13.6, 0.9) * ang(-24, 0, 0), C.wallDark, nil, { ghost = true })
	part(f, "StreetArm", v(0.7, 0.4, 3), at * cf(0, 14.1, 3), C.wallDark, nil, { ghost = true })
	blob(f, "StreetHood", v(2.4, 0.9, 3.4), at * cf(0, 13.9, 3.6), C.wallLight, nil, { ghost = true, noShadow = true })
	blob(f, "StreetBulb", v(1.8, 0.8, 2.6), at * cf(0, 13.6, 3.6), color, NEON, { ghost = true })
end

local function buildDecor(map)
	local f = folder(map, "Decor")
	local street = folder(f, "Street")

	-- фонари вдоль дорог и у баз
	for _, s in { -1, 1 } do
		for _, z in { -112, -64, 64, 112 } do
			streetLamp(street, cf(s * 118, 0, z) * ang(0, s * 90, 0), if s < 0 then C.cyan else C.yellow)
			table.insert(taken, { s * 118, z, 3 })
		end
		for _, z in { -92, -56 } do
			streetLamp(street, cf(s * 20, 0, z) * ang(0, s * -90, 0), rgb(255, 235, 190))
			table.insert(taken, { s * 20, z, 2 })
		end
	end
	for _, s in { -1, 1 } do
		for _, z in { 160, 184 } do
			streetLamp(street, cf(s * 118, 0, z) * ang(0, s * 90, 0), if s < 0 then C.pink else C.cyan)
			table.insert(taken, { s * 118, z, 3 })
		end
		streetLamp(street, cf(s * 58, 0, 206), C.purple)
	end
	-- скамейки вокруг площади, лицом к колбе
	for _, a in { 22, 68, 112, 158, 202, 248, 292, 338 } do
		local at = cf(0, 0.6, 0) * ang(0, a, 0) * cf(0, 0, 38) * ang(0, 180, 0)
		bench(street, at)
	end
	-- указатели на перекрёстках
	for _, w in {
		{ -23, -44, "MUTATION LAB", C.purple }, { 23, -44, "EGGS", C.yellow }, { -48, 20, "STEAL ZONE", C.red }, { 48, 20, "UPGRADES", C.green },
		{ -26, 189, "REBIRTH ZONE", C.pink }, { 26, 189, "SECRET LAB", C.cyan }, { 27, 141, "EVENT ZONE", C.purple },
	} do
		table.insert(taken, { w[1], w[2], 5 })
		cyl(street, "PostPole", 0.7, 8, cf(w[1], 4, w[2]), C.wallDark)
		sign(street, "Post", 11, 2.4, cf(w[1], 8.4, w[2]), { { w[3], C.white } }, w[4])
	end
	-- голографические экраны у магазина
	for _, s in { -1, 1 } do
		local at = cf(s * 42, 0.7, 84) * ang(0, s * -90, 0)
		part(street, "HoloFrame", v(13, 10, 1), at * cf(0, 7.5, 0), C.wallDark)
		part(street, "HoloScreen", v(11.6, 8.6, 1.2), at * cf(0, 7.5, 0), if s < 0 then C.purple else C.blue, NEON)
		part(street, "HoloLeg", v(2, 3, 2), at * cf(0, 1.4, 0), C.wallDark)
	end
	-- конусы, камеры и ограждение у Steal Zone
	local steal = cf(-86, 0, 58) * ang(0, 60, 0)
	for i = -2, 2 do
		local c = steal * cf(i * 9, 0, 23)
		cyl(street, "Cone", 1.9, 0.4, c * cf(0, 0.5, 0), rgb(40, 40, 50))
		cyl(street, "Cone", 1.4, 1.3, c * cf(0, 1.2, 0), rgb(255, 120, 40))
		cyl(street, "Cone", 0.9, 1, c * cf(0, 2.3, 0), C.white)
		cyl(street, "Cone", 0.5, 0.7, c * cf(0, 3.1, 0), rgb(255, 120, 40))
	end
	for _, s in { -1, 1 } do
		local c = steal * cf(s * 24, 0, 16)
		cyl(street, "CamPole", 0.8, 11, c * cf(0, 5.5, 0), C.wallDark)
		part(street, "Cam", v(1.6, 1.5, 3), c * cf(0, 11.4, -0.6) * ang(-20, s * 25, 0), C.white)
		part(street, "CamEye", v(0.9, 0.9, 0.3), c * cf(0, 11.4, -0.6) * ang(-20, s * 25, 0) * cf(0, 0, -1.6), C.red, NEON)
	end
	-- украшения баз: клумбы у входа и антенны (не мешают щиту и проходу)
	for _, s in { -1, 1 } do
		for _, z in { -96, -32, 32, 96 } do
			local at = cf(s * 176, 0, z) * ang(0, s * -90, 0)
			for _, k in { -1, 1 } do
				part(street, "BasePlanter", v(9, 1.6, 1.6), at * cf(k * 19.5, 0.9, 29.2), C.wallDark)
				for j = -1, 1 do
					leaf(street, 2.3, at * cf(k * 19.5 + j * 2.8, 2.2, 29.2), rgb(80, 200, 95))
				end
			end
			cyl(street, "Antenna", 0.5, 9, at * cf(-22, 19.5, -27), C.wallDark)
			part(street, "AntennaTip", v(1.4, 1.4, 1.4), at * cf(-22, 24.4, -27), C.red, NEON, { shape = "ball", ghost = true })
		end
	end

	-- парящие острова
	local sky = folder(f, "Islands")
	for i, p in { v(-96, 96, -128), v(104, 112, -120), v(-150, 118, 70), v(150, 100, 84) } do
		local at = cf(p) * ang(0, i * 50, 0)
		cyl(sky, "IslandTop", 34, 4, at, C.grass, nil, { noShadow = true })
		cyl(sky, "IslandRock", 29, 8, at * cf(0, -5.5, 0), C.rock, nil, { noShadow = true })
		cyl(sky, "IslandRock", 19, 8, at * cf(1, -12.5, 0), rgb(122, 120, 144), nil, { noShadow = true })
		cyl(sky, "IslandRock", 9, 7, at * cf(0, -19, 1), C.rock, nil, { noShadow = true })
		tree(sky, p.X - 5, p.Z + 3, 1.3, p.Y + 2, true)
		tree(sky, p.X + 7, p.Z - 4, 0.9, p.Y + 2, true)
		for k = 0, 2 do
			part(sky, "IslandCrystal", v(1.8, 7 - k * 1.5, 1.8), at * cf(4 + k * 2, 4, 7) * ang(0, 45, k * -14), if i % 2 == 0 then C.purple else C.cyan, NEON)
		end
	end

	-- растительность и ящики по свободным местам
	local green = folder(f, "Green")
	for _, spec in {
		{ "barrels", 5, -116, 116, -106, 112 }, { "crates", 5, -116, 116, -106, 112 }, { "crystals", 9, -118, 118, -106, 112 },
		{ "bush", 26, -118, 118, -106, 112 }, { "mushrooms", 9, -118, 118, -106, 112 }, { "flowers", 34, -118, 118, -106, 112 }, { "grass", 28, -118, 118, -106, 112 },
		-- новый район
		{ "bush", 26, -205, 205, 144, 304 }, { "flowers", 26, -205, 205, 144, 304 }, { "crystals", 9, -205, 205, 144, 304 }, { "mushrooms", 8, -205, 205, 144, 304 }, { "grass", 20, -205, 205, 144, 304 },
		{ "barrels", 4, -205, 205, 144, 304 }, { "crates", 5, -205, 205, 144, 304 },
		-- углы и площадки у водопадов
		{ "bush", 14, -205, 205, -186, -128 }, { "flowers", 12, -205, 205, -186, -128 }, { "crystals", 6, -205, 205, -186, -128 },
	} do
		scatter(green, spec[1], spec[2], spec[3], spec[4], spec[5], spec[6])
	end
	for _, t in { { -160, -172 }, { 160, -172 }, { -204, -172 }, { 204, -172 }, { -156, 176 }, { 156, 176 }, { -204, 216 }, { 204, 216 }, { -30, 296 }, { 30, 296 }, { -108, 300 }, { 108, 300 }, { -204, 176 }, { 204, 176 },{ -92, -150 }, { 92, -150 } } do
		if free(t[1], t[2], 3) then
			tree(green, t[1], t[2], rng:NextNumber(1, 1.4))
		end
	end
end

function MapBuilder.build()
	table.clear(taken)
	local map = Instance.new("Model")
	map.Name = "Map"
	buildTerrain(map)
	buildPlaza(map)
	buildHQ(map)
	buildShop(map)
	buildLab(map)
	buildEggs(map)
	buildUpgrades(map)
	buildStealZone(map)
	buildRebirthZone(map)
	buildSecretLab(map)
	buildEventZone(map)
	buildStart(map)
	buildWinter(map)
	buildMoonGate(map)
	buildMoon(map)
	buildCity(map)

	local bases = folder(map, "Bases")
	local i = 0
	for _, z in { -32, 32, -96, 96 } do
		for _, s in { -1, 1 } do
			i += 1
			buildBase(bases, i, cf(s * 176, 0, z) * ang(0, s * -90, 0))
		end
	end

	buildDecor(map)

	local spawn = Instance.new("SpawnLocation")
	spawn.Name = "Spawn"
	spawn.Size = v(10, 0.6, 10)
	spawn.CFrame = cf(0, 0.8, START_Z + 5)
	spawn.Color = C.wallLight
	spawn.Material = PLASTIC
	spawn.Anchored = true
	spawn.Neutral = true
	spawn.Duration = 0
	spawn.TopSurface = Enum.SurfaceType.Smooth
	spawn.Parent = map
	return map
end

return MapBuilder
