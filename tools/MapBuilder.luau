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
	yellow = rgb(255, 205, 50), red = rgb(255, 50, 60), green = rgb(60, 230, 140), wood = rgb(150, 92, 58),
	rock = rgb(142, 140, 160), trunk = rgb(125, 80, 55),
}
local NEON, GLASS = Enum.Material.Neon, Enum.Material.Glass
local PLASTIC = Enum.Material.SmoothPlastic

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
	end
	p.Size = size
	p.CFrame = at
	p.Color = color
	p.Material = material or PLASTIC
	p.Anchored = true
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Transparency = opts and opts.t or 0
	p.CanCollide = not (opts and opts.ghost)
	p.CastShadow = not (material == NEON or material == GLASS or (opts and opts.noShadow))
	p.CanTouch = false
	p.Parent = parent
	return p
end

local function cyl(parent, name, d, h, at, color, material: any?, opts: any?)
	opts = opts or {}
	opts.shape = "cyl"
	return part(parent, name, v(d, h, d), at, color, material, opts)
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
		g.PixelsPerStud = 30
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

local function display(parent, id, at, scale: number?)
	local m = SpecimenModels.build(id)
	local s = scale or 1
	for _, d in m:GetChildren() do
		if d:IsA("BasePart") then
			d.Size = d.Size * s
			d.Anchored = true
			local c = d.CFrame
			d.CFrame = at * (cf(c.Position * s) * c.Rotation)
			for _, w in d:GetChildren() do
				if w:IsA("Weld") then
					w:Destroy()
				end
			end
		end
	end
	m.Name = "Display_" .. id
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
	if kind < 0.3 then
		-- ёлка из убывающих ярусов
		local g = rgb(40, 140, 82):Lerp(rgb(60, 165, 90), rng:NextNumber())
		cyl(parent, "Trunk", 1.4 * s, 4 * s, base * cf(0, 2 * s, 0), C.trunk, nil, { noShadow = far })
		for i = 0, if far then 2 else 3 do
			cyl(parent, "Pine", (8 - i * 1.9) * s, 2.3 * s, base * cf(0, (4.2 + i * 2.2) * s, 0), g:Lerp(C.white, i * 0.05), nil, { ghost = true, noShadow = far })
		end
		return
	end
	local g = if kind < 0.65 then rgb(66, 178, 70) elseif kind < 0.94 then rgb(92, 204, 80) else rgb(255, 150, 200)
	cyl(parent, "Trunk", 1.6 * s, 7 * s, base * cf(0, 3.5 * s, 0), C.trunk, nil, { noShadow = far })
	leaf(parent, 7.6 * s, base * cf(0, 9 * s, 0), g, not far)
	leaf(parent, 5.4 * s, base * cf(2.8 * s, 7.6 * s, 0.8 * s), g:Lerp(rgb(20, 80, 40), 0.16), not far)
	leaf(parent, 5 * s, base * cf(-2.6 * s, 8 * s, -1 * s), g:Lerp(C.white, 0.06))
	if not far then
		leaf(parent, 4.4 * s, base * cf(0.6 * s, 12 * s, 0.4 * s), g:Lerp(C.white, 0.14))
	end
end

local function rock(parent, x, z, s)
	table.insert(taken, { x, z, 6 * s })
	part(parent, "Rock", v(6 * s, 4 * s, 5 * s), cf(x, 1.2 * s, z) * ang(12, rng:NextNumber(0, 360), 8), C.rock)
	part(parent, "Rock", v(3.6 * s, 2.6 * s, 4 * s), cf(x + 4 * s, 0.8 * s, z + 1.5 * s) * ang(-8, rng:NextNumber(0, 360), 14), rgb(122, 120, 144))
end

-- Газон с белым бордюром
local function lawn(parent, x, z, w, d, rot: number?)
	local at = cf(x, 0, z) * ang(0, rot or 0, 0)
	part(parent, "Curb", v(w + 2, 0.9, d + 2), at * cf(0, 0.1, 0), C.white)
	part(parent, "Lawn", v(w, 1, d), at * cf(0, 0.25, 0), C.grass)
