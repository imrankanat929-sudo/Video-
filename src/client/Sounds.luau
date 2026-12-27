--[[
	Звуки. Собраны из файлов, встроенных в клиент Roblox: загружать ничего не нужно.
	Чтобы поставить свой звук, загрузите его в Creator Hub и замените id на "rbxassetid://...".

	Поле notes — список нот: { задержка, высота, до какой высоты скользит, длина, файл, громкость }.
	Последние четыре необязательны. fx — эффекты: reverb, distort, tremolo, chorus (сила 0..1).
	Sounds.play(имя) — в интерфейсе; Sounds.at(имя, точка) — в мире, тише с расстоянием.
]]
local ContentProvider = game:GetService("ContentProvider")
local SoundService = game:GetService("SoundService")
local TweenService = game:GetService("TweenService")

local S = "rbxasset://sounds/"
local PING = S .. "electronicpingshort.wav"
local CLICK = S .. "clickfast.wav"
local SLASH = S .. "swordslash.wav"
local LUNGE = S .. "swordlunge.wav"
local BOOM = S .. "impact_explosion_03.mp3"
local SPLASH = S .. "impact_water.mp3"
local WIND = S .. "action_falling.mp3"
local SWIM = S .. "action_swim.mp3"
local LAND = S .. "action_jump_land.mp3"
local JUMP = S .. "action_jump.mp3"
local SNAP = S .. "snap.mp3"

-- Чем заменить файл, если в этой версии Roblox его нет: { файл, поправка высоты }
local BACKUP: { [string]: { any } } = {
	[BOOM] = { LUNGE, 0.45 }, [SPLASH] = { SLASH, 0.6 }, [WIND] = { SLASH, 0.4 }, [SWIM] = { SLASH, 0.7 },
	[LAND] = { CLICK, 0.5 }, [JUMP] = { SLASH, 1.3 }, [SNAP] = { CLICK, 1.2 },
}

