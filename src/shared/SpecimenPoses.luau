--[[
	Движение частей существ. Общий код для базы (SpecimenController), сцены яйца (Reveal) и показа над гнездом.
	Обычным видам хватает имён деталей (limbMotion). У видов из CUSTOM свои покой, ходьба и особое движение:
	  t — время, s — ходьба 0..1, k — ход особого движения 0..1 (0, если его нет).
	Конечность собирается из нескольких деталей вокруг общей точки: b:limb(имя, точка) в SpecimenModels.
	Имена, начинающиеся с Head (HeadJaw, HeadFlame), едут вместе с головой и двигаются сами.
]]
local Specimens = require(script.Parent.Config.Specimens)

local Poses = {}

local cf, ang, v = CFrame.new, CFrame.Angles, Vector3.new
local sin, cos, abs, pi = math.sin, math.cos, math.abs, math.pi
local ID = CFrame.identity

-- плавный участок: 0 до a, 1 после b
local function seg(k: number, a: number, b: number): number
	local x = math.clamp((k - a) / (b - a), 0, 1)
	return x * x * (3 - 2 * x)
end
-- поднялся за a..b, держится, вернулся за c..d
local function hold(k: number, a: number, b: number, c: number, d: number): number
	return seg(k, a, b) - seg(k, c, d)
end


local CUSTOM: { [string]: any } = {}

---------------------------------------------------------------- Bubble Blob: желе
CUSTOM.BubbleBlob = {
	-- центр и размер оболочки (детали Shell): тянутся только плиты и рёбра, скругления остаются круглыми
	middle = v(0, 2.25, 0), box = v(3.5, 3.3, 2.9),
	body = function(t, s, k)
		local hop = abs(sin(t * 5)) * s
		return cf(0, hop * 0.7 + hold(k, 0.35, 0.5, 0.7, 0.9) * 0.6, 0) * ang(0, 0, sin(t * 2.6) * 0.05 + sin(t * 5) * 0.12 * s)
	end,
	limbs = function(t, s, k)
		local jig = sin(t * 5.2) * 0.035
		local hop = (abs(sin(t * 5)) - 0.45) * 0.22 * s
		-- вдох, раздулся, выпустил пузыри, качнулся обратно
		local puff = hold(k, 0.08, 0.45, 0.52, 0.66) * 0.42 - hold(k, 0.6, 0.68, 0.72, 0.95) * 0.14
		local y = 1 + jig + hop + puff * 0.8
		local x = 1 - jig * 0.7 - hop * 0.6 + puff
		local wave = sin(t * 5) * (0.12 + s * 0.5)
		return {
			scale = v(x, y, x), closed = k > 0.05 and k < 0.9,
			ArmL = ang(wave, 0, -0.1 - puff * 1.8), ArmR = ang(-wave, 0, 0.1 + puff * 1.8),
			LegL = ang(sin(t * 5) * 0.7 * s, 0, 0), LegR = ang(-sin(t * 5) * 0.7 * s, 0, 0),
			Bubbles = cf(0, sin(t * 1.7) * 0.12, 0),
		}
	end,
}

---------------------------------------------------------------- Toxic Frog: копит слизь и плюёт
CUSTOM.ToxicFrog = {
	body = function(t, s, k)
		local hop = math.max(0, sin(t * 6)) * s
		return cf(0, hop * 0.9 + sin(t * 2.2) * 0.05, hold(k, 0.1, 0.4, 0.48, 0.56) * 0.5 - hold(k, 0.48, 0.56, 0.7, 0.95) * 0.4)
			* ang(-hop * 0.2 + hold(k, 0.1, 0.4, 0.46, 0.55) * 0.22 - hold(k, 0.46, 0.55, 0.7, 0.95) * 0.12, 0, 0)
	end,
	limbs = function(t, s, k)
		local step = sin(t * 6)
		local kick = math.max(0, step) * s
		local open = hold(k, 0.44, 0.5, 0.66, 0.85)
		return {
			Head = ang(sin(t * 2.2) * 0.04 + hold(k, 0.1, 0.4, 0.46, 0.55) * 0.3, 0, 0), HeadJaw = ang(-open * 0.55 - abs(sin(t * 1.1)) * 0.04, 0, 0),
			LegFL = ang(kick * 0.8, 0, 0), LegFR = ang(kick * 0.8, 0, 0), LegBL = ang(-kick * 0.9, 0, 0), LegBR = ang(-kick * 0.9, 0, 0),
			Tail = ang(sin(t * 6) * 0.07 * (0.3 + s), 0, sin(t * 3) * 0.05 + sin(k * 60) * 0.06 * hold(k, 0.05, 0.15, 0.4, 0.5)),
		}
	end,
}

