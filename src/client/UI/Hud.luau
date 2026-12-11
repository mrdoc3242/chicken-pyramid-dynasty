--!strict
-- HUD: верхняя панель (круг, цепь, пирамида, Robux) с подсказками, меню слева
-- (крупные кнопки-иконки), карточка «Что дальше?», уведомления и баннеры.

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local SocialService = game:GetService("SocialService")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local GameData = require(ReplicatedStorage.Shared.GameData)
local Remotes = require(ReplicatedStorage.Shared.Remotes)
local Theme = require(script.Parent.Theme)

local C = Theme.Colors
local Hud = {}

local App: any = nil
local gui: ScreenGui
local toastHolder: Frame
local bannerHolder: Frame
local topBar: Frame
local menu: Frame
local goalCard: TextButton
local goalTitle: TextLabel
local goalText: TextLabel
local goalIcon: Frame
local goalAction: (() -> ())? = nil

local chips: { [string]: any } = {}
local buttons: { [string]: TextButton } = {}
local badges: { [string]: TextLabel } = {}
local letterButton: TextButton
local luckChip: Frame
local luckLabel: TextLabel

-- ---------------------------------------------------------------------
-- Верхняя панель
-- ---------------------------------------------------------------------
local function chip(parent: Instance, name: string, order: number, width: number, icon: string, iconColor: Color3, tooltip: string | () -> string): (TextButton, TextLabel, TextLabel, Frame)
	local frame = Theme.New("TextButton", {
		Name = name,
		Text = "",
		AutoButtonColor = false,
		Size = UDim2.fromOffset(width, 56),
		BackgroundColor3 = C.Bg,
		BackgroundTransparency = 0.12,
		LayoutOrder = order,
		Parent = parent,
	}) :: TextButton
	frame:SetAttribute("TooltipOnTap", true)
	Theme.Corner(frame, 14)
	Theme.Stroke(frame, C.Stroke, 1.5, 0.4)
	Theme.Gradient(frame, Color3.new(1, 1, 1), Color3.fromRGB(190, 185, 210))
	local badge = Theme.IconBadge(frame, icon, 40, iconColor, {
		AnchorPoint = Vector2.new(0, 0.5),
		Position = UDim2.new(0, 8, 0.5, 0),
		ZIndex = 2,
	})
	local caption = Theme.Label({
		Name = "Caption",
		Text = "",
		Font = Theme.FontBold,
		TextColor3 = C.Muted,
		Size = UDim2.new(1, -62, 0, 16),
		Position = UDim2.fromOffset(54, 7),
		TextXAlignment = Enum.TextXAlignment.Left,
		MaxTextSize = 12,
		ZIndex = 2,
		Parent = frame,
	})
	local value = Theme.Label({
		Name = "Value",
		Text = "",
		Font = Theme.FontBlack,
		Size = UDim2.new(1, -62, 0, 24),
		Position = UDim2.fromOffset(54, 23),
		TextXAlignment = Enum.TextXAlignment.Left,
		MaxTextSize = 19,
		ZIndex = 2,
		Parent = frame,
	})
	Theme.Tooltip(frame, tooltip)
	return frame, caption, value, badge
end