end

local function lamp(parent, at, color)
	part(parent, "LampBase", v(2.4, 1.2, 2.4), at * cf(0, 0.6, 0), C.wallDark)
	part(parent, "LampPole", v(1, 7, 1), at * cf(0, 4.5, 0), C.wallDark)
	part(parent, "LampGlow", v(1.4, 3.6, 1.4), at * cf(0, 5.6, 0), color, NEON)
	part(parent, "LampCap", v(2.4, 1.1, 2.4), at * cf(0, 8.2, 0), C.wallDark)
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
	part(walls, "WallBack", v(W, H, 1), at * cf(0, 1 + H / 2, -L / 2 + 0.5), C.wall)
	part(walls, "Beam", v(W + 0.6, 2.4, 2.4), at * cf(0, H + 0.2, L / 2 - 0.5), C.wallDark)
	part(walls, "BeamBack", v(W + 0.6, 2, 1.6), at * cf(0, H, -L / 2 + 0.5), C.wallDark)
	for i = -1, 1 do
		accent(v(10, 0.5, 0.3), cf(i * 16, 10, -L / 2 + 1.1))
		part(walls, "Screen", v(9, 4.6, 0.3), at * cf(i * 16, 6.5, -L / 2 + 1.1), rgb(40, 60, 110), nil, { ghost = true })
		part(walls, "ScreenGlow", v(7.6, 3.2, 0.2), at * cf(i * 16, 6.5, -L / 2 + 1.35), rgb(90, 190, 255), NEON, { ghost = true, t = 0.25 })
	end

	local s = sign(base, "Sign", 26, 8, at * cf(0, H + 5.6, L / 2 - 0.5), { { "PLAYER", C.white }, { "BASE", C.green } })
	s.Name = "Sign"

	-- платформы: 4 ряда по 4, проход посередине; сначала открываются дальние от входа
	local pads = folder(base, "Pads")
	local n = 0
	for _, z in { -20, -9, 2, 13 } do
		for _, x in { -10, 10, -20, 20 } do
			n += 1
			local p = cyl(pads, "Pad" .. n, 7, 0.8, at * cf(x, 1.4, z), C.wallDark)
			p:SetAttribute("Slot", n)
			local ring = cyl(p, "Ring", 7.6, 0.4, at * cf(x, 1.3, z), C.blue, NEON)
			ring.CanCollide = false
			-- точка установки: поверхность платформы, лицом ко входу
			local top = part(p, "Top", v(1, 0.2, 1), at * cf(x, 1.8, z) * ang(0, 180, 0), C.white, nil, { t = 1, ghost = true })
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
	cyl(f, "Mast", 2, 30, at * cf(0, 116, -11), C.wallDark)
	part(f, "MastGlow", v(5, 5, 5), at * cf(0, 132, -11), C.cyan, NEON, { shape = "ball" })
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
	cyl(f, "FlaskNeck", 4, 8, at * cf(0, 73, 24), rgb(150, 235, 255), GLASS, { t = 0.3 })
	cyl(f, "FlaskRim", 5.4, 1.4, at * cf(0, 77.5, 24), C.white)
	part(f, "FlaskBody", v(12, 12, 12), at * cf(0, 65, 24), rgb(60, 180, 255), NEON, { shape = "ball" })
	part(f, "FlaskGlass", v(13.6, 13.6, 13.6), at * cf(0, 65, 24), rgb(200, 240, 255), GLASS, { shape = "ball", t = 0.6 })
	sign(f, "Title", 56, 24, at * cf(0, 46, 25.6), { { "STEAL A", C.white }, { "SPECIMEN", rgb(230, 90, 255) } }, C.purple)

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
	part(f, "Back", v(54, 14, 3), at * cf(0, 7.6, -19), C.wall)
	part(f, "BackTop", v(56, 2, 4), at * cf(0, 15, -19), C.yellow, NEON)
	sign(f, "EggSign", 28, 7, at * cf(0, 20, -18), { { "EGGS", C.yellow } }, C.yellow)
	for i, egg in Eggs.list do
		local x = (i - 3) * 11
		local z = -8 + math.abs(i - 3) * 2.2
		local c = at * cf(x, 0, z)
		cyl(f, "Nest", 9, 1.6, c * cf(0, 1.6, 0), C.wallLight)
		cyl(f, "NestRing", 9.6, 0.5, c * cf(0, 2, 0), egg.color, NEON)
		cyl(f, "NestTop", 6.4, 1.2, c * cf(0, 2.8, 0), C.wallDark)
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
	for i, c in { rgb(150, 255, 60), C.cyan, rgb(80, 255, 200) } do
		local x = (i - 2) * 13
		part(f, "Stand", v(8, 2, 8), at * cf(x, 2, -2), C.wallLight)
		part(f, "StandGlow", v(8.4, 0.4, 8.4), at * cf(x, 3, -2), c, NEON)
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