---------------------------------------------------------------- Crystal Wolf: воет, собирая кристаллы
CUSTOM.CrystalWolf = {
	body = function(t, s, k)
		local howl = hold(k, 0.08, 0.3, 0.74, 0.95)
		return cf(0, sin(t * 2) * 0.05 + abs(sin(t * 7)) * 0.14 * s, 0) * ang(howl * 0.12, 0, sin(t * 7) * 0.025 * s)
	end,
	limbs = function(t, s, k)
		local step = sin(t * 7) * 0.6 * s
		local howl = hold(k, 0.08, 0.3, 0.74, 0.95)
		return {
			Head = ang(sin(t * 2) * 0.05 + howl * 0.6, 0, 0), HeadJaw = ang(-howl * 0.5, 0, 0),
			LegFL = ang(step, 0, 0), LegBR = ang(step, 0, 0), LegFR = ang(-step, 0, 0), LegBL = ang(-step, 0, 0),
			Tail = ang(sin(t * 2) * 0.06 + howl * 0.35, sin(t * (2 + 0)) * 0.18 + sin(t * 7) * 0.2 * s, 0),
			CrystalL = ang(0, 0, -howl * 0.35 - sin(t * 2) * 0.05), CrystalR = ang(0, 0, howl * 0.35 + sin(t * 2) * 0.05),
		}
	end,
}

---------------------------------------------------------------- Cyber Monkey: вертится, стучит перчаткой, включает гаджеты
CUSTOM.CyberMonkey = {
	body = function(t, s, k)
		local up = hold(k, 0.05, 0.2, 0.8, 0.97)
		return cf(0, abs(sin(t * 3)) * 0.14 * (1 - s) + abs(sin(t * 8)) * 0.45 * s + abs(sin(k * 25)) * 0.5 * up, 0) * ang(-0.16 * s, sin(t * 8) * 0.1 * s, sin(t * 3) * 0.03)
	end,
	limbs = function(t, s, k)
		local step = sin(t * 8) * s
		local up = hold(k, 0.05, 0.2, 0.8, 0.97)
		-- в покое раз в несколько секунд стучит кулаком по перчатке
		local tap = math.max(0, sin(t * 0.8) - 0.55) * 2.2 * (1 - s) * (1 - up)
		local hit = tap * (0.8 + sin(t * 14) * 0.2)
		return {
			Head = ang(sin(t * 3) * 0.05 + up * 0.18, sin(t * 0.9) * 0.3 * (1 - s) * (1 - up), sin(t * 1.5) * 0.08),
			HeadJaw = ang(-up * 0.35, 0, 0),
			ArmL = ang(step * 1.1 + hit * 1.1, 0, -up * 2.3 + hit * 0.5), ArmR = ang(-step * 1.1 + hit * 1.2, 0, up * 2.3 - hit * 0.6),
			LegL = ang(-step * 0.9, 0, -up * 0.2), LegR = ang(step * 0.9, 0, up * 0.2),
			Tail = ang(sin(t * 2.4) * 0.15 + up * 0.3, sin(t * 1.8) * 0.4 + step * 0.4, 0),
		}
	end,
}

