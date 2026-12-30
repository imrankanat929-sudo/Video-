-- Набор элементов интерфейса: единый стиль, масштаб под экран, иконки существ.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage.Shared
local SpecimenModels = require(Shared.SpecimenModels)
local Remotes = require(Shared.Remotes)
local Sounds = require(script.Parent.Parent.Sounds)

local rgb = Color3.fromRGB

local Kit = {}

Kit.C = {
	bg = rgb(38, 40, 68), card = rgb(54, 57, 94), cardDark = rgb(28, 29, 50), stroke = rgb(16, 16, 30), white = rgb(255, 255, 255),
	dim = rgb(172, 178, 214), green = rgb(46, 204, 113), red = rgb(240, 70, 80), blue = rgb(56, 150, 255), purple = rgb(178, 80, 250),
	yellow = rgb(255, 196, 40), gray = rgb(98, 102, 134), orange = rgb(255, 130, 50), pink = rgb(255, 90, 170), teal = rgb(30, 195, 200), violet = rgb(110, 90, 255),
}
local C = Kit.C

Kit.FONT = Enum.Font.FredokaOne

local gui: ScreenGui

function Kit.make(class: string, props: any, children: { any }?): any
	local o = Instance.new(class) :: any
	if o:IsA("GuiObject") then
		o.BorderSizePixel = 0
	end
	local parent = nil
	for k, val in props do
		if k == "Parent" then
			parent = val
		else
			o[k] = val
		end
	end
	for _, c in children or {} do
		c.Parent = o
	end
	o.Parent = parent
	return o
end
local make = Kit.make

function Kit.gui(): ScreenGui
	if not gui then
		gui = make("ScreenGui", {
			Name = "GameUI", ResetOnSpawn = false, ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
			Parent = Players.LocalPlayer:WaitForChild("PlayerGui"),
		})
	end
	return gui
end

function Kit.corner(r: number)
	return make("UICorner", { CornerRadius = UDim.new(0, r) })
end

function Kit.stroke(t: number, color: Color3?)
	return make("UIStroke", { Thickness = t, Color = color or C.stroke, ApplyStrokeMode = Enum.ApplyStrokeMode.Border })
end

function Kit.gradient(color: Color3)
	return make("UIGradient", { Rotation = 90, Color = ColorSequence.new(color, color:Lerp(rgb(60, 60, 110), 0.3)) })
end

-- Текст с обводкой. TextScaled + UITextSizeConstraint: длинные строки ужимаются, а не обрезаются.
function Kit.text(props: any): any
	local size = props.TextSize or 20
	local strokeWidth = props.Stroke
	props.TextSize = nil
	props.Stroke = nil
	local base = {
		BackgroundTransparency = 1, Font = Kit.FONT, TextColor3 = C.white, TextScaled = true,
	}
	for k, val in props do
		base[k] = val
	end
	local t = make("TextLabel", base, { make("UITextSizeConstraint", { MaxTextSize = size, MinTextSize = 6 }) })
	if strokeWidth ~= 0 then
		make("UIStroke", { Thickness = strokeWidth or 2, Color = C.stroke, Parent = t })
	end
	return t
end

-- Масштаб: макет рассчитан на 1280x720 и ужимается под телефон, но не мельче удобного для пальца
local scaled: { UIScale } = {}
local current = 1
local function computeScale(): number
	local camera = workspace.CurrentCamera
	local size = camera and camera.ViewportSize or Vector2.new(1280, 720)
	return math.clamp(math.min(size.X / 1280, size.Y / 720), 0.6, 1.5)
end

function Kit.scale(): number
	return current
end

function Kit.scaled(frame: GuiObject): UIScale
	local s = make("UIScale", { Scale = current, Parent = frame })
	table.insert(scaled, s)
	return s
end

function Kit.watchViewport()
	local function update()
		current = computeScale()
		for _, s in scaled do
			s.Scale = current
		end
	end
	update()
	local camera = workspace.CurrentCamera
	if camera then
		camera:GetPropertyChangedSignal("ViewportSize"):Connect(update)
	end
end

function Kit.tween(o: Instance, time: number, goal: any, style: Enum.EasingStyle?, dir: Enum.EasingDirection?): Tween
	local t = TweenService:Create(o, TweenInfo.new(time, style or Enum.EasingStyle.Quad, dir or Enum.EasingDirection.Out), goal)
	t:Play()
	return t
end

