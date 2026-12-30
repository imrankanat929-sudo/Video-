--[[
	Подстраивает графику под устройство. Телефон начинает со среднего уровня; если кадров мало — уровень снижается,
	если долго всё плавно — возвращается. Меняется только картинка у этого игрока.
	level: 1 — всё, 2 — ближе анимации, 3 — ещё и без теней.
]]
local Lighting = game:GetService("Lighting")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local QualityController = {
	level = 1,
	ROOT = { 150, 100, 70 }, -- до какого расстояния существа двигаются
	LIMB = { 75, 50, 35 }, -- и до какого шевелят лапами и головой
	SMALL = { 130, 85, 60 }, -- дальше мелкие детали существ не рисуются
}

local CHECK = 5
local LOW, HIGH = 32, 52 -- кадров в секунду
local CALM = 6 -- столько хороших проверок подряд нужно, чтобы прибавить графику

function QualityController.set(level: number)
	QualityController.level = level
	Lighting.GlobalShadows = level < 3
end

function QualityController.start()
	local best = if UserInputService.TouchEnabled and not UserInputService.MouseEnabled then 2 else 1
	QualityController.set(best)
	local frames, since, good, need = 0, os.clock(), 0, CALM
	RunService.RenderStepped:Connect(function()
		frames += 1
		local passed = os.clock() - since
		if passed < CHECK then
			return
		end
		local fps = frames / passed
		frames, since = 0, os.clock()
		local level = QualityController.level
		good = if fps > HIGH then good + 1 else 0
		if passed > CHECK * 2 then
			return -- игра была свёрнута, такой замер не в счёт
		elseif fps < LOW and level < 3 then
			QualityController.set(level + 1)
			need = math.min(need * 2, 60) -- чтобы не прыгать туда-сюда
		elseif good >= need and level > best then
			good = 0
			QualityController.set(level - 1)
		end
	end)
end

return QualityController