local function buildTopBar()
	topBar = Theme.New("Frame", {
		Name = "TopBar",
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0, 8),
		Size = UDim2.fromOffset(820, 56),
		BackgroundTransparency = 1,
		Parent = gui,
	})
	Theme.List(topBar, 8, true)

	local f1, c1, v1 = chip(topBar, "Circle", 1, 196, "🔺", C.Gold, function()
		local s = App.State
		local name = s and s.MaterialName or "Песчаник"
		return string.format("<b>Круг династии</b>\nСейчас пирамида строится из материала «%s». После вершины «Письмо счастья» открывает следующий круг: новый материал, титул и более быстрая кладка.", name)
	end)
	c1.Text = "КРУГ"
	chips.Circle = { Frame = f1, Value = v1 }

	local f2, c2, v2, b2 = chip(topBar, "Chain", 2, 182, "🔥", C.Hot, function()
		return string.format(
			"<b>Цепь Счастья</b>\nПока цепь <font color=\"#FF8040\">горячая</font>, курицы несутся на %d%% быстрее, а прилавок светится. Цепь разогревают продажи, приглашения друзей и новый круг.",
			math.floor(Config.Laying.HotChainBonus * 100)
		)
	end)
	c2.Text = "ЦЕПЬ СЧАСТЬЯ"
	chips.Chain = { Frame = f2, Value = v2, Caption = c2, Badge = b2 }

	local f3, c3, v3 = chip(topBar, "Pyramid", 3, 220, "🏛", C.Teal, function()
		local s = App.State
		if not s then
			return "Пирамида"
		end
		return string.format("<b>Пирамида</b>\nКаждая продажа яйца с вашего прилавка — шаг стройки. Для яруса %d нужно продаж: %d (сейчас %d). На 10-м ярусе курица поднимается на вершину.", math.min(s.PyramidTier + 1, s.MaxTiers), s.StepsNeeded, s.PyramidSteps)
	end)
	c3.Text = "ПИРАМИДА"
	v3.Size = UDim2.new(1, -62, 0, 20)
	v3.Position = UDim2.fromOffset(54, 21)
	local barBg = Theme.New("Frame", {
		Name = "Progress",
		Size = UDim2.new(1, -66, 0, 8),
		Position = UDim2.new(0, 54, 1, -13),
		BackgroundColor3 = Color3.fromRGB(16, 13, 24),
		ZIndex = 2,
		Parent = f3,
	})
	Theme.Corner(barBg, 4)
	local fill = Theme.New("Frame", {
		Name = "Fill",
		Size = UDim2.fromScale(0, 1),
		BackgroundColor3 = C.Gold,
		ZIndex = 3,
		Parent = barBg,
	})
	Theme.Corner(fill, 4)
	Theme.Gradient(fill, Color3.fromRGB(255, 236, 150), Color3.fromRGB(230, 150, 40), 0)
	chips.Pyramid = { Frame = f3, Value = v3, Fill = fill }

	local f4, c4, v4 = chip(topBar, "Robux", 4, 190, "💰", C.Green, function()
		local s = App.State
		local total = s and s.TotalRobuxEarned or 0
		local fee = s and s.PlatformFee or Config.PlatformFee
		return string.format("<b>Продажи династии</b>\nСумма до комиссии Roblox: R$ %s.\nПосле комиссии %d%% ≈ R$ %s. Robux приходят в Pending по правилам Roblox.", GameData.FormatNumber(total), math.floor(fee * 100), GameData.FormatNumber(total * (1 - fee)))
	end)
	c4.Text = "ПРОДАЖИ (ДО КОМИССИИ)"
	chips.Robux = { Frame = f4, Value = v4 }

	luckChip = Theme.New("Frame", {
		Name = "Luck",
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0, 72),
		Size = UDim2.fromOffset(300, 30),
		BackgroundColor3 = Color3.fromRGB(60, 150, 80),
		BackgroundTransparency = 0.1,
		Visible = false,
		Parent = gui,
	})
	Theme.Corner(luckChip, 15)
	Theme.Stroke(luckChip, Color3.fromRGB(180, 255, 190), 1.5, 0.3)
	luckLabel = Theme.Label({ Text = "", Font = Theme.FontBold, Size = UDim2.new(1, -16, 1, -6), Position = UDim2.fromOffset(8, 3), MaxTextSize = 16, Parent = luckChip })
end

-- ---------------------------------------------------------------------
-- Меню слева
-- ---------------------------------------------------------------------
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
		Hud.Toast("Приглашения недоступны на этом устройстве или аккаунте", "warn")
	end
end

