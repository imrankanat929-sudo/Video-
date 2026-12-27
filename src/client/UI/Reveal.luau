--[[
	Полноэкранная сцена получения существа: яйцо (или капсула мутации) падает, качается и трескается,
	свечение перебирает цвета редкости, скорлупа разлетается, существо выпрыгивает и показывает своё особое движение.
	Результат уже известен от сервера, здесь только зрелище. Касание ускоряет, второе — закрывает.
]]
local Shared = game:GetService("ReplicatedStorage").Shared
local Specimens = require(Shared.Config.Specimens)
local Rarities = require(Shared.Config.Rarities)
local Mutations = require(Shared.Config.Mutations)
local Eggs = require(Shared.Config.Eggs)
local Abilities = require(Shared.Config.Abilities)
local EggModel = require(Shared.EggModel)
local SpecimenModels = require(Shared.SpecimenModels)
local Poses = require(Shared.SpecimenPoses)
local Format = require(Shared.Format)
local Sounds = require(script.Parent.Parent.Sounds)
local Kit = require(script.Parent.Kit)

local C = Kit.C
local make = Kit.make
local rgb = Color3.fromRGB
local sin, abs, pi = math.sin, math.abs, math.pi
local Reveal = { playing = false }

local EGG = 6 -- высота яйца в сцене
local CAPSULE = { id = "Mutation", color = rgb(200, 80, 255), spots = rgb(110, 235, 255) }
local RARITY_COLOR = {}
for _, r in Rarities do
	RARITY_COLOR[r.order] = r.color
end

-- Искры интерфейса к особому движению: цвета и форма под способность
local SPARKS: { [string]: any } = {
	bubbles = { round = true, colors = { rgb(160, 225, 255), rgb(225, 190, 255) }, size = 34, hollow = true },
	spit = { round = true, colors = { rgb(190, 255, 40), rgb(155, 65, 225) }, size = 20 }, toxic = { round = true, colors = { rgb(130, 255, 60) }, size = 18 },
	crystals = { colors = { rgb(85, 225, 255), rgb(70, 130, 240) }, size = 24 }, frost = { colors = { rgb(190, 240, 255) }, size = 18 },
	gadgets = { colors = { rgb(255, 205, 45), rgb(60, 235, 235) }, size = 14 }, electric = { colors = { rgb(255, 235, 80), rgb(90, 220, 255) }, size = 14 },
	plasmaBreath = { round = true, colors = { rgb(95, 238, 255), rgb(50, 125, 255), rgb(165, 85, 240) }, size = 26 }, plasma = { round = true, colors = { rgb(255, 90, 220) }, size = 22 },
	fire = { round = true, colors = { rgb(255, 120, 30), rgb(255, 210, 70) }, size = 24 },
	rift = { colors = { rgb(150, 80, 255), rgb(90, 245, 255), rgb(44, 28, 70) }, size = 26 }, portal = { colors = { rgb(120, 60, 230) }, size = 22 },
}

local function outBack(x: number): number
	local y = math.clamp(x, 0, 1) - 1
	return 1 + 2.7 * y * y * y + 1.7 * y * y
end

