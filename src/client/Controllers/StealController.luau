-- Переноска украденного: баннер, метка своей базы, поза с поднятыми руками, подсветка вора.
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local Kit = require(script.Parent.Parent.UI.Kit)

local C = Kit.C
local player = Players.LocalPlayer

local StealController = {}

local function myBase(): Instance?
	for _, base in CollectionService:GetTagged("Base") do
		if base:GetAttribute("Owner") == player.UserId then
			return base
		end
	end
	return nil
end

local function buildMarker()
	local marker = Kit.make("BillboardGui", { Name = "HomeMarker", Size = UDim2.fromOffset(180, 50), StudsOffsetWorldSpace = Vector3.new(0, 30, 0), AlwaysOnTop = true, LightInfluence = 0, Enabled = false, Parent = Kit.gui() })
	local text = Kit.text({ Text = "🏠", TextSize = 24, Stroke = 3, Size = UDim2.fromScale(1, 1), Parent = marker })
	return marker, text
end

local function buildBanner()
	local f = Kit.make("Frame", { Name = "CarryBanner", Visible = false, AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -96), Size = UDim2.fromOffset(460, 62), BackgroundColor3 = C.cardDark, Parent = Kit.gui() }, { Kit.corner(14), Kit.stroke(4, C.red) })
	Kit.scaled(f)
	local text = Kit.text({ Text = "", TextSize = 22, Size = UDim2.new(1, -124, 1, -12), Position = UDim2.fromOffset(10, 6), Parent = f })
	Kit.button({ Text = "Drop", Color = C.red, Size = UDim2.fromOffset(98, 42), AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -10, 0.5, 0), Parent = f, OnClick = function()
		Kit.call("CancelSteal")
	end })
	return f, text
end

-- Поза: плечи вверх поверх обычной анимации бега
local function pose()
	for _, other in Players:GetPlayers() do
		if other:GetAttribute("Carrying") and other.Character then
			for _, names in { { "RightUpperArm", "RightShoulder" }, { "LeftUpperArm", "LeftShoulder" } } do
				local arm = other.Character:FindFirstChild(names[1])
				local joint = arm and arm:FindFirstChild(names[2])
				if joint and joint:IsA("Motor6D") then
					joint.Transform = CFrame.Angles(math.rad(172), 0, 0)
				end
			end
		end
	end
end

local function watchThief(other: Player)
	local highlight: Highlight? = nil
	local function update()
		if highlight then
			highlight:Destroy()
			highlight = nil
		end
		if other:GetAttribute("Carrying") and not other:GetAttribute("Cloaked") and other ~= player and other.Character then
			local h = Instance.new("Highlight")
			h.FillColor = C.red
			h.FillTransparency = 0.6
			h.OutlineColor = C.white
			h.Parent = other.Character
			highlight = h
		end
	end
	other:GetAttributeChangedSignal("Carrying"):Connect(update)
	other:GetAttributeChangedSignal("Cloaked"):Connect(update) -- плащ прячет и подсветку
end

function StealController.start()
	local marker, markerText = buildMarker()
	local banner, bannerText = buildBanner()
	task.spawn(function()
		while true do
			task.wait(0.2)
			local base = myBase() :: any
			local character = player.Character
			local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
			local carrying = player:GetAttribute("Carrying")
			banner.Visible = carrying ~= nil
			if base and root then
				local distance = (base.Origin.Position - root.Position).Magnitude
				marker.Adornee = base.Origin
				marker.Enabled = distance > 45 and distance < 1000 -- не с Луны
				markerText.Text = `🏠 YOUR BASE {math.floor(distance)}m`
				markerText.TextColor3 = if carrying then C.yellow else C.white
				if carrying then
					bannerText.Text = `Carrying {carrying}! Run home: {math.floor(distance)}m`
				end
			end
		end
	end)
	for _, other in Players:GetPlayers() do
		watchThief(other)
	end
	Players.PlayerAdded:Connect(watchThief)
	-- PreSimulation идёт после аниматора, иначе он перезапишет позу
	RunService.PreSimulation:Connect(pose)
end

return StealController
