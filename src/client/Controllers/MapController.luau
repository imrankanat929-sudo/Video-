--[[
	Оживляет детали карты с меткой MapAnim. Атрибуты: Anim, Speed, Center (для orbit).
	Двигаются только детали рядом с камерой, раз в два кадра, поэтому на телефоне это дёшево.
]]
local CollectionService = game:GetService("CollectionService")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local RANGE = 130

local MapController = {}
local entries: { [BasePart]: any } = {}

local MOVES = {
	spin = function(e, t)
		e.part.CFrame = e.at * CFrame.Angles(0, t % (math.pi * 2), 0)
	end,
	bob = function(e, t)
		e.part.CFrame = e.at + Vector3.new(0, math.sin(t * 2 + e.phase) * 0.6, 0)
	end,
	orbit = function(e, t)
		e.part.CFrame = CFrame.new(e.center) * CFrame.Angles(0, t % (math.pi * 2), 0) * e.offset
	end,
	blink = function(e, t)
		e.part.Transparency = e.base + (1 - e.base) * (0.5 + 0.5 * math.sin(t * 3 + e.phase)) * 0.8
	end,
}

local function add(o: Instance)
	local part = o :: BasePart
	if entries[part] then
		return
	end
	local center = part:GetAttribute("Center") or part.Position
	entries[part] = {
		part = part, move = MOVES[part:GetAttribute("Anim")], speed = part:GetAttribute("Speed") or 1, at = part.CFrame,
		center = center, offset = CFrame.new(center):Inverse() * part.CFrame, phase = part.Position.X + part.Position.Z, base = part.Transparency,
	}
end

local frame = 0
function MapController.step()
	frame += 1
	local camera = workspace.CurrentCamera
	if not camera or frame % 2 == 1 then
		return
	end
	local eye, now = camera.CFrame.Position, os.clock()
	for _, e in entries do
		-- список ближних деталей пересматриваем редко
		if frame % 30 == 0 or e.near == nil then
			e.near = (e.center - eye).Magnitude < RANGE
		end
		if e.near then
			e.move(e, now * e.speed)
		end
	end
end

function MapController.start()
	CollectionService:GetInstanceAddedSignal("MapAnim"):Connect(add)
	CollectionService:GetInstanceRemovedSignal("MapAnim"):Connect(function(o)
		entries[o :: BasePart] = nil
	end)
	for _, o in CollectionService:GetTagged("MapAnim") do
		add(o)
	end
	-- телефон: самые мелкие украшения убираются только у этого игрока
	if UserInputService.TouchEnabled and not UserInputService.MouseEnabled then
		for _, o in CollectionService:GetTagged("Detail") do
			o:Destroy()
		end
	end
	RunService.RenderStepped:Connect(MapController.step)
end

return MapController