---------------------------------------------------------------- Plasma Dragon: встал на дыбы, взревел, выдохнул плазму
CUSTOM.PlasmaDragon = {
	body = function(t, s, k)
		local rear = hold(k, 0.05, 0.28, 0.34, 0.44)
		local blow = hold(k, 0.36, 0.46, 0.78, 0.96)
		return cf(0, sin(t * 2) * 0.06 + abs(sin(t * 5)) * 0.16 * s + rear * 0.7, rear * 0.4 - blow * 0.3 + sin(k * 120) * 0.05 * blow)
			* ang(rear * 0.42 - blow * 0.08, 0, sin(t * 5) * 0.05 * s)
	end,
	limbs = function(t, s, k)
		local step = sin(t * 5) * 0.55 * s
		local rear = hold(k, 0.05, 0.28, 0.34, 0.44)
		local blow = hold(k, 0.36, 0.46, 0.78, 0.96)
		local wing = sin(t * 2) * 0.12 + sin(t * 5) * 0.12 * s + (rear + blow) * 0.55
		-- пламя рогов и хвоста дрожит
		local flick = ang(sin(t * 11) * 0.12, sin(t * 4) * 0.4, sin(t * 8.3) * 0.14)
		return {
			Head = ang(sin(t * 2) * 0.05 + rear * 0.35 - blow * 0.05, 0, 0), HeadJaw = ang(-(rear * 0.35 + blow * 0.6) - 0.05, 0, 0),
			HeadFlameL = flick, HeadFlameR = ang(sin(t * 10 + 1) * 0.12, sin(t * 4 + 2) * 0.4, sin(t * 9 + 1) * 0.14),
			LegFL = ang(step + rear * 0.9, 0, 0), LegBR = ang(step, 0, 0), LegFR = ang(-step + rear * 0.6, 0, 0), LegBL = ang(-step, 0, 0),
			WingL = ang(0, 0, -wing), WingR = ang(0, 0, wing),
			Tail = ang(sin(t * 2) * 0.08 + rear * 0.3, sin(t * 1.6) * 0.25 + sin(t * 5) * 0.15 * s, 0),
		}
	end,
}

---------------------------------------------------------------- Experiment Zero: парит, глаза плывут следом, рвёт пространство
CUSTOM.ExperimentZero = {
	body = function(t, s, k)
		local up = hold(k, 0.05, 0.3, 0.8, 0.98)
		local glitch = if up > 0.9 and math.floor(k * 40) % 5 == 0 then 0.25 else 0
		return cf(glitch, 0.35 + sin(t * 1.7) * 0.2 + abs(sin(t * 6)) * 0.2 * s + up * 1.6, 0) * ang(sin(t * 1.1) * 0.03 - 0.12 * s, sin(t * 0.8) * 0.08, sin(t * 1.3) * 0.05)
	end,
	limbs = function(t, s, k)
		local step = sin(t * 6) * 0.65 * s
		local up = hold(k, 0.05, 0.3, 0.8, 0.98)
		local spin = seg(k, 0.15, 0.85) * pi * 4
		local function eye(phase, side)
			return cf(side * up * 0.8 + sin(t * 0.9 + phase) * 0.2, sin(t * 1.6 + phase) * 0.35 + up * 0.6, cos(t * 0.9 + phase) * 0.25 + s * 0.5) * ang(0, sin(t * 0.7 + phase) * 0.35, sin(t + phase) * 0.12)
		end
		return {
			Head = ang(sin(t * 1.7) * 0.05 + up * 0.12, 0, sin(t * 1.1) * 0.05), HeadDrip = ang(sin(t * 2) * 0.07, 0, sin(t * 1.6) * 0.09),
			ArmL = ang(sin(t * 1.7) * 0.06 - step, 0, -0.06 - up * 1.25), ArmR = ang(-sin(t * 1.7) * 0.06 + step, 0, 0.06 + up * 1.25),
			LegL = ang(step - up * 0.15, 0, -up * 0.08), LegR = ang(-step + up * 0.25, 0, up * 0.08),
			FloatL = eye(0, -1), FloatR = eye(2.4, 1), Orbit = ang(0, t * 0.7 + spin, 0) * cf(0, sin(t * 1.3) * 0.25 + up * 0.5, 0),
			Core = ang(0, 0, t * 0.8 + spin),
		}
	end,
}