------------------------------------------------------------------------ ЛАНДШАФТ
local function buildTerrain(map)
	local g = folder(map, "Ground")
	part(g, "Grass", v(820, 8, 760), cf(0, -4, 0), C.grass)
	-- дороги чуть выше травы
	part(g, "RoadNS", v(34, 0.4, 240), cf(0, 0.1, 10), C.road)
	part(g, "RoadEW", v(300, 0.4, 30), cf(0, 0.12, 0), C.road)
	for _, s in { -1, 1 } do
		part(g, "RoadSide", v(26, 0.4, 290), cf(s * 134, 0.14, 0), C.road)
		part(g, "RoadCross", v(270, 0.4, 24), cf(0, 0.16, s * 128 - (if s < 0 then -8 else 0)), C.road)
		part(g, "EdgeOut", v(1.4, 0.7, 290), cf(s * 147.4, 0.2, 0), C.white)
		part(g, "Diag", v(110, 0.4, 22), cf(s * 62, 0.13, -48) * ang(0, s * 40, 0), C.road)
		part(g, "Diag", v(110, 0.4, 20), cf(s * 60, 0.13, 40) * ang(0, s * -35, 0), C.road)
	end
	-- плитка: редкие светлые квадраты
	for _ = 1, 70 do
		local side = rng:NextInteger(1, 3)
		local x, z
		if side == 1 then
			x, z = rng:NextNumber(-13, 13), rng:NextNumber(-98, 125)
		else
			x, z = (if side == 2 then -1 else 1) * rng:NextNumber(124, 144), rng:NextNumber(-138, 138)
		end
		part(g, "Tile", v(5, 0.12, 5), cf(math.round(x / 5) * 5, 0.34, math.round(z / 5) * 5), C.road2, nil, { ghost = true })
	end
	lawn(g, -42, -104, 46, 16)
	lawn(g, 42, -104, 46, 16)
	lawn(g, 0, 152, 130, 20)

	local nature = folder(map, "Nature")
	for _, t in {
		{ -58, -104, 1 }, { -34, -106, 0.8 }, { 58, -104, 1 }, { 34, -106, 0.8 },
		{ -113, -104, 1.1 }, { 113, -104, 1.1 }, { -112, -24, 0.9 }, { 114, -22, 0.9 }, { -114, 104, 1.2 }, { 114, 108, 1.2 },
		{ -70, 104, 1 }, { 66, 110, 1 }, { -90, 112, 0.8 }, { -50, 152, 1 }, { -20, 153, 0.8 }, { 24, 152, 0.9 }, { 52, 153, 1.1 },
		{ -108, 20, 0.8 }, { -40, -30, 0.6 }, { 40, -30, 0.6 },
	} do
		tree(nature, t[1], t[2], t[3])
	end
	for _, r in { { -100, 104, 1.3 }, { 100, 116, 1 }, { -112, -40, 1 }, { 110, -40, 1.1 }, { -36, 150, 0.8 }, { 10, 154, 0.7 }, { -104, 10, 0.7 } } do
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
		for _ = 1, trees do
			tree(hills, x + rng:NextNumber(-w / 3, w / 3), z + rng:NextNumber(-d / 3, d / 3), rng:NextNumber(1.3, 2.2), h + 2, true)
		end
	end
	local function wall(x, z, w, h, d)
		part(hills, "Mountain", v(w, h, d), cf(x, h / 2 - 4, z), rgb(104, 104, 140):Lerp(rgb(132, 130, 164), rng:NextNumber()), nil, { noShadow = true })
		part(hills, "MountainTop", v(w + 3, 5, d + 3), cf(x, h - 3, z), rgb(70, 158, 88):Lerp(rgb(92, 184, 100), rng:NextNumber()), nil, { noShadow = true })
	end
	for _, s in { -1, 1 } do
		for z = -230, 230, 38 do
			cliff(s * (238 + rng:NextNumber(-3, 5)), z, 50, rng:NextNumber(26, 46), 44, rng:NextInteger(0, 1))
			cliff(s * (284 + rng:NextNumber(-5, 5)), z + 15, 56, rng:NextNumber(66, 92), 52, rng:NextInteger(1, 2))
		end
		-- соседние блоки перекрываются на 14 стадов, щелей нет
		for z = -330, 330, 44 do
			wall(s * 342, z, 60, rng:NextNumber(118, 158), 58)
		end
		for x = -342, 342, 44 do
			wall(x, s * 318, 58, rng:NextNumber(118, 158), 60)
		end
		for x = -200, 200, 40 do
			cliff(x, if s > 0 then 203 + rng:NextNumber(0, 4) else -222 + rng:NextNumber(-4, 2), 46, if s > 0 then rng:NextNumber(18, 32) else rng:NextNumber(38, 62), 40, rng:NextInteger(0, 1))
			cliff(x + 14, s * 256, 52, rng:NextNumber(66, 92), 50, rng:NextInteger(1, 2))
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
		local c = cf(math.cos(a) * 330, 205 + (i % 3) * 22, math.sin(a) * 330)
		for k = -1, 1 do
			local d = 46 - math.abs(k) * 14
			part(clouds, "Cloud", v(d, d, d), c * cf(k * 26, math.abs(k) * -5, k * 6), C.white, nil, { shape = "ball", ghost = true, noShadow = true })
		end
	end
	-- невидимая граница
	local walls = folder(map, "Bounds")
	for _, s in { -1, 1 } do
		part(walls, "Wall", v(2, 160, 420), cf(s * 212, 78, 0), C.white, nil, { t = 1, noShadow = true })
		part(walls, "Wall", v(430, 160, 2), cf(0, 78, if s < 0 then -190 else 174), C.white, nil, { t = 1, noShadow = true })
	end
