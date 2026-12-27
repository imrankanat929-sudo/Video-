--[[
	Всё, что игрок видит на существах: анимация, таблички, доступность кнопок.
	Сервер двигать модели не должен — это экономит сеть; движение считает каждый клиент сам.

	Слои движения: поза тела (BODY) + прогулка по платформе, прыжки и поворот к игроку (behave)
	+ голова, дыхание, моргание и конечности (animate) + особые способности (SpecimenFX).
]]
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local Shared = game:GetService("ReplicatedStorage").Shared
local Specimens = require(Shared.Config.Specimens)
local Rarities = require(Shared.Config.Rarities)
local Mutations = require(Shared.Config.Mutations)
local SpecimenModels = require(Shared.SpecimenModels)
local Formulas = require(Shared.Formulas)
local Format = require(Shared.Format)
local Abilities = require(Shared.Config.Abilities)
local FX = require(script.Parent.Parent.FX)
local SpecimenFX = require(script.Parent.Parent.SpecimenFX)
local State = require(script.Parent.Parent.State)
local Kit = require(script.Parent.Parent.UI.Kit)

local player = Players.LocalPlayer
local cf, ang = CFrame.new, CFrame.Angles
local sin, cos, abs = math.sin, math.cos, math.abs

local ROOT_RANGE, LIMB_RANGE = 150, 75
local FX_RANGE, FX_GAP = 60, 0.7 -- способности: дальность и пауза между любыми двумя (бережём телефоны)
local GREET_RANGE = 13

local SpecimenController = {}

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

type Entry = {
	model: Model, root: BasePart, origin: CFrame, carried: boolean, body: (number) -> CFrame, speed: number, phase: number,
	limbs: { { weld: Weld, c0: CFrame, kind: string, pivot: CFrame } }, hues: { BasePart }, born: number,
	eyes: { any }, chest: SpecialMesh?, aura: ParticleEmitter?, height: number, rarity: number, color: Color3, ability: string?, display: boolean,
	pos: Vector3, goal: Vector3?, yaw: number, yawGoal: number, roam: number, actUntil: number, greeted: boolean, landed: boolean,
	jumpAt: number, sinkAt: number, sinkDepth: number, blinkAt: number, closed: boolean, wideUntil: number, eyeScale: number, nextFx: number,
}
local entries: { [Model]: Entry } = {}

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
		return CFrame.identity
	end
	return nil
end

-- stride: 0 — стоит, 1 — идёт; head — готовый поворот головы
local function limbMotion(kind: string, t: number, stride: number, head: CFrame): CFrame
	if kind == "Head" or kind == "HeadEye" then
		return head
	end
	local leg = sin(t * (5 + stride * 4)) * (0.12 + stride * 0.5)
	if kind == "WingL" then
		return ang(0, 0, sin(t * 5) * 0.4)
	elseif kind == "WingR" then
		return ang(0, 0, -sin(t * 5) * 0.4)
	elseif kind == "Leg1" then
		return ang(leg, 0, 0)
	elseif kind == "Leg2" then
		return ang(-leg, 0, 0)
	elseif kind == "Orbit" then
		return ang(0, t * 1.4, 0)
	end
	return ang(sin(t * 2.3) * 0.1, 0, cos(t * 1.9) * 0.14)
end

local function billboard(model: Model, root: BasePart): any
	local id = model:GetAttribute("SpeciesId") :: string
	local trait = model:GetAttribute("Trait") :: string?
	local info = Specimens.byId[id]
	local own = model:GetAttribute("Owner") == player.UserId
	local b = Kit.make("BillboardGui", {
		Name = "Info", Adornee = root, Size = UDim2.fromScale(8, 3.4), StudsOffsetWorldSpace = Vector3.new(0, (model:GetAttribute("Height") or 4) + 2.6, 0),
		MaxDistance = 70, LightInfluence = 0,
	})
	local function line(text: string, y: number, h: number, color: Color3)
		return Kit.make("TextLabel", {
			BackgroundTransparency = 1, Font = Kit.FONT, Text = text, TextScaled = true, TextColor3 = color, Size = UDim2.fromScale(1, h), Position = UDim2.fromScale(0, y), Parent = b,
		}, { Kit.make("UIStroke", { Thickness = 2, Color = Kit.C.stroke }) })
	end
	line(SpecimenModels.displayName(id, trait), 0, 0.3, if trait then Mutations.traits[trait].color else Kit.C.white)
	line(info.rarity, 0.29, 0.2, Rarities[info.rarity].color)
	local income = line("", 0.49, 0.24, Kit.C.yellow)
	local function updateIncome()
		income.Text = "+" .. Format.money(model:GetAttribute("Income") or 0) .. "/s"
	end
	model:GetAttributeChangedSignal("Income"):Connect(updateIncome)
	updateIncome()
	local price = model:GetAttribute("Price")
	if price then
		line(Format.money(price), 0.73, 0.27, Kit.C.green)
	elseif own then
		local stored = line("", 0.73, 0.27, Color3.fromRGB(110, 255, 130))
		local function updateStored()
			stored.Text = Format.money(model:GetAttribute("Stored") or 0)
		end
		model:GetAttributeChangedSignal("Stored"):Connect(updateStored)
		updateStored()
	end
	b.Parent = root
	return b
