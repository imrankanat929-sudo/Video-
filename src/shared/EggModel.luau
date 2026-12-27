-- Яйцо из основного эллипсоида и утопленных в него пятен. Используется и на карте, и в анимации открытия.
local EggModel = {}

local SPOTS = { { 20, 10 }, { -25, 60 }, { 35, 110 }, { -5, 160 }, { 25, 215 }, { -30, 260 }, { 10, 310 }, { 60, 40 }, { 58, 200 } }

function EggModel.build(egg, height: number): Model
	local model = Instance.new("Model")
	model.Name = egg.id .. "Egg"
	local r = height / 2
	local function ball(name: string, size: Vector3, at: CFrame, color: Color3)
		local p = Instance.new("Part")
		p.Name = name
		p.Size = size
		p.CFrame = at
		p.Color = color
		p.Material = Enum.Material.SmoothPlastic
		p.Anchored = true
		p.CanCollide = false
		p.CanTouch = false
		p.CanQuery = false
		local m = Instance.new("SpecialMesh")
		m.MeshType = Enum.MeshType.Sphere
		m.Parent = p
		p.Parent = model
		return p
	end
	local shell = ball("Shell", Vector3.new(height * 0.76, height, height * 0.76), CFrame.new(0, r, 0), egg.color)
	model.PrimaryPart = shell
	for _, s in SPOTS do
		local lat, lon = math.rad(s[1]), math.rad(s[2])
		local dir = Vector3.new(math.cos(lat) * math.sin(lon) * 0.76, math.sin(lat), math.cos(lat) * math.cos(lon) * 0.76)
		local pos = Vector3.new(0, r, 0) + dir * r * 0.95
		-- пятно — сплюснутый шарик, повёрнутый по нормали эллипсоида
		local normal = Vector3.new(dir.X / 0.58, dir.Y, dir.Z / 0.58).Unit
		local d = height * (0.17 + (s[2] % 50) / 900)
		ball("Spot", Vector3.new(d, d, height * 0.09), CFrame.lookAt(pos, pos + normal), egg.spots)
	end
	return model
end

-- Точка на скорлупе: азимут и широта в градусах, out — множитель радиуса
local function onShell(height: number, lon: number, lat: number, out: number): Vector3
	local a, b, r = math.rad(lon), math.rad(lat), height / 2 * out
	return Vector3.new(math.cos(b) * math.sin(a) * 0.76 * r, height / 2 + math.sin(b) * r, math.cos(b) * math.cos(a) * 0.76 * r)
end

--[[ Светящаяся трещина-зигзаг вокруг яйца. Возвращает список шагов: step(i) показывает i-ю часть.
	Растёт от лица, повёрнутого к камере интерфейса, в обе стороны. ]]
function EggModel.cracks(model: Model, height: number, color: Color3): { BasePart }
	local list = {}
	local function segment(a: Vector3, b: Vector3)
		local p = Instance.new("Part")
		p.Name = "Crack"
		p.Size = Vector3.new(height * 0.025, height * 0.025, (b - a).Magnitude + height * 0.015)
		p.CFrame = CFrame.lookAt((a + b) / 2, b)
		p.Color = color
		p.Material = Enum.Material.Neon
		p.Transparency = 1
		p.Anchored, p.CanCollide, p.CanTouch, p.CanQuery, p.CastShadow = true, false, false, false, false
		p.Parent = model
		table.insert(list, p)
	end
	local function at(i: number): Vector3
		return onShell(height, 209 + i * 18, 14 + (if i % 2 == 0 then 9 else -9) + (i * 37) % 7, 1.015)
	end
	for i = 0, 9 do
		segment(at(i), at(i + 1))
		segment(at(-i), at(-i - 1))
		if i % 3 == 1 then
			-- ответвление вверх и вниз
			local from = at(i)
			segment(from, onShell(height, 209 + i * 18 + 8, 46, 1.015))
			segment(at(-i), onShell(height, 209 - i * 18 - 6, -22, 1.015))
		end
	end
	return list
end

-- Осколки скорлупы: { деталь, направление }. Начальное место — на поверхности яйца.
function EggModel.shards(egg, height: number, parent: Instance): { any }
	local list = {}
	for i = 1, 16 do
		local at = onShell(height, i * 137.5, -50 + (i * 53) % 120, 0.95)
		local dir = (at - Vector3.new(0, height * 0.4, 0)).Unit
		local p = Instance.new("WedgePart")
		p.Name = "Shard"
		p.Size = Vector3.new(height * 0.05, height * (0.13 + (i % 3) * 0.05), height * (0.16 + (i % 4) * 0.03))
		p.CFrame = CFrame.lookAt(at, at + dir) * CFrame.Angles(0, math.pi / 2, i)
		p.Color = if i % 4 == 0 then egg.spots else egg.color
		p.Material = Enum.Material.SmoothPlastic
		p.Anchored, p.CanCollide, p.CanTouch, p.CanQuery, p.CastShadow = true, false, false, false, false
		p.Parent = parent
		table.insert(list, { part = p, from = p.CFrame, dir = dir })
	end
	return list
end

-- Полёт осколков через t секунд после взрыва; at — основание яйца
function EggModel.fly(shards: { any }, t: number, at: CFrame, height: number)
	for i, s in shards do
		local move = s.dir * height * 1.9 * t + Vector3.new(0, height * (0.9 * t - 2.4 * t * t), 0)
		s.part.CFrame = at * CFrame.new(move) * s.from * CFrame.Angles(t * (5 + i % 4), t * 4, 0)
		s.part.Transparency = math.clamp((t - 0.45) / 0.35, 0, 1)
	end
end

-- Качает яйцо вокруг основания
function EggModel.tilt(model: Model, at: CFrame, height: number, tilt: number, turn: number, lift: number)
	model:PivotTo(at * CFrame.new(0, lift, 0) * CFrame.Angles(0, turn, tilt) * CFrame.new(0, height / 2, 0))
end

return EggModel
