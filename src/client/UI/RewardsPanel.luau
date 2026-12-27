-- Награды: вход каждый день, подарки за время в игре, промокоды, бонус за друзей.
local SocialService = game:GetService("SocialService")
local Shared = game:GetService("ReplicatedStorage").Shared
local Rewards = require(Shared.Config.Rewards)
local Eggs = require(Shared.Config.Eggs)
local Formulas = require(Shared.Formulas)
local Format = require(Shared.Format)
local State = require(script.Parent.Parent.State)
local Kit = require(script.Parent.Kit)
local Reveal = require(script.Parent.Reveal)

local C = Kit.C
local make = Kit.make

local function describe(r): (string, string)
	if r.egg then
		return "🥚", Eggs.byId[Formulas.bonusEgg(State.data.rebirths + r.egg)].name
	end
	return "💵", Format.money(Formulas.reward(r, State.player:GetAttribute("Income") or 0))
end

return function()
	local panel = Kit.panel("Rewards", "🎁 FREE REWARDS", C.pink, Vector2.new(800, 560))
	local c = panel.content
	local function title(text: string, y: number)
		return Kit.text({ Text = text, TextSize = 19, TextColor3 = C.yellow, TextXAlignment = Enum.TextXAlignment.Left, Size = UDim2.new(1, -8, 0, 24), Position = UDim2.fromOffset(4, y), Parent = c })
	end

	title("📅 LOG IN 7 DAYS IN A ROW", 0)
	local days = {}
	for i, r in Rewards.daily do
		local f = Kit.card({ Name = "Day" .. i, Size = UDim2.fromOffset(102, 112), Position = UDim2.fromOffset((i - 1) * 111, 28), Parent = c })
		Kit.text({ Text = "Day " .. i, TextSize = 17, Size = UDim2.new(1, -8, 0, 20), Position = UDim2.fromOffset(4, 4), Parent = f })
		local icon = Kit.text({ Text = "", TextSize = 36, Stroke = 0, Size = UDim2.new(1, 0, 0, 44), Position = UDim2.fromOffset(0, 26), Parent = f })
		local what = Kit.text({ Text = "", TextSize = 16, TextColor3 = C.green, Size = UDim2.new(1, -8, 0, 32), Position = UDim2.fromOffset(4, 74), Parent = f })
		days[i] = { r = r, frame = f, border = f:FindFirstChildOfClass("UIStroke"), icon = icon, what = what }
	end
	local claim = Kit.button({ Name = "ClaimDaily", Text = "", TextSize = 22, Size = UDim2.fromOffset(280, 42), AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 148), Parent = c, OnClick = function()
		Reveal.claim("ClaimDaily")
	end })

	title("⏱ PLAY TODAY", 196)
	local gifts = {}
	for i, r in Rewards.gifts do
		local f = Kit.card({ Name = "Gift" .. i, Size = UDim2.fromOffset(249, 96), Position = UDim2.fromOffset((i - 1) * 259, 222), Parent = c })
		local icon = Kit.text({ Text = "", TextSize = 38, Stroke = 0, Size = UDim2.fromOffset(56, 56), Position = UDim2.fromOffset(6, 20), Parent = f })
		local what = Kit.text({ Text = "", TextSize = 20, TextColor3 = C.green, Size = UDim2.fromOffset(174, 28), Position = UDim2.fromOffset(66, 8), Parent = f })
		local take = Kit.button({ Name = "Claim", Text = "", TextSize = 20, Size = UDim2.fromOffset(170, 44), Position = UDim2.fromOffset(68, 42), Parent = f, OnClick = function()
			Reveal.claim("ClaimGift")
		end })
		gifts[i] = { r = r, icon = icon, what = what, take = take }
	end

	local code = Kit.card({ Name = "Code", Size = UDim2.new(1, -2, 0, 62), Position = UDim2.fromOffset(0, 330), Parent = c })
	Kit.text({ Text = "🎟 CODE", TextSize = 22, Size = UDim2.fromOffset(120, 40), Position = UDim2.fromOffset(10, 11), Parent = code })
	local box = make("TextBox", {
		Name = "Box", Text = "", PlaceholderText = "type a code here", Font = Kit.FONT, TextSize = 22, TextColor3 = C.white, PlaceholderColor3 = C.dim, ClearTextOnFocus = false,
		BackgroundColor3 = C.cardDark, Size = UDim2.new(1, -310, 0, 42), Position = UDim2.fromOffset(138, 10), Parent = code,
	}, { Kit.corner(10), Kit.stroke(2) })
	Kit.button({ Name = "Redeem", Text = "REDEEM", TextSize = 20, Size = UDim2.fromOffset(150, 42), Position = UDim2.new(1, -160, 0, 10), Parent = code, OnClick = function()
		local text = box.Text
		if #text > 0 and #text <= 40 and Reveal.claim("RedeemCode", text) then
			box.Text = ""
		end
	end })

	local friends = Kit.card({ Name = "Friends", Size = UDim2.new(1, -2, 0, 62), Position = UDim2.fromOffset(0, 404), Parent = c })
	local count = Kit.text({ Text = "", TextSize = 20, TextXAlignment = Enum.TextXAlignment.Left, Size = UDim2.new(1, -190, 0, 42), Position = UDim2.fromOffset(14, 10), Parent = friends })
	Kit.button({ Name = "Invite", Text = "INVITE", Color = C.blue, TextSize = 20, Size = UDim2.fromOffset(150, 42), Position = UDim2.new(1, -160, 0, 10), Parent = friends, OnClick = function()
		pcall(function()
			SocialService:PromptGameInvite(State.player)
		end)
	end })

	local function refresh()
		if not State.loaded then
			return
		end
		local next_, ready = State.daily()
		for i, d in days do
			d.icon.Text, d.what.Text = describe(d.r)
			local taken = if ready then i < next_ else i <= State.data.daily.streak
			if taken then
				d.icon.Text = "✅"
			end
			d.border.Color = if ready and i == next_ then C.yellow else C.stroke
			d.frame.BackgroundColor3 = if ready and i == next_ then C.purple else C.card
		end
		local left = 86400 - workspace:GetServerTimeNow() % 86400
		claim.Label.Text = if ready then `CLAIM DAY {next_}` else string.format("Next in %dh %02dm", left // 3600, left % 3600 // 60)
		claim.BackgroundColor3 = if ready then C.green else C.gray
		local played, n = State.playedToday(), State.data.gifts.n
		for i, g in gifts do
			g.icon.Text, g.what.Text = describe(g.r)
			local wait_ = g.r.at * 60 - played
			g.take.Label.Text = if i <= n then "DONE ✔" elseif wait_ > 0 then Format.time(wait_) else "CLAIM"
			g.take.BackgroundColor3 = if i == n + 1 and wait_ <= 0 then C.green else C.gray
		end
		local f = State.player:GetAttribute("Friends") or 0
		count.Text = if f > 0 then `👥 {f} friend{if f > 1 then "s" else ""} here: +{math.round(f * Rewards.FRIEND_BONUS * 100)}% income!` else `👥 +{math.round(Rewards.FRIEND_BONUS * 100)}% income for each friend on your server`
	end
	panel.onOpen = refresh
	State.onChange(function()
		if Kit.isOpen("Rewards") then
			refresh()
		end
	end)
	task.spawn(function()
		while true do
			task.wait(0.5)
			if Kit.isOpen("Rewards") then
				refresh()
			end
		end
	end)
end