end

-- Свою кнопку STEAL прячем, у чужих ставим длительность с учётом улучшения
local function updatePrompt(model: Model)
	local root = model.PrimaryPart
	local prompt = root and root:FindFirstChild("StealPrompt") :: ProximityPrompt?
	if prompt then
		prompt.Enabled = model:GetAttribute("Owner") ~= player.UserId
		prompt.HoldDuration = Formulas.stealHold(State.data.upgrades.Hands)
	end
end

-- Сияние редкости: чем реже, тем гуще. Включается только вблизи
local function rarityAura(root: BasePart, order: number, color: Color3): ParticleEmitter?
	if order < 4 then
		return nil
	end
	local e = Instance.new("ParticleEmitter")
	e.Name = "RarityFx"
	e.Color = ColorSequence.new(color)
	e.LightEmission = 0.8
	e.Rate = 2 + (order - 4) * 2
	e.Lifetime = NumberRange.new(1.2, 2)
	e.Speed = NumberRange.new(1.5, 3)
	e.SpreadAngle = Vector2.new(50, 50)
	e.Size = FX.fade(0.4, 0)
	e.Enabled = false
	e.Parent = root
	return e
end

local function add(instance: Instance)
	local model = instance :: Model
	if entries[model] or not model:IsDescendantOf(workspace) then
		return
	end
	-- модель может прийти раньше своих деталей
	local root = model:WaitForChild("Root", 10) :: BasePart?
	if not root or not model.Parent then
		return
	end
	local info = Specimens.byId[model:GetAttribute("SpeciesId") :: string]
	local carried = model:GetAttribute("Carried") == true
	local display = model:HasTag("Display") -- витрина на карте: без таблички и прогулок
	local order, color = Rarities[info.rarity].order, Rarities[info.rarity].color
	local trait = model:GetAttribute("Trait")
	if trait then
		color = Mutations.traits[trait].color
	end
	local height = model:GetAttribute("Height") or 4
	local now = os.clock()
	local entry: Entry = {
		model = model, root = root, origin = root.CFrame, carried = carried, body = BODY[info.anim], speed = info.speed,
		phase = (root.Position.X * 0.37 + root.Position.Z * 0.73) % 10, limbs = {}, hues = {}, born = if display then 0 else now,
		eyes = {}, height = height, rarity = order, color = color, ability = Abilities[info.id], display = display,
		aura = if carried or display then nil else rarityAura(root, order, color),
		pos = Vector3.zero, yaw = 0, yawGoal = 0, roam = if display then 0 else math.clamp(2.6 - height * 0.2, 0.7, 1.7), actUntil = now + 1 + math.random() * 3, greeted = false, landed = display,
		jumpAt = 0, sinkAt = 0, sinkDepth = 0, blinkAt = now + math.random() * 4, closed = false, wideUntil = 0, eyeScale = 1, nextFx = now + 4 + math.random() * 10,
	}
	local neck = model:GetAttribute("Neck") :: Vector3?
	local volume = 0
	for _, p in model:GetChildren() do
		if p:IsA("BasePart") and p ~= root then
			local weld = p:FindFirstChild("Joint") :: Weld?
			local pivot = weld and limbPivot(p.Name, weld.C0, neck)
			if weld and pivot then
				table.insert(entry.limbs, { weld = weld, c0 = weld.C0, kind = p.Name, pivot = pivot })
			end
			local mesh = p:FindFirstChildOfClass("SpecialMesh")
			if p.Name == "Eye" or p.Name == "HeadEye" then
				table.insert(entry.eyes, mesh or p)
			elseif mesh and p.Name == "Part" and p.Size.X * p.Size.Y * p.Size.Z > volume then
				volume = p.Size.X * p.Size.Y * p.Size.Z
				entry.chest = mesh
			end
			if p:GetAttribute("Hue") then
				table.insert(entry.hues, p)
			end
		end
	end
	entries[model] = entry
	if carried then
		-- неоновый след за украденным
		local a, b, trail = Instance.new("Attachment"), Instance.new("Attachment"), Instance.new("Trail")
		a.Position, b.Position = Vector3.new(-1, 0, 0), Vector3.new(1, 0, 0)
		a.Parent, b.Parent = root, root
		trail.Attachment0, trail.Attachment1 = a, b
		trail.Color = ColorSequence.new(color)
		trail.LightEmission = 0.8
		trail.Lifetime = 0.7
		trail.Transparency = FX.fade(0.2, 1)
		trail.Parent = root
	elseif not display then
		billboard(model, root)
		updatePrompt(model)
	end
