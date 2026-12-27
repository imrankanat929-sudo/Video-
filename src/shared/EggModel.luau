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

return EggModel