end

------------------------------------------------------------------------ ДЕКОР

-- Свободно ли место: не дорога, не здание, не база и не другой декор
local ZONES = {
	-- { x, z, радиус }
	{ 0, 0, 46 }, { -76, -66, 33 }, { 76, -66, 35 }, { 84, 34, 27 }, { 92, 78, 17 }, { -86, 58, 35 },
}
local RECTS = {
	-- { x0, x1, z0, z1 }
	{ -19, 19, -134, 142 }, { -150, 150, -17, 17 }, { -149, -119, -146, 146 }, { 119, 149, -146, 146 }, { -150, 150, 114, 142 },
	{ -150, 150, -134, -106 }, { -49, 49, 53, 115 }, { -76, 76, -190, -124 }, { -206, -146, -124, -4 }, { 146, 206, -124, -4 }, { -206, -146, 4, 124 }, { 146, 206, 4, 124 },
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
		leaf(f, 4.4, at * cf(0, 1.4, 0), g)
		leaf(f, 3.2, at * cf(2, 1, 0.6), g:Lerp(C.white, 0.1))
		leaf(f, 2.8, at * cf(-1.8, 0.9, 0.8), g:Lerp(C.black, 0.12))
	end },
	flowers = { 2.4, function(f, at)
		local color = FLOWERS[rng:NextInteger(1, #FLOWERS)]
		for i = 0, 2 do
			local c = at * ang(0, i * 120 + rng:NextNumber(0, 50), 0) * cf(rng:NextNumber(0.6, 1.9), 0, 0)
			local h = rng:NextNumber(1, 1.8)
			part(f, "Stem", v(0.2, h, 0.2), c * cf(0, h / 2, 0), rgb(50, 150, 60), nil, { ghost = true, noShadow = true })
			part(f, "Petals", v(1.1, 0.35, 1.1), c * cf(0, h, 0) * ang(12, i * 30, 0), color, nil, { ghost = true, noShadow = true })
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
			cyl(f, "MushCap", h, h * 0.3, c * cf(0, h, 0), rgb(120, 90, 255), NEON, { ghost = true })
			cyl(f, "MushTop", h * 0.6, h * 0.25, c * cf(0, h * 1.22, 0), rgb(170, 140, 255), nil, { ghost = true, noShadow = true })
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
			cyl(f, "BarrelGlow", 2.75, 0.5, c * cf(0, 2.2, 0), rgb(130, 255, 80), NEON)
		end
	end },
	crates = { 3.6, function(f, at)
		for i, c in { cf(-1.6, 1.6, 0), cf(1.8, 1.6, 0.4) * ang(0, 14, 0), cf(0, 4.7, 0.2) * ang(0, -9, 0) } do
			part(f, "Crate", v(3.1, 3.1, 3.1), at * c, if i == 2 then rgb(90, 98, 138) else rgb(188, 128, 76))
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
	cyl(f, "StreetBase", 2, 0.8, at * cf(0, 0.6, 0), C.wallDark)
	cyl(f, "StreetPole", 0.7, 13, at * cf(0, 7, 0), C.wallDark)
	part(f, "StreetArm", v(0.6, 0.6, 4), at * cf(0, 13.3, 1.6), C.wallDark, nil, { ghost = true })
	part(f, "StreetBulb", v(1.6, 0.8, 2.4), at * cf(0, 12.9, 3), color, NEON, { ghost = true })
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
	-- скамейки вокруг площади, лицом к колбе
	for _, a in { 22, 68, 112, 158, 202, 248, 292, 338 } do
		local at = cf(0, 0.6, 0) * ang(0, a, 0) * cf(0, 0, 38) * ang(0, 180, 0)
		bench(street, at)
	end
	-- указатели на перекрёстках
	for _, w in {
		{ -23, -44, "MUTATION LAB", C.purple }, { 23, -44, "EGGS", C.yellow }, { -48, 20, "STEAL ZONE", C.red }, { 48, 20, "UPGRADES", C.green },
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
		-- южная полоса, углы и площадки у водопадов
		{ "bush", 12, -205, 205, 144, 172 }, { "flowers", 12, -205, 205, 144, 172 }, { "crystals", 5, -205, 205, 144, 172 },
		{ "bush", 14, -205, 205, -186, -128 }, { "flowers", 12, -205, 205, -186, -128 }, { "crystals", 6, -205, 205, -186, -128 },
	} do
		scatter(green, spec[1], spec[2], spec[3], spec[4], spec[5], spec[6])
	end
	for _, t in { { -170, -150 }, { 170, -150 }, { -190, -172 }, { 190, -172 }, { -176, 152 }, { 176, 152 }, { -120, 156 }, { 120, 156 }, { -92, -150 }, { 92, -150 } } do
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
	spawn.Size = v(14, 0.6, 14)
	spawn.CFrame = cf(0, 0.5, 124)
	spawn.Color = C.cyan
	spawn.Material = PLASTIC
	spawn.Anchored = true
	spawn.Neutral = true
	spawn.Duration = 0
	spawn.TopSurface = Enum.SurfaceType.Smooth
	spawn.Parent = map
	return map
end

return MapBuilder
