--[[
	Защита от скоростных, телепортирующих и летающих читов.
	Персонажем управляет устройство игрока, поэтому сервер сверяет: мог ли он пробежать столько за это время
	и есть ли под ним земля. Не мог — возвращаем на последнее честное место; запас прощает лаги связи.
	Отключаем только за непрерывные нарушения: случайный сбой интернета до этого не дотянет.
	Кражу дополнительно и строже проверяет StealingService.
]]
local Players = game:GetService("Players")
local GameConfig = require(game:GetService("ReplicatedStorage").Shared.Config.GameConfig)

local GuardService = {}
local S: any

local STEP = 0.25
local FLAT = Vector3.new(1, 0, 1)
local MARGIN = 1.35 -- во сколько раз можно обгонять положенную скорость
local BANK_SECONDS, BANK_EXTRA = 2.5, 25 -- запас пути, который копится, пока связь тормозит
local AIR_TIME, AIR_HEIGHT = 4, 14 -- прыжок даже на Луне короче
local QUIET = 1 -- после нашего телепорта от клиента ещё идут старые координаты
local STRIKES, STRIKE_TIME = 16, 60 -- нарушения считаются не чаще раза в секунду

type Track = { character: Model, at: Vector3, bank: number, safe: CFrame, airAt: number?, from: Vector3?, quietUntil: number }
local tracks: { [Player]: Track } = {}
local strikes: { [Player]: { count: number, since: number } } = {}

local function bankMax(player: Player): number
	return math.max(S.CharacterService.speedOf(player), GameConfig.WALK_SPEED) * BANK_SECONDS + BANK_EXTRA
end

-- Принять нынешнее место игрока как честное (появление, перенос сервером)
function GuardService.trust(player: Player, from: Vector3?)
	local character, root = player.Character, S.BaseService.rootOf(player)
	if not character or not root then
		tracks[player] = nil
		return
	end
	tracks[player] = {
		character = character, at = root.Position, bank = bankMax(player), safe = root.CFrame, airAt = nil,
		from = from, quietUntil = if from then os.clock() + QUIET else 0,
	}
end

-- Любой перенос игрока сервером идёт отсюда, иначе защита примет его за чит
function GuardService.teleport(player: Player, at: CFrame)
	local character, root = player.Character, S.BaseService.rootOf(player)
	if not character then
		return
	end
	local from = root and root.Position
	character:PivotTo(at)
	GuardService.trust(player, from)
	S.StealingService.moved(player)
end

-- Мог ли игрок честно оказаться там, где он сейчас: проверка перед тем, как что-то ему отдать
function GuardService.honest(player: Player): boolean
	local t, root = tracks[player], S.BaseService.rootOf(player)
	return t ~= nil and root ~= nil and ((root.Position - t.at) * FLAT).Magnitude <= t.bank + 15
end

local function punish(player: Player, t: Track)
	local now = os.clock()
	local s = strikes[player]
	if not s or now - s.since > STRIKE_TIME then
		s = { count = 0, since = now }
		strikes[player] = s
	end
	s.count += 1
	if s.count >= STRIKES then
		player:Kick("Your movement looks wrong. If this is a mistake, check your connection and rejoin.")
		return
	end
	S.StealingService.cancel(player, "The specimen slipped away!") -- иначе возврат мог бы сам донести добычу до базы
	GuardService.teleport(player, t.safe)
	if tracks[player] then
		tracks[player].bank = GameConfig.WALK_SPEED -- после нарушения полного запаса нет
	end
end

function GuardService.step(dt: number)
	local now = os.clock()
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.RespectCanCollide = true
	local characters = {}
	for _, player in Players:GetPlayers() do
		table.insert(characters, player.Character)
	end
	params.FilterDescendantsInstances = characters
	for _, player in Players:GetPlayers() do
		local t, root = tracks[player], S.BaseService.rootOf(player)
		if not t or not root or t.character ~= player.Character then
			continue -- следить начинаем после появления (CharacterService.onCharacter)
		end
		local position = root.Position
		if now < t.quietUntil and t.from and (position - t.from).Magnitude < 25 then
			continue
		end
		t.bank = math.min(t.bank + (S.CharacterService.speedOf(player) * MARGIN + 2) * dt, bankMax(player))
		local moved = ((position - t.at) * FLAT).Magnitude
		if moved > t.bank then
			punish(player, t)
			continue
		end
		t.bank -= moved
		t.at = position
		if workspace:Blockcast(CFrame.new(position), Vector3.new(4, 1, 4), Vector3.new(0, -AIR_HEIGHT, 0), params) then
			t.airAt = nil
			t.safe = root.CFrame
		else
			local airAt = t.airAt or now
			t.airAt = airAt
			if now - airAt > AIR_TIME then
				punish(player, t)
			end
		end
	end
end

function GuardService.Init(services)
	S = services
	Players.PlayerRemoving:Connect(function(player)
		tracks[player] = nil
		strikes[player] = nil
	end)
end

function GuardService.Start()
	while true do
		local dt = task.wait(STEP)
		GuardService.step(dt or STEP)
	end
end

return GuardService