local LIBRARY: { [string]: any } = {
	---------------------------------------------- интерфейс
	click = { id = CLICK, volume = 0.5, notes = { { 0, 1 } } },
	open = { id = CLICK, volume = 0.5, notes = { { 0, 0.8 }, { 0.05, 1.2 }, { 0.02, 1.6, 2, 0.3, JUMP, 0.12 } } },
	error = { id = PING, volume = 0.35, notes = { { 0, 0.55 }, { 0.1, 0.45 } } },
	coin = { id = PING, volume = 0.35, notes = { { 0, 1.6 }, { 0.06, 2.1 }, { 0.11, 2.6 } } },
	buy = { id = PING, volume = 0.45, notes = { { 0, 1 }, { 0.08, 1.25 }, { 0.16, 1.5 }, { 0, 0.9, nil, nil, CLICK, 0.5 } } },
	notify = { id = PING, volume = 0.25, notes = { { 0, 1.2 } } },
	quest = { id = PING, volume = 0.5, fx = { reverb = 0.4 }, notes = { { 0, 1 }, { 0.1, 1.26 }, { 0.2, 1.5 }, { 0.34, 1.26 }, { 0.44, 2 }, { 0.44, 1 } } },
	crystal = { id = PING, volume = 0.4, fx = { reverb = 0.6 }, notes = { { 0, 2.2 }, { 0.05, 2.8 }, { 0.12, 3.4 } } },
	event = { id = PING, volume = 0.6, fx = { reverb = 0.6 }, notes = { { 0, 0.5, 1, 0.6 }, { 0.3, 0.75 }, { 0.3, 1.5 }, { 0.5, 1 }, { 0.5, 2 }, { 0, 0.7, nil, 1, BOOM, 0.35 } } },
	shield = { id = PING, volume = 0.45, fx = { reverb = 0.5, chorus = 0.6 }, notes = { { 0, 0.4, 1.6, 0.7 }, { 0.05, 0.6, 1.8, 0.7, WIND, 0.3 } } },
	alarm = { id = PING, volume = 0.7, notes = { { 0, 0.8 }, { 0.15, 1.2 }, { 0.3, 0.8 }, { 0.45, 1.2 }, { 0.6, 0.8 }, { 0.75, 1.2 } } },
	rebirth = { id = PING, volume = 0.6, fx = { reverb = 0.8 }, notes = { { 0, 0.5 }, { 0.12, 0.75 }, { 0.24, 1 }, { 0.36, 1.5 }, { 0.48, 2 }, { 0.6, 3 }, { 0.6, 0.6, nil, 1.6, BOOM, 0.5 }, { 0, 0.5, 2, 0.8, WIND, 0.4 } } },
	stolen = { id = PING, volume = 0.55, notes = { { 0, 1.5 }, { 0.08, 1.12 }, { 0.16, 1.5 }, { 0.24, 2.25 }, { 0, 1.4, nil, nil, SLASH, 0.4 } } },
	lab = { id = PING, volume = 0.4, fx = { tremolo = 0.8, reverb = 0.4 }, notes = { { 0, 0.4, 2.4, 1.2 }, { 0.2, 0.5, nil, 1.1, SWIM, 0.5 } } },
	swing = { id = SLASH, volume = 0.5, notes = { { 0, 1 } } },
	hit = { id = LUNGE, volume = 0.6, notes = { { 0, 1.1 }, { 0, 1.3, nil, 0.4, LAND, 0.6 } } },
	---------------------------------------------- яйцо
	-- Без электронного писка: дерево, скорлупа, воздух и приглушённые колокольчики.
	-- Лучший вариант — свои записи из папки sounds/ (см. CustomSounds ниже), это замена на случай, если их нет.
	drop = { id = LAND, volume = 0.9, notes = { { 0, 0.62 }, { 0.3, 0.85, nil, nil, nil, 0.35 } } },
	shake = { id = LAND, volume = 0.55, fx = { soft = 0.3 }, notes = { { 0, 1.7, nil, 0.15 }, { 0.09, 2, nil, 0.12, nil, 0.3 } } },
	crack = { id = SNAP, volume = 0.5, notes = { { 0, 0.75 }, { 0.05, 1.05, nil, nil, nil, 0.3 }, { 0.11, 1.4, nil, nil, nil, 0.18 } } },
	charge = { id = WIND, volume = 0.45, fx = { reverb = 0.5 }, notes = { { 0, 0.7, 1.7, 0.8 }, { 0.1, 0.8, 1.9, 0.7, SWIM, 0.15 } } },
	burst = { id = SNAP, volume = 0.7, fx = { reverb = 0.25 }, notes = { { 0, 0.55 }, { 0.02, 0.8 }, { 0.07, 1.15, nil, nil, nil, 0.4 }, { 0.12, 1.5, nil, nil, nil, 0.25 }, { 0, 0.5, nil, nil, LAND, 0.9 }, { 0, 1.5, 0.7, 0.4, WIND, 0.4 } } },
	suspense = { id = LAND, volume = 0.8, fx = { reverb = 0.5 }, notes = { { 0, 0.45 }, { 0.35, 0.5 }, { 0.7, 0.56 }, { 0, 0.5, 0.9, 1.1, WIND, 0.2 } } },
	reveal = { id = PING, volume = 0.22, fx = { reverb = 0.8, soft = 1 }, notes = { { 0, 0.75 }, { 0.09, 0.94 }, { 0.18, 1.12 }, { 0.3, 1.5 }, { 0, 1.2, nil, nil, JUMP, 0.35 } } },
	epic = { id = PING, volume = 0.26, fx = { reverb = 1, soft = 1 }, notes = { { 0, 0.5 }, { 0, 0.75 }, { 0.12, 0.94 }, { 0.24, 1.12 }, { 0.36, 1.5 }, { 0.55, 0.75 }, { 0.55, 1.12 }, { 0.55, 1.88 }, { 0.55, 0.6, nil, nil, LAND, 0.7 } } },
	secret = { id = PING, volume = 0.28, fx = { reverb = 1, soft = 1 }, notes = { { 0, 0.42 }, { 0, 0.5 }, { 0.25, 0.63 }, { 0.5, 0.75 }, { 0.75, 1 }, { 1, 0.5 }, { 1, 0.75 }, { 1, 1.26 }, { 1, 1.5 }, { 0, 0.5, nil, nil, LAND, 0.9 }, { 1, 0.6, nil, 1.6, BOOM, 0.35 } } },
	---------------------------------------------- способности (имена как в SpecimenFX.kinds)
	electric = { id = PING, volume = 0.4, fx = { distort = 0.7, tremolo = 1 }, notes = { { 0, 2.6, 0.7, 0.35 }, { 0.16, 3, 0.8, 0.3 }, { 0.3, 2.2, 0.5, 0.3 } } },
	fire = { id = WIND, volume = 0.6, fx = { distort = 0.3 }, notes = { { 0.2, 0.7, 1.1, 1.1 }, { 0.2, 0.8, nil, 0.8, BOOM, 0.25 } } },
	frost = { id = WIND, volume = 0.45, fx = { reverb = 0.7 }, notes = { { 0.2, 1.6, 2.1, 1.1 }, { 0.3, 2.6, nil, nil, PING, 0.15 }, { 0.6, 3.1, nil, nil, PING, 0.15 } } },
	plasma = { id = WIND, volume = 0.5, fx = { chorus = 0.8 }, notes = { { 0.2, 1, 1.6, 1 }, { 0.2, 0.5, 1.4, 0.7, PING, 0.25 } } },
	toxic = { id = SWIM, volume = 0.6, notes = { { 0, 0.7, 1.1, 1 } } },
	portal = { id = WIND, volume = 0.5, fx = { reverb = 0.9, chorus = 0.6 }, notes = { { 0, 0.5, 1.5, 1 }, { 0, 0.3, 0.9, 1, PING, 0.35 } } },
	teleport = { id = PING, volume = 0.4, fx = { chorus = 0.7 }, notes = { { 0, 0.8, 3, 0.35 }, { 0.5, 3, 0.8, 0.35 } } },
	gaze = { id = PING, volume = 0.35, fx = { tremolo = 0.6 }, notes = { { 0, 0.6, 0.9, 1 } } },
	cosmic = { id = PING, volume = 0.35, fx = { reverb = 1 }, notes = { { 0, 1 }, { 0.2, 1.5 }, { 0.4, 2.25 }, { 0.6, 3 } } },
	quake = { id = BOOM, volume = 0.5, notes = { { 0.45, 0.7, nil, 1.2 }, { 0.45, 0.6, nil, nil, LAND, 0.8 } } },
	beam = { id = PING, volume = 0.4, fx = { reverb = 0.7 }, notes = { { 0, 0.4, 2, 0.8 }, { 0.5, 0.9, nil, 1, BOOM, 0.3 } } },
	-- шесть видов с собственными позами: по времени движения
	bubbles = { id = SWIM, volume = 0.45, notes = {
		{ 0.1, 0.8, 1.8, 0.9 }, { 1.1, 1.5, 2.2, 0.3, JUMP, 0.4 }, { 1.15, 2.2, 3, 0.15, PING, 0.2 }, { 1.3, 2.6, 3.4, 0.15, PING, 0.2 }, { 1.42, 2.3, 3.2, 0.15, PING, 0.2 }, { 1.6, 2.9, 3.8, 0.15, PING, 0.15 },
	} },
	spit = { id = SWIM, volume = 0.5, notes = { { 0.15, 0.6, 1.1, 0.8 }, { 1, 1.5, nil, 0.3, JUMP, 0.6 }, { 1.45, 1.3, nil, 0.9, SPLASH, 0.6 } } },
	crystals = { id = PING, volume = 0.3, fx = { reverb = 0.9 }, notes = {
		{ 0.2, 0.5, 0.85, 0.5 }, { 0.7, 0.85, 0.6, 1.1 }, { 0.4, 2 }, { 0.55, 2.25 }, { 0.7, 2.5 }, { 0.85, 3 }, { 1.55, 1.5 }, { 1.55, 2.25 }, { 1.55, 1.2, nil, 0.8, BOOM, 0.25 },
	} },
	gadgets = { id = PING, volume = 0.3, notes = {
		{ 0.05, 1.5, 2, 0.12 }, { 0.2, 1.9, 2.5, 0.12 }, { 0.4, 1.2, 2.4, 0.3 }, { 0.7, 2.8, 0.8, 0.25 }, { 1.24, 2.4, 0.6, 0.25 }, { 1.8, 3, 0.8, 0.25 }, { 2.3, 2, nil, nil, nil, 0.2 }, { 2.4, 2.6, nil, nil, nil, 0.2 },
	} },
	plasmaBreath = { id = WIND, volume = 0.65, fx = { distort = 0.45, reverb = 0.4 }, notes = { { 0.15, 0.35, 0.6, 0.9 }, { 0.5, 0.35, 0.25, 0.7, LUNGE, 0.6 }, { 1.2, 0.8, 1.3, 1.1 }, { 1.2, 0.9, nil, 1.2, BOOM, 0.45 }, { 1.2, 0.5, 1.6, 0.8, PING, 0.2 } } },
	rift = { id = WIND, volume = 0.5, fx = { reverb = 1, chorus = 0.8 }, notes = {
		{ 0.1, 0.3, 1.2, 1.6 }, { 0.5, 0.35, nil, 1.6, BOOM, 0.5 }, { 0.5, 0.3, 0.22, 1.5, PING, 0.5 }, { 0.9, 3, 0.5, 0.12, PING, 0.2 }, { 1.4, 2.6, 0.4, 0.12, PING, 0.2 }, { 2, 3.2, 0.5, 0.12, PING, 0.2 }, { 2.7, 1.2, 0.3, 0.5, PING, 0.35 },
	} },
	---------------------------------------------- голоса: когда к существу подходят и когда оно вылупилось
	hello = { id = JUMP, volume = 0.3, notes = { { 0, 1.4, 1.8, 0.3 } } },
	voiceBubbleBlob = { id = PING, volume = 0.22, notes = { { 0, 1.8, 2.6, 0.14 }, { 0.16, 2.2, 3.2, 0.16 } } },
	voiceToxicFrog = { id = LUNGE, volume = 0.45, fx = { tremolo = 1 }, notes = { { 0, 0.5, 0.75, 0.22 }, { 0.26, 0.55, 0.85, 0.25 } } },
	voiceCrystalWolf = { id = PING, volume = 0.25, fx = { reverb = 0.7 }, notes = { { 0, 0.7, 1, 0.25 }, { 0.25, 1, 0.75, 0.6 } } },
	voiceCyberMonkey = { id = PING, volume = 0.22, notes = { { 0, 1.6, 2.2, 0.08 }, { 0.1, 1.6, 2.4, 0.08 }, { 0.2, 1.8, 2.8, 0.08 }, { 0.32, 2.6, 1.6, 0.12 } } },
	voicePlasmaDragon = { id = LUNGE, volume = 0.6, fx = { distort = 0.4, reverb = 0.3 }, notes = { { 0, 0.4, 0.28, 0.8 }, { 0, 0.5, 0.35, 0.7, WIND, 0.4 } } },
	voiceExperimentZero = { id = PING, volume = 0.35, fx = { reverb = 1, chorus = 1 }, notes = { { 0, 0.35, 0.25, 0.9 }, { 0.2, 0.52, 0.37, 0.8 } } },
}

