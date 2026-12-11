--!strict
-- HUD: верхняя панель (круг, цепь, пирамида, Robux), боковые кнопки, тосты и баннеры.

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local SocialService = game:GetService("SocialService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local GameData = require(ReplicatedStorage.Shared.GameData)
local Remotes = require(ReplicatedStorage.Shared.Remotes)
local Theme = require(script.Parent.Theme)

local C = Theme.Colors
local Hud = {}

local App: any = nil
local gui: ScreenGui
local toastHolder: Frame
local bannerHolder: Frame

local chips: { [string]: any } = {}
local buttons: { [string]: TextButton } = {}
local letterButton: TextButton
local luckChip: Frame
local luckLabel: TextLabel

local function chip(parent: Instance, name: string, order: number, width: number): (Frame, TextLabel, TextLabel)
	local frame = Theme.New("Frame", {
		Name = name,
		Size = UDim2.fromOffset(width, 54),
		BackgroundColor3 = C.Bg,
		BackgroundTransparency = 0.1,
		LayoutOrder = order,
		Parent = parent,
	})
	Theme.Corner(frame, 12)
	Theme.Stroke(frame, C.Gold, 1.5, 0.3)
	local caption = Theme.Label({
		Name = "Caption",
		Text = "",
		Font = Theme.Font,
		TextColor3 = C.Muted,
		Size = UDim2.new(1, -12, 0, 16),
		Position = UDim2.fromOffset(6, 4),
		MaxTextSize = 13,
		Parent = frame,
	})
	local value = Theme.Label({
		Name = "Value",
		Text = "",
		Font = Theme.FontBlack,
		Size = UDim2.new(1, -12, 0, 26),
		Position = UDim2.fromOffset(6, 20),
		MaxTextSize = 20,
		Parent = frame,
	})
	return frame, caption, value
end

local function buildTopBar()
	local bar = Theme.New("Frame", {
		Name = "TopBar",
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0, 6),
		Size = UDim2.fromOffset(760, 54),
		BackgroundTransparency = 1,
		Parent = gui,
	})
	Theme.List(bar, 8, true)

	local f1, c1, v1 = chip(bar, "Circle", 1, 190)
	c1.Text = "Письмо счастья"
	chips.Circle = { Frame = f1, Value = v1 }

	local f2, c2, v2 = chip(bar, "Chain", 2, 170)
	c2.Text = "Цепь Счастья"
	chips.Chain = { Frame = f2, Value = v2, Caption = c2 }

	local f3, c3, v3 = chip(bar, "Pyramid", 3, 190)
	c3.Text = "Пирамида"
	v3.Size = UDim2.new(1, -12, 0, 20)
	local barBg = Theme.New("Frame", {
		Name = "Progress",
		Size = UDim2.new(1, -16, 0, 7),
		Position = UDim2.new(0, 8, 1, -11),
		BackgroundColor3 = C.PanelLight,
		Parent = f3,
	})
	Theme.Corner(barBg, 4)
	local fill = Theme.New("Frame", {
		Name = "Fill",
		Size = UDim2.fromScale(0, 1),
		BackgroundColor3 = C.Gold,
		Parent = barBg,
	})
	Theme.Corner(fill, 4)
	chips.Pyramid = { Frame = f3, Value = v3, Fill = fill }

	local f4, c4, v4 = chip(bar, "Robux", 4, 180)
	c4.Text = "Заработано (до комиссии)"
	chips.Robux = { Frame = f4, Value = v4 }

	luckChip = Theme.New("Frame", {
		Name = "Luck",
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0, 66),
		Size = UDim2.fromOffset(260, 28),
		BackgroundColor3 = C.Purple,
		BackgroundTransparency = 0.15,
		Visible = false,
		Parent = gui,
	})
	Theme.Corner(luckChip, 14)
	luckLabel = Theme.Label({ Text = "", Font = Theme.FontBold, Size = UDim2.fromScale(1, 1), MaxTextSize = 16, Parent = luckChip })
end

local function invite()
	local player = Players.LocalPlayer
	local ok, canInvite = pcall(function()
		return SocialService:CanSendGameInviteAsync(player)
	end)
	if ok and canInvite then
		local success = pcall(function()
			SocialService:PromptGameInvite(player)
		end)
		if not success then
			Hud.Toast("Не удалось открыть окно приглашения", "warn")
		end
	else
		Hud.Toast("Приглашения недоступны на этом устройстве/аккаунте", "warn")
	end
end

