-- Всплывающие уведомления сверху экрана
local Shared = game:GetService("ReplicatedStorage").Shared
local Remotes = require(Shared.Remotes)
local Sounds = require(script.Parent.Parent.Sounds)
local Kit = require(script.Parent.Parent.UI.Kit)

local C = Kit.C
local COLORS = { info = C.blue, good = C.green, bad = C.red, alert = C.orange }
local MAX = 3

local NotificationController = {}
local holder
local active: { any } = {}
local order = 0

local function dismiss(item)
	local i = table.find(active, item)
	if not i then
		return
	end
	table.remove(active, i)
	Kit.tween(item.scale, 0.18, { Scale = 0 })
	task.delay(0.2, item.frame.Destroy, item.frame)
end

function NotificationController.show(text: string, kind: string)
	-- одинаковое сообщение не копим, а продлеваем
	for _, item in active do
		if item.text == text then
			item.expires = os.clock() + 3
			return
		end
	end
	if #active >= MAX then
		dismiss(active[1])
	end
	order += 1
	local color = COLORS[kind] or C.blue
	local frame = Kit.make("Frame", { LayoutOrder = order, Size = UDim2.fromOffset(520, 40), BackgroundColor3 = C.cardDark, BackgroundTransparency = 0.1, Parent = holder }, { Kit.corner(12), Kit.stroke(3, color) })
	Kit.text({ Text = text, TextSize = 20, Size = UDim2.new(1, -20, 1, -8), Position = UDim2.fromOffset(10, 4), Parent = frame })
	local scale = Kit.make("UIScale", { Scale = 0.5, Parent = frame })
	Kit.tween(scale, 0.25, { Scale = 1 }, Enum.EasingStyle.Back)
	Sounds.play(if kind == "bad" then "error" else "notify")
	table.insert(active, { text = text, frame = frame, scale = scale, expires = os.clock() + (if kind == "alert" then 5 else 3) })
end

function NotificationController.start()
	holder = Kit.make("Frame", { Name = "Toasts", BackgroundTransparency = 1, AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 62), Size = UDim2.fromOffset(540, 200), ZIndex = 60, Parent = Kit.gui() }, {
		Kit.make("UIListLayout", { Padding = UDim.new(0, 8), HorizontalAlignment = Enum.HorizontalAlignment.Center, SortOrder = Enum.SortOrder.LayoutOrder }),
	})
	Kit.scaled(holder)
	-- при открытой панели поднимаемся к самому верху, чтобы не закрывать её кнопки
	Kit.onPanel(function(panel)
		holder.Position = UDim2.new(0.5, 0, 0, if panel then 4 else 62)
	end)
	Kit.setToast(NotificationController.show)
	Remotes.event("Notify").OnClientEvent:Connect(NotificationController.show)
	task.spawn(function()
		while true do
			task.wait(0.2)
			for _, item in table.clone(active) do
				if os.clock() > item.expires then
					dismiss(item)
				end
			end
		end
	end)
end

return NotificationController