local EFFECTS: { [string]: { any } } = {
	reverb = { "ReverbSoundEffect", function(e, k)
		e.DecayTime, e.WetLevel, e.DryLevel = 1 + k * 2.5, -14 + k * 10, 0
	end },
	distort = { "DistortionSoundEffect", function(e, k)
		e.Level = k
	end },
	tremolo = { "TremoloSoundEffect", function(e, k)
		e.Depth, e.Duty, e.Frequency = k, 0.5, 18
	end },
	-- срезает верхние частоты: резкий сигнал становится мягким, как маримба
	soft = { "EqualizerSoundEffect", function(e, k)
		e.HighGain, e.MidGain, e.LowGain = -40 * k, -6 * k, 3
	end },
	chorus = { "ChorusSoundEffect", function(e, k)
		e.Depth, e.Mix, e.Rate = 0.4 * k, 0.5 * k, 2
	end },
}

local Sounds = { library = LIBRARY }

-- Файлы проверяются один раз при входе; пропавшие заменяются из BACKUP
local missing: { [string]: boolean } = {}
task.spawn(function()
	local list = {}
	local files = {}
	for id in BACKUP do
		files[id] = true
	end
	local own = SoundService:FindFirstChild("CustomSounds")
	for _, s in own and own:GetChildren() or {} do
		if s:IsA("Sound") and s.SoundId ~= "" then
			files[s.SoundId] = true
		end
	end
	for id in files do
		-- именно объекты Sound: строку Roblox может принять за картинку
		local probe = Instance.new("Sound")
		probe.SoundId = id
		table.insert(list, probe)
	end
	pcall(function()
		ContentProvider:PreloadAsync(list, function(id: string, status: Enum.AssetFetchStatus)
			if status ~= Enum.AssetFetchStatus.Success then
				missing[id] = true
			end
		end)
	end)
end)