local function menuButton(name: string, icon: string, label: string, color: Color3, order: number, tooltip: string, onClick: () -> ()): TextButton
	local button = Theme.New("TextButton", {
		Name = name,
		Text = "",
		AutoButtonColor = false,
		Size = UDim2.fromOffset(80, 80),
		BackgroundColor3 = color,
		LayoutOrder = order,
		Parent = menu,
	}) :: TextButton
	Theme.Corner(button, 16)
	Theme.Gradient(button, Color3.new(1, 1, 1), Color3.fromRGB(175, 175, 190))
	Theme.New("UIStroke", { Color = Theme.Darker(color, 0.5), Thickness = 2.5, ApplyStrokeMode = Enum.ApplyStrokeMode.Border, Parent = button })
	Theme.Label({
		Name = "Glyph",
		Text = icon,
		Size = UDim2.new(1, -18, 0, 38),
		Position = UDim2.fromOffset(9, 7),
		ZIndex = 2,
		Parent = button,
	})
	local caption = Theme.Label({
		Name = "Caption",
		Text = label,
		Font = Theme.FontBlack,
		Size = UDim2.new(1, -6, 0, 20),
		Position = UDim2.new(0, 3, 1, -26),
		MaxTextSize = 14,
		ZIndex = 2,
		Parent = button,
	})
	Theme.New("UIStroke", { Color = Color3.fromRGB(20, 14, 30), Thickness = 1.5, Transparency = 0.2, Parent = caption })
	local scale = Theme.New("UIScale", { Parent = button })
	button.MouseEnter:Connect(function()
		TweenService:Create(scale, TweenInfo.new(0.12), { Scale = 1.07 }):Play()
	end)
	button.MouseLeave:Connect(function()
		TweenService:Create(scale, TweenInfo.new(0.12), { Scale = 1 }):Play()
	end)
	button.MouseButton1Down:Connect(function()
		TweenService:Create(scale, TweenInfo.new(0.07), { Scale = 0.92 }):Play()
	end)
	button.MouseButton1Up:Connect(function()
		TweenService:Create(scale, TweenInfo.new(0.1), { Scale = 1 }):Play()
	end)
	button.Activated:Connect(function()
		Theme.Click()
		Theme.HideTooltip()
		onClick()
	end)
	Theme.Tooltip(button, tooltip)
	badges[name] = Theme.CountBadge(button, 2)
	buttons[name] = button
	return button
end

