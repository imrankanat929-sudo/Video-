-- Кнопки у зданий на карте открывают соответствующие панели
local CollectionService = game:GetService("CollectionService")
local Kit = require(script.Parent.Parent.UI.Kit)

local PromptController = {}

local function bind(point: Instance)
	local prompt = point:WaitForChild("Prompt") :: ProximityPrompt
	prompt.Triggered:Connect(function()
		local panel = point:GetAttribute("Panel") :: string
		if not Kit.isOpen(panel) then
			Kit.open(panel, point:GetAttribute("Arg"))
		end
	end)
end

function PromptController.start()
	for _, point in CollectionService:GetTagged("PanelPoint") do
		task.spawn(bind, point)
	end
end

return PromptController
