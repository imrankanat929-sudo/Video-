--[[
	События сервера: раз в EVENT_INTERVAL на EVENT_DURATION секунд включается следующее из Config/Events.
	Клиенты узнают о них из атрибутов workspace: EventId, EventEnds, EventNext (время GetServerTimeNow).
]]
local Players = game:GetService("Players")
local Shared = game:GetService("ReplicatedStorage").Shared
local GameConfig = require(Shared.Config.GameConfig)
local Events = require(Shared.Config.Events)
local Format = require(Shared.Format)

local EventService = {}
local S: any

local CRYSTAL_GAP, CRYSTAL_MAX, CRYSTAL_REACH = 1.5, 25, 5

local active: any = nil
local endsAt, nextAt, crystalAt = 0, 0, 0
local order = 0
local crystals: { BasePart } = {}
local folder: Folder

local function now(): number
	return workspace:GetServerTimeNow()
end

local function zone(): any
	return (workspace :: any).Map.EventZone
end

-- Множитель текущего события: "income", "luck", "mutationLuck", "mutationTime"
function EventService.mult(name: string): number
	return active and active[name] or 1
end

local function publish()
	workspace:SetAttribute("EventId", active and active.id or nil)
	workspace:SetAttribute("EventEnds", endsAt)
	workspace:SetAttribute("EventNext", nextAt)
end

local function clearCrystals()
	for _, c in crystals do
		c:Destroy()
	end
	table.clear(crystals)
end

function EventService.start(id: string)
	active = Events.byId[id]
	endsAt = now() + GameConfig.EVENT_DURATION
	nextAt = now() + GameConfig.EVENT_INTERVAL
	crystalAt = 0
	publish()
	S.Net.notifyAll(`{active.icon} {active.name}! {active.desc}`, "alert")
	S.Net.effectAll("EventStart", { id = id })
end

function EventService.stop()
	if not active then
		return
	end
	S.Net.notifyAll(`{active.icon} {active.name} is over`, "info")
	active = nil
	clearCrystals()
	publish()
end

function EventService.crystalReward(player: Player): number
	return math.floor(math.max(100, S.EconomyService.incomePerSecond(player) * 4))
end

-- Кристалл с деньгами; ими же усыпана Луна (MoonService)
function EventService.makeCrystal(center: CFrame, near: number, far: number, color: Color3, parent: Instance): BasePart
	local a, r = math.random() * math.pi * 2, near + math.random() * (far - near)
	local c = Instance.new("Part")
	c.Name = "Crystal"
	c.Size = Vector3.new(1.6, 3.2, 1.6)
	c.Color = color
	c.Material = Enum.Material.Neon
	c.Anchored = true
	c.CanCollide = false
	c.CanTouch = false
	c.CanQuery = false
	c.CFrame = center * CFrame.new(math.cos(a) * r, 3, math.sin(a) * r) * CFrame.Angles(0, a, 0.3)
	c:SetAttribute("Anim", "spin")
	c:SetAttribute("Speed", 2)
	c:AddTag("MapAnim")
	c.Parent = parent
	return c
end

function EventService.collect(crystals: { BasePart })
	for _, player in Players:GetPlayers() do
		local root = S.PlayerDataService.get(player) and S.BaseService.rootOf(player)
		if root then
			for i = #crystals, 1, -1 do
				local c = crystals[i]
				if (c.Position - root.Position).Magnitude < CRYSTAL_REACH and S.GuardService.honest(player) then
					table.remove(crystals, i)
					local amount = EventService.crystalReward(player)
					S.EconomyService.add(player, amount)
					S.Net.effect(player, "Crystal", { amount = amount, position = c.Position })
					c:Destroy()
				end
			end
		end
	end
end

local function setBoard(top: string, bottom: string)
	for _, gui in zone().EventBoard:GetChildren() do
		if gui:IsA("SurfaceGui") then
			(gui :: any).Line1.Text = top;
			(gui :: any).Line2.Text = bottom
		end
	end
end

function EventService.step()
	local t = now()
	if active and t >= endsAt then
		EventService.stop()
	end
	if t >= nextAt then
		order = order % #Events.list + 1
		EventService.start(Events.list[order].id)
	end
	if active and active.crystals then
		if t >= crystalAt and #crystals < CRYSTAL_MAX then
			crystalAt = t + CRYSTAL_GAP
			table.insert(crystals, EventService.makeCrystal(zone().Center.CFrame, 8, 32, active.color, folder))
		end
		EventService.collect(crystals)
	end
end

function EventService.Init(services)
	S = services
	folder = Instance.new("Folder")
	folder.Name = "Crystals"
	folder.Parent = zone()
	order = math.random(0, #Events.list - 1)
	nextAt = now() + GameConfig.EVENT_FIRST
	publish()
end

function EventService.Start()
	local label = 0
	while true do
		task.wait(0.2)
		EventService.step()
		local t = now()
		if t >= label then
			label = t + 1
			if active then
				setBoard(active.name:upper(), Format.time(endsAt - t))
			else
				setBoard("NEXT EVENT", Format.time(nextAt - t))
			end
		end
	end
end

return EventService
