--[[
	Всё, что игрок видит на существах: анимация, таблички, доступность кнопок.
	Сервер двигать модели не должен — это экономит сеть; движение считает каждый клиент сам.

	Слои движения: поза тела (Poses.body) + прогулка по платформе, прыжки и поворот к игроку (behave)
	+ голова, дыхание, моргание и конечности (animate, позы — shared/SpecimenPoses) + особые способности (SpecimenFX).
]]
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local Shared = game:GetService("ReplicatedStorage").Shared
local Specimens = require(Shared.Config.Specimens)
local Rarities = require(Shared.Config.Rarities)
local Mutations = require(Shared.Config.Mutations)
local SpecimenModels = require(Shared.SpecimenModels)
local Poses = require(Shared.SpecimenPoses)
local Formulas = require(Shared.Formulas)
local Format = require(Shared.Format)
local Abilities = require(Shared.Config.Abilities)
local FX = require(script.Parent.Parent.FX)
local SpecimenFX = require(script.Parent.Parent.SpecimenFX)
local Sounds = require(script.Parent.Parent.Sounds)
local State = require(script.Parent.Parent.State)
local Kit = require(script.Parent.Parent.UI.Kit)
local Quality = require(script.Parent.QualityController)
local Remotes = require(Shared.Remotes)

local player = Players.LocalPlayer
local cf, ang = CFrame.new, CFrame.Angles
local sin, cos = math.sin, math.cos

local BEHIND = 30 -- всё, что дальше и за спиной камеры, не двигаем
local FX_RANGE, FX_GAP = 60, 0.7 -- способности: дальность и пауза между любыми двумя (бережём телефоны)
local GREET_RANGE = 13
local SMALL = 0.8 -- детали меньше этого вдали не видны, и мы их не рисуем

local SpecimenController = {}

