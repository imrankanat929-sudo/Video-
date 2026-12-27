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

-- Запускает особую позу на time секунд; существо на это время останавливается
local function begin(e, time: number)
	e.actAt, e.actTime, e.goal = os.clock(), time, nil
	e.actUntil = os.clock() + time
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
	---------------------------------------------- шесть видов с собственными позами (SpecimenPoses)
	-- раздулся и выпустил пузыри
	bubbles = function(e)
		begin(e, 2.2)
		task.wait(1.1)
		if not alive(e) then
			return
		end
		local c = middle(e)
		for i = 1, 10 do
			local a, d = i / 10 * math.pi * 2, 0.5 + math.random() * 0.9
			local dir = Vector3.new(math.cos(a), 0.35 + math.random() * 0.7, math.sin(a))
			local p = FX.part(Vector3.one * d * 0.4, cf(c + dir * 1.6), if i % 3 == 0 then rgb(225, 190, 255) else rgb(160, 225, 255), 1.7, Enum.PartType.Ball)
			p.Material = Enum.Material.Glass
			p.Transparency = 0.35
			FX.tween(p, 1.6, { Position = c + dir * (4 + math.random() * 1.5), Size = Vector3.one * d, Transparency = 1 })
		end
		FX.burst(c, rgb(190, 235, 255), 14, 9)
	end,
	-- плевок слизью по дуге и лужа
	spit = function(e)
		begin(e, 2)
		task.wait(1)
		if not alive(e) then
			return
		end
		local y = rgb(190, 255, 40)
		local from = e.root.CFrame * cf(0, e.height * 0.5, -2.6)
		local land = ground(e) + (from.LookVector * Vector3.new(1, 0, 1)).Unit * 7.5
		local blob = FX.part(Vector3.one * 1.1, from, y, 1, Enum.PartType.Ball)
		FX.emitter(from * ang(-math.pi / 2, 0, 0), y, 0.35, { Rate = 50, Speed = NumberRange.new(8, 12), SpreadAngle = Vector2.new(14, 14), Lifetime = NumberRange.new(0.3, 0.5), Acceleration = Vector3.new(0, -14, 0), Size = FX.fade(0.7, 0.1) })
		FX.during(0.45, function(k)
			blob.CFrame = cf(from.Position:Lerp(land, k) + Vector3.new(0, math.sin(k * math.pi) * 2, 0))
		end)
		blob.Transparency = 1
		local puddle = FX.part(Vector3.new(0.12, 0.6, 0.6), cf(land) * ang(0, 0, math.pi / 2), y, 2.2, Enum.PartType.Cylinder)
		FX.tween(puddle, 0.25, { Size = Vector3.new(0.12, 4, 4) }, Enum.EasingStyle.Back)
		task.delay(1.2, FX.tween, puddle, 0.9, { Transparency = 1 })
		FX.burst(land, y, 18, 11)
	end,
	-- кристаллы растут у лап, затем импульс
	crystals = function(e)
		begin(e, 2.6)
		task.wait(0.35)
		local at = ground(e)
		for i = 1, 8 do
			if not alive(e) then
				return
			end
			local a = i / 8 * math.pi * 2
			local h = 1.4 + (i % 3) * 0.7
			local base = cf(at) * ang(0, a, 0) * cf(0, 0, -2.9) * ang(-0.35, math.pi / 4, 0)
			local p = FX.part(Vector3.new(0.6, 0.2, 0.6), base, if i % 2 == 0 then rgb(90, 230, 255) else rgb(70, 150, 255), 2.1)
			FX.tween(p, 0.35, { Size = Vector3.new(0.6, h, 0.6), CFrame = base * cf(0, h / 2, 0) }, Enum.EasingStyle.Back)
			task.delay(1.5, FX.tween, p, 0.4, { Transparency = 1 })
			task.wait(0.08)
		end
		task.wait(0.55)
		if alive(e) then
			FX.ring(at, rgb(120, 235, 255), 13, 0.7)
			FX.burst(middle(e), rgb(150, 240, 255), 26, 14)
			FX.flash(middle(e), rgb(120, 230, 255), 22, 0.8)
		end
	end,
	-- дрон, голограмма и электрический разряд
	gadgets = function(e)
		begin(e, 2.8)
		task.wait(0.4)
		if not alive(e) then
			return
		end
		local c = e.root.CFrame
		local y, cyan = rgb(255, 205, 45), rgb(80, 235, 255)
		local drone = FX.part(Vector3.one * 1.1, c, rgb(170, 172, 194), 2.4, Enum.PartType.Ball)
		drone.Material = Enum.Material.SmoothPlastic
		local face = FX.part(Vector3.new(0.7, 0.3, 0.2), c, y, 2.4)
		local rotor = FX.part(Vector3.new(2, 0.1, 0.3), c, rgb(255, 150, 40), 2.4)
		local screen = FX.part(Vector3.new(0.1, 1.5, 0.1), c * cf(-3, 3, -0.8), cyan, 2.4)
		screen.Transparency = 0.5
		FX.tween(screen, 0.3, { Size = Vector3.new(2.3, 1.5, 0.1) }, Enum.EasingStyle.Back)
		for i = -1, 1, 2 do
			local dot = FX.part(Vector3.new(0.3, 0.3, 0.14), c * cf(-3 + i * 0.45, 3.1, -0.85), rgb(255, 255, 255), 2.4)
			task.delay(1.9, FX.tween, dot, 0.3, { Transparency = 1 })
		end
		task.delay(1.9, FX.tween, screen, 0.3, { Transparency = 1 })
		task.spawn(FX.during, 2.2, function(k)
			local at = c * cf(2.6, e.height + math.sin(k * 14) * 0.25 + (1 - math.min(1, k * 5)) * -3, -0.4)
			drone.CFrame = at
			face.CFrame = at * cf(0, 0, -0.5)
			rotor.CFrame = at * cf(0, 0.75, 0) * ang(0, k * 90, 0)
		end)
		for i = 1, 6 do
			task.wait(0.28)
			if not alive(e) then
				return
			end
			local m = middle(e)
			for _ = 1, 2 do
				local a = math.random() * math.pi * 2
				FX.bolt(m, m + Vector3.new(math.cos(a) * 3.8, math.random() * 4 - 1.5, math.sin(a) * 3.8), if i % 2 == 0 then cyan else y)
			end
			if i % 3 == 0 then
				FX.ring(ground(e), cyan, 10, 0.5)
				FX.flash(m, cyan, 16, 0.25)
			end
		end
	end,
	-- вздыбился, взревел и выдохнул плазму
	plasmaBreath = function(e)
		begin(e, 2.8)
		task.wait(0.55)
		FX.ring(ground(e), rgb(90, 235, 255), 9, 0.6)
		task.wait(0.65)
		if not alive(e) then
			return
		end
		local mouth = e.root.CFrame * cf(0, e.height * 0.56, -3.2) * ang(-math.pi / 2, 0, 0)
		for i, c in { rgb(110, 70, 255), rgb(60, 170, 255), rgb(190, 250, 255) } do
			FX.emitter(mouth, c, 0.9, {
				Rate = 46 - i * 8, Speed = NumberRange.new(13, 18), SpreadAngle = Vector2.new(15 - i * 3, 15 - i * 3), Lifetime = NumberRange.new(0.4, 0.65),
				Size = FX.fade(1 / i + 0.3, 3.2 / i), Transparency = FX.fade(0.05, 1), RotSpeed = NumberRange.new(-120, 120),
			})
		end
		FX.flash(mouth.Position, rgb(90, 220, 255), 24, 1.2)
		for _ = 1, 3 do
			FX.ring(ground(e), rgb(90, 150, 255), 13, 0.6)
			task.wait(0.3)
		end
	end,
	-- искажение: кольцо-портал за спиной, обломки и помехи
	rift = function(e)
		begin(e, 3.2)
		task.wait(0.5)
		if not alive(e) then
			return
		end
		local c = e.root.CFrame * cf(0, e.height * 0.55, 1.2)
		local colors = { rgb(170, 80, 255), rgb(90, 220, 255), rgb(110, 60, 230) }
		local ring, debris = {}, {}
		for i = 1, 16 do
			ring[i] = FX.part(Vector3.new(1.7, 0.35, 0.35), c, colors[i % 3 + 1], 2.4)
		end
		for i = 1, 7 do
			debris[i] = FX.part(Vector3.new(0.5, 0.9, 0.5), c, if i % 2 == 0 then rgb(40, 24, 66) else rgb(110, 60, 200), 2.4)
			debris[i].Material = Enum.Material.SmoothPlastic
		end
		FX.emitter(c, rgb(160, 90, 255), 1.8, { Rate = 24, Speed = NumberRange.new(2, 5), SpreadAngle = Vector2.new(180, 180), Size = FX.fade(1.2, 0), Transparency = FX.fade(0.3, 1) })
		FX.flash(c.Position, rgb(150, 80, 255), 28, 2)
		FX.during(2.2, function(k)
			local open = math.min(1, k * 5) * math.min(1, (1 - k) * 6)
			for i, p in ring do
				local wob = if (i + math.floor(k * 30)) % 9 == 0 then 0.5 else 0
				p.CFrame = c * ang(0, 0, i / 16 * math.pi * 2 + k * 5) * cf(0, 4 * open + wob, 0)
				p.Transparency = 1 - open * 0.9
			end
			for i, p in debris do
				local a = i / 7 * math.pi * 2 - k * 7
				p.CFrame = c * cf(math.cos(a) * 4.6 * open, math.sin(a * 1.3) * 2.6, math.sin(a) * 3.4 * open - 1.2) * ang(k * 9 + i, k * 7, i)
				p.Transparency = 1 - open
			end
		end)
		if alive(e) then
			FX.ring(ground(e), colors[1], 13, 0.6)
			FX.burst(middle(e), colors[2], 24, 14)
		end
	end,
}

function SpecimenFX.play(kind: string, entry: any, color: Color3)
	task.spawn(SpecimenFX.kinds[kind], entry, color)
end

return SpecimenFX
