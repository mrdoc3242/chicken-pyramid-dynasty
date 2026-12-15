--!strict
-- HUD: верхняя панель (уровень, монеты, амбар, животные, ускоритель) с подсказками, меню слева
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
		Size = UDim2.fromOffset(1000, 56),
		BackgroundTransparency = 1,
		Parent = gui,
	})
	Theme.List(topBar, 8, true)

	local f1, c1, v1, b1 = chip(topBar, "Level", 1, 220, "⭐", C.Gold, function()
		local s = App.State
		if not s then
			return ""
		end
		return string.format("<b>Уровень фермы %d</b>\nОпыт: %d из %d.\nОпыт дают урожай, продукция, заказы и лайки гостей. Новые уровни открывают культуры, животных и постройки.", s.Level, s.Xp, s.XpNeed)
	end)
	c1.Text = "УРОВЕНЬ"
	local barBg = Theme.New("Frame", { Size = UDim2.new(1, -66, 0, 6), Position = UDim2.new(0, 54, 1, -10), BackgroundColor3 = Color3.fromRGB(16, 13, 24), ZIndex = 2, Parent = f1 })
	Theme.Corner(barBg, 3)
	local bar = Theme.New("Frame", { Size = UDim2.fromScale(0, 1), BackgroundColor3 = C.Gold, ZIndex = 3, Parent = barBg })
	Theme.Corner(bar, 3)
	chips.Level = { Frame = f1, Value = v1, Badge = b1, Bar = bar }

	local f2, c2, v2 = chip(topBar, "Coins", 2, 170, "💰", Color3.fromRGB(240, 200, 60), function()
		return "<b>Монеты</b>\nИгровая валюта фермы: заказы, продажи в лавке, задания и мини-игра. Тратятся на постройки, животных, грядки и украшения."
	end)
	c2.Text = "МОНЕТЫ"
	chips.Coins = { Frame = f2, Value = v2 }

	local f3, c3, v3 = chip(topBar, "Barn", 3, 170, "🏚", C.GoldDark, function()
		local s = App.State
		return string.format("<b>Амбар</b>\nСюда попадает урожай и продукция. Места: %d из %d. Расширяйте амбар за монеты.\nУдобрение: 🌱 %d.", s and s.BarnUsed or 0, s and s.BarnCap or 0, s and s.Fertilizer or 0)
	end)
	c3.Text = "АМБАР"
	chips.Barn = { Frame = f3, Value = v3 }

	local f4, c4, v4, b4 = chip(topBar, "Animals", 4, 250, "🐔", C.Teal, function()
		return string.format("<b>Животные</b>\nЖивотные дают продукцию, только пока они сыты и чисты. Если не кормить животное %s, оно погибнет. Корм делают на кормовом заводе.", GameData.FormatDuration(App.State and App.State.StarveTime or Config.AnimalStarveTime))
	end)
	c4.Text = "ЖИВОТНЫЕ"
	chips.Animals = { Frame = f4, Value = v4, Badge = b4 }

	local f5, c5, v5 = chip(topBar, "Boost", 5, 150, "⚡", C.Purple, function()
		return "<b>Ускоритель ×2</b>\nВсё растёт и производится вдвое быстрее, пока он действует."
	end)
	c5.Text = "УСКОРИТЕЛЬ"
	f5.Visible = false
	chips.Boost = { Frame = f5, Value = v5 }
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
		Size = UDim2.fromOffset(64, 64),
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
		Size = UDim2.new(1, -24, 0, 28),
		Position = UDim2.fromOffset(12, 5),
		ZIndex = 2,
		Parent = button,
	})
	local caption = Theme.Label({
		Name = "Caption",
		Text = label,
		Font = Theme.FontBlack,
		Size = UDim2.new(1, -4, 0, 16),
		Position = UDim2.new(0, 2, 1, -21),
		MaxTextSize = 12,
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
		-- Сверху слева под панелью: внизу слева на телефонах джойстик,
		-- а окно чата на ПК перенесено вниз (Main.client).
		AnchorPoint = Vector2.new(0, 0),
		Position = UDim2.new(0, 10, 0, 72),
		Size = UDim2.fromOffset(204, 274),
		BackgroundTransparency = 1,
		Parent = gui,
	})
	Theme.New("UIGridLayout", {
		CellSize = UDim2.fromOffset(64, 64),
		CellPadding = UDim2.fromOffset(6, 6),
		SortOrder = Enum.SortOrder.LayoutOrder,
		VerticalAlignment = Enum.VerticalAlignment.Top,
		Parent = menu,
	})

	menuButton("Barn", "🏚", "Амбар", Color3.fromRGB(205, 140, 60), 1, "<b>Амбар</b>\nУрожай, продукция, яйца и роспись яиц.", function()
		App.Open("Barn")
	end)
	menuButton("Orders", "📋", "Заказы", Color3.fromRGB(240, 110, 80), 2, "<b>Доска заказов</b>\nОтправляйте товары покупателям за монеты и опыт.", function()
		App.Open("Orders")
	end)
	menuButton("Farm", "🌻", "Ферма", Color3.fromRGB(120, 190, 70), 3, "<b>Ферма</b>\nГрядки, загоны, постройки, украшения и мини-игра.", function()
		App.Open("Farm")
	end)
	menuButton("Stall", "🏪", "Лавка", Color3.fromRGB(230, 90, 130), 4, "<b>Лавка и рынок</b>\nПродавайте товары соседям за монеты и покупайте у них.", function()
		App.Open("Stall")
	end)
	menuButton("Shop", "✨", "Магазин", Color3.fromRGB(60, 180, 230), 5, "<b>Магазин</b>\nУскорители, редкие животные, украшения и пропуска.", function()
		App.Open("Shop")
	end)
	menuButton("Rewards", "🎁", "Награды", Color3.fromRGB(255, 150, 60), 6, "<b>Награды</b>\nЕжедневный подарок и задания дня.", function()
		App.Open("Rewards")
	end)
	menuButton("Social", "🏆", "Соседи", Color3.fromRGB(150, 100, 255), 7, "<b>Соседи, друзья и рейтинг</b>\nХодите в гости, помогайте с заказами, ставьте лайки.", function()
		App.Open("Social")
	end)
	menuButton("Events", "📅", "События", Color3.fromRGB(110, 170, 255), 8, "<b>События</b>\nЦели недели и сезонная ярмарка.", function()
		App.Open("Events")
	end)
	menuButton("Pets", "🐾", "Питомцы", Color3.fromRGB(240, 170, 90), 9, "<b>Питомцы-помощники</b>\nЯйца питомцев, коллекция и бусты для фермы. Обмен — в окне «Соседи».", function()
		App.Open("Pets")
	end)
	menuButton("Transport", "🚜", "Транспорт", Color3.fromRGB(215, 70, 60), 9.5, "<b>Транспорт</b>\nСкейтборд, самокат и трактор: сесть, слезть или купить.", function()
		App.Open("Transport")
	end)
	menuButton("Invite", "💌", "Друзья", Color3.fromRGB(255, 120, 170), 10, "<b>Пригласить друга</b>\nПозовите друзей на ферму.", invite)
	menuButton("Home", "🏠", "Домой", Color3.fromRGB(110, 190, 110), 11, "<b>Домой</b>\nТелепорт на ваш участок.", function()
		App.Action("TeleportHome")
	end)
	local musicButton: TextButton
	musicButton = menuButton("Music", "🔊", "Музыка", Color3.fromRGB(90, 160, 200), 12, "<b>Музыка</b>\nВключить или выключить фоновую музыку.", function()
		if App.Music then
			local on = App.Music.Toggle()
			local glyph = musicButton:FindFirstChild("Glyph", true) :: TextLabel?
			if glyph then
				glyph.Text = if on then "🔊" else "🔇"
			end
		end
	end)
	menuButton("Help", "❓", "Помощь", Color3.fromRGB(120, 120, 150), 13, "<b>Помощь</b>\nЗапустить обучение заново.", function()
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
	goalIcon = Theme.IconBadge(goalCard, "🌾", 42, C.PanelLight, { Position = UDim2.fromOffset(10, 32), ZIndex = 2 })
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
	goalText.Text = text .. (action and "  <font color=\"#FFC846\">›</font>" or "")
	goalAction = action
end

type AnimalInfo = { Hungry: number, Dirty: number, Ready: number, StarveAt: number?, ReadyAt: number?, Total: number, HungryPen: string?, ReadyPen: string?, DirtyPen: string? }

local function animalInfo(state: any): AnimalInfo
	local info: AnimalInfo = { Hungry = 0, Dirty = 0, Ready = 0, Total = 0 }
	for _, penId in Config.PenOrder do
		for _, a in state.Pens[penId] or {} do
			info.Total += 1
			if a.Ready then
				info.Ready += 1
				info.ReadyPen = info.ReadyPen or penId
			end
			if not a.Fed then
				info.Hungry += 1
				info.HungryPen = info.HungryPen or penId
				if (a.StarveAt or 0) > 0 then
					info.StarveAt = math.min(info.StarveAt or math.huge, a.StarveAt)
				end
			elseif not a.Clean then
				info.Dirty += 1
				info.DirtyPen = info.DirtyPen or penId
			elseif not a.Ready and (a.ReadyAt or 0) > 0 then
				info.ReadyAt = math.min(info.ReadyAt or math.huge, a.ReadyAt)
			end
		end
	end
	return info
end

local function hasAll(state: any, items: { [string]: number }): boolean
	for id, n in items do
		if (state.Items[id] or 0) < n then
			return false
		end
	end
	return true
end

local function readyOrders(state: any): number
	local n = 0
	for _, o in state.Orders do
		if o.NextAt == 0 and hasAll(state, o.Items) then
			n += 1
		end
	end
	return n
end

local function fieldCounts(state: any): (number, number)
	local ripe, empty = 0, 0
	for _, f in state.Fields do
		if f.State == "Ripe" then
			ripe += 1
		elseif f.State == "Empty" then
			empty += 1
		end
	end
	return ripe, empty
end

local function refreshGoal(state: any)
	local a = animalInfo(state)
	local ripe, empty = fieldCounts(state)
	local rewards = state.Rewards
	local questReady = false
	if rewards then
		for _, q in rewards.Quests do
			questReady = questReady or (not q.Claimed and q.Progress >= q.Goal)
		end
	end
	local readyBuilding: string? = nil
	local idleBuilding: string? = nil
	for _, id in Config.BuildingOrder do
		local b = state.Buildings[id]
		if b then
			if #b.Ready > 0 then
				readyBuilding = readyBuilding or id
			elseif #b.Queue == 0 then
				idleBuilding = idleBuilding or id
			end
		end
	end
	local opened = state.Expansion and state.Expansion.Count or 0
	local nextZone = Config.Expansions[opened + 1]
	local zoneReady = nextZone ~= nil and state.Level >= nextZone.Level
	local nextBuild: any = nil
	for _, id in Config.PenOrder do
		local def = (Config.Pens :: any)[id]
		local zone = GameData.ZoneOfPen(id)
		if not state.Pens[id] and (zone == nil or zone <= opened) and state.Level >= def.Level and state.Coins >= def.Cost then
			nextBuild = nextBuild or { Kind = "Pen", Id = id, Def = def }
		end
	end
	for _, id in Config.BuildingOrder do
		local def = (Config.Buildings :: any)[id]
		local zone = GameData.ZoneOfBuilding(id)
		if not state.Buildings[id] and (zone == nil or zone <= opened) and state.Level >= def.Level and state.Coins >= def.Cost then
			nextBuild = nextBuild or { Kind = "Building", Id = id, Def = def }
		end
	end
	local penFeed = function(penId: string): string
		local def = (Config.Pens :: any)[penId]
		return (Config.Animals :: any)[def.Animal].Feed
	end

	if a.Hungry > 0 and a.HungryPen and (state.Items[penFeed(a.HungryPen)] or 0) > 0 then
		local pen = a.HungryPen
		setGoal("🍽", C.Hot, string.format("Покормите животных (%d)", a.Hungry), "Голодные животные не работают, а через 12 ч без еды погибают.", function()
			App.Open("Pen", pen)
		end)
	elseif a.Hungry > 0 and state.Buildings.FeedMill then
		setGoal("🌾", C.Hot, "Сделайте корм", "Корма нет. Сделайте его на кормовом заводе из пшеницы и кукурузы.", function()
			App.Open("Building", "FeedMill")
		end)
	elseif a.Ready > 0 and a.ReadyPen then
		local pen = a.ReadyPen
		setGoal("🥚", C.Green, string.format("Соберите продукцию (%d)", a.Ready), "Животные кое-что для вас приготовили!", function()
			App.Open("Pen", pen)
		end)
	elseif ripe > 0 then
		setGoal("🌾", C.Green, string.format("Соберите урожай (%d)", ripe), "Нажмите, чтобы собрать всё созревшее.", function()
			App.Action("Harvest", "all")
		end)
	elseif readyBuilding then
		local id = readyBuilding
		setGoal("📦", C.Green, "Заберите товары", (Config.Buildings :: any)[id].Name .. ": продукция готова.", function()
			App.Open("Building", id)
		end)
	elseif zoneReady and nextZone then
		setGoal(nextZone.Icon, C.Teal, "Новая земля: " .. nextZone.Name, "Земля за задним забором ждёт вас — откройте её бесплатно!", function()
			App.Open("Expand")
		end)
	elseif rewards and rewards.DailyCanClaim then
		setGoal("🎁", Color3.fromRGB(255, 150, 60), "Подарок дня", "Заберите ежедневную награду.", function()
			App.Open("Rewards")
		end)
	elseif questReady then
		setGoal("📜", Color3.fromRGB(255, 150, 60), "Задание выполнено", "Заберите монеты за задание.", function()
			App.Open("Rewards")
		end)
	elseif readyOrders(state) > 0 then
		setGoal("🚚", C.Green, "Отправьте заказ", "Для заказа всё готово — получите монеты и опыт.", function()
			App.Open("Orders")
		end)
	elseif a.Dirty > 0 and a.DirtyPen then
		local pen = a.DirtyPen
		setGoal("🧼", Color3.fromRGB(80, 160, 230), "Помойте животных", "Грязные животные не работают. Мыть — бесплатно.", function()
			App.Open("Pen", pen)
		end)
	elseif empty > 0 then
		setGoal("🌱", C.Green, string.format("Посадите грядки (%d)", empty), "Пустые грядки ждут семян.", function()
			App.Open("Plant")
		end)
	elseif state.BarnUsed >= state.BarnCap * 0.9 then
		setGoal("🏚", C.Hot, "Амбар почти полон", "Продайте лишнее в лавке или расширьте амбар.", function()
			App.Open("Barn")
		end)
	elseif nextBuild then
		local nb = nextBuild
		setGoal(nb.Def.Icon, C.Gold, "Постройте: " .. nb.Def.Name, string.format("Хватает монет (%d 💰).", nb.Def.Cost), function()
			App.Open("Build", { Kind = nb.Kind, Id = nb.Id })
		end)
	elseif idleBuilding then
		local id = idleBuilding
		setGoal((Config.Buildings :: any)[id].Icon, C.PanelLight, "Запустите производство", (Config.Buildings :: any)[id].Name .. " простаивает.", function()
			App.Open("Building", id)
		end)
	else
		setGoal("📋", C.PanelLight, "Выполняйте заказы", "Заказы дают монеты и опыт для новых уровней.", function()
			App.Open("Orders")
		end)
	end
end

-- ---------------------------------------------------------------------
-- Обновление
-- ---------------------------------------------------------------------
local function refreshStatic(state: any)
	chips.Level.Value.Text = string.format("Ур. %d", state.Level)
	chips.Level.Bar.Size = UDim2.fromScale(math.clamp(state.Xp / math.max(1, state.XpNeed), 0, 1), 1)
	chips.Coins.Value.Text = GameData.FormatNumber(state.Coins or 0)
	chips.Barn.Value.Text = string.format("%d/%d", state.BarnUsed, state.BarnCap)
	chips.Barn.Value.TextColor3 = if state.BarnUsed >= state.BarnCap then C.Hot else C.Text

	local orders = readyOrders(state)
	badges.Orders.Visible = orders > 0
	badges.Orders.Text = tostring(orders)
	badges.Barn.Visible = state.BarnUsed >= state.BarnCap
	badges.Barn.Text = "!"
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
	local eventCount = 0
	if rewards then
		for _, g in rewards.Weekly or {} do
			if not g.Claimed and g.Progress >= g.Goal then
				eventCount += 1
			end
		end
		if rewards.WeeklyChestReady then
			eventCount += 1
		end
	end
	if state.Event then
		for _, o in state.Event.Orders do
			if o.NextAt == 0 and hasAll(state, o.Items) then
				eventCount += 1
			end
		end
	end
	badges.Events.Visible = eventCount > 0
	badges.Events.Text = tostring(eventCount)
	local eventButton = buttons.Events
	if eventButton then
		local glyph = eventButton:FindFirstChild("Glyph") :: TextLabel?
		local caption = eventButton:FindFirstChild("Caption") :: TextLabel?
		if glyph then
			glyph.Text = if state.Event then "❄" else "📅"
		end
		if caption then
			caption.Text = if state.Event then "Ярмарка" else "События"
		end
	end
	local a = animalInfo(state)
	local ripe = fieldCounts(state)
	local farmCount = ripe + a.Ready
	badges.Farm.Visible = farmCount > 0
	badges.Farm.Text = tostring(farmCount)
	refreshGoal(state)
end

local function tick()
	local state = App.State
	if not state then
		return
	end
	local now = Workspace:GetServerTimeNow()
	local chipA = chips.Animals
	local glyph = chipA.Badge:FindFirstChild("Glyph") :: TextLabel
	local a = animalInfo(state)
	if a.Total == 0 then
		chipA.Value.Text = "Нет животных"
		chipA.Value.TextColor3 = C.Muted
		chipA.Badge.BackgroundColor3 = C.PanelLight
		glyph.Text = "🐔"
	elseif a.Hungry > 0 then
		local text = string.format("Голодны: %d", a.Hungry)
		if a.StarveAt then
			text ..= " · ☠ " .. GameData.FormatTime(a.StarveAt - now)
		end
		chipA.Value.Text = text
		chipA.Value.TextColor3 = C.Hot
		chipA.Badge.BackgroundColor3 = C.Hot
		glyph.Text = "🍽"
	elseif a.Dirty > 0 then
		chipA.Value.Text = string.format("Грязные: %d", a.Dirty)
		chipA.Value.TextColor3 = C.Hot
		chipA.Badge.BackgroundColor3 = Color3.fromRGB(80, 160, 230)
		glyph.Text = "🧼"
	elseif a.Ready > 0 then
		chipA.Value.Text = string.format("Готово: %d", a.Ready)
		chipA.Value.TextColor3 = C.Green
		chipA.Badge.BackgroundColor3 = C.Green
		glyph.Text = "✅"
	else
		chipA.Value.Text = if a.ReadyAt then "⏳ " .. GameData.FormatTime(a.ReadyAt - now) else string.format("Все сыты (%d)", a.Total)
		chipA.Value.TextColor3 = C.Text
		chipA.Badge.BackgroundColor3 = C.Teal
		glyph.Text = "🐔"
	end
	local boostLeft = (state.BoostUntil or 0) - now
	chips.Boost.Frame.Visible = boostLeft > 0
	if boostLeft > 0 then
		chips.Boost.Value.Text = GameData.FormatTime(boostLeft)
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
	local _, breaks = string.gsub(text, "\n", "")
	local extra = math.min(breaks, 3) * 24
	local frame = Theme.New("Frame", {
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0, -160 - extra),
		Size = UDim2.fromOffset(620, (if opts.ButtonText then 134 else 96) + extra),
		BackgroundColor3 = opts.Color or Color3.fromRGB(70, 48, 16),
		BackgroundTransparency = 0.04,
		Parent = bannerHolder,
	})
	Theme.Corner(frame, 18)
	Theme.Stroke(frame, C.Gold, 3)
	Theme.Gradient(frame, Color3.new(1, 1, 1), Color3.fromRGB(170, 160, 150))
	Theme.Label({ Text = title, Font = Theme.FontBlack, TextColor3 = C.Gold, Size = UDim2.new(1, -24, 0, 36), Position = UDim2.fromOffset(12, 10), MaxTextSize = 30, Parent = frame })
	Theme.Label({ Text = text, Size = UDim2.new(1, -24, 0, 36 + extra), Position = UDim2.fromOffset(12, 48), MaxTextSize = 18, Parent = frame })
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
			local t = TweenService:Create(frame, TweenInfo.new(0.35, Enum.EasingStyle.Quad, Enum.EasingDirection.In), { Position = UDim2.new(0.5, 0, 0, -170 - extra) })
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
