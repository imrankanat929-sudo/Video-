--[[
	Звуки. Используются файлы, встроенные в клиент Roblox, поэтому ничего загружать не нужно.
	Чтобы поставить свои, замените id на "rbxassetid://...".
	Поле notes — мелодия: список { задержка, высота }.
]]
local SoundService = game:GetService("SoundService")

local PING = "rbxasset://sounds/electronicpingshort.wav"
local CLICK = "rbxasset://sounds/clickfast.wav"

local LIBRARY = {
	click = { id = CLICK, volume = 0.5, notes = { { 0, 1 } } },
	open = { id = CLICK, volume = 0.5, notes = { { 0, 0.8 }, { 0.05, 1.2 } } },
	error = { id = PING, volume = 0.35, notes = { { 0, 0.55 }, { 0.1, 0.45 } } },
	coin = { id = PING, volume = 0.35, notes = { { 0, 1.6 }, { 0.06, 2.1 } } },
	buy = { id = PING, volume = 0.45, notes = { { 0, 1 }, { 0.08, 1.25 }, { 0.16, 1.5 } } },
	notify = { id = PING, volume = 0.25, notes = { { 0, 1.2 } } },
	alarm = { id = PING, volume = 0.7, notes = { { 0, 0.8 }, { 0.15, 1.2 }, { 0.3, 0.8 }, { 0.45, 1.2 }, { 0.6, 0.8 }, { 0.75, 1.2 } } },
	shake = { id = CLICK, volume = 0.6, notes = { { 0, 0.6 } } },
	reveal = { id = PING, volume = 0.5, notes = { { 0, 1 }, { 0.09, 1.25 }, { 0.18, 1.5 }, { 0.27, 2 }, { 0.42, 2 } } },
	epic = { id = PING, volume = 0.6, notes = { { 0, 0.75 }, { 0.1, 1 }, { 0.2, 1.25 }, { 0.3, 1.5 }, { 0.4, 1.87 }, { 0.5, 2.25 }, { 0.65, 3 } } },
	swing = { id = "rbxasset://sounds/swordslash.wav", volume = 0.5, notes = { { 0, 1 } } },
	hit = { id = "rbxasset://sounds/swordlunge.wav", volume = 0.6, notes = { { 0, 1.1 } } },
}

local Sounds = {}

function Sounds.play(name: string)
	local s = LIBRARY[name]
	for _, note in s.notes do
		task.delay(note[1], function()
			local sound = Instance.new("Sound")
			sound.SoundId = s.id
			sound.Volume = s.volume
			sound.PlaybackSpeed = note[2]
			sound.Parent = SoundService
			sound:Play()
			task.delay(3, sound.Destroy, sound)
		end)
	end
end

return Sounds
