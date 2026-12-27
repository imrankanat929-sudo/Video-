-- Реакция на события сервера: деньги, покупки, тревога, оглушение, rebirth.
local Players = game:GetService("Players")
local Shared = game:GetService("ReplicatedStorage").Shared
local Remotes = require(Shared.Remotes)
local Specimens = require(Shared.Config.Specimens)
local Rarities = require(Shared.Config.Rarities)
local Format = require(Shared.Format)
local Events = require(Shared.Config.Events)
local Abilities = require(Shared.Config.Abilities)
local Eggs = require(Shared.Config.Eggs)
local EggModel = require(Shared.EggModel)
local SpecimenModels = require(Shared.SpecimenModels)
local Poses = require(Shared.SpecimenPoses)
local FX = require(script.Parent.Parent.FX)
local Sounds = require(script.Parent.Parent.Sounds)
local Kit = require(script.Parent.Parent.UI.Kit)
local Reveal = require(script.Parent.Parent.UI.Reveal)
local Notifications = require(script.Parent.NotificationController)

local C = Kit.C
local player = Players.LocalPlayer

local EffectsController = {}

local function root(): BasePart?
	local character = player.Character
	return character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
end

local function burst(color: Color3, count: number)
	local r = root()
	if not r then
		return
	end
	local a = Instance.new("Attachment")
	a.Parent = r
	local e = Instance.new("ParticleEmitter")
	e.Color = ColorSequence.new(color)
	e.LightEmission = 0.6
	e.Speed = NumberRange.new(10, 18)
	e.SpreadAngle = Vector2.new(180, 180)
	e.Lifetime = NumberRange.new(0.5, 1)
	e.Drag = 3
	e.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.9), NumberSequenceKeypoint.new(1, 0) })
	e.Rate = 0
	e.Parent = a
	e:Emit(count)
	task.delay(1.5, a.Destroy, a)
end

-- Цветная вспышка по краям экрана
local function flash(color: Color3, times: number)
	local f = Kit.make("Frame", { Size = UDim2.new(1, 0, 1, 120), Position = UDim2.fromOffset(0, -60), BackgroundColor3 = color, BackgroundTransparency = 1, ZIndex = 40, Active = false, Parent = Kit.gui() })
	task.spawn(function()
		for _ = 1, times do
			Kit.tween(f, 0.18, { BackgroundTransparency = 0.7 })
			task.wait(0.2)
			Kit.tween(f, 0.25, { BackgroundTransparency = 1 })
			task.wait(0.28)
		end
		f:Destroy()
	end)
end

local function popup(text: string, color: Color3)
	local label = Kit.text({ Text = text, TextColor3 = color, TextSize = 40, Stroke = 4, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0.5, math.random(-60, 60), 0.62, 0), Size = UDim2.fromOffset(320, 50), ZIndex = 30, Parent = Kit.gui() })
	Kit.tween(label, 0.9, { Position = label.Position - UDim2.fromScale(0, 0.16) })
	task.delay(0.6, function()
		Kit.tween(label, 0.3, { TextTransparency = 1 })
		local stroke = label:FindFirstChildOfClass("UIStroke")
		if stroke then
			Kit.tween(stroke, 0.3, { Transparency = 1 })
		end
	end)
	task.delay(1, label.Destroy, label)
end

local function feet(): Vector3?
	local r = root()
	return r and r.Position - Vector3.new(0, 2.8, 0)
end

local function rarity(id: string)
	return Rarities[Specimens.byId[id].rarity]
end

-- Луч энергии: светящийся цилиндр между точками
local function energy(a: Vector3, b: Vector3, color: Color3, time: number)
	local d = (b - a).Magnitude
	for i, w in { 1.1, 0.4 } do
		local p = FX.part(Vector3.new(w, w, d), CFrame.lookAt((a + b) / 2, b), if i == 1 then color else C.white, time + 0.1)
		p.Transparency = if i == 1 then 0.4 else 0
		FX.tween(p, time, { Transparency = 1, Size = Vector3.new(0.05, 0.05, d) })
	end
end