type Entry = {
	model: Model, root: BasePart, origin: CFrame, carried: boolean, speed: number, phase: number,
	rig: any, stride: number, actAt: number, actTime: number, hues: { BasePart }, born: number,
	eyes: { any }, chest: SpecialMesh?, aura: ParticleEmitter?, height: number, rarity: number, color: Color3, ability: string?, display: boolean,
	pos: Vector3, goal: Vector3?, yaw: number, yawGoal: number, roam: number, actUntil: number, greeted: boolean, landed: boolean,
	guard: CFrame?, -- место будки, если это сторожевой пёс
	jumpAt: number, sinkAt: number, sinkDepth: number, blinkAt: number, closed: boolean, wideUntil: number, eyeScale: number, nextFx: number,
	small: { BasePart }, tiny: boolean, -- мелкие детали и спрятаны ли они сейчас
}
local entries: { [Model]: Entry } = {}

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
		model = model, root = root, origin = root.CFrame, carried = carried, speed = info.speed,
		phase = (root.Position.X * 0.37 + root.Position.Z * 0.73) % 10, rig = Poses.rig(model), stride = 0, actAt = 0, actTime = 1, hues = {}, born = if display then 0 else now,
		eyes = {}, height = height, rarity = order, color = color, ability = Abilities[info.id], display = display,
		aura = if carried or display then nil else rarityAura(root, order, color),
		guard = if model.Name == "GuardDog" then root.CFrame else nil,
		pos = Vector3.zero, yaw = 0, yawGoal = 0, roam = if display then 0 else math.clamp(2.6 - height * 0.2, 0.7, 1.7), actUntil = now + 1 + math.random() * 3, greeted = false, landed = display,
		jumpAt = 0, sinkAt = 0, sinkDepth = 0, blinkAt = now + math.random() * 4, closed = false, wideUntil = 0, eyeScale = 1, nextFx = now + 4 + math.random() * 10,
		small = {}, tiny = false,
	}
	local volume = 0
	for _, p in model:GetChildren() do
		if p:IsA("BasePart") and p ~= root then
			local mesh = p:FindFirstChildOfClass("SpecialMesh")
			if p.Name == "Eye" or p.Name == "HeadEye" then
				table.insert(entry.eyes, mesh or p)
			elseif mesh and not entry.rig.custom and p.Name == "Part" and p.Size.X * p.Size.Y * p.Size.Z > volume then
				volume = p.Size.X * p.Size.Y * p.Size.Z
				entry.chest = mesh
			end
			if math.max(p.Size.X, p.Size.Y, p.Size.Z) < SMALL then
				table.insert(entry.small, p)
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
local lastFx, lastVoice = 0, 0
local function behave(e: Entry, now: number, dt: number, me: Vector3?, distance: number): number
	local toMe = me and e.origin:PointToObjectSpace(me) - e.pos
	local close = toMe ~= nil and toMe.Magnitude < GREET_RANGE
	if close and toMe then
		if not e.greeted then
			e.greeted = true
			e.jumpAt = now
			e.wideUntil = now + 0.8
			if not e.display and now - lastVoice > 1.2 then
				lastVoice = now
				Sounds.at(Sounds.voice(e.model:GetAttribute("SpeciesId") :: string), e.root.Position)
			end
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
			Sounds.at(e.ability, e.root.Position)
		end
	elseif now > e.actUntil and now > e.actAt + e.actTime and not close then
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
local function animate(e: Entry, now: number, t: number, stride: number, k: number, me: Vector3?)
	local pitch, yaw = sin(t * 1.3) * 0.07, sin(t * 0.7) * 0.32
	if me and e.greeted then
		local p = (e.root.CFrame * cf(0, e.height * 0.7, 0)):PointToObjectSpace(me)
		yaw = math.clamp(math.atan2(-p.X, -p.Z), -0.8, 0.8)
		pitch = math.clamp(math.atan2(p.Y, Vector2.new(p.X, p.Z).Magnitude), -0.35, 0.35)
	end
	local head = ang(0, yaw, 0) * ang(pitch, 0, sin(t * 0.9) * 0.05)
	local pose = Poses.apply(e.rig, t, if e.rig.custom then e.stride else stride, k, head)
	if now > e.blinkAt then
		e.closed = not e.closed
		e.blinkAt = now + (if e.closed then 0.13 else 2 + math.random() * 4)
	end
	setEyes(e, if e.closed or (pose and pose.closed) then 0.12 elseif now < e.wideUntil then 1.28 else 1)
	if e.chest then
		local puff = sin(t * 2.2) * 0.03
		e.chest.Scale = Vector3.new(1 + puff, 1 - puff * 0.6, 1 + puff)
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
	local eye, look = camera.CFrame.Position, camera.CFrame.LookVector
	local rootRange, limbRange, smallRange = Quality.ROOT[Quality.level], Quality.LIMB[Quality.level], Quality.SMALL[Quality.level]
	local now = os.clock()
	local dt = math.clamp(now - lastStep, 0, 0.1)
	lastStep = now
	local character = player.Character
	local mine = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	local me = mine and mine.Position
	local index = 0
	for _, e in entries do
		index += 1
		-- сторожевой пёс: сервер шлёт точку, сюда добегаем плавно
		if e.guard then
			local follow = e.model:GetAttribute("Follow") :: CFrame?
			e.origin = e.origin:Lerp(follow or e.guard, math.min(1, dt * 10))
		end
		local position = if e.carried then e.root.Position else e.origin.Position
		local distance = (position - eye).Magnitude
		if e.aura and frame % 15 == 0 then
			e.aura.Enabled = distance < limbRange
		end
		-- запас в 10 стадов, чтобы на границе не мигало
		local tiny = distance > (if e.tiny then smallRange - 10 else smallRange)
		if tiny ~= e.tiny then
			e.tiny = tiny
			for _, p in e.small do
				p.LocalTransparencyModifier = if tiny then 1 else 0
			end
		end
		if distance > rootRange then
			continue
		end
		if now - e.born > 1 and not e.carried then
			-- за спиной не видно вовсе, а вдали хватает 15 кадров в секунду; модели чередуются, чтобы не было рывков
			if (distance > BEHIND and (position - eye):Dot(look) < 0) or (distance > limbRange and (frame + index) % 4 ~= 0) then
				continue
			end
		end
		local t = now * e.speed + e.phase
		local stride = 0
		local k = (now - e.actAt) / e.actTime
		if k >= 1 then
			k = 0
		end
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
				if distance < limbRange then
					stride = behave(e, now, dt, me, distance)
					if e.guard and e.model:GetAttribute("Follow") then
						stride, e.yaw = 1, 0
					end
				end
			end
			e.stride += (stride - e.stride) * math.min(1, dt * 8) -- шаг разгоняется и гаснет плавно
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
			e.root.CFrame = e.origin * cf(e.pos.X, lift, e.pos.Z) * ang(0, e.yaw, 0) * ang(pitch, 0, 0) * Poses.body(e.rig, t, e.stride, k)
		end
		-- мелкие движения через кадр: на телефоне это заметно дешевле
		if distance < limbRange and frame % 2 == 0 then
			animate(e, now, t, stride, k, me)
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
	-- накопленные деньги приходят одним списком; пишем их в атрибуты только у себя
	Remotes.event("Stored").OnClientEvent:Connect(function(list)
		local stored = {}
		for _, item in list do
			stored[item[1]] = item[2]
		end
		for model in entries do
			local value = model:GetAttribute("Owner") == player.UserId and stored[model:GetAttribute("Uid")]
			if value then
				model:SetAttribute("Stored", value)
			end
		end
	end)
	RunService.RenderStepped:Connect(SpecimenController.step)
end

return SpecimenController