local function note(s: any, n: any, parent: Instance, near: boolean)
	local id, pitch = n[5] or s.id, 1
	if missing[id] then
		pitch = BACKUP[id][2]
		id = BACKUP[id][1]
	end
	local sound = Instance.new("Sound")
	sound.SoundId = id
	sound.Volume = n[6] or s.volume
	sound.PlaybackSpeed = n[2] * pitch
	if near then
		sound.RollOffMode = Enum.RollOffMode.InverseTapered
		sound.RollOffMinDistance = 10
		sound.RollOffMaxDistance = 70
	end
	for name, k in s.fx or {} do
		local e = Instance.new(EFFECTS[name][1]) :: any
		EFFECTS[name][2](e, k)
		e.Parent = sound
	end
	sound.Parent = parent
	sound:Play()
	local length = n[4]
	if n[3] then
		TweenService:Create(sound, TweenInfo.new(length or 0.3), { PlaybackSpeed = n[3] * pitch }):Play()
	end
	if length then
		task.delay(length, function()
			TweenService:Create(sound, TweenInfo.new(0.15), { Volume = 0 }):Play()
		end)
	end
	-- запас по времени — на хвост эха
	task.delay(if length then length + 0.2 else 3, sound.Destroy, sound)
end

--[[ Свои звуки: SoundService/CustomSounds, имя объекта Sound = имя звука в LIBRARY.
	Если там вписан SoundId и он загрузился, играет он; иначе — набор из встроенных файлов. ]]
