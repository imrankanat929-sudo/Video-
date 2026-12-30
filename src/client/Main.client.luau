-- Точка входа клиента
local ReplicatedStorage = game:GetService("ReplicatedStorage")
if not game:IsLoaded() then
	game.Loaded:Wait() -- карта и её метки должны прийти целиком
end
local Shared = ReplicatedStorage:WaitForChild("Shared")
ReplicatedStorage:WaitForChild("Remotes")
require(Shared:WaitForChild("Remotes"))

local Controllers = script.Parent:WaitForChild("Controllers")

require(script.Parent:WaitForChild("State")).start()
for _, name in { "QualityController", "NotificationController", "UIController", "MapController", "SpecimenController", "StealController", "EffectsController", "PromptController", "GuideController", "ActionController", "MoonController" } do
	local controller = require(Controllers:WaitForChild(name)) :: any
	controller.start()
end