--[[ Кнопка. Возвращает TextButton с детьми Label.
	props: Text, Color, Size, Position, AnchorPoint, TextSize, Parent, OnClick, LayoutOrder ]]
function Kit.button(props: any): any
	local b = make("TextButton", {
		Name = props.Name or "Button", Text = "", AutoButtonColor = true, BackgroundColor3 = props.Color or C.green,
		Size = props.Size, Position = props.Position or UDim2.new(), AnchorPoint = props.AnchorPoint or Vector2.zero,
		LayoutOrder = props.LayoutOrder or 0, ZIndex = props.ZIndex or 1,
	}, { Kit.corner(10), Kit.stroke(3), Kit.gradient(C.white) })
	-- блик сверху
	make("Frame", { Name = "Shine", Size = UDim2.new(1, -8, 0.42, 0), Position = UDim2.fromOffset(4, 3), BackgroundColor3 = C.white, BackgroundTransparency = 0.8, ZIndex = 0, Parent = b }, { Kit.corner(8) })
	Kit.text({ Name = "Label", Text = props.Text or "", TextSize = props.TextSize or 22, Size = UDim2.new(1, -12, 1, -8), Position = UDim2.fromOffset(6, 4), Parent = b })
	local s = make("UIScale", { Parent = b })
	b.MouseEnter:Connect(function()
		Kit.tween(s, 0.12, { Scale = 1.05 })
	end)
	b.MouseLeave:Connect(function()
		Kit.tween(s, 0.12, { Scale = 1 })
	end)
	b.Activated:Connect(function()
		Sounds.play("click")
		s.Scale = 0.9
		Kit.tween(s, 0.25, { Scale = 1 }, Enum.EasingStyle.Back)
		if props.OnClick then
			props.OnClick()
		end
	end)
	b.Parent = props.Parent
	return b
end

-- Карточка: скруглённая рамка с обводкой
function Kit.card(props: any): any
	props.BackgroundColor3 = props.BackgroundColor3 or C.card
	return make("Frame", props, { Kit.corner(12), Kit.stroke(3) })
end

-- Объёмная иконка в ViewportFrame
function Kit.viewport(model: Model, height: number, props: any): any
	local vp = make("ViewportFrame", {
		BackgroundTransparency = 1, Ambient = rgb(190, 190, 210), LightColor = rgb(255, 255, 255), LightDirection = Vector3.new(-0.5, -1, 0.8),
	})
	for k, val in props do
		if k ~= "Parent" then
			vp[k] = val
		end
	end
	model.Parent = vp -- модели собраны в начале координат, двигать не нужно
	local camera = Instance.new("Camera")
	camera.FieldOfView = 32
	local h = math.max(height, 3.6)
	local target = Vector3.new(0, height * 0.5, 0)
	camera.CFrame = CFrame.lookAt(target + Vector3.new(-0.55, 0.28, -1).Unit * h * 2.7, target)
	camera.Parent = vp
	vp.CurrentCamera = camera
	vp.Parent = props.Parent
	return vp
end

function Kit.specimenIcon(id: string, trait: string?, props: any): any
	local model = SpecimenModels.build(id, trait)
	local aura = (model.PrimaryPart :: BasePart):FindFirstChild("Aura")
	if aura then
		aura:Destroy()
	end
	return Kit.viewport(model, model:GetAttribute("Height") :: number, props)
end

-- Прокручиваемая сетка
function Kit.grid(props: any, cell: UDim2, gap: number): any
	local f = make("ScrollingFrame", {
		BackgroundTransparency = 1, ScrollBarThickness = 8, ScrollBarImageColor3 = C.dim, CanvasSize = UDim2.new(),
		AutomaticCanvasSize = Enum.AutomaticSize.Y, ScrollingDirection = Enum.ScrollingDirection.Y,
	}, {
		make("UIGridLayout", { CellSize = cell, CellPadding = UDim2.fromOffset(gap, gap), SortOrder = Enum.SortOrder.LayoutOrder }),
		make("UIPadding", { PaddingLeft = UDim.new(0, 4), PaddingTop = UDim.new(0, 4), PaddingRight = UDim.new(0, 12), PaddingBottom = UDim.new(0, 8) }),
	})
	for k, val in props do
		f[k] = val
	end
	return f
end

--[[ Сопоставляет список данных карточкам: лишние удаляет, новые создаёт, остальные обновляет.
	create(item) -> карточка (таблица с полем frame), update(card, item, порядок) ]]