local function custom(name: string, parent: Instance, near: boolean): boolean
	local own = SoundService:FindFirstChild("CustomSounds")
	local source = own and own:FindFirstChild(name) :: Sound?
	if not source or source.SoundId == "" or missing[source.SoundId] then
		return false
	end
	local sound = source:Clone()
	if near then
		sound.RollOffMode = Enum.RollOffMode.InverseTapered
		sound.RollOffMinDistance = 10
		sound.RollOffMaxDistance = 70
	end
	sound.Parent = parent
	sound:Play()
	task.delay(6, sound.Destroy, sound)
	return true
end

function Sounds.play(name: string)
	if custom(name, SoundService, false) then
		return
	end
	local s = LIBRARY[name]
	for _, n in s.notes do
		task.delay(n[1], note, s, n, SoundService, false)
	end
end

function Sounds.at(name: string, position: Vector3)
	local s = LIBRARY[name]
	local last = 0
	local point = Instance.new("Attachment")
	point.WorldPosition = position
	point.Parent = workspace.Terrain
	if custom(name, point, true) then
		task.delay(6, point.Destroy, point)
		return
	end
	for _, n in s.notes do
		last = math.max(last, n[1])
		task.delay(n[1], note, s, n, point, true)
	end
	task.delay(last + 3.2, point.Destroy, point)
end

-- Имя голоса вида
function Sounds.voice(id: string): string
	return if LIBRARY["voice" .. id] then "voice" .. id else "hello"
end

return Sounds
