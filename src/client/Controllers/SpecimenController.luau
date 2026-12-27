--[[
	Всё, что игрок видит на существах: анимация, таблички, доступность кнопок.
	Сервер двигать модели не должен — это экономит сеть; покачивание считает каждый клиент сам.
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
local State = require(script.Parent.Parent.State)
local Kit = require(script.Parent.Parent.UI.Kit)

local player = Players.LocalPlayer
local cf, ang = CFrame.new, CFrame.Angles
local sin, cos, abs = math.sin, math.cos, math.abs

local ROOT_RANGE, LIMB_RANGE = 150, 75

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
	spin = function(t) return cf(0, 0.3 + sin(t * 2) * 0.25, 0) * ang(0, t * 1.6, 0) end,
	glitch = function(t)
		local k = math.floor(t * 7)
		local jump = (k * 7919) % 11 == 0
		return cf(if jump then ((k * 31) % 5 - 2) * 0.22 else 0, sin(t * 2) * 0.12, 0) * ang(0, sin(t) * 0.25, if jump then 0.12 else 0)
	end,
}

type Entry = {
	model: Model, root: BasePart, origin: CFrame, carried: boolean, body: (number) -> CFrame, speed: number, phase: number,
	limbs: { { weld: Weld, c0: CFrame, kind: string, pivot: CFrame } }, hues: { BasePart }, born: number, stored: any?,
}
local entries: { [Model]: Entry } = {}

local function limbPivot(name: string, c0: CFrame): CFrame?
	if name == "WingL" then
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

local function limbMotion(kind: string, t: number): CFrame
	if kind == "WingL" then
		return ang(0, 0, sin(t * 5) * 0.4)
	elseif kind == "WingR" then
		return ang(0, 0, -sin(t * 5) * 0.4)
	elseif kind == "Leg1" then
		return ang(sin(t * 5) * 0.35, 0, 0)
	elseif kind == "Leg2" then
		return ang(-sin(t * 5) * 0.35, 0, 0)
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
	local entry: Entry = {
		model = model, root = root, origin = root.CFrame, carried = carried, body = BODY[info.anim], speed = info.speed,
		phase = (root.Position.X * 0.37 + root.Position.Z * 0.73) % 10, limbs = {}, hues = {}, born = os.clock(),
	}
	for _, p in model:GetChildren() do
		if p:IsA("BasePart") and p ~= root then
			local weld = p:FindFirstChild("Joint") :: Weld?
			local pivot = weld and limbPivot(p.Name, weld.C0)
			if weld and pivot then
				table.insert(entry.limbs, { weld = weld, c0 = weld.C0, kind = p.Name, pivot = pivot })
			end
			if p:GetAttribute("Hue") then
				table.insert(entry.hues, p)
			end
		end
	end
	entries[model] = entry
	if not carried then
		billboard(model, root)
		updatePrompt(model)
	end
end

local frame = 0
function SpecimenController.step()
	frame += 1
	local camera = workspace.CurrentCamera
	if not camera then
		return
	end
	local eye = camera.CFrame.Position
	local now = os.clock()
	for _, e in entries do
		local position = if e.carried then e.root.Position else e.origin.Position
		local distance = (position - eye).Magnitude
		if distance > ROOT_RANGE then
			continue
		end
		local t = now * e.speed + e.phase
		if not e.carried then
			-- новое существо «падает» на платформу
			local age = now - e.born
			local drop = if age < 0.45 then (1 - age / 0.45) ^ 2 * 7 else 0
			e.root.CFrame = e.origin * cf(0, drop, 0) * e.body(t)
		end
		-- конечности через кадр: на телефоне это заметно дешевле
		if distance < LIMB_RANGE and frame % 2 == 0 then
			for _, l in e.limbs do
				l.weld.C0 = l.pivot * limbMotion(l.kind, t) * l.pivot:Inverse() * l.c0
			end
			for _, p in e.hues do
				p.Color = Color3.fromHSV(((p:GetAttribute("Hue") :: number) + now * 0.25) % 1, 0.75, 1)
			end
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
	CollectionService:GetInstanceAddedSignal("Specimen"):Connect(add)
	CollectionService:GetInstanceRemovedSignal("Specimen"):Connect(function(model)
		entries[model :: Model] = nil
	end)
	for _, model in CollectionService:GetTagged("Specimen") do
		task.spawn(add, model)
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
