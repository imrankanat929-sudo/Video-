-- На Луне у игрока ночь, звёзды и слабая гравитация. Меняется только у него самого.
local Lighting = game:GetService("Lighting")
local State = require(script.Parent.Parent.State)
local Sounds = require(script.Parent.Parent.Sounds)
local Kit = require(script.Parent.Parent.UI.Kit)

local MoonController = {}

local MOON = {
	[Lighting] = { ClockTime = 0, Brightness = 2, Ambient = Color3.fromRGB(120, 124, 170), OutdoorAmbient = Color3.fromRGB(130, 136, 190) },
	[workspace] = { Gravity = 62 },
}
local usual: { [Instance]: any }? = nil

local function apply()
	local there = State.player:GetAttribute("OnMoon") == true
	if there == (usual ~= nil) then
		return
	end
	local atmosphere = Lighting:FindFirstChildOfClass("Atmosphere")
	if there then
		MOON[atmosphere or Lighting] = if atmosphere then { Density = 0, Haze = 0 } else MOON[Lighting]
		local saved = {}
		for o, props in MOON :: any do
			saved[o] = {}
			for k, value in props do
				saved[o][k] = o[k]
				o[k] = value
			end
		end
		usual = saved
	else
		for o, props in usual :: any do
			for k, value in props do
				o[k] = value
			end
		end
		usual = nil
	end
	-- мягкая вспышка прикрывает смену неба
	Sounds.play("portal")
	local f = Kit.make("Frame", { Size = UDim2.new(1, 0, 1, 120), Position = UDim2.fromOffset(0, -60), BackgroundColor3 = Color3.fromRGB(190, 240, 255), ZIndex = 45, Active = false, Parent = Kit.gui() })
	Kit.tween(f, 0.8, { BackgroundTransparency = 1 })
	task.delay(0.85, f.Destroy, f)
end

function MoonController.start()
	State.player:GetAttributeChangedSignal("OnMoon"):Connect(apply)
	apply()
end

return MoonController
