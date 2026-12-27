--[[
	Особые способности существ (Config/Abilities). Каждая функция получает запись аниматора
	(см. SpecimenController) и цвет; положение меняет только через e.pos и e.jumpAt.
]]
local FX = require(script.Parent.FX)
local rgb = Color3.fromRGB
local cf, ang = CFrame.new, CFrame.Angles

local SpecimenFX = {}

local function middle(e): Vector3
	return (e.root.CFrame * cf(0, e.height * 0.5, 0)).Position
end

local function ground(e): Vector3
	return (e.origin * cf(e.pos)).Position + Vector3.new(0, 0.15, 0)
end

local function alive(e): boolean
	return e.model.Parent ~= nil
end

local function hide(e, on: boolean)
	for _, p in e.model:GetChildren() do
		if p:IsA("BasePart") then
			p.LocalTransparencyModifier = if on then 1 else 0
		end
	end
end

-- Струя из пасти
local function breath(color: Color3, core: Color3, size: number, rise: number)
	return function(e)
		e.actUntil = os.clock() + 1.6
		task.wait(0.25)
		if not alive(e) then
			return
		end
		local mouth = e.root.CFrame * cf(0, e.height * 0.6, -1.8) * ang(-math.pi / 2, 0, 0)
		for i, c in { color, core } do
			FX.emitter(mouth, c, 1, {
				Rate = if i == 1 then 45 else 20, Speed = NumberRange.new(9, 13), SpreadAngle = Vector2.new(11, 11), Lifetime = NumberRange.new(0.35, 0.65),
				Size = FX.fade(size * 0.35 / i, size / i), Transparency = FX.fade(0.1, 1), Acceleration = Vector3.new(0, rise, 0),
			})
		end
		FX.flash(mouth.Position, color, 14, 1)
	end
end

local function portalDisc(position: Vector3, color: Color3, time: number)
	for i, d in { 6, 4 } do
		local p = FX.part(Vector3.new(0.1, 0.4, 0.4), cf(position + Vector3.new(0, i * 0.06, 0)) * ang(0, 0, math.pi / 2), if i == 1 then color else rgb(12, 6, 26), time + 0.5, Enum.PartType.Cylinder)
		FX.tween(p, 0.3, { Size = Vector3.new(0.1, d, d) }, Enum.EasingStyle.Back)
		task.delay(time, FX.tween, p, 0.3, { Size = Vector3.new(0.1, 0.1, 0.1) })
	end
	FX.emitter(cf(position), color, time, { Rate = 26, Speed = NumberRange.new(3, 7), SpreadAngle = Vector2.new(35, 35), Size = FX.fade(0.45, 0) })
end

SpecimenFX.kinds = {
	electric = function(e, color)
		for _ = 1, 4 do
			if not alive(e) then
				return
			end
			local c = middle(e)
			for _ = 1, 2 do
				local a = math.random() * math.pi * 2
				FX.bolt(c, c + Vector3.new(math.cos(a) * 3.4, math.random() * 4 - 2, math.sin(a) * 3.4), if math.random() < 0.4 then rgb(255, 255, 255) else rgb(255, 240, 90))
			end
			FX.flash(c, rgb(255, 240, 120), 14, 0.2)
			task.wait(0.14)
		end
	end,
	fire = breath(rgb(255, 110, 25), rgb(255, 235, 120), 2.4, 5),
	frost = breath(rgb(140, 220, 255), rgb(255, 255, 255), 2, -2),
	plasma = breath(rgb(255, 80, 240), rgb(140, 240, 255), 2.4, 1),
	toxic = breath(rgb(150, 255, 50), rgb(230, 255, 150), 2.2, 2),
	-- провалился в портал и вынырнул в другом месте платформы
	portal = function(e, color)
		e.actUntil = os.clock() + 2.4
		portalDisc(ground(e), color, 0.9)
		task.wait(0.3)
		e.sinkAt, e.sinkDepth = os.clock(), e.height + 1
		task.wait(0.55)
		if not alive(e) then
			return
		end
		local a = math.random() * math.pi * 2
		e.pos = Vector3.new(math.cos(a), 0, math.sin(a)) * e.roam
		portalDisc(ground(e), color, 0.9)
		task.wait(0.75)
		FX.burst(middle(e), color, 12)
	end,
	teleport = function(e, color)
		e.actUntil = os.clock() + 1.4
		for _ = 1, 2 do
			if not alive(e) then
				return
			end
			FX.burst(middle(e), color, 16, 8)
			hide(e, true)
			task.wait(0.22)
			local a = math.random() * math.pi * 2
			e.pos = Vector3.new(math.cos(a), 0, math.sin(a)) * e.roam
			hide(e, false)
			FX.ring(ground(e), color, 6, 0.35)
			task.wait(0.4)
		end
	end,
	gaze = function(e, color)
		e.actUntil = os.clock() + 1.8
		e.wideUntil = os.clock() + 1.5
		task.wait(0.2)
		if not alive(e) then
			return
		end
		local eye = e.root.CFrame * cf(0, e.height * 0.68, -1.8)
		FX.flash(eye.Position, color, 18, 1.4)
		local ray = FX.part(Vector3.new(7, 0.5, 0.5), eye * cf(0, -0.4, -3.4) * ang(-0.1, 0, 0) * ang(0, math.pi / 2, 0), color, 1.6, Enum.PartType.Cylinder)
		ray.Transparency = 0.3
		FX.tween(ray, 1.4, { Transparency = 1, Size = Vector3.new(7, 1.6, 1.6) })
	end,
	cosmic = function(e)
		local at = e.root.CFrame * cf(0, e.height * 0.5, 0)
		for _, c in { rgb(255, 120, 230), rgb(120, 230, 255), rgb(255, 235, 140) } do
			FX.emitter(at, c, 1.2, {
				Rate = 18, Speed = NumberRange.new(3, 6), SpreadAngle = Vector2.new(180, 180), Lifetime = NumberRange.new(0.8, 1.5), Drag = 1.5, Size = FX.fade(0.55, 0), RotSpeed = NumberRange.new(-180, 180),
			})
		end
		FX.ring(at.Position, rgb(190, 130, 255), 10, 0.9)
	end,
	quake = function(e, color)
		e.jumpAt = os.clock()
		task.wait(0.5)
		if alive(e) then
			FX.ring(ground(e), color, 11, 0.55)
			FX.burst(ground(e), color, 14, 10)
		end
	end,
	beam = function(e, color)
		e.jumpAt = os.clock()
		FX.beam(ground(e), color, 26, 3, 1.2)
		FX.ring(ground(e), color, 9, 0.7)
		FX.flash(middle(e), color, 20, 1)
	end,
}

function SpecimenFX.play(kind: string, entry: any, color: Color3)
	task.spawn(SpecimenFX.kinds[kind], entry, color)
end

return SpecimenFX
