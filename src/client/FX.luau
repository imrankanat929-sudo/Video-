--[[
	Кирпичики эффектов в мире: вспышка частиц, кольцо, луч, молния.
	Всё создаётся только на этом клиенте и само себя убирает.
]]
local Debris = game:GetService("Debris")
local TweenService = game:GetService("TweenService")

local FX = {}
local rgb = Color3.fromRGB
local cf, ang = CFrame.new, CFrame.Angles
local holder: Folder

function FX.folder(): Instance
	if not holder then
		holder = Instance.new("Folder")
		holder.Name = "ClientFX"
		holder.Parent = workspace
	end
	return holder
end

-- Кладёт готовую модель к эффектам; через life секунд она исчезнет в любом случае
function FX.adopt(o: Instance, life: number)
	o.Parent = FX.folder()
	Debris:AddItem(o, life)
end

-- Вызывает fn(0..1) каждый кадр и ждёт конца
function FX.during(time: number, fn: (number) -> ())
	local from = os.clock()
	while os.clock() - from < time do
		fn((os.clock() - from) / time)
		task.wait()
	end
end

function FX.near(position: Vector3, range: number): boolean
	local camera = workspace.CurrentCamera
	return camera ~= nil and (camera.CFrame.Position - position).Magnitude < range
end

function FX.tween(o: Instance, time: number, goal: any, style: Enum.EasingStyle?)
	TweenService:Create(o, TweenInfo.new(time, style or Enum.EasingStyle.Quad, Enum.EasingDirection.Out), goal):Play()
end

function FX.part(size: Vector3, at: CFrame, color: Color3, life: number, shape: any?): Part
	local p = Instance.new("Part")
	p.Anchored = true
	p.CanCollide = false
	p.CanTouch = false
	p.CanQuery = false
	p.CastShadow = false
	p.Material = Enum.Material.Neon
	p.Color = color
	if shape then
		p.Shape = shape
	end
	p.Size = size
	p.CFrame = at
	p.Parent = FX.folder()
	Debris:AddItem(p, life)
	return p
end

function FX.fade(size0: number, size1: number)
	return NumberSequence.new({ NumberSequenceKeypoint.new(0, size0), NumberSequenceKeypoint.new(1, size1) })
end

-- Невидимая точка с частицами. props перекрывают свойства ParticleEmitter.
function FX.emitter(at: CFrame, color: Color3, life: number, props: any): ParticleEmitter
	local p = FX.part(Vector3.new(0.2, 0.2, 0.2), at, color, life + 2)
	p.Transparency = 1
	local e = Instance.new("ParticleEmitter") :: any
	e.Color = ColorSequence.new(color)
	e.LightEmission = 0.7
	e.Lifetime = NumberRange.new(0.5, 1)
	e.Rate = 0
	e.Size = FX.fade(0.8, 0)
	for k, val in props do
		e[k] = val
	end
	e.Parent = p
	if e.Rate > 0 then
		task.delay(life, function()
			e.Enabled = false
		end)
	end
	return e
end

function FX.burst(position: Vector3, color: Color3, count: number, speed: number?)
	local s = speed or 12
	FX.emitter(cf(position), color, 1, { Speed = NumberRange.new(s * 0.6, s), SpreadAngle = Vector2.new(180, 180), Drag = 3 }):Emit(count)
end

-- Кольцо, расходящееся по земле
function FX.ring(position: Vector3, color: Color3, diameter: number, time: number?)
	local t = time or 0.5
	local p = FX.part(Vector3.new(0.15, 1, 1), cf(position) * ang(0, 0, math.pi / 2), color, t + 0.1, Enum.PartType.Cylinder)
	p.Transparency = 0.25
	FX.tween(p, t, { Size = Vector3.new(0.1, diameter, diameter), Transparency = 1 })
end

-- Столб света
function FX.beam(position: Vector3, color: Color3, height: number, width: number, time: number?)
	local t = time or 0.8
	for i, k in { 1, 0.45 } do
		local p = FX.part(Vector3.new(height, width * k, width * k), cf(position + Vector3.new(0, height / 2, 0)) * ang(0, 0, math.pi / 2), if i == 1 then color else rgb(255, 255, 255), t + 0.1, Enum.PartType.Cylinder)
		p.Transparency = if i == 1 then 0.45 else 0.15
		FX.tween(p, t, { Size = Vector3.new(height, 0.05, 0.05), Transparency = 1 })
	end
end

-- Ломаная молния между двумя точками
function FX.bolt(a: Vector3, b: Vector3, color: Color3, thickness: number?)
	local from = a
	local n = 4
	local spread = (b - a).Magnitude * 0.13
	for i = 1, n do
		local to = if i == n then b else a:Lerp(b, i / n) + Vector3.new(math.random() - 0.5, math.random() - 0.5, math.random() - 0.5) * 2 * spread
		local d = (to - from).Magnitude
		if d > 0.05 then
			local w = thickness or 0.16
			local p = FX.part(Vector3.new(w, w, d), CFrame.lookAt((from + to) / 2, to), color, 0.24)
			FX.tween(p, 0.2, { Transparency = 1 })
		end
		from = to
	end
end

function FX.flash(position: Vector3, color: Color3, range: number, time: number)
	local p = FX.part(Vector3.new(0.2, 0.2, 0.2), cf(position), color, time + 0.1)
	p.Transparency = 1
	local l = Instance.new("PointLight")
	l.Color = color
	l.Range = range
	l.Brightness = 4
	l.Shadows = false
	l.Parent = p
	FX.tween(l, time, { Brightness = 0 })
end

return FX
