local Events = require(game:GetService("ReplicatedStorage").Shared.Config.Events)
local Format = require(game:GetService("ReplicatedStorage").Shared.Format)
local State = require(script.Parent.Parent.State)
local Kit = require(script.Parent.Kit)

local C = Kit.C
local make = Kit.make

return function()
	local panel = Kit.panel("Events", "🎉 SERVER EVENTS", C.purple, Vector2.new(740, 540))
	local c = panel.content
	local head = make("Frame", { Name = "Head", Size = UDim2.new(1, 0, 0, 70), BackgroundColor3 = C.cardDark, Parent = c }, { Kit.corner(14), Kit.stroke(3, C.yellow) })
	local status = Kit.text({ Name = "Status", Text = "", TextSize = 28, TextColor3 = C.yellow, Size = UDim2.new(1, -20, 1, -16), Position = UDim2.fromOffset(10, 8), Parent = head })
	local rows = {}
	for i, e in Events.list do
		local f = make("Frame", { Name = e.id, Position = UDim2.fromOffset(0, 82 + (i - 1) * 78), Size = UDim2.new(1, 0, 0, 70), BackgroundColor3 = C.card, Parent = c }, { Kit.corner(12) })
		local border = Kit.stroke(3)
		border.Parent = f
		Kit.text({ Text = e.icon, TextSize = 42, Stroke = 0, Size = UDim2.fromOffset(60, 60), Position = UDim2.fromOffset(8, 5), Parent = f })
		Kit.text({ Text = e.name, TextSize = 24, TextColor3 = e.color, TextXAlignment = Enum.TextXAlignment.Left, Size = UDim2.new(1, -220, 0, 28), Position = UDim2.fromOffset(78, 7), Parent = f })
		Kit.text({ Text = e.desc, TextSize = 18, Stroke = 1, TextXAlignment = Enum.TextXAlignment.Left, Size = UDim2.new(1, -220, 0, 24), Position = UDim2.fromOffset(78, 38), Parent = f })
		local live = Kit.text({ Text = "LIVE", TextSize = 26, TextColor3 = C.green, Visible = false, Size = UDim2.fromOffset(110, 40), Position = UDim2.new(1, -124, 0, 15), Parent = f })
		rows[e.id] = { e = e, border = border, live = live }
	end
	local boss = Kit.card({ Name = "Boss", BackgroundColor3 = C.cardDark, AnchorPoint = Vector2.new(0, 1), Position = UDim2.fromScale(0, 1), Size = UDim2.new(1, 0, 0, 56), Parent = c })
	local bossText = Kit.text({ Text = "", TextSize = 22, Size = UDim2.new(1, -20, 1, -12), Position = UDim2.fromOffset(10, 6), Parent = boss })
	local function refresh()
		local now = workspace:GetServerTimeNow()
		bossText.Text = if workspace:GetAttribute("BossHp") then `👹 {workspace:GetAttribute("BossName")} is in the Event Zone! Hit it!` else `👹 Next boss in {Format.time(math.max(0, (workspace:GetAttribute("BossNext") or now) - now))}. Everyone who hits it gets paid!`
		local active, left = State.event()
		status.Text = if active then `{active.icon} {active.name} is live!  {Format.time(left)}` else `Next event in {Format.time(left)}`
		for _, r in rows do
			local on = r.e == active
			r.live.Visible = on
			r.border.Color = if on then r.e.color else C.stroke
		end
	end
	panel.onOpen = refresh
	task.spawn(function()
		while true do
			task.wait(0.5)
			if Kit.isOpen("Events") then
				refresh()
			end
		end
	end)
end