end

local function wrap(a: number): number
	return (a + math.pi) % (math.pi * 2) - math.pi
end

-- Чем существо занято: приветствует игрока, гуляет, прыгает, показывает способность
local lastFx = 0
local function behave(e: Entry, now: number, dt: number, me: Vector3?, distance: number): number
	local toMe = me and e.origin:PointToObjectSpace(me) - e.pos
	local close = toMe ~= nil and toMe.Magnitude < GREET_RANGE
	if close and toMe then
		if not e.greeted then
			e.greeted = true
			e.jumpAt = now
			e.wideUntil = now + 0.8
		end
		e.goal = nil
		if e.display then
			e.yawGoal = 0
		else
			e.yawGoal = math.atan2(-toMe.X, -toMe.Z)
		end
	elseif toMe and toMe.Magnitude > GREET_RANGE + 6 then
		e.greeted = false
	end

	if e.ability and now > e.nextFx then
		e.nextFx = now + 9 + math.random() * 9
		if distance < FX_RANGE and now - lastFx > FX_GAP and not e.display then
			lastFx = now
			SpecimenFX.play(e.ability, e, e.color)
		end
	elseif now > e.actUntil and not close then
		local roll = math.random()
		e.actUntil = now + 2 + math.random() * 3
		if roll < 0.55 and e.roam > 0 then
			local a = math.random() * math.pi * 2
			e.goal = Vector3.new(cos(a), 0, sin(a)) * e.roam * math.random()
		elseif roll < 0.75 then
			e.jumpAt = now
		else
			e.yawGoal = if e.display then 0 else (math.random() - 0.5) * 2
		end
	end

	local stride = 0
	if e.goal then
		local d = e.goal - e.pos
		local step = 1.5 * dt
		if d.Magnitude <= step then
			e.pos = e.goal
			e.goal = nil
		else
			e.pos += d.Unit * step
			e.yawGoal = math.atan2(-d.X, -d.Z)
			stride = 1
		end
	end
	e.yaw = wrap(e.yaw + wrap(e.yawGoal - e.yaw) * math.min(1, dt * 6))
	return stride
end

local function setEyes(e: Entry, scale: number)
	if e.eyeScale == scale then
		return
	end
	e.eyeScale = scale
	for _, eye in e.eyes do
		if eye:IsA("SpecialMesh") then
			eye.Scale = if scale < 1 then Vector3.new(1, scale, 1) else Vector3.new(scale, scale, 1)
		else
			eye.LocalTransparencyModifier = if scale < 1 then 1 else 0
		end
	end
end

-- Голова, глаза, дыхание, лапы
local function animate(e: Entry, now: number, t: number, stride: number, me: Vector3?)
	local pitch, yaw = sin(t * 1.3) * 0.07, sin(t * 0.7) * 0.32
	if me and e.greeted then
		local p = (e.root.CFrame * cf(0, e.height * 0.7, 0)):PointToObjectSpace(me)
		yaw = math.clamp(math.atan2(-p.X, -p.Z), -0.8, 0.8)
		pitch = math.clamp(math.atan2(p.Y, Vector2.new(p.X, p.Z).Magnitude), -0.35, 0.35)
	end
	local head = ang(0, yaw, 0) * ang(pitch, 0, sin(t * 0.9) * 0.05)
	for _, l in e.limbs do
		l.weld.C0 = l.pivot * limbMotion(l.kind, t, stride, head) * l.pivot:Inverse() * l.c0
	end
	if now > e.blinkAt then
		e.closed = not e.closed
		e.blinkAt = now + (if e.closed then 0.13 else 2 + math.random() * 4)
	end
	setEyes(e, if e.closed then 0.12 elseif now < e.wideUntil then 1.28 else 1)
	if e.chest then
		local k = sin(t * 2.2) * 0.03
		e.chest.Scale = Vector3.new(1 + k, 1 - k * 0.6, 1 + k)
	end
	for _, p in e.hues do
		p.Color = Color3.fromHSV(((p:GetAttribute("Hue") :: number) + now * 0.25) % 1, 0.75, 1)
	end
