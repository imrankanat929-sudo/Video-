local Shared = game:GetService("ReplicatedStorage").Shared
local Quests = require(Shared.Config.Quests)
local Eggs = require(Shared.Config.Eggs)
local EggModel = require(Shared.EggModel)
local Formulas = require(Shared.Formulas)
local Format = require(Shared.Format)
local State = require(script.Parent.Parent.State)
local Kit = require(script.Parent.Kit)
local Reveal = require(script.Parent.Reveal)

local C = Kit.C
local make = Kit.make

return function()
	local panel = Kit.panel("Quests", "📜 DAILY QUESTS", C.orange, Vector2.new(760, 560))
	local c = panel.content
	local timer = Kit.text({ Text = "", TextSize = 18, TextColor3 = C.dim, Size = UDim2.new(1, 0, 0, 22), Parent = c })
	local rows = {}
	for i, q in Quests.list do
		local f = make("Frame", { Name = q.id, Position = UDim2.fromOffset(0, 26 + (i - 1) * 69), Size = UDim2.new(1, 0, 0, 62), BackgroundColor3 = C.card, Parent = c }, { Kit.corner(12), Kit.stroke(3) })
		Kit.text({ Text = q.icon, TextSize = 36, Stroke = 0, Size = UDim2.fromOffset(52, 52), Position = UDim2.fromOffset(6, 5), Parent = f })
		local title = Kit.text({ Text = q.text, TextSize = 21, TextXAlignment = Enum.TextXAlignment.Left, Size = UDim2.new(1, -390, 0, 24), Position = UDim2.fromOffset(66, 6), Parent = f })
		local bar = make("Frame", { Size = UDim2.new(1, -390, 0, 20), Position = UDim2.fromOffset(66, 35), BackgroundColor3 = C.stroke, Parent = f }, { Kit.corner(10) })
		local fill = make("Frame", { Size = UDim2.fromScale(0, 1), BackgroundColor3 = C.orange, Parent = bar }, { Kit.corner(10) })
		local count = Kit.text({ Text = "", TextSize = 15, Size = UDim2.fromScale(1, 1), ZIndex = 2, Parent = bar })
		local reward = Kit.text({ Text = "", TextSize = 22, TextColor3 = C.green, Size = UDim2.fromOffset(140, 40), Position = UDim2.new(1, -312, 0, 11), Parent = f })
		local claim = Kit.button({ Name = "Claim", Text = "", TextSize = 20, Size = UDim2.fromOffset(150, 44), Position = UDim2.new(1, -160, 0, 9), Parent = f, OnClick = function()
			Kit.call("ClaimQuest", q.id)
		end })
		rows[q.id] = { q = q, title = title, fill = fill, count = count, reward = reward, claim = claim }
	end

	-- приз за все задания
	local bonus = make("Frame", { Name = "Bonus", AnchorPoint = Vector2.new(0, 1), Position = UDim2.fromScale(0, 1), Size = UDim2.new(1, 0, 0, 92), BackgroundColor3 = C.cardDark, Parent = c }, { Kit.corner(14), Kit.stroke(3, C.yellow) })
	local icon = make("Frame", { BackgroundTransparency = 1, Size = UDim2.fromOffset(86, 86), Position = UDim2.fromOffset(8, 3), Parent = bonus })
	local shown: string? = nil
	Kit.text({ Text = "🎁 Finish all quests", TextSize = 24, TextColor3 = C.yellow, TextXAlignment = Enum.TextXAlignment.Left, Size = UDim2.new(1, -300, 0, 30), Position = UDim2.fromOffset(104, 14), Parent = bonus })
	local prize = Kit.text({ Text = "", TextSize = 19, TextXAlignment = Enum.TextXAlignment.Left, Size = UDim2.new(1, -300, 0, 26), Position = UDim2.fromOffset(104, 48), Parent = bonus })
	local busy = false
	local take = Kit.button({ Name = "ClaimBonus", Text = "", TextSize = 22, Size = UDim2.fromOffset(170, 54), Position = UDim2.new(1, -182, 0, 19), Parent = bonus, OnClick = function()
		if busy or Reveal.playing then
			return
		end
		busy = true
		local ok, data = Kit.call("ClaimQuestBonus")
		busy = false
		if ok then
			Reveal.play(data)
		end
	end })

	local function refresh()
		local quests = State.data.quests
		if not quests then
			return
		end
		local income = State.player:GetAttribute("Income") or 0
		local claimed = 0
		for id, r in rows do
			local s = quests.list[id]
			local done = s.p >= s.g
			r.title.Text = Formulas.questText(r.q, s.g)
			r.fill.Size = UDim2.fromScale(s.p / s.g, 1)
			r.fill.BackgroundColor3 = if done then C.green else C.orange
			r.count.Text = if r.q.money then `{Format.money(s.p)} / {Format.money(s.g)}` else `{s.p} / {s.g}`
			r.reward.Text = "+" .. Format.money(Formulas.questReward(r.q, income))
			r.claim.Label.Text = if s.c then "DONE ✔" elseif done then "CLAIM" else "IN PROGRESS"
			r.claim.BackgroundColor3 = if done and not s.c then C.green else C.gray
			claimed += if s.c then 1 else 0
		end
		local eggId = Formulas.bonusEgg(State.data.rebirths)
		if shown ~= eggId then
			shown = eggId
			for _, old in icon:GetChildren() do
				old:Destroy()
			end
			Kit.viewport(EggModel.build(Eggs.byId[eggId], 6), 6, { Size = UDim2.fromScale(1, 1), Parent = icon })
		end
		prize.Text = `Prize: free {Eggs.byId[eggId].name}`
		take.Label.Text = if quests.bonus then "DONE ✔" elseif claimed == #Quests.list then "HATCH!" else `{claimed}/{#Quests.list}`
		take.BackgroundColor3 = if claimed == #Quests.list and not quests.bonus then C.yellow else C.gray
	end
	panel.onOpen = refresh
	State.onChange(function()
		if Kit.isOpen("Quests") then
			refresh()
		end
	end)
	task.spawn(function()
		while true do
			if Kit.isOpen("Quests") then
				local left = 86400 - workspace:GetServerTimeNow() % 86400
				timer.Text = string.format("New quests in %dh %02dm", left // 3600, left % 3600 // 60)
			end
			task.wait(0.5)
		end
	end)
end