---------------------------------------------------------------- обычные виды
-- Движение тела: t — время с учётом скорости вида
local BODY: { [string]: (number) -> CFrame } = {
	squash = function(t) return cf(0, abs(sin(t * 2.4)) * 0.35, 0) * ang(0, 0, sin(t * 2.4) * 0.09) end,
	hop = function(t) return cf(0, math.max(0, sin(t * 4)) * 1.1, 0) * ang(-math.max(0, sin(t * 4)) * 0.16, 0, 0) end,
	scurry = function(t) return cf(sin(t * 1.3) * 0.7, abs(sin(t * 9)) * 0.08, cos(t * 0.9) * 0.35) * ang(0, cos(t * 1.3) * 0.35, 0) end,
	look = function(t) return cf(0, sin(t * 1.5) * 0.15, 0) * ang(sin(t * 0.9) * 0.12, math.clamp(sin(t * 0.8) * 1.6, -0.7, 0.7), 0) end,
	sway = function(t) return ang(0, sin(t * 0.7) * 0.2, sin(t * 1.8) * 0.13) end,
	stomp = function(t) return cf(0, abs(sin(t * 3)) * 0.28, 0) * ang(0, 0, sin(t * 3) * 0.1) end,
	float = function(t) return cf(sin(t * 0.8) * 0.25, 0.6 + sin(t * 1.7) * 0.5, 0) * ang(sin(t * 1.1) * 0.08, sin(t * 0.6) * 0.3, 0) end,
	flap = function(t) return cf(0, 0.7 + sin(t * 3) * 0.45, 0) * ang(sin(t * 1.5) * 0.08, 0, sin(t * 1.2) * 0.1) end,
	breathe = function(t) return cf(0, sin(t * 2) * 0.12, 0) * ang(sin(t * 2) * 0.05, sin(t * 0.7) * 0.25, 0) end,
	wobble = function(t) return cf(sin(t * 2.2) * 0.2, 0, 0) * ang(cos(t * 2.2) * 0.09, 0, -sin(t * 2.2) * 0.16) end,
	prowl = function(t) return cf(0, abs(sin(t * 4)) * 0.1, sin(t * 1) * 0.7) * ang(0, sin(t * 0.8) * 0.45, 0) end,
	bounce = function(t) return cf(0, abs(sin(t * 3.4)) * 0.6, 0) * ang(sin(t * 6.8) * 0.06, 0, sin(t * 3.4) * 0.07) end,
	slither = function(t) return cf(sin(t * 1.6) * 0.3, 0, 0) * ang(0, cos(t * 1.6) * 0.28, sin(t * 1.6) * 0.06) end,
	hover = function(t) return cf(0, 0.55 + sin(t * 2.1) * 0.35, 0) * ang(-0.06 + sin(t * 1.4) * 0.05, 0, cos(t * 1.7) * 0.07) end,
	spin = function(t) return cf(0, 0.3 + sin(t * 2) * 0.25, 0) * ang(0, t * 1.6, 0) end,
	glitch = function(t)
		local k = math.floor(t * 7)
		local jump = (k * 7919) % 11 == 0
		return cf(if jump then ((k * 31) % 5 - 2) * 0.22 else 0, sin(t * 2) * 0.12, 0) * ang(0, sin(t) * 0.25, if jump then 0.12 else 0)
	end,
}