end

local frame = 0
local lastStep = 0
function SpecimenController.step()
	frame += 1
	local camera = workspace.CurrentCamera
	if not camera then
		return
	end
	local eye = camera.CFrame.Position
	local now = os.clock()
	local dt = math.clamp(now - lastStep, 0, 0.1)
	lastStep = now
	local character = player.Character
	local mine = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	local me = mine and mine.Position
	for _, e in entries do
		local position = if e.carried then e.root.Position else e.origin.Position
		local distance = (position - eye).Magnitude
		if e.aura and frame % 15 == 0 then
			e.aura.Enabled = distance < LIMB_RANGE
		end
		if distance > ROOT_RANGE then
			continue
		end
		local t = now * e.speed + e.phase
		local stride = 0
		if not e.carried then
			local lift = 0
			-- новое существо «падает» на платформу
			local age = now - e.born
			if age < 0.45 then
				lift = (1 - age / 0.45) ^ 2 * 7
			else
				if not e.landed then
					e.landed = true
					local at = e.origin.Position + Vector3.new(0, 0.15, 0)
					-- при входе в игру модели приходят пачкой: эффект только у тех, что появились рядом с игроком
					if me and (me - at).Magnitude < 90 and State.loaded then
						FX.ring(at, e.color, 9)
						if e.rarity >= 4 then
							FX.beam(at, e.color, 14 + e.rarity * 4, 1 + e.rarity * 0.4)
						end
					end
				end
				if distance < LIMB_RANGE then
					stride = behave(e, now, dt, me, distance)
				end
			end
			local pitch = 0
			local jump = (now - e.jumpAt) / 0.5
			if jump < 1 then
				lift += sin(jump * math.pi) * 1.7
				pitch = cos(jump * math.pi) * 0.14
			end
			local sink = (now - e.sinkAt) / 1.1
			if sink < 1 then
				lift -= sin(sink * math.pi) * e.sinkDepth
			end
			e.root.CFrame = e.origin * cf(e.pos.X, lift, e.pos.Z) * ang(0, e.yaw, 0) * ang(pitch, 0, 0) * e.body(t)
		end
		-- мелкие движения через кадр: на телефоне это заметно дешевле
		if distance < LIMB_RANGE and frame % 2 == 0 then
			animate(e, now, t, stride, me)
		end
	end
end

-- Щит своей базы не должен мешать хозяину; кнопки чужих баз не показываем
local function watchBase(base: Instance)
	local shield = base:WaitForChild("Shield") :: BasePart
	local function update()
		local own = base:GetAttribute("Owner") == player.UserId
		if own then
			shield.CanCollide = false
		end
		(base :: any).ShieldConsole.ShieldPrompt.Enabled = own
		for _, pad in (base :: any).Pads:GetChildren() do
			local prompt = pad.Top.UnlockPrompt
			if not own and prompt.Enabled then
				prompt.Enabled = false
			end
		end
	end
	shield:GetPropertyChangedSignal("CanCollide"):Connect(update)
	base:GetAttributeChangedSignal("Owner"):Connect(update)
	for _, pad in (base :: any).Pads:GetChildren() do
		pad.Top.UnlockPrompt:GetPropertyChangedSignal("Enabled"):Connect(update)
	end
	update()
end

function SpecimenController.start()
	for _, tag in { "Specimen", "Display" } do
		CollectionService:GetInstanceAddedSignal(tag):Connect(add)
		CollectionService:GetInstanceRemovedSignal(tag):Connect(function(model)
			entries[model :: Model] = nil
		end)
		for _, model in CollectionService:GetTagged(tag) do
			task.spawn(add, model)
		end
	end
	for _, base in CollectionService:GetTagged("Base") do
		task.spawn(watchBase, base)
	end
	State.onChange(function()
		for model in entries do
			updatePrompt(model)
		end
	end)
	RunService.RenderStepped:Connect(SpecimenController.step)
end

return SpecimenController
