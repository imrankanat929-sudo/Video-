-- Таблица игроков сервера. Данные — атрибуты игроков, которые ставит сервер.
local Players = game:GetService("Players")
local Format = require(game:GetService("ReplicatedStorage").Shared.Format)
local State = require(script.Parent.Parent.State)
local Kit = require(script.Parent.Kit)

local C = Kit.C
local make = Kit.make

local TABS = {
	{ id = "Money", text = "💵 Money", show = Format.money },
	{ id = "Income", text = "⚡ Income", show = function(n) return Format.money(n) .. "/s" end },
	{ id = "Steals", text = "🦹 Steals", show = Format.short },
	{ id = "Rebirths", text = "🌀 Rebirths", show = Format.short },
}
local MEDALS = { "🥇", "🥈", "🥉" }

return function()
	local panel = Kit.panel("Leaders", "🏆 LEADERBOARD", C.yellow, Vector2.new(640, 540))
	local c = panel.content
	local tab = TABS[1]
	local buttons = {}
	local refresh
	for i, t in TABS do
		buttons[i] = Kit.button({ Name = t.id, Text = t.text, TextSize = 19, Size = UDim2.new(0.25, -8, 0, 44), Position = UDim2.new((i - 1) * 0.25, 4, 0, 2), Parent = c, OnClick = function()
			tab = t
			refresh()
		end })
	end
	local rows = {}
	for i = 1, 8 do
		local f = make("Frame", { Name = "Row" .. i, Visible = false, Position = UDim2.fromOffset(0, 58 + (i - 1) * 49), Size = UDim2.new(1, 0, 0, 43), BackgroundColor3 = C.card, Parent = c }, { Kit.corner(10), Kit.stroke(2) })
		Kit.text({ Text = MEDALS[i] or tostring(i), TextSize = 26, Stroke = if i <= 3 then 0 else 2, Size = UDim2.fromOffset(46, 35), Position = UDim2.fromOffset(6, 4), Parent = f })
		local name = Kit.text({ Name = "Who", Text = "", TextSize = 22, TextXAlignment = Enum.TextXAlignment.Left, Size = UDim2.new(1, -250, 0, 31), Position = UDim2.fromOffset(60, 6), Parent = f })
		local value = Kit.text({ Name = "Value", Text = "", TextSize = 22, TextColor3 = C.green, TextXAlignment = Enum.TextXAlignment.Right, Size = UDim2.fromOffset(176, 31), Position = UDim2.new(1, -188, 0, 6), Parent = f })
		rows[i] = { frame = f, name = name, value = value }
	end

	function refresh()
		for i, t in TABS do
			buttons[i].BackgroundColor3 = if t == tab then C.orange else C.gray
		end
		local list = Players:GetPlayers()
		table.sort(list, function(a, b)
			local x, y = a:GetAttribute(tab.id) or 0, b:GetAttribute(tab.id) or 0
			return if x == y then a.UserId < b.UserId else x > y
		end)
		for i, r in rows do
			local p = list[i]
			r.frame.Visible = p ~= nil
			if p then
				r.name.Text = p.DisplayName
				r.value.Text = tab.show(p:GetAttribute(tab.id) or 0)
				r.frame.BackgroundColor3 = if p == State.player then C.blue else C.card
			end
		end
	end
	panel.onOpen = refresh
	task.spawn(function()
		while true do
			task.wait(1)
			if Kit.isOpen("Leaders") then
				refresh()
			end
		end
	end)
end