-- Вылупление над гнездом: яйцо-двойник качается, лопается, существо показывает своё движение и исчезает.
-- Одновременно не больше двух, чтобы толпа у гнезда не тормозила телефоны.
local hatching = 0
local HATCH_EGG = 3.4
local function hatch(p: any, at: Vector3)
	local r = rarity(p.id)
	if hatching >= 2 then
		FX.burst(at, r.color, 20, 14)
		return
	end
	hatching += 1
	local config = Eggs.byId[p.egg]
	local toCamera = (workspace.CurrentCamera.CFrame.Position - at) * Vector3.new(1, 0, 1)
	local floor = if toCamera.Magnitude > 1 then CFrame.lookAt(at, at + toCamera) else CFrame.new(at)
	local shell = EggModel.build(config, HATCH_EGG)
	local cracks = EggModel.cracks(shell, HATCH_EGG, r.color)
	FX.adopt(shell, 3)
	local step = 0
	FX.during(1.3, function(k)
		EggModel.tilt(shell, floor, HATCH_EGG, math.sin(k * 26) * 0.24 * k, 0, math.sin(math.min(1, k * 4) * math.pi) * 1.2)
		local upto = math.floor(k * #cracks)
		if upto - step >= 5 then
			Sounds.at("crack", at)
			for i = step + 1, upto do
				cracks[i].Transparency = 0
			end
			step = upto
		end
	end)
	shell:Destroy()
	local shards = EggModel.shards(config, HATCH_EGG, FX.folder())
	for _, s in shards do
		FX.adopt(s.part, 3)
	end
	Sounds.at("burst", at)
	FX.burst(at + Vector3.new(0, 1.5, 0), r.color, 26, 16)
	FX.ring(at, r.color, 14, 0.7)
	if r.order >= 4 then
		FX.beam(at, r.color, 20 + r.order * 5, 4, 1.2)
	end
	local model = SpecimenModels.build(p.id)
	local rig = Poses.rig(model)
	local ability = Abilities[p.id]
	FX.adopt(model, 6)
	rig.root.CFrame = floor
	Sounds.at(ability or "hello", at)
	FX.during(3.4, function(k)
		local t = k * 3.4
		EggModel.fly(shards, math.min(t, 0.8), floor, HATCH_EGG)
		local special = math.clamp((t - 0.4) / 2.3, 0, 1)
		if special == 1 then
			special = 0
		end
		local lift = math.sin(math.min(1, t / 0.5) * math.pi) * 2
		rig.root.CFrame = floor * CFrame.new(0, lift, 0) * Poses.body(rig, t, 0, special)
		Poses.apply(rig, t, 0, special, CFrame.identity)
		-- под конец растворяется
		if k > 0.85 then
			for _, d in model:GetChildren() do
				if d:IsA("BasePart") then
					d.LocalTransparencyModifier = (k - 0.85) / 0.15
				end
			end
		end
	end)
	model:Destroy()
	hatching -= 1
end

local handlers: { [string]: (any) -> () } = {
	Collect = function(p)
		Sounds.play("coin")
		popup("+" .. Format.money(p.amount), Color3.fromRGB(110, 255, 130))
		burst(Color3.fromRGB(255, 215, 70), 14)
		local at = feet()
		if at then
			FX.ring(at, C.green, 12, 0.5)
		end
	end,
	Purchase = function(p)
		Sounds.play("buy")
		local r = rarity(p.id)
		burst(r.color, 30)
		local at = feet()
		if at then
			FX.ring(at, r.color, 8 + r.order * 2, 0.6)
			if r.order >= 3 then
				FX.beam(at, r.color, 10 + r.order * 5, 1 + r.order * 0.4, 0.9)
			end
		end
	end,
	Discover = function(p)
		-- при открытии яйца и мутации «NEW!» покажет сама сцена
		task.delay(0.3, function()
			while Reveal.playing do
				task.wait(0.2)
			end
			Notifications.show(`📖 New in your Index: {Specimens.byId[p.id].name}! +1% income`, "info")
		end)
	end,
	Stunned = function(p)
		Sounds.play("hit")
		flash(C.white, 1)
		local r = root()
		if r then
			local away = (r.Position - p.from) * Vector3.new(1, 0, 1)
			local dir = if away.Magnitude > 0.1 then away.Unit else -r.CFrame.LookVector
			r.AssemblyLinearVelocity = dir * 45 + Vector3.new(0, 32, 0)
		end
	end,
	Alarm = function()
		Sounds.play("alarm")
		flash(C.red, 4)
	end,
	StealSuccess = function(p)
		Sounds.play("stolen")
		popup("STOLEN!", C.yellow)
		burst(Rarities[Specimens.byId[p.id].rarity].color, 50)
	end,
	Shield = function(p)
		local r = root()
		if r and (r.Position - p.position).Magnitude < 60 then
			Sounds.play("shield")
		end
		if FX.near(p.position, 160) then
			FX.ring(p.position, Color3.fromRGB(110, 235, 255), 70, 0.9)
		end
	end,
	Quest = function(p)
		Sounds.play("quest")
		popup("+" .. Format.money(p.amount), C.yellow)
		burst(C.orange, 40)
	end,
	Crystal = function(p)
		Sounds.play("crystal")
		popup("+" .. Format.money(p.amount), Color3.fromRGB(120, 235, 255))
		FX.burst(p.position, Color3.fromRGB(90, 225, 255), 18)
	end,
	EventStart = function(p)
		local e = Events.byId[p.id]
		Sounds.play("event")
		flash(e.color, 2)
		local zone = (workspace :: any).Map.EventZone.Center.Position
		if FX.near(zone, 260) then
			FX.beam(zone, e.color, 90, 12, 2)
			FX.ring(zone, e.color, 84, 1.4)
		end
	end,
	-- яйцо открыли — над гнездом вылупляется существо; видят все рядом
	Hatch = function(p)
		local map = (workspace :: any).Map
		local egg
		for _, place in { "Eggs", "SecretLab", "Moon", "Winter" } do
			local folder = map:FindFirstChild(place)
			egg = egg or (folder and folder:FindFirstChild(p.egg .. "Egg"))
		end
		if egg and FX.near(egg.Shell.Position, 120) then
			hatch(p, egg.Shell.Position + Vector3.new(0, egg.Shell.Size.Y / 2 + 0.5, 0))
		end
	end,
	-- мутация: лучи из входных капсул в среднюю
	LabWork = function()
		local lab = (workspace :: any).Map.MutationLab
		local out = lab.PodOutput.Position
		if FX.near(out, 130) then
			Sounds.at("lab", out)
			for _, pod in lab:GetChildren() do
				if pod.Name == "PodInput" then
					energy(pod.Position, out, C.purple, 1.2)
					FX.bolt(pod.Position + Vector3.new(0, 4, 0), out + Vector3.new(0, 4, 0), Color3.fromRGB(110, 235, 255), 0.25)
				end
			end
			FX.flash(out, C.purple, 30, 1)
		end
	end,
	LabDone = function(p)
		local out = (workspace :: any).Map.MutationLab.PodOutput.Position
		if FX.near(out, 130) then
			local r = rarity(p.id)
			FX.beam(out - Vector3.new(0, 5, 0), r.color, 34, 7, 1.4)
			FX.burst(out + Vector3.new(0, 7, 0), r.color, 34, 18)
		end
	end,
	Rebirth = function()
		Sounds.play("rebirth")
		flash(C.pink, 2)
		popup("REBIRTH!", C.pink)
		burst(C.pink, 80)
		local at = feet()
		if at then
			FX.beam(at, C.pink, 70, 9, 1.6)
			for i = 0, 2 do
				task.delay(i * 0.25, FX.ring, at, if i == 1 then C.yellow else C.pink, 26, 0.9)
			end
		end
	end,
	Hook = function(p)
		if FX.near(p.from, 120) then
			energy(p.from, p.to, C.teal, 0.5)
			FX.ring(p.to - Vector3.new(0, 2.8, 0), C.teal, 9, 0.4)
			Sounds.at("swing", p.to)
		end
	end,
	BossSpawn = function(p)
		if FX.near(p.position, 260) then
			FX.beam(p.position, C.red, 80, 14, 2)
			FX.ring(p.position, C.red, 60, 1.4)
			Sounds.at("quake", p.position)
		end
	end,
	BossHit = function(p)
		if FX.near(p.position, 90) then
			FX.burst(p.position, C.yellow, 10, 16)
			Sounds.at("hit", p.position)
		end
	end,
	-- круг на земле заполняется, пока босс замахивается: успей отбежать или подпрыгнуть
	BossSlam = function(p)
		if not FX.near(p.position, 200) then
			return
		end
		local floor = CFrame.new(p.position + Vector3.new(0, 0.3, 0)) * CFrame.Angles(0, 0, math.pi / 2)
		local d = p.radius * 2
		local rim = FX.part(Vector3.new(0.12, d, d), floor, C.red, p.time, Enum.PartType.Cylinder)
		rim.Transparency = 0.75
		local fill = FX.part(Vector3.new(0.2, 1, 1), floor, C.orange, p.time, Enum.PartType.Cylinder)
		fill.Transparency = 0.5
		FX.tween(fill, p.time, { Size = Vector3.new(0.2, d, d) }, Enum.EasingStyle.Linear)
		task.wait(p.time)
		FX.ring(p.position + Vector3.new(0, 0.4, 0), C.yellow, d * 1.3, 0.5)
		FX.burst(p.position + Vector3.new(0, 1, 0), C.orange, 30, 30)
		Sounds.at("quake", p.position)
	end,
	BossDown = function(p)
		if FX.near(p.position, 260) then
			for i = 0, 3 do
				task.delay(i * 0.2, FX.burst, p.position + Vector3.new(0, 3 + i * 4, 0), if i % 2 == 0 then C.yellow else C.red, 40, 30)
			end
			FX.beam(p.position, C.yellow, 90, 16, 1.6)
			Sounds.at("burst", p.position)
		end
	end,
	-- яйцо, которое игрок не открывал сам: приз лучшему бойцу с боссом
	FreeEgg = function(p)
		while Reveal.playing do
			task.wait(0.3)
		end
		Kit.close()
		Reveal.play(p)
	end,
	TradeDone = function()
		Sounds.play("quest")
		burst(C.blue, 40)
	end,
	Swing = function(p)
		local other = Players:GetPlayerByUserId(p.userId)
		local character = other and other.Character
		local r, mine = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?, root()
		if r and mine and (r.Position - mine.Position).Magnitude < 50 then
			Sounds.play("swing")
		end
		if other == player and character then
			-- стандартный скрипт анимаций Roblox проигрывает удар по этому объекту
			local tool = character:FindFirstChildOfClass("Tool")
			if tool then
				local anim = Instance.new("StringValue")
				anim.Name = "toolanim"
				anim.Value = "Slash"
				anim.Parent = tool
			end
		end
	end,
}

function EffectsController.start()
	Remotes.event("Effect").OnClientEvent:Connect(function(name: string, payload: any)
		local handler = handlers[name]
		if handler then
			handler(payload)
		end
	end)
end

return EffectsController