function Kit.sync(cards: { [any]: any }, list: { any }, key: (any) -> any, create: (any) -> any, update: (any, any, number) -> ())
	local seen = {}
	for i, item in list do
		local k = key(item)
		seen[k] = true
		if not cards[k] then
			cards[k] = create(item)
		end
		update(cards[k], item, i)
	end
	for k, card in cards do
		if not seen[k] then
			card.frame:Destroy()
			cards[k] = nil
		end
	end
end

------------------------------------------------------------------ Панели
local panels: { [string]: any } = {}
local openName: string? = nil
local openListeners: { (string?) -> () } = {}

-- fn(имя открытой панели или nil)
function Kit.onPanel(fn: (string?) -> ())
	table.insert(openListeners, fn)
end

local function announce()
	for _, fn in openListeners do
		fn(openName)
	end
end

function Kit.panel(name: string, title: string, color: Color3, size: Vector2)
	local frame = make("Frame", {
		Name = name, Visible = false, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.54, 0.5),
		Size = UDim2.fromOffset(size.X, size.Y), BackgroundColor3 = C.bg, ZIndex = 10, Active = true,
	}, { Kit.corner(18), Kit.stroke(5, color), Kit.gradient(C.white) })
	local header = make("Frame", { Name = "Header", Size = UDim2.new(1, 0, 0, 58), BackgroundColor3 = color, Parent = frame }, { Kit.corner(18), Kit.gradient(C.white) })
	-- закрываем нижние скругления шапки
	make("Frame", { Size = UDim2.new(1, 0, 0, 18), Position = UDim2.new(0, 0, 1, -18), BackgroundColor3 = color:Lerp(rgb(0, 0, 0), 0.2), Parent = header })
	Kit.text({ Name = "Title", Text = title, TextSize = 34, Stroke = 3, Size = UDim2.new(1, -150, 1, -12), Position = UDim2.fromOffset(20, 6), TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 2, Parent = header })
	Kit.button({ Name = "Close", Text = "X", Color = C.red, TextSize = 26, Size = UDim2.fromOffset(46, 42), AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -10, 0.5, 0), ZIndex = 3, Parent = header, OnClick = function()
		Kit.close()
	end })
	-- цветная полоска-подсветка под шапкой
	make("Frame", { Name = "Glow", Size = UDim2.new(1, 0, 0, 4), Position = UDim2.fromOffset(0, 58), BackgroundColor3 = color:Lerp(C.white, 0.45), Parent = frame })
	local content = make("Frame", { Name = "Content", BackgroundTransparency = 1, Position = UDim2.fromOffset(16, 70), Size = UDim2.new(1, -32, 1, -84), Parent = frame })
	local scale = Kit.scaled(frame)
	frame.Parent = Kit.gui()
	local panel = { name = name, frame = frame, header = header, content = content, scale = scale, onOpen = nil :: ((any) -> ())? }
	panels[name] = panel
	return panel
end

function Kit.isOpen(name: string): boolean
	return openName == name
end

function Kit.close()
	local p = openName and panels[openName]
	openName = nil
	if p then
		p.frame.Visible = false
		announce()
	end
end

function Kit.open(name: string, arg: any?)
	if openName == name then
		if arg == nil then
			Kit.close()
			return
		end
	else
		Kit.close()
	end
	local p = panels[name]
	openName = name
	Sounds.play("open")
	if p.onOpen then
		p.onOpen(arg)
	end
	p.frame.Visible = true
	announce()
	p.scale.Scale = current * 0.8
	Kit.tween(p.scale, 0.25, { Scale = current }, Enum.EasingStyle.Back)
end

------------------------------------------------------------------ Вызовы сервера
local toast: (string, string) -> ()
function Kit.setToast(fn)
	toast = fn
end

function Kit.toast(text: string, kind: string)
	toast(text, kind)
end

-- Запрос к серверу; сообщения об успехе и ошибке показываются сами.
function Kit.call(name: string, ...): (boolean, any)
	local args = table.pack(...)
	local sent, ok, message, data = pcall(function()
		return Remotes.func(name):InvokeServer(table.unpack(args, 1, args.n))
	end)
	if not sent then
		ok, message, data = false, "Connection problem", nil
	end
	if message then
		toast(message, if ok then "good" else "bad")
	elseif not ok then
		Sounds.play("error")
	end
	return ok, data
end

return Kit
