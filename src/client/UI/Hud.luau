--!strict
-- HUD: верхняя панель (курица, таймер яйца, корм, продажи) с подсказками, меню слева
-- (крупные кнопки-иконки), карточка «Что дальше?», уведомления и баннеры.

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local SocialService = game:GetService("SocialService")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local GameData = require(ReplicatedStorage.Shared.GameData)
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
		Size = UDim2.fromOffset(980, 56),
		BackgroundTransparency = 1,
		Parent = gui,
	})
	Theme.List(topBar, 8, true)

	local f1, c1, v1 = chip(topBar, "Chicken", 1, 200, "🐔", C.Gold, function()
		local s = App.State
		local eggs = s and s.BaseEggs or Config.Chicken.BaseEggs
		local starve = s and s.StarveTime or Config.Chicken.StarveTime
		return string.format("<b>Куры</b>\nКурица вылупляется из яйца и сносит максимум %d яйца (%d с улучшением «Крепкая курица»), потом уходит на покой. Если не кормить её %s, она погибнет. Больше гнёзд — больше кур одновременно (Ферма).", eggs, eggs + Config.Chicken.ExtraEggs, GameData.FormatDuration(starve))
	end)
	c1.Text = "КУРЫ"
	chips.Chicken = { Frame = f1, Value = v1 }

	local f2, c2, v2, b2 = chip(topBar, "Timer", 2, 230, "⏳", C.Teal, function()
		local s = App.State
		local interval = s and s.LayInterval or Config.Chicken.LayInterval
		return string.format("<b>Следующее яйцо</b>\nКурица сносит 1 яйцо в %s, но таймер идёт, только пока она <font color=\"#FFB050\">сыта</font> и <font color=\"#7FD0FF\">чистая</font>. После каждого яйца её снова нужно покормить и помыть.", GameData.FormatDuration(interval))
	end)
	c2.Text = "СЛЕДУЮЩЕЕ ЯЙЦО"
	chips.Timer = { Frame = f2, Value = v2, Badge = b2 }

	local f3, c3, v3 = chip(topBar, "Feed", 3, 150, "🌾", C.GoldDark, function()
		return "<b>Корм</b>\nОдна порция — на одно яйцо. Корм продаётся в Магазине. Кормушка стоит рядом с гнездом."
	end)
	c3.Text = "КОРМ"
	chips.Feed = { Frame = f3, Value = v3 }

	local f4, c4, v4 = chip(topBar, "Robux", 4, 190, "💰", C.Green, function()
		local s = App.State
		local total = s and s.TotalRobuxEarned or 0
		local fee = s and s.PlatformFee or Config.PlatformFee
		return string.format("<b>Продажи яиц</b>\nСумма до комиссии Roblox: R$ %s.\nПосле комиссии %d%% ≈ R$ %s. Robux приходят в Pending по правилам Roblox. Продажи не гарантированы.", GameData.FormatNumber(total), math.floor(fee * 100), GameData.FormatNumber(total * (1 - fee)))
	end)
	c4.Text = "ПРОДАЖИ (ДО КОМИССИИ)"
	chips.Robux = { Frame = f4, Value = v4 }

	local f5, c5, v5 = chip(topBar, "Coins", 5, 170, "🪙", Color3.fromRGB(240, 200, 60), function()
		local s = App.State
		return string.format("<b>Монеты фермы</b>\nИгровая валюта: награды за вход, задания, урожай и мини-игру. Тратятся на улучшения фермы.\nУдобрение: %d.", s and s.Fertilizer or 0)
	end)
	c5.Text = "МОНЕТЫ"
	chips.Coins = { Frame = f5, Value = v5 }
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
		Size = UDim2.fromOffset(170, 450),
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
	menuButton("Chicken", "🐔", "Курица", Color3.fromRGB(150, 100, 255), 3, "<b>Моя курица</b>\nСостояние курицы, корм, мытьё и таймер яйца.", function()
		App.Open("Chicken")
	end)
	menuButton("Shop", "✨", "Магазин", Color3.fromRGB(60, 180, 230), 4, "<b>Магазин</b>\nЯйцо, корм, улучшение курицы и VIP-место на рынке.", function()
		App.Open("Shop")
	end)
	menuButton("Farm", "🌻", "Ферма", Color3.fromRGB(120, 190, 70), 5, "<b>Ферма</b>\nГнёзда, грядки, украшения и мини-игра за монеты.", function()
		App.Open("Farm")
	end)
	menuButton("Rewards", "🎁", "Награды", Color3.fromRGB(255, 150, 60), 6, "<b>Награды</b>\nЕжедневный подарок и задания дня.", function()
		App.Open("Rewards")
	end)
	menuButton("Invite", "💌", "Друзья", Color3.fromRGB(255, 120, 170), 7, "<b>Пригласить друга</b>\nПозовите друзей на ферму.", invite)
	menuButton("Home", "🏠", "Домой", Color3.fromRGB(110, 190, 110), 8, "<b>Домой</b>\nТелепорт на ваш участок.", function()
		App.Action("TeleportHome")
	end)
	local musicButton: TextButton
	musicButton = menuButton("Music", "🔊", "Музыка", Color3.fromRGB(90, 160, 200), 10, "<b>Музыка</b>\nВключить или выключить фоновую музыку.", function()
		if App.Music then
			local on = App.Music.Toggle()
			local glyph = musicButton:FindFirstChild("Glyph", true) :: TextLabel?
			if glyph then
				glyph.Text = if on then "🔊" else "🔇"
			end
		end
	end)
	menuButton("Help", "❓", "Помощь", Color3.fromRGB(120, 120, 150), 9, "<b>Помощь</b>\nЗапустить обучение заново.", function()
		if App.StartTutorial then
			App.StartTutorial(true)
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

local function goHome()
	App.Action("TeleportHome")
end

local function refreshGoal(state: any)
	local listed: { [string]: boolean } = {}
	for _, listing in state.Listings do
		listed[listing.EggId] = true
	end
	local free = 0
	for _, egg in state.Inventory do
		if not listed[egg.EggId] then
			free += 1
		end
	end
	local listings = countListings(state)
	local chickens = state.Chickens or {}
	local hungry, dirty = false, false
	for _, c in chickens do
		hungry = hungry or not c.Fed
		dirty = dirty or not c.Clean
	end
	local rewards = state.Rewards
	local questReady = false
	if rewards then
		for _, q in rewards.Quests do
			if not q.Claimed and q.Progress >= q.Goal then
				questReady = true
			end
		end
	end
	local rotSoon = 0
	local now = Workspace:GetServerTimeNow()
	for _, egg in state.Inventory do
		if (egg.RotAt or 0) > 0 and egg.RotAt - now < 6 * 3600 then
			rotSoon += 1
		end
	end

	if (state.NestCount or 0) > 0 then
		setGoal("🥚", C.GoldDark, string.format("Соберите яйца (%d)", state.NestCount), "Подойдите к гнезду и нажмите E.", goHome)
	elseif hungry and (state.Feed or 0) <= 0 then
		setGoal("🌾", C.Hot, "Купите корм", "Голодная курица не несётся, а через 12 ч без еды погибнет.", function()
			App.Open("Shop")
		end)
	elseif hungry then
		setGoal("🌾", C.GoldDark, "Покормите кур", "Подойдите к кормушке у гнезда.", goHome)
	elseif dirty then
		setGoal("🧼", Color3.fromRGB(80, 160, 230), "Помойте кур", "Мойка у гнезда, это бесплатно.", goHome)
	elseif rewards and rewards.DailyCanClaim then
		setGoal("🎁", Color3.fromRGB(255, 150, 60), "Подарок дня", "Заберите ежедневную награду.", function()
			App.Open("Rewards")
		end)
	elseif questReady then
		setGoal("📜", Color3.fromRGB(255, 150, 60), "Задание выполнено", "Заберите монеты за задание.", function()
			App.Open("Rewards")
		end)
	elseif #chickens == 0 and free > 0 then
		setGoal("🐣", C.Green, "Вылупите курицу", "Яйцо ждёт в рюкзаке. Нажмите «Вылупить».", function()
			App.Open("Inventory")
		end)
	elseif #chickens == 0 then
		setGoal("🛒", Color3.fromRGB(60, 180, 230), "Нужно яйцо", "Купите яйцо на рынке у игроков или в Магазине.", function()
			App.Open("Shop")
		end)
	elseif rotSoon > 0 then
		setGoal("⏰", C.Hot, string.format("Яйца портятся (%d)", rotSoon), "Продайте, вылупите или подождите удобрения.", function()
			App.Open("Inventory")
		end)
	elseif free > 0 and listings < state.BoothSlots then
		setGoal("🏪", Color3.fromRGB(240, 110, 80), "Выставьте яйцо", string.format("Свободных яиц: %d. Цена — %d R$.", free, state.EggPrice), function()
			App.Open("Booth")
		end)
	elseif (state.Fertilizer or 0) > 0 then
		setGoal("🌱", C.Green, "Посадите грядку", "Удобрение есть — посадите урожай на ферме.", goHome)
	else
		local c = chickens[1]
		setGoal("🐔", C.PanelLight, string.format("%s несётся", c.Name), string.format("Яйцо %d из %d скоро будет в гнезде.", c.EggsLaid + 1, c.MaxEggs), function()
			App.Open("Chicken")
		end)
	end
end

-- ---------------------------------------------------------------------
-- Обновление
-- ---------------------------------------------------------------------
local function refreshStatic(state: any)
	local chickens = state.Chickens or {}
	if #chickens == 1 then
		local c = chickens[1]
		chips.Chicken.Value.Text = string.format("%s · %d/%d", c.Name, c.EggsLaid, c.MaxEggs)
	elseif #chickens > 1 then
		chips.Chicken.Value.Text = string.format("%d из %d гнёзд", #chickens, state.NestSlots or 1)
	else
		chips.Chicken.Value.Text = "Нет курицы"
	end
	chips.Feed.Value.Text = string.format("%d порц.", state.Feed or 0)
	chips.Feed.Value.TextColor3 = (state.Feed or 0) > 0 and C.Text or C.Hot
	chips.Robux.Value.Text = "R$ " .. GameData.FormatNumber(state.TotalRobuxEarned)
	chips.Coins.Value.Text = GameData.FormatNumber(state.Coins or 0)
	local count = #state.Inventory
	badges.Inventory.Visible = count > 0
	badges.Inventory.Text = tostring(count)
	local needsCare = false
	for _, c in chickens do
		needsCare = needsCare or not c.Fed or not c.Clean
	end
	badges.Chicken.Visible = needsCare
	badges.Chicken.Text = "!"
	local rewards = state.Rewards
	local rewardCount = 0
	if rewards then
		rewardCount = if rewards.DailyCanClaim then 1 else 0
		for _, q in rewards.Quests do
			if not q.Claimed and q.Progress >= q.Goal then
				rewardCount += 1
			end
		end
	end
	badges.Rewards.Visible = rewardCount > 0
	badges.Rewards.Text = tostring(rewardCount)
	local ripe = 0
	for _, bed in state.Beds or {} do
		if bed.State == "Ripe" then
			ripe += 1
		end
	end
	badges.Farm.Visible = ripe > 0
	badges.Farm.Text = tostring(ripe)
	refreshGoal(state)
end

local function tick()
	local state = App.State
	if not state then
		return
	end
	local timer = chips.Timer
	local glyph = timer.Badge:FindFirstChild("Glyph") :: TextLabel
	local chickens = state.Chickens or {}
	local now = Workspace:GetServerTimeNow()
	local soonest: number? = nil
	local starveAt: number? = nil
	local needFeed, needWash = false, false
	for _, c in chickens do
		if c.Fed and c.Clean and (c.ReadyAt or 0) > 0 then
			soonest = math.min(soonest or math.huge, c.ReadyAt)
		end
		if not c.Fed then
			needFeed = true
			if (c.StarveAt or 0) > 0 then
				starveAt = math.min(starveAt or math.huge, c.StarveAt)
			end
		end
		if not c.Clean then
			needWash = true
		end
	end
	if #chickens == 0 then
		timer.Value.Text = "—"
		timer.Value.TextColor3 = C.Muted
		timer.Badge.BackgroundColor3 = C.PanelLight
		glyph.Text = "⏳"
	elseif needFeed or needWash then
		local needs = {}
		if needFeed then
			table.insert(needs, "корм")
		end
		if needWash then
			table.insert(needs, "мытьё")
		end
		local text = "Нужно: " .. table.concat(needs, ", ")
		if starveAt then
			text ..= " · ☠ " .. GameData.FormatTime(starveAt - now)
		end
		timer.Value.Text = text
		timer.Value.TextColor3 = C.Hot
		timer.Badge.BackgroundColor3 = C.Hot
		glyph.Text = "⏸"
	else
		timer.Value.Text = if soonest then GameData.FormatTime(soonest - now) else "—"
		timer.Value.TextColor3 = C.Text
		timer.Badge.BackgroundColor3 = C.Teal
		glyph.Text = "⏳"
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