-- options: { id, trait?, egg?, isNew? }
function Reveal.play(options: any)
	if Reveal.playing then
		return
	end
	Reveal.playing = true
	Kit.close()
	local info = Specimens.byId[options.id]
	local trait = options.trait and Mutations.traits[options.trait]
	local color = if trait then trait.color else Rarities[info.rarity].color
	local order = math.max(Rarities[info.rarity].order, if trait then Rarities[trait.rarity].order else 0)
	local middle = UDim2.fromScale(0.5, 0.42)
	local half = Vector2.new(0.5, 0.5)

	local screen = make("TextButton", { Name = "Reveal", Text = "", AutoButtonColor = false, Size = UDim2.new(1, 0, 1, 120), Position = UDim2.fromOffset(0, -60), BackgroundColor3 = Color3.new(0, 0, 0), BackgroundTransparency = 1, ZIndex = 50, Parent = Kit.gui() })
	local center = make("Frame", { AnchorPoint = half, Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(600, 560), BackgroundTransparency = 1, Parent = screen })
	local scale = make("UIScale", { Scale = Kit.scale(), Parent = center })
	Kit.tween(screen, 0.3, { BackgroundTransparency = 0.35 })

	local alive = true
	local tapped = 0
	local ready = false -- существо показано, касание закрывает
	local function finish()
		if not alive then
			return
		end
		alive = false
		Kit.tween(screen, 0.2, { BackgroundTransparency = 1 })
		Kit.tween(scale, 0.2, { Scale = 0 })
		task.wait(0.2)
		screen:Destroy()
		Reveal.playing = false
	end
	screen.Activated:Connect(function()
		tapped = os.clock()
		if ready then
			finish()
		end
	end)
	-- Кадры: fn получает время с начала участка. Касание ускоряет участки до появления существа
	local function animate(time: number, hurry: boolean, fn: (number) -> ())
		local t, last = 0, os.clock()
		while alive and t < time do
			local now = os.clock()
			t += (now - last) * (if hurry and tapped > 0 then 4 else 1)
			last = now
			fn(math.min(t, time))
			task.wait()
		end
	end

	-- мягкое свечение: круги один в другом
	local glow = make("Frame", { AnchorPoint = half, Position = middle, Size = UDim2.fromOffset(300, 300), BackgroundTransparency = 1, Parent = center })
	local halos = {}
	for i = 1, 4 do
		halos[i] = make("Frame", { AnchorPoint = half, Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(1.25 - i * 0.2, 1.25 - i * 0.2), BackgroundColor3 = C.white, BackgroundTransparency = 1, Parent = glow }, { make("UICorner", { CornerRadius = UDim.new(0, 999) }) })
	end
	local function setGlow(tint: Color3, power: number)
		for _, h in halos do
			h.BackgroundColor3 = tint
			h.BackgroundTransparency = 1 - power * 0.22
		end
	end

	local function sparks(count: number, colors: { Color3 }, size: number, round: boolean?, hollow: boolean?, reach: number)
		for i = 1, count do
			local a = (i + math.random() * 0.6) / count * pi * 2
			local d = size * (0.6 + math.random() * 0.8)
			local tint = colors[i % #colors + 1]
			local s = make("Frame", { AnchorPoint = half, Position = middle, Rotation = math.random(0, 90), Size = UDim2.fromOffset(d, d), BackgroundColor3 = tint, BackgroundTransparency = if hollow then 0.6 else 0.05, ZIndex = 2, Parent = center })
			if round then
				make("UICorner", { CornerRadius = UDim.new(0, 999), Parent = s })
			end
			if hollow then
				make("UIStroke", { Thickness = 2, Color = C.white, Transparency = 0.2, Parent = s })
			end
			local r = reach * (0.6 + math.random() * 0.5)
			local time = 0.7 + math.random() * 0.5
			Kit.tween(s, time, { Position = middle + UDim2.fromOffset(math.cos(a) * r, sin(a) * r * 0.8), Rotation = math.random(-180, 180), Size = UDim2.fromOffset(if hollow then d else 0, if hollow then d else 0), BackgroundTransparency = 1 })
			task.delay(time, s.Destroy, s)
		end
	end
	local function ripple(tint: Color3, size: number, time: number)
		local stroke = make("UIStroke", { Thickness = 8, Color = tint })
		local r = make("Frame", { AnchorPoint = half, Position = middle, Size = UDim2.fromOffset(60, 60), BackgroundTransparency = 1, ZIndex = 2, Parent = center }, { make("UICorner", { CornerRadius = UDim.new(0, 999) }), stroke })
		Kit.tween(r, time, { Size = UDim2.fromOffset(size, size) })
		Kit.tween(stroke, time, { Transparency = 1, Thickness = 1 })
		task.delay(time, r.Destroy, r)
	end

	---------------------------------------------- яйцо
	local egg = options.egg and Eggs.byId[options.egg] or CAPSULE
	local shell = EggModel.build(egg, EGG)
	local cracks = EggModel.cracks(shell, EGG, C.white)
	local vp = Kit.viewport(shell, EGG, { AnchorPoint = half, Position = middle, Size = UDim2.fromOffset(420, 420), ZIndex = 3, Parent = center })
	local floor = CFrame.identity

	-- упало сверху и отскочило
	local landed = false
	animate(0.75, true, function(t)
		local lift = if t < 0.32 then (1 - (t / 0.32) ^ 2) * 9 else abs(sin((t - 0.32) / 0.43 * pi * 2)) * 0.9 * (1 - (t - 0.32) / 0.43)
		if t >= 0.32 and not landed then
			landed = true
			Sounds.play("drop")
			ripple(C.white, 360, 0.4)
		end
		EggModel.tilt(shell, floor, EGG, sin(t * 16) * 0.08, 0, lift)
	end)

	-- удары изнутри; каждый открывает часть трещины. Чем реже существо, тем дольше интрига
	local knocks = 3 + math.min(order, 5)
	local shown = 0
	local tint = RARITY_COLOR[1]
	for i = 1, knocks do
		Sounds.play("shake")
		Sounds.play("crack")
		local side = if i % 2 == 0 then 1 else -1
		-- свечение поднимается по редкостям и останавливается на настоящей
		tint = if i == knocks then color else RARITY_COLOR[math.clamp(math.ceil(i / knocks * order), 1, order)]
		local upto = math.floor(i / knocks * #cracks)
		for j = shown + 1, upto do
			cracks[j].Transparency = 0
		end
		shown = upto
		for _, p in cracks do
			p.Color = tint:Lerp(C.white, 0.35)
		end
		sparks(5 + i, { egg.color, egg.spots, tint }, 14, false, false, 220)
		local time = math.max(0.24, 0.46 - i * 0.035)
		animate(time, true, function(t)
			local k = t / time
			EggModel.tilt(shell, floor, EGG, side * (0.16 + i * 0.03) * sin(k * pi) + sin(k * 40) * 0.02 * i / knocks, 0, abs(sin(k * pi)) * 0.12 * i)
			setGlow(tint, 0.2 + i / knocks * 0.5 + sin(k * pi) * 0.2)
		end)
	end
	-- затихло и набирает силу
	if alive then
		Sounds.play("charge")
	end
	animate(0.6, true, function(t)
		local k = t / 0.6
		EggModel.tilt(shell, floor, EGG, sin(t * 70) * 0.05 * k, 0, 0)
		vp.Size = UDim2.fromOffset(420 + 50 * k * k, 420 + 50 * k * k)
		setGlow(tint:Lerp(C.white, k * 0.6), 0.7 + k * 0.5)
		glow.Size = UDim2.fromOffset(300 + 170 * k, 300 + 170 * k)
	end)

	---------------------------------------------- вылупилось
	local rays = make("Frame", { AnchorPoint = half, Position = middle, Size = UDim2.fromOffset(1, 1), BackgroundTransparency = 1, Parent = center })
	for i = 1, 8 do
		make("Frame", {
			AnchorPoint = half, Size = UDim2.fromOffset(620, 34), Rotation = i * 22.5, BackgroundColor3 = color, BackgroundTransparency = 0.72, Parent = rays,
		}, { make("UIGradient", { Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.5, 0), NumberSequenceKeypoint.new(1, 1) }) }) })
	end
	local flash = make("Frame", { Size = UDim2.fromScale(1, 1), BackgroundColor3 = C.white, ZIndex = 5, Parent = screen })
	Kit.tween(flash, 0.45, { BackgroundTransparency = 1 })
	setGlow(color, 0.8)
	shell.Parent = nil
	shell:Destroy()
	local shards = EggModel.shards(egg, EGG, vp)
	Sounds.play("burst")
	Sounds.play(if order >= 7 then "secret" elseif order >= 5 then "epic" else "reveal")
	ripple(color, 620, 0.7)
	sparks(14 + order * 3, { color, C.white, egg.color }, 20, false, false, 330)

	local icon = Kit.specimenIcon(options.id, options.trait, { AnchorPoint = half, Position = middle, Size = UDim2.fromOffset(60, 60), ZIndex = 2, Parent = center })
	Kit.tween(icon, 0.5, { Size = UDim2.fromOffset(420, 420) }, Enum.EasingStyle.Back)
	if options.isNew then
		local new = Kit.text({ Text = "NEW!", TextColor3 = C.yellow, TextSize = 44, Stroke = 4, Rotation = -40, Size = UDim2.fromOffset(150, 60), Position = UDim2.fromOffset(60, 40), ZIndex = 4, Parent = center })
		Kit.tween(new, 0.6, { Rotation = -12 }, Enum.EasingStyle.Back)
	end
	local function line(text: string, tone: Color3, size: number, stroke: number?, y: number, h: number)
		local l = Kit.text({ Text = text, TextColor3 = tone, TextSize = size, Stroke = stroke, Size = UDim2.new(1, 0, 0, h), Position = UDim2.fromOffset(0, y + 40), ZIndex = 4, Parent = center })
		Kit.tween(l, 0.35, { Position = UDim2.fromOffset(0, y) }, Enum.EasingStyle.Back)
	end
	line(SpecimenModels.displayName(options.id, options.trait), C.white, 48, 4, 410, 56)
	local sub = info.rarity:upper()
	if trait then
		sub ..= `  •  {trait.name:upper()} x{trait.mult}`
	end
	if info.egg then
		sub ..= "  •  EGG EXCLUSIVE"
	end
	line(sub, color, 30, 3, 464, 36)
	line(`Base income +{Format.money(info.income * (if trait then trait.mult else 1))}/s   (tap to continue)`, C.dim, 20, nil, 506, 26)

	-- выпрыгнуло, поздоровалось, показало особое движение; дальше стоит и поворачивается
	local model = icon:FindFirstChildOfClass("Model")
	local rig = Poses.rig(model, true)
	local height = model:GetAttribute("Height") :: number
	local ability = Abilities[options.id]
	local special = SPARKS[ability] or { colors = { color, C.white }, size = 18 }
	local START, LENGTH = 0.75, 2.4
	local cue, spoke, popped = false, false, false
	animate(6.5, false, function(t)
		ready = t > 0.6
		if shards and t < 0.8 then
			EggModel.fly(shards, t, floor, EGG)
		elseif shards then
			shards = nil :: any
			vp:Destroy()
		end
		local k = (t - START) / LENGTH
		if k > 0 and not cue then
			cue = true
			if ability then
				Sounds.play(ability)
			end
		end
		if t > 0.35 and not spoke then
			spoke = true
			Sounds.play(Sounds.voice(options.id))
		end
		if k > 0.48 and not popped then
			popped = true
			ripple(special.colors[1], 560, 0.6)
			for i = 0, 2 do
				task.delay(i * 0.14, function()
					if alive then
						sparks(12, special.colors, special.size, special.round, special.hollow, 300)
					end
				end)
			end
		end
		if k < 0 or k > 1 then
			k = 0
		end
		local lift, turn = (1 - outBack(t / 0.5)) * -height * 0.35 + sin(math.clamp((t - 0.1) / 0.5, 0, 1) * pi) * height * 0.16, sin(t * 1.5) * 0.35
		if not rig.custom and k > 0 then
			-- у обычных видов особое движение — прыжок с оборотом
			lift += sin(math.clamp(k * 2.4 - 0.7, 0, 1) * pi) * height * 0.16
			turn += math.clamp(k * 2.4 - 0.7, 0, 1) * pi * 2
		end
		rig.root.CFrame = CFrame.new(0, lift, 0) * CFrame.Angles(0, turn, 0) * Poses.body(rig, t, 0, k)
		Poses.apply(rig, t, 0, k, CFrame.Angles(sin(t * 1.3) * 0.07, sin(t * 0.9) * 0.2, 0))
		rays.Rotation = t * 25
		setGlow(color, 0.65 + sin(t * 3) * 0.15)
	end)
	finish()
end

return Reveal