local function buildSideButtons()
	local isTouch = UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled
	local holder = Theme.New("Frame", {
		Name = "SideButtons",
		AnchorPoint = isTouch and Vector2.new(0.5, 1) or Vector2.new(1, 0.5),
		Position = isTouch and UDim2.new(0.5, 0, 1, -8) or UDim2.new(1, -10, 0.5, 0),
		Size = isTouch and UDim2.fromOffset(640, 56) or UDim2.fromOffset(210, 420),
		BackgroundTransparency = 1,
		Parent = gui,
	})
	Theme.List(holder, 8, isTouch)

	local defs: { { any } } = {
		{ "Invite", "Пригласить друга\n(+Буст цепи)", C.Hot, invite },
		{ "Inventory", "🥚 Яйца", nil, function()
			App.Open("Inventory")
		end },
		{ "Booth", "🏪 Прилавок", nil, function()
			App.Open("Booth")
		end },
		{ "Dynasty", "👑 Династия", nil, function()
			App.Open("Dynasty")
		end },
		{ "Shop", "✨ Магазин", C.Purple, function()
			App.Open("Shop")
		end },
		{ "Home", "🏠 Домой", C.PanelLight, function()
			App.Action("TeleportHome")
		end },
	}
	for i, def in defs do
		local button = Theme.Button({
			Name = def[1],
			Text = def[2],
			Color = def[3],
			TextColor3 = (def[3] == nil) and C.Bg or C.Text,
			Size = isTouch and UDim2.fromOffset(98, 52) or UDim2.fromOffset(200, 52),
			LayoutOrder = i,
			MaxTextSize = 18,
			Parent = holder,
			OnClick = def[4],
		})
		buttons[def[1]] = button
	end

	letterButton = Theme.Button({
		Name = "Letter",
		Text = "📜 Письмо счастья",
		Color = C.GoldDark,
		TextColor3 = C.Text,
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0, 100),
		Size = UDim2.fromOffset(260, 50),
		Parent = gui,
		OnClick = function()
			App.Open("Letter")
		end,
	})
	letterButton.Visible = false
	task.spawn(function()
		while true do
			if letterButton.Visible then
				TweenService:Create(letterButton, TweenInfo.new(0.6), { BackgroundColor3 = C.Gold }):Play()
				task.wait(0.6)
				TweenService:Create(letterButton, TweenInfo.new(0.6), { BackgroundColor3 = C.GoldDark }):Play()
				task.wait(0.6)
			else
				task.wait(0.5)
			end
		end
	end)

	SocialService.GameInvitePromptClosed:Connect(function(sender: Instance, recipientIds: { any })
		if sender == Players.LocalPlayer then
			Remotes.Event("InviteResult"):FireServer(#recipientIds)
		end
	end)
end

local function refreshStatic(state: any)
	chips.Circle.Value.Text = string.format("Круг %s · %s", state.CircleRoman, state.MaterialName)
	chips.Pyramid.Value.Text = string.format("Ярус %d / %d", state.PyramidTier, state.MaxTiers)
	local fraction = state.PyramidTier >= state.MaxTiers and 1 or (state.PyramidTier + state.PyramidSteps / math.max(1, state.StepsNeeded)) / state.MaxTiers
	TweenService:Create(chips.Pyramid.Fill, TweenInfo.new(0.4), { Size = UDim2.fromScale(math.clamp(fraction, 0, 1), 1) }):Play()
	chips.Robux.Value.Text = "R$ " .. GameData.FormatNumber(state.TotalRobuxEarned)
	buttons.Inventory.Text = string.format("🥚 Яйца (%d)", #state.Inventory)
	letterButton.Visible = state.PendingLetter == true
end

local function tick()
	local state = App.State
	if not state then
		return
	end
	local now = Workspace:GetServerTimeNow()
	local left = (state.ChainExpiresAt or 0) - now
	local chain = chips.Chain
	if left > 0 then
		chain.Value.Text = "🔥 Горячая " .. GameData.FormatTime(left)
		chain.Value.TextColor3 = C.Hot
		chain.Frame.BackgroundColor3 = Color3.fromRGB(60, 30, 14)
	else
		chain.Value.Text = "❄ Холодная"
		chain.Value.TextColor3 = C.Cold
		chain.Frame.BackgroundColor3 = C.Bg
	end
	local luckLeft = (Workspace:GetAttribute("ServerLuckUntil") :: number? or 0) - now
	if luckLeft > 0 then
		luckChip.Visible = true
		luckLabel.Text = "🍀 Удача сервера: кладка +50% · " .. GameData.FormatTime(luckLeft)
	else
		luckChip.Visible = false
	end
end

local KIND_COLORS: { [string]: Color3 } = {
	info = C.Panel,
	success = Color3.fromRGB(30, 90, 50),
	warn = Color3.fromRGB(120, 50, 30),
	gold = Color3.fromRGB(110, 80, 20),
	chain = Color3.fromRGB(120, 55, 15),
}

function Hud.Toast(text: string, kind: string?)
	if text == "" then
		return
	end
	local frame = Theme.New("Frame", {
		Size = UDim2.fromOffset(440, 44),
		BackgroundColor3 = KIND_COLORS[kind or "info"] or C.Panel,
		BackgroundTransparency = 0.05,
		Parent = toastHolder,
	})
	Theme.Corner(frame, 10)
	Theme.Stroke(frame, kind == "gold" and C.Gold or C.Muted, 1.5, 0.3)
	Theme.Label({ Text = text, Size = UDim2.new(1, -16, 1, -8), Position = UDim2.fromOffset(8, 4), MaxTextSize = 17, Parent = frame })
	local children = toastHolder:GetChildren()
	local count = 0
	for _, c in children do
		if c:IsA("Frame") then
			count += 1
		end
	end
	if count > 4 then
		for _, c in children do
			if c:IsA("Frame") and c ~= frame then
				c:Destroy()
				break
			end
		end
	end
	task.delay(4.5, function()
		if frame.Parent then
			local t = TweenService:Create(frame, TweenInfo.new(0.3), { BackgroundTransparency = 1 })
			t:Play()
			for _, d in frame:GetDescendants() do
				if d:IsA("TextLabel") then
					TweenService:Create(d, TweenInfo.new(0.3), { TextTransparency = 1 }):Play()
				elseif d:IsA("UIStroke") then
					TweenService:Create(d, TweenInfo.new(0.3), { Transparency = 1 }):Play()
				end
			end
			t.Completed:Wait()
			frame:Destroy()
		end
	end)
end

export type BannerOptions = {
	Color: Color3?,
	Duration: number?,
	ButtonText: string?,
	OnButton: (() -> ())?,
}

function Hud.Banner(title: string, text: string, options: BannerOptions?)
	local opts: BannerOptions = options or {}
	for _, c in bannerHolder:GetChildren() do
		c:Destroy()
	end
	local frame = Theme.New("Frame", {
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0, -140),
		Size = UDim2.fromOffset(620, opts.ButtonText and 128 or 92),
		BackgroundColor3 = opts.Color or Color3.fromRGB(60, 40, 10),
		BackgroundTransparency = 0.05,
		Parent = bannerHolder,
	})
	Theme.Corner(frame, 16)
	Theme.Stroke(frame, C.Gold, 3)
	Theme.Label({ Text = title, Font = Theme.FontBlack, TextColor3 = C.Gold, Size = UDim2.new(1, -20, 0, 36), Position = UDim2.fromOffset(10, 8), MaxTextSize = 30, Parent = frame })
	Theme.Label({ Text = text, Size = UDim2.new(1, -20, 0, 36), Position = UDim2.fromOffset(10, 46), MaxTextSize = 19, Parent = frame })
	if opts.ButtonText and opts.OnButton then
		local cb = opts.OnButton
		Theme.Button({
			Text = opts.ButtonText,
			Size = UDim2.fromOffset(240, 34),
			AnchorPoint = Vector2.new(0.5, 1),
			Position = UDim2.new(0.5, 0, 1, -8),
			Parent = frame,
			OnClick = function()
				cb()
				frame:Destroy()
			end,
		})
	end
	TweenService:Create(frame, TweenInfo.new(0.45, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Position = UDim2.new(0.5, 0, 0, 0) }):Play()
	task.delay(opts.Duration or 6, function()
		if frame.Parent then
			local t = TweenService:Create(frame, TweenInfo.new(0.35, Enum.EasingStyle.Quad, Enum.EasingDirection.In), { Position = UDim2.new(0.5, 0, 0, -160) })
			t:Play()
			t.Completed:Wait()
			frame:Destroy()
		end
	end)
end

function Hud.Init(app: any, screenGui: ScreenGui)
	App = app
	gui = screenGui
	buildTopBar()
	buildSideButtons()

	toastHolder = Theme.New("Frame", {
		Name = "Toasts",
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.new(0.5, 0, 1, -80),
		Size = UDim2.fromOffset(440, 260),
		BackgroundTransparency = 1,
		Parent = gui,
	})
	local layout = Theme.List(toastHolder, 6)
	layout.VerticalAlignment = Enum.VerticalAlignment.Bottom

	bannerHolder = Theme.New("Frame", {
		Name = "Banners",
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0, 160),
		Size = UDim2.fromOffset(620, 140),
		BackgroundTransparency = 1,
		ZIndex = 30,
		Parent = gui,
	})

	App.OnState(refreshStatic)
	local acc = 0
	RunService.Heartbeat:Connect(function(dt)
		acc += dt
		if acc >= 0.25 then
			acc = 0
			tick()
		end
	end)
end

return Hud