local function limbPivot(name: string, c0: CFrame, neck: Vector3?): CFrame?
	if (name == "Head" or name == "HeadEye") and neck then
		return cf(neck)
	elseif name == "WingL" then
		return cf(-0.9, c0.Y, c0.Z)
	elseif name == "WingR" then
		return cf(0.9, c0.Y, c0.Z)
	elseif name == "Leg1" or name == "Leg2" then
		return cf(c0.X, c0.Y + 0.8, c0.Z)
	elseif name == "Tail" then
		return cf(c0.X * 0.5, c0.Y * 0.6, c0.Z * 0.5)
	elseif name == "Orbit" then
		return ID
	end
	return nil
end

-- Особое движение обычного вида: присел, взвился на дыбы, встряхнулся, приземлился
local function rise(k: number): (number, number, number)
	return hold(k, 0.02, 0.2, 0.24, 0.34), hold(k, 0.26, 0.42, 0.72, 0.9), hold(k, 0.42, 0.5, 0.66, 0.74)
end

local function plainBody(rig, t: number, s: number, k: number): CFrame
	local c = rig.plain(t)
	if s > 0.01 then
		-- на ходу: подскок на каждый шаг, наклон вперёд, перевалка
		c *= cf(0, abs(sin(t * 9)) * 0.16 * s, 0) * ang(-0.07 * s, sin(t * 9) * 0.05 * s, cos(t * 9) * 0.05 * s)
	end
	if k > 0 then
		local crouch, up, shake = rise(k)
		c = c:Lerp(ID, up) * cf(0, up * 0.75 - crouch * 0.18, up * 0.25) * ang(up * 0.32 - crouch * 0.14, sin(k * 90) * 0.07 * shake, sin(k * 110) * 0.05 * shake)
	end
	return c
end

-- phase сдвигает хвосты и щупальца друг относительно друга: колышутся волной, а не строем
local function limbMotion(kind: string, t: number, s: number, head: CFrame, k: number, phase: number): CFrame
	if kind == "Head" or kind == "HeadEye" then
		return head
	end
	local _, up, shake = 0, 0, 0
	if k > 0 then
		_, up, shake = rise(k)
	end
	if kind == "WingL" or kind == "WingR" then
		-- мах с быстрым опусканием; в особом движении крылья и руки взлетают вверх
		local w = t * 5 + shake * sin(k * 80) * 0.6
		local flap = (sin(w) + sin(w * 2) * 0.25) * 0.36 + up * 0.75
		local swing = sin(t * 9) * 0.35 * s
		return if kind == "WingL" then ang(swing, 0, -flap) else ang(-swing, 0, flap)
	elseif kind == "Leg1" or kind == "Leg2" then
		local leg = sin(t * 5) * 0.08 * (1 - s) + sin(t * 9) * 0.62 * s
		return ang((if kind == "Leg1" then leg else -leg) + up * 0.28, 0, 0)
	elseif kind == "Orbit" then
		return ang(0, t * 1.4 + seg(k, 0.2, 0.8) * pi * 4, 0) * cf(0, up * 0.5, 0)
	end
	return ang(sin(t * 2.3 + phase) * 0.12 + up * 0.18, 0, cos(t * 1.9 + phase) * 0.15 + sin(t * 9) * 0.1 * s + sin(k * 70) * 0.14 * shake)
end

---------------------------------------------------------------- применение
-- free = true: модель вне мира (ViewportFrame), сварка снимается и детали ставятся напрямую
function Poses.rig(model: Model, free: boolean?): any
	local root = (model :: any).Root :: BasePart
	local id = model:GetAttribute("SpeciesId") :: string
	local custom = CUSTOM[id]
	local neck = model:GetAttribute("Neck") :: Vector3?
	local rig = { root = root, custom = custom, plain = BODY[Specimens.byId[id].anim], free = free, neck = cf(neck or Vector3.zero), limbs = {}, scale = Vector3.one }
	for _, p in model:GetChildren() do
		local weld = p:FindFirstChild("Joint") :: any
		if weld then
			local own = p:GetAttribute("Pivot") :: Vector3?
			local c0 = weld.C0
			local pivot = if own then cf(own) else limbPivot(p.Name, c0, neck)
			if pivot or custom or free then
				table.insert(rig.limbs, {
					part = p, weld = weld, c0 = c0, kind = p.Name, pivot = pivot, size = (p :: any).Size, phase = if own then own.X * 1.7 + own.Z * 1.1 else 0,
					head = neck ~= nil and p.Name:sub(1, 4) == "Head", sub = p.Name:sub(1, 4) == "Head" and p.Name ~= "Head" and p.Name ~= "HeadEye",
				})
			end
			if free then
				weld:Destroy()
			end
		end
	end
	return rig
