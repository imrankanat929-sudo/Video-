--[[
	Полноэкранная сцена получения существа: тряска яйца (или капсулы мутации), вспышка, показ.
	Результат уже известен от сервера, здесь только зрелище.
]]
local RunService = game:GetService("RunService")
local Shared = game:GetService("ReplicatedStorage").Shared
local Specimens = require(Shared.Config.Specimens)
local Rarities = require(Shared.Config.Rarities)
local Mutations = require(Shared.Config.Mutations)
local Eggs = require(Shared.Config.Eggs)
local EggModel = require(Shared.EggModel)
local SpecimenModels = require(Shared.SpecimenModels)
local Format = require(Shared.Format)
local Sounds = require(script.Parent.Parent.Sounds)
local Kit = require(script.Parent.Kit)

local C = Kit.C
local make = Kit.make
local Reveal = { playing = false }

local function capsule(): Model
	-- «яйцо» для мутации: светящаяся капсула
	return EggModel.build({ id = "Mutation", color = Color3.fromRGB(200, 80, 255), spots = Color3.fromRGB(110, 235, 255) }, 6)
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

	local screen = make("TextButton", { Name = "Reveal", Text = "", AutoButtonColor = false, Size = UDim2.new(1, 0, 1, 120), Position = UDim2.fromOffset(0, -60), BackgroundColor3 = Color3.new(0, 0, 0), BackgroundTransparency = 1, ZIndex = 50, Parent = Kit.gui() })
	local center = make("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(600, 560), BackgroundTransparency = 1, Parent = screen })
	local scale = make("UIScale", { Scale = Kit.scale(), Parent = center })
	Kit.tween(screen, 0.3, { BackgroundTransparency = 0.35 })

	local rays = make("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.42), Size = UDim2.fromOffset(1, 1), BackgroundTransparency = 1, Visible = false, Parent = center })
	for i = 1, 8 do
		make("Frame", {
			AnchorPoint = Vector2.new(0.5, 0.5), Size = UDim2.fromOffset(620, 34), Rotation = i * 22.5, BackgroundColor3 = color, BackgroundTransparency = 0.72, Parent = rays,
		}, { make("UIGradient", { Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.5, 0), NumberSequenceKeypoint.new(1, 1) }) }) })
	end

	local egg = options.egg and Eggs.byId[options.egg]
	local shell = if egg then EggModel.build(egg, 6) else capsule()
	local vp = Kit.viewport(shell, 6, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.42), Size = UDim2.fromOffset(380, 380), ZIndex = 2, Parent = center })

	-- тряска ускоряется; чем реже существо, тем дольше интрига
	local shakes = 4 + math.min(order, 5)
	for i = 1, shakes do
		Sounds.play("shake")
		local side = if i % 2 == 0 then 1 else -1
		Kit.tween(vp, 0.1, { Rotation = side * (6 + i * 2), Size = UDim2.fromOffset(380 + i * 8, 380 + i * 8) })
		task.wait(0.11)
		Kit.tween(vp, 0.1, { Rotation = 0 })
		task.wait(math.max(0.05, 0.26 - i * 0.03))
	end

	local flash = make("Frame", { Size = UDim2.fromScale(1, 1), BackgroundColor3 = C.white, ZIndex = 5, Parent = screen })
	vp:Destroy()
	rays.Visible = true
	Kit.tween(flash, 0.5, { BackgroundTransparency = 1 })
	Sounds.play(if order >= 5 then "epic" else "reveal")

	local icon = Kit.specimenIcon(options.id, options.trait, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.42), Size = UDim2.fromOffset(120, 120), ZIndex = 3, Parent = center })
	Kit.tween(icon, 0.5, { Size = UDim2.fromOffset(400, 400) }, Enum.EasingStyle.Back)
	if options.isNew then
		Kit.text({ Text = "NEW!", TextColor3 = C.yellow, TextSize = 44, Stroke = 4, Rotation = -12, Size = UDim2.fromOffset(150, 60), Position = UDim2.fromOffset(60, 40), ZIndex = 4, Parent = center })
	end
	Kit.text({ Text = SpecimenModels.displayName(options.id, options.trait), TextSize = 48, Stroke = 4, Size = UDim2.new(1, 0, 0, 56), Position = UDim2.fromOffset(0, 410), ZIndex = 4, Parent = center })
	local sub = info.rarity:upper()
	if trait then
		sub ..= `  •  {trait.name:upper()} x{trait.mult}`
	end
	Kit.text({ Text = sub, TextColor3 = color, TextSize = 30, Stroke = 3, Size = UDim2.new(1, 0, 0, 36), Position = UDim2.fromOffset(0, 464), ZIndex = 4, Parent = center })
	Kit.text({ Text = `Base income +{Format.money(info.income * (if trait then trait.mult else 1))}/s   (tap to continue)`, TextColor3 = C.dim, TextSize = 20, Size = UDim2.new(1, 0, 0, 26), Position = UDim2.fromOffset(0, 506), ZIndex = 4, Parent = center })

	local model = icon:FindFirstChildOfClass("Model")
	local started = os.clock()
	local spin = RunService.RenderStepped:Connect(function()
		local t = os.clock() - started
		rays.Rotation = t * 25
		if model then
			model:PivotTo(CFrame.Angles(0, math.sin(t * 1.5) * 0.5, 0))
		end
	end)
	local done = false
	local function finish()
		if done then
			return
		end
		done = true
		Kit.tween(screen, 0.2, { BackgroundTransparency = 1 })
		Kit.tween(scale, 0.2, { Scale = 0 })
		task.wait(0.2)
		spin:Disconnect()
		screen:Destroy()
		Reveal.playing = false
	end
	screen.Activated:Connect(function()
		if os.clock() - started > 0.6 then
			finish()
		end
	end)
	task.delay(5, finish)
end

return Reveal