local function buildMenu()
	menu = Theme.New("Frame", {
		Name = "Menu",
		AnchorPoint = Vector2.new(0, 0.5),
		Position = UDim2.new(0, 10, 0.5, 0),
		Size = UDim2.fromOffset(170, 360),
		BackgroundTransparency = 1,
		Parent = gui,
	})
	Theme.New("UIGridLayout", {
		CellSize = UDim2.fromOffset(80, 80),
		CellPadding = UDim2.fromOffset(10, 10),
		SortOrder = Enum.SortOrder.LayoutOrder,
		VerticalAlignment = Enum.VerticalAlignment.Center,
		Parent = menu,
	})

	menuButton("Inventory", "🥚", "Яйца", Color3.fromRGB(255, 190, 70), 1, "<b>Рюкзак</b>\nВсе собранные и купленные яйца.", function()
		App.Open("Inventory")
	end)
	menuButton("Booth", "🏪", "Прилавок", Color3.fromRGB(240, 110, 80), 2, "<b>Мой прилавок</b>\nВыставьте яйца на продажу через свой Gamepass или футболку.", function()
		App.Open("Booth")
	end)
	menuButton("Dynasty", "👑", "Династия", Color3.fromRGB(150, 100, 255), 3, "<b>Зал Династии</b>\nСтатистика, наследники, музей и Аллея памяти.", function()
		App.Open("Dynasty")
	end)
	menuButton("Shop", "✨", "Магазин", Color3.fromRGB(60, 180, 230), 4, "<b>Магазин</b>\nПропуска и бусты, которые ускоряют игру.", function()
		App.Open("Shop")
	end)
	menuButton("Invite", "💌", "Друзья", Color3.fromRGB(255, 120, 170), 5, "<b>Пригласить друга</b>\nОтправьте приглашение: Цепь Счастья продлится.", invite)
	menuButton("Home", "🏠", "Домой", Color3.fromRGB(110, 190, 110), 6, "<b>Домой</b>\nТелепорт на ваш участок.", function()
		App.Action("TeleportHome")
	end)
	local musicButton: TextButton
	musicButton = menuButton("Music", "🔊", "Музыка", Color3.fromRGB(90, 160, 200), 8, "<b>Музыка</b>\nВключить или выключить фоновую музыку.", function()
		if App.Music then
			local on = App.Music.Toggle()
			local glyph = musicButton:FindFirstChild("Glyph", true) :: TextLabel?
			if glyph then
				glyph.Text = if on then "🔊" else "🔇"
			end
		end
	end)
	menuButton("Help", "❓", "Помощь", Color3.fromRGB(120, 120, 150), 7, "<b>Помощь</b>\nЗапустить обучение заново.", function()
		if App.StartTutorial then
			App.StartTutorial(true)
		end
	end)

	letterButton = Theme.Button({
		Name = "Letter",
		Text = "📜 Открыть Письмо счастья",
		Color = C.GoldDark,
		TextColor3 = C.Text,
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0, 110),
		Size = UDim2.fromOffset(300, 52),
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

-- ---------------------------------------------------------------------
-- Карточка «Что дальше?»
-- ---------------------------------------------------------------------
local function buildGoal()
	goalCard = Theme.New("TextButton", {
		Name = "Goal",
		Text = "",
		AutoButtonColor = false,
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(1, -10, 0.5, 30),
		Size = UDim2.fromOffset(270, 96),
		BackgroundColor3 = C.Bg,
		BackgroundTransparency = 0.12,
		Parent = gui,
	}) :: TextButton
	Theme.Corner(goalCard, 14)
	Theme.Stroke(goalCard, C.Gold, 2, 0.35)
	Theme.Gradient(goalCard, Color3.new(1, 1, 1), Color3.fromRGB(190, 185, 210))
	Theme.Label({
		Text = "ЧТО ДАЛЬШЕ?",
		Font = Theme.FontBlack,
		TextColor3 = C.Gold,
		Size = UDim2.new(1, -20, 0, 16),
		Position = UDim2.fromOffset(12, 8),
		TextXAlignment = Enum.TextXAlignment.Left,
		MaxTextSize = 13,
		ZIndex = 2,
		Parent = goalCard,
	})
	goalIcon = Theme.IconBadge(goalCard, "🥚", 42, C.PanelLight, { Position = UDim2.fromOffset(10, 32), ZIndex = 2 })
	goalTitle = Theme.Label({
		Text = "",
		Font = Theme.FontBold,
		Size = UDim2.new(1, -72, 0, 22),
		Position = UDim2.fromOffset(62, 28),
		TextXAlignment = Enum.TextXAlignment.Left,
		MaxTextSize = 16,
		ZIndex = 2,
		Parent = goalCard,
	})
	goalText = Theme.Label({
		Text = "",
		TextColor3 = C.Muted,
		Size = UDim2.new(1, -72, 0, 36),
		Position = UDim2.fromOffset(62, 52),
		TextXAlignment = Enum.TextXAlignment.Left,
		TextYAlignment = Enum.TextYAlignment.Top,
		MaxTextSize = 13,
		ZIndex = 2,
		Parent = goalCard,
	})
	goalCard.Activated:Connect(function()
		if goalAction then
			Theme.Click()
			goalAction()
		end
	end)
	local scale = Theme.New("UIScale", { Parent = goalCard })
	goalCard.MouseEnter:Connect(function()
		TweenService:Create(scale, TweenInfo.new(0.12), { Scale = 1.03 }):Play()
	end)
	goalCard.MouseLeave:Connect(function()
		TweenService:Create(scale, TweenInfo.new(0.12), { Scale = 1 }):Play()
	end)
end

local function setGoal(icon: string, color: Color3, title: string, text: string, action: (() -> ())?)
	(goalIcon:FindFirstChild("Glyph") :: TextLabel).Text = icon
	goalIcon.BackgroundColor3 = color
	goalTitle.Text = title
	goalText.Text = text .. (action and "  <font color=\"#FFC846\">▸</font>" or "")
	goalAction = action
end

local function countListings(state: any): number
	local n = 0
	for _ in state.Listings do
		n += 1
	end
	return n
end

local function refreshGoal(state: any)
	local listed: { [string]: boolean } = {}
	for _, listing in state.Listings do
		listed[listing.EggId] = true
	end
	local sellable, purchased = 0, 0
	for _, egg in state.Inventory do
		if egg.Purchased then
			purchased += 1
		elseif not listed[egg.EggId] then
			sellable += 1
		end
	end
	local nest = (state.NestCounts and state.NestCounts.main or 0) + (state.NestCounts and state.NestCounts.heir1 or 0) + (state.NestCounts and state.NestCounts.heir2 or 0)
	local listings = countListings(state)

	if state.PendingLetter then
		setGoal("📜", C.Gold, "Передайте эстафету", "Откройте Письмо счастья и начните новый круг.", function()
			App.Open("Letter")
		end)
	elseif state.Chicken.State == "Finale" then
		setGoal("👑", C.Gold, "Курица на вершине!", "Выставьте Предсмертное яйцо на пьедестал прилавка.", function()
			App.Open("Booth")
		end)
	elseif nest > 0 then
		setGoal("🥚", C.GoldDark, string.format("Соберите яйца (%d)", nest), "Подойдите к гнезду и нажмите E.", function()
			App.Action("TeleportHome")
		end)
	elseif purchased > 0 then
		setGoal("🐣", C.Green, "Вылупите курицу", "Купленное яйцо ждёт в рюкзаке.", function()
			App.Open("Inventory")
		end)
	elseif sellable > 0 and listings < state.BoothSlots then
		setGoal("🏪", Color3.fromRGB(240, 110, 80), "Выставьте яйцо", string.format("Яиц для продажи: %d. Откройте прилавок.", sellable), function()
			App.Open("Booth")
		end)
	elseif listings > 0 then
		setGoal("🏛", C.Teal, string.format("Ярус %d: %d/%d", math.min(state.PyramidTier + 1, state.MaxTiers), state.PyramidSteps, state.StepsNeeded), "Яйца на витрине ждут покупателей. Позовите друзей!", invite)
	else
		setGoal("🐔", C.PanelLight, "Курица несёт яйца", string.format("Новое яйцо примерно раз в %d с.", math.floor(state.LayInterval + 0.5)), nil)
	end
end

-- ---------------------------------------------------------------------
-- Обновление
-- ---------------------------------------------------------------------
local function refreshStatic(state: any)
	chips.Circle.Value.Text = string.format("%s · %s", state.CircleRoman, state.MaterialName)
	chips.Pyramid.Value.Text = string.format("Ярус %d / %d", state.PyramidTier, state.MaxTiers)
	local fraction = state.PyramidTier >= state.MaxTiers and 1 or (state.PyramidTier + state.PyramidSteps / math.max(1, state.StepsNeeded)) / state.MaxTiers
	TweenService:Create(chips.Pyramid.Fill, TweenInfo.new(0.4), { Size = UDim2.fromScale(math.clamp(fraction, 0.02, 1), 1) }):Play()
	chips.Robux.Value.Text = "R$ " .. GameData.FormatNumber(state.TotalRobuxEarned)
	local count = #state.Inventory
	badges.Inventory.Visible = count > 0
	badges.Inventory.Text = tostring(count)
	letterButton.Visible = state.PendingLetter == true
	refreshGoal(state)
end

local function tick()
	local state = App.State
	if not state then
		return
	end
	local now = Workspace:GetServerTimeNow()
	local left = (state.ChainExpiresAt or 0) - now
	local chain = chips.Chain
	local glyph = chain.Badge:FindFirstChild("Glyph") :: TextLabel
	if left > 0 then
		chain.Value.Text = "Горячая " .. GameData.FormatTime(left)
		chain.Value.TextColor3 = C.Hot
		chain.Frame.BackgroundColor3 = Color3.fromRGB(70, 34, 20)
		chain.Badge.BackgroundColor3 = C.Hot
		glyph.Text = "🔥"
	else
		chain.Value.Text = "Холодная"
		chain.Value.TextColor3 = C.Cold
		chain.Frame.BackgroundColor3 = C.Bg
		chain.Badge.BackgroundColor3 = C.Cold
		glyph.Text = "❄"
	end
	local luckLeft = (Workspace:GetAttribute("ServerLuckUntil") :: number? or 0) - now
	if luckLeft > 0 then
		luckChip.Visible = true
		luckLabel.Text = "🍀 Удача сервера: кладка +50% · " .. GameData.FormatTime(luckLeft)
	else
		luckChip.Visible = false
	end
end

-- ---------------------------------------------------------------------
-- Уведомления
-- ---------------------------------------------------------------------
local KIND_STYLE: { [string]: { Color: Color3, Icon: string } } = {
	info = { Color = C.PanelLight, Icon = "💬" },
	success = { Color = C.Green, Icon = "✔" },
	warn = { Color = C.Red, Icon = "⚠" },
	gold = { Color = C.Gold, Icon = "⭐" },
	chain = { Color = C.Hot, Icon = "🔥" },
}

function Hud.Toast(text: string, kind: string?)
	if text == "" then
		return
	end
	local style = KIND_STYLE[kind or "info"] or KIND_STYLE.info
	local frame = Theme.New("Frame", {
		Size = UDim2.fromOffset(460, 46),
		BackgroundColor3 = C.Bg,
		BackgroundTransparency = 0.08,
		Parent = toastHolder,
	})
	Theme.Corner(frame, 12)
	Theme.Stroke(frame, style.Color, 2, 0.2)
	local accent = Theme.New("Frame", {
		Size = UDim2.new(0, 6, 1, -14),
		Position = UDim2.fromOffset(8, 7),
		BackgroundColor3 = style.Color,
		BorderSizePixel = 0,
		Parent = frame,
	})
	Theme.Corner(accent, 3)
	Theme.Label({ Text = style.Icon, Size = UDim2.fromOffset(26, 26), Position = UDim2.fromOffset(20, 10), Parent = frame })
	Theme.Label({ Text = text, Size = UDim2.new(1, -66, 1, -10), Position = UDim2.fromOffset(52, 5), TextXAlignment = Enum.TextXAlignment.Left, MaxTextSize = 16, Parent = frame })
	local scale = Theme.New("UIScale", { Scale = 0.8, Parent = frame })
	TweenService:Create(scale, TweenInfo.new(0.2, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1 }):Play()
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
				elseif d:IsA("Frame") then
					TweenService:Create(d, TweenInfo.new(0.3), { BackgroundTransparency = 1 }):Play()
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
		Position = UDim2.new(0.5, 0, 0, -160),
		Size = UDim2.fromOffset(620, opts.ButtonText and 134 or 96),
		BackgroundColor3 = opts.Color or Color3.fromRGB(70, 48, 16),
		BackgroundTransparency = 0.04,
		Parent = bannerHolder,
	})
	Theme.Corner(frame, 18)
	Theme.Stroke(frame, C.Gold, 3)
	Theme.Gradient(frame, Color3.new(1, 1, 1), Color3.fromRGB(170, 160, 150))
	Theme.Label({ Text = title, Font = Theme.FontBlack, TextColor3 = C.Gold, Size = UDim2.new(1, -24, 0, 36), Position = UDim2.fromOffset(12, 10), MaxTextSize = 30, Parent = frame })
	Theme.Label({ Text = text, Size = UDim2.new(1, -24, 0, 36), Position = UDim2.fromOffset(12, 48), MaxTextSize = 18, Parent = frame })
	if opts.ButtonText and opts.OnButton then
		local cb = opts.OnButton
		Theme.Button({
			Text = opts.ButtonText,
			Size = UDim2.fromOffset(260, 36),
			AnchorPoint = Vector2.new(0.5, 1),
			Position = UDim2.new(0.5, 0, 1, -10),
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
			local t = TweenService:Create(frame, TweenInfo.new(0.35, Enum.EasingStyle.Quad, Enum.EasingDirection.In), { Position = UDim2.new(0.5, 0, 0, -170) })
			t:Play()
			t.Completed:Wait()
			frame:Destroy()
		end
	end)
end

-- Доступ к элементам HUD для обучения.
function Hud.Get(name: string): GuiObject?
	if name == "TopBar" then
		return topBar
	elseif name == "Goal" then
		return goalCard
	elseif name == "Menu" then
		return menu
	end
	return buttons[name]
end

function Hud.SetMenuVisible(visible: boolean)
	menu.Visible = visible
	goalCard.Visible = visible
end

function Hud.Init(app: any, screenGui: ScreenGui)
	App = app
	gui = screenGui
	buildTopBar()
	buildMenu()
	buildGoal()

	toastHolder = Theme.New("Frame", {
		Name = "Toasts",
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.new(0.5, 0, 1, -16),
		Size = UDim2.fromOffset(460, 270),
		BackgroundTransparency = 1,
		ZIndex = 50,
		Parent = gui,
	})
	local layout = Theme.List(toastHolder, 6)
	layout.VerticalAlignment = Enum.VerticalAlignment.Bottom

	bannerHolder = Theme.New("Frame", {
		Name = "Banners",
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0, 170),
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