end

function Poses.body(rig, t: number, s: number, k: number): CFrame
	return if rig.custom then rig.custom.body(t, s, k) else plainBody(rig, t, s, k)
end

-- Растяжение тела. Обычная деталь только отъезжает; деталь оболочки сдвигается к своей грани
-- либо, если лежит посередине оси, удлиняется вдоль неё.
local function stretch(rig, l, scale: Vector3): CFrame
	local c = l.c0
	if l.kind ~= "Shell" then
		return cf(c.Position * scale) * c.Rotation
	end
	local grow = rig.custom.box * (scale - Vector3.one)
	local at = c.Position - rig.custom.middle
	local function axis(x: number, g: number): (number, number)
		if abs(x) < 0.01 then
			return x, g
		end
		return x + math.sign(x) * g / 2, 0
	end
	local x, gx = axis(at.X, grow.X)
	local y, gy = axis(at.Y, grow.Y)
	local z, gz = axis(at.Z, grow.Z)
	-- вклад каждой оси тела в размеры повёрнутой детали
	local i, j, k = c:VectorToObjectSpace(Vector3.xAxis), c:VectorToObjectSpace(Vector3.yAxis), c:VectorToObjectSpace(Vector3.zAxis)
	l.part.Size = l.size + i * i * gx + j * j * gy + k * k * gz
	return cf(rig.custom.middle * scale + v(x, y, z)) * c.Rotation
end

-- Ставит все части. Возвращает позу особых видов (в ней бывает closed — зажмуриться)
function Poses.apply(rig, t: number, s: number, k: number, head: CFrame): any
	local pose = rig.custom and rig.custom.limbs(t, s, k)
	local scale = pose and pose.scale or Vector3.one
	local resized = scale ~= rig.scale
	rig.scale = scale
	if k > 0 then
		-- во время особого движения голову ведёт поза; обычные виды запрокидывают её и рычат
		head = head:Lerp(ID, sin(k * pi))
		if not pose then
			local crouch, up, shake = rise(k)
			head *= ang(up * 0.3 - crouch * 0.25, 0, sin(k * 100) * 0.08 * shake)
		end
	end
	local headAt = pose and rig.neck * head * (pose.Head or ID) * rig.neck:Inverse()
	local base = rig.root.CFrame
	for _, l in rig.limbs do
		local c = l.c0
		if pose then
			local m = pose[l.kind]
			if l.head then
				if l.sub and l.pivot and m then
					c = l.pivot * m * l.pivot:Inverse() * c
				end
				c = headAt * c
			elseif l.pivot then
				c = l.pivot * (m or limbMotion(l.kind, t, s, ID, k, l.phase)) * l.pivot:Inverse() * c
			end
			if scale ~= Vector3.one or resized then
				-- тянется место детали, а поворот конечности остаётся поверх
				c = stretch(rig, l, scale) * l.c0:Inverse() * c
			end
		elseif l.pivot then
			c = l.pivot * limbMotion(l.kind, t, s, head, k, l.phase) * l.pivot:Inverse() * c
		end
		if rig.free then
			l.part.CFrame = base * c
		elseif l.pivot or resized or scale ~= Vector3.one then
			l.weld.C0 = c
		end
	end
	return pose
end

Poses.custom = CUSTOM

return Poses
