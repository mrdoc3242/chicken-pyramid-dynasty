--!strict
-- Пошаговое обучение для новичков: подсветка элементов интерфейса (затемнение
-- вокруг цели + прыгающая стрелка), подсветка объектов на участке (контур,
-- маркер с расстоянием и световая дорожка от персонажа). Можно пропустить,
-- можно открыть снова кнопкой «Помощь».

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local Theme = require(script.Parent.Theme)

local C = Theme.Colors
local player = Players.LocalPlayer

local Tutorial = {}

local App: any = nil
local Hud: any = nil
local Windows: any = nil

local overlay: ScreenGui
local overlayScale: UIScale
local layer: Frame
local dims: { Frame } = {}
local ring: Frame
local arrow: TextLabel
local cardFrame: Frame
local stepLabel: TextLabel
local titleLabel: TextLabel
local bodyLabel: TextLabel
local waitLabel: TextLabel
local progressFill: Frame
local nextButton: TextButton
local skipStepButton: TextButton
local skipAllButton: TextButton
local iconBadge: Frame
local portrait: Frame
local typeToken = 0

local active = false
local stepIndex = 0
local stepToken = 0
local enterData: { [string]: any } = {}
local worldFolder: Folder? = nil
local renderConn: RBXScriptConnection? = nil

type Step = {
	Icon: string,
	Title: string,
	Text: string,
	Manual: boolean?,
	Short: string?, -- короткая подсказка, когда открыто окно и Клуша стоит в углу
	NextText: string?,
	Gui: (() -> GuiObject?)?,
	World: (() -> Instance?)?,
	Done: ((state: any) -> boolean)?,
	OnEnter: (() -> ())?,
}

-- ---------------------------------------------------------------------
-- Поиск объектов
-- ---------------------------------------------------------------------
local function myPlot(): Model?
	local map = Workspace:FindFirstChild(Config.Map.ExistingMapName)
	local plots = map and map:FindFirstChild("Plots")
	if not plots then
		return nil
	end
	for _, plot in plots:GetChildren() do
		if plot:IsA("Model") and plot:GetAttribute("OwnerUserId") == player.UserId then
			return plot
		end
	end
	return nil
end

local function plotFind(name: string): Instance?
	local plot = myPlot()
	return plot and plot:FindFirstChild(name, true)
end

local function tagged(name: string): GuiObject?
	for _, inst in CollectionService:GetTagged(name) do
		if inst:IsA("GuiObject") and inst.Parent and inst.AbsoluteSize.X > 0 then
			return inst
		end
	end
	return nil
end

local function isShown(obj: GuiObject): boolean
	local node: Instance? = obj
	while node and node:IsA("GuiObject") do
		if not (node :: GuiObject).Visible then
			return false
		end
		node = node.Parent
	end
	return obj:IsDescendantOf(player:WaitForChild("PlayerGui"))
end

-- ---------------------------------------------------------------------
-- Шаги
-- ---------------------------------------------------------------------

local function anyField(state: any, fieldState: string): boolean
	for _, f in state.Fields do
		if f.State == fieldState then
			return true
		end
	end
	return false
end

local STEPS: { Step } = {
	{
		Icon = "🌻",
		Title = "Ко-ко! Я Клуша",
		Text = "Добро пожаловать в Build your Farm! Это <b>ваша ферма</b>. Здесь выращивают урожай, ухаживают за животными, строят мастерские и выполняют заказы соседей.\n\nЯ покажу, что и куда нажимать. Это займёт минутку!",
		Manual = true,
		NextText = "Поехали! ›",
	},
	{
		Icon = "🌾",
		Title = "Соберите урожай",
		Text = "Пшеница на грядках уже созрела. Подойдите к подсвеченной грядке и нажмите <b>E</b> (или коснитесь кнопки). Урожай попадёт в амбар.",
		World = function()
			return plotFind("Field_1")
		end,
		Done = function(state)
			return (state.Stats.Harvests or 0) > 0 or not anyField(state, "Ripe")
		end,
		OnEnter = function()
			Windows.CloseAll()
		end,
	},
	{
		Icon = "🌱",
		Gui = function()
			return tagged("Tut_PlantButton")
		end,
		Title = "Посадите новую культуру",
		Short = "Нажмите <b>«Посадить»</b> у пшеницы — стрелка показывает кнопку. Удобрение 🌱 удваивает урожай.",
		Text = "Нажмите <b>E</b> у пустой грядки и выберите культуру. Посадка тратит 1 единицу урожая из амбара — так пшеница даёт ещё больше пшеницы. Удобрение 🌱 удваивает урожай.",
		World = function()
			return plotFind("Field_1")
		end,
		Done = function(state)
			return anyField(state, "Growing")
		end,
	},
	{
		Icon = "🐔",
		Title = "Курятник",
		Text = "Ваши курицы несут яйца, только пока они <b>сыты</b> и <b>чисты</b>. Подойдите к курятнику: <b>E</b> — покормить, помыть и собрать яйца (если всё сделано, откроется окно загона). <font color=\"#FF7A50\">Без корма 12 часов животное погибает!</font>",
		Manual = true,
		NextText = "Дальше ›",
		World = function()
			return plotFind("Pen_Coop")
		end,
	},
	{
		Icon = "🏭",
		Title = "Сделайте корм",
		Short = "Выберите <b>«Корм для кур»</b> и запустите производство. Готовый товар заберите с полки.",
		Text = "Корм для кур делают на <b>кормовом заводе</b> из пшеницы и кукурузы. Подойдите к нему, нажмите <b>E</b> и выберите «Корм для кур». Готовый товар заберите с полки.",
		World = function()
			return plotFind("Building_FeedMill")
		end,
		Done = function(state)
			local mill = state.Buildings.FeedMill
			return (state.Stats.Produced or 0) > 0 or (mill ~= nil and (#mill.Queue > 0 or #mill.Ready > 0))
		end,
	},
	{
		Icon = "📋",
		Title = "Доска заказов",
		Short = "Это окно заказов. Здесь видно, что просят жители и сколько заплатят.",
		Text = "Жители заказывают товары с вашей фермы и платят монетами и опытом. Нажмите кнопку <b>«Заказы»</b>.",
		Gui = function()
			return Hud.Get("Orders")
		end,
		Done = function()
			return Windows.IsOpen("Orders")
		end,
	},
	{
		Icon = "🚚",
		Title = "Как выполнить заказ",
		Short = "Зелёные цифры — товар есть, красные — ещё нужно сделать. Когда всего хватает, жмите <b>«Отправить»</b>.",
		Text = "Зелёные цифры — товар уже есть в амбаре, красные — ещё нужно вырастить или сделать. Когда всего хватает, нажмите <b>«Отправить»</b>. Неподходящий заказ можно отклонить 🗑.",
		Manual = true,
		NextText = "Понятно ›",
		Gui = function()
			return tagged("Tut_Order")
		end,
	},
	{
		Icon = "🏚",
		Title = "Амбар и лавка",
		Text = "В <b>амбаре</b> хранится всё собранное, его можно расширять. Лишнее продавайте в <b>лавке</b> другим игрокам за монеты. Яйца портятся через 3 дня и становятся удобрением, а на яйце можно нарисовать картинку для галереи фермы 🎨.",
		Manual = true,
		NextText = "Дальше ›",
		Gui = function()
			return Hud.Get("Barn")
		end,
		OnEnter = function()
			Windows.CloseAll()
		end,
	},
	{
		Icon = "🔨",
		Title = "Развивайте ферму",
		Text = "В окне <b>«Ферма»</b> покупаются новые грядки, загоны (коровы, овечки), мастерские (пекарня, молочный цех…) и украшения. Новые уровни открывают новые культуры и постройки. Там же мини-игра «Сбежавшие цыплята».",
		Manual = true,
		NextText = "Дальше ›",
		Gui = function()
			return Hud.Get("Farm")
		end,
	},
	{
		Icon = "🏆",
		Title = "Соседи и рейтинг",
		Text = "Ходите в гости к соседям, ставьте лайки уютным фермам и попадите в таблицу лучших фермеров на площади. Каждый день — подарок и задания в <b>«Награды»</b>.",
		Manual = true,
		NextText = "Дальше ›",
		Gui = function()
			return Hud.Get("Social")
		end,
	},
	{
		Icon = "⭐",
		Title = "Верхняя панель",
		Text = "Здесь ваш <b>уровень</b>, <b>монеты</b>, заполненность <b>амбара</b> и состояние <b>животных</b>. Наведите курсор или коснитесь плашки, чтобы увидеть подсказку.",
		Manual = true,
		NextText = "Дальше ›",
		Gui = function()
			return Hud.Get("TopBar")
		end,
	},
	{
		Icon = "🧭",
		Title = "Что дальше?",
		Text = "Эта карточка всегда подсказывает следующий шаг. Нажмите на неё — и игра сама откроет нужное окно.",
		Manual = true,
		NextText = "Дальше ›",
		Gui = function()
			return Hud.Get("Goal")
		end,
	},
	{
		Icon = "❓",
		Title = "Всё готово!",
		Text = "Если что-то забудете — нажмите <b>«Помощь»</b>, и я прибегу снова. Удачи на ферме, ко-ко!",
		Manual = true,
		NextText = "Начать игру ✔",
		Gui = function()
			return Hud.Get("Help")
		end,
	},
}

-- ---------------------------------------------------------------------
-- Мир: контур, маркер и дорожка
-- ---------------------------------------------------------------------
local function clearWorld()
	if worldFolder then
		worldFolder:Destroy()
		worldFolder = nil
	end
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	local att = root and root:FindFirstChild("CP_TutorialAttachment")
	if att then
		att:Destroy()
	end
end

local function setupWorld(target: Instance)
	clearWorld()
	local folder = Instance.new("Folder")
	folder.Name = "CP_Tutorial"
	folder.Parent = Workspace
	worldFolder = folder

	local anchorPart: BasePart? = nil
	if target:IsA("BasePart") then
		anchorPart = target
	elseif target:IsA("Model") then
		anchorPart = target.PrimaryPart or target:FindFirstChildWhichIsA("BasePart", true)
	end
	if not anchorPart then
		return
	end
	local ap = anchorPart :: BasePart

	local highlight = Instance.new("Highlight")
	highlight.Adornee = target
	highlight.FillColor = C.Gold
	highlight.FillTransparency = 0.7
	highlight.OutlineColor = Color3.fromRGB(255, 230, 120)
	highlight.OutlineTransparency = 0
	highlight.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
	highlight.Parent = folder

	local marker = Instance.new("Part")
	marker.Name = "Marker"
	marker.Anchored = true
	marker.CanCollide = false
	marker.CanQuery = false
	marker.CanTouch = false
	marker.Transparency = 1
	marker.Size = Vector3.one
	marker.CFrame = CFrame.new(ap.Position + Vector3.new(0, math.max(ap.Size.Y / 2, 1) + 1, 0))
	marker.Parent = folder

	local billboard = Instance.new("BillboardGui")
	billboard.Size = UDim2.fromOffset(140, 110)
	billboard.StudsOffsetWorldSpace = Vector3.new(0, 6, 0)
	billboard.AlwaysOnTop = true
	billboard.LightInfluence = 0
	billboard.Adornee = marker
	billboard.Parent = folder
	local bArrow = Theme.Label({
		Text = "▼",
		Font = Theme.FontBlack,
		TextColor3 = C.Gold,
		Size = UDim2.new(1, 0, 0, 60),
		Parent = billboard,
	})
	Theme.New("UIStroke", { Color = Color3.fromRGB(60, 30, 0), Thickness = 3, Parent = bArrow })
	local distLabel = Theme.Label({
		Text = "",
		Font = Theme.FontBlack,
		Size = UDim2.new(1, 0, 0, 30),
		Position = UDim2.fromOffset(0, 66),
		MaxTextSize = 22,
		Parent = billboard,
	})
	Theme.New("UIStroke", { Color = Color3.fromRGB(20, 10, 0), Thickness = 2, Parent = distLabel })
	TweenService:Create(bArrow, TweenInfo.new(0.5, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, true), { Position = UDim2.fromOffset(0, 12) }):Play()

	-- Световая дорожка от персонажа к цели
	local targetAtt = Instance.new("Attachment")
	targetAtt.Parent = marker
	local beam = Instance.new("Beam")
	beam.Name = "Path"
	beam.Attachment1 = targetAtt
	beam.Color = ColorSequence.new(Color3.fromRGB(255, 230, 120), C.Gold)
	beam.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.2),
		NumberSequenceKeypoint.new(0.8, 0.35),
		NumberSequenceKeypoint.new(1, 1),
	})
	beam.LightEmission = 1
	beam.LightInfluence = 0
	beam.Width0 = 1.2
	beam.Width1 = 0.4
	beam.FaceCamera = true
	beam.Segments = 20
	beam.CurveSize0 = 0
	beam.CurveSize1 = 0
	beam.Texture = "rbxasset://textures/particles/sparkles_main.dds"
	beam.TextureMode = Enum.TextureMode.Wrap
	beam.TextureLength = 3
	beam.TextureSpeed = 1.5
	beam.Parent = folder

	local token = stepToken
	task.spawn(function()
		while worldFolder == folder and token == stepToken do
			local character = player.Character
			local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
			if root then
				local att = root:FindFirstChild("CP_TutorialAttachment") :: Attachment?
				if not att then
					local newAtt = Instance.new("Attachment")
					newAtt.Name = "CP_TutorialAttachment"
					newAtt.Position = Vector3.new(0, -2.4, 0)
					newAtt.Parent = root
					att = newAtt
				end
				beam.Attachment0 = att
				local dist = (root.Position - ap.Position).Magnitude
				distLabel.Text = string.format("%d м", math.floor(dist / 3.57 + 0.5))
				beam.Enabled = dist > 14
			end
			task.wait(0.2)
		end
	end)
end

-- ---------------------------------------------------------------------
-- Интерфейс: затемнение вокруг цели, рамка, стрелка
-- ---------------------------------------------------------------------
local function hideSpotlight()
	for _, d in dims do
		d.Visible = false
	end
	ring.Visible = false
	arrow.Visible = false
end

local function placeCard(targetCenterY: number?, screenH: number)
	local h = cardFrame.AbsoluteSize.Y / overlayScale.Scale
	if targetCenterY == nil then
		cardFrame.AnchorPoint = Vector2.new(0.5, 0.5)
		cardFrame.Position = UDim2.fromScale(0.5, 0.5)
	elseif targetCenterY > screenH * 0.5 then
		cardFrame.AnchorPoint = Vector2.new(0.5, 0)
		cardFrame.Position = UDim2.new(0.5, 0, 0, math.max(76, targetCenterY - h - 160))
		if targetCenterY - h - 160 < 76 then
			cardFrame.Position = UDim2.new(0.5, 0, 0, 76)
		end
	else
		cardFrame.AnchorPoint = Vector2.new(0.5, 1)
		cardFrame.Position = UDim2.new(0.5, 0, 1, -24)
	end
end

local function placePortrait()
	local s = overlayScale.Scale
	local pos = cardFrame.AbsolutePosition / s
	local size = cardFrame.AbsoluteSize / s
	portrait.Position = UDim2.fromOffset(pos.X - 26, pos.Y + size.Y + 10)
end

-- Карточка не должна закрывать открытое окно и то, на что показывает стрелка.
-- Если окно открыто, Клуша отходит в сторону и даёт короткую подсказку.
local compact = false
local function setCompact(on: boolean)
	if compact == on then
		return
	end
	compact = on
	cardFrame.Size = UDim2.fromOffset(if on then 500 else 620, 0)
	local st = STEPS[stepIndex]
	if st then
		bodyLabel.Text = if on then st.Short or st.Text else st.Text
		bodyLabel.MaxVisibleGraphemes = -1
	end
	bodyLabel.TextSize = if on then (if Theme.IsTouch then 17 else 15) else (if Theme.IsTouch then 19 else 17)
	waitLabel.Visible = (not on) and st ~= nil and st.Manual ~= true
	skipAllButton.Visible = (not on) and stepIndex < #STEPS
end

local function overlap(ax: number, ay: number, aw: number, ah: number, bx: number, by: number, bw: number, bh: number): number
	local w = math.min(ax + aw, bx + bw) - math.max(ax, bx)
	local h = math.min(ay + ah, by + bh) - math.max(ay, by)
	if w <= 0 or h <= 0 then
		return 0
	end
	return w * h
end

local function avoidOverlap(target: { number }?)
	local s = overlayScale.Scale
	local screen = layer.AbsoluteSize / s
	local rects: { { number } } = {}
	for _, frame in Windows.OpenFrames() do
		local p = frame.AbsolutePosition / s
		local z = frame.AbsoluteSize / s
		table.insert(rects, { p.X, p.Y, z.X, z.Y })
	end
	setCompact(#rects > 0)
	if #rects == 0 and not target then
		return
	end
	-- карточка вместе с Клушей (она торчит слева и снизу)
	local size = cardFrame.AbsoluteSize / s
	local cw, ch = size.X + 30, size.Y + 40
	local W, H = screen.X, screen.Y
	local candidates = {
		{ (W - cw) / 2 + 26, 76 },
		{ (W - cw) / 2 + 26, H - ch - 10 },
		{ 36, H - ch - 10 },
		{ W - cw + 16, H - ch - 10 },
		{ 36, 76 },
		{ W - cw + 16, 76 },
		{ 36, (H - ch) / 2 },
		{ W - cw + 16, (H - ch) / 2 },
	}
	local best, bestScore = nil, math.huge
	for i, c in candidates do
		local x, y = c[1] - 26, c[2]
		local score = i -- при равенстве — привычные места
		if target then
			score += overlap(x, y, cw, ch, target[1] - 20, target[2] - 50, target[3] + 40, target[4] + 100) * 100
		end
		for _, r in rects do
			score += overlap(x, y, cw, ch, r[1], r[2], r[3], r[4])
		end
		if score < bestScore then
			best, bestScore = c, score
		end
	end
	if best then
		cardFrame.AnchorPoint = Vector2.new(0, 0)
		cardFrame.Position = UDim2.fromOffset(best[1], best[2])
	end
end

local function updateSpotlight()
	if not active then
		return
	end
	placePortrait()
	local step = STEPS[stepIndex]
	if not step then
		return
	end
	local s = overlayScale.Scale
	local screen = layer.AbsoluteSize / s
	local target: GuiObject? = step.Gui and step.Gui() or nil
	if not target or not isShown(target) then
		hideSpotlight()
		if not step.World then
			-- вступление: мягко затемняем весь экран
			dims[1].Position = UDim2.fromOffset(0, 0)
			dims[1].Size = UDim2.fromOffset(screen.X, screen.Y)
			dims[1].Visible = true
		end
		placeCard(if step.World then screen.Y else nil, screen.Y)
		-- карточка для шага в мире — сверху, чтобы не закрывать персонажа
		if step.World then
			cardFrame.AnchorPoint = Vector2.new(0.5, 0)
			cardFrame.Position = UDim2.new(0.5, 0, 0, 76)
		end
		avoidOverlap(nil)
		placePortrait()
		return
	end
	local t = target :: GuiObject
	local pad = 8
	local pos = t.AbsolutePosition / s - Vector2.new(pad, pad)
	local size = t.AbsoluteSize / s + Vector2.new(pad * 2, pad * 2)
	local x, y, w, h = pos.X, pos.Y, size.X, size.Y
	local W, H = screen.X, screen.Y
	dims[1].Position = UDim2.fromOffset(0, 0)
	dims[1].Size = UDim2.fromOffset(W, math.max(0, y))
	dims[2].Position = UDim2.fromOffset(0, y + h)
	dims[2].Size = UDim2.fromOffset(W, math.max(0, H - y - h))
	dims[3].Position = UDim2.fromOffset(0, y)
	dims[3].Size = UDim2.fromOffset(math.max(0, x), h)
	dims[4].Position = UDim2.fromOffset(x + w, y)
	dims[4].Size = UDim2.fromOffset(math.max(0, W - x - w), h)
	for _, d in dims do
		d.Visible = true
	end
	ring.Visible = true
	ring.Position = UDim2.fromOffset(x, y)
	ring.Size = UDim2.fromOffset(w, h)

	arrow.Visible = true
	local bob = math.sin(os.clock() * 6) * 6
	local cx = x + w / 2
	if x < 40 and h > 40 then
		-- элемент у левого края: стрелка справа, указывает влево
		arrow.Text = "◀"
		arrow.Position = UDim2.fromOffset(x + w + 34 + bob, y + h / 2)
	elseif y > 90 then
		arrow.Text = "▼"
		arrow.Position = UDim2.fromOffset(cx, y - 30 + bob)
	else
		arrow.Text = "▲"
		arrow.Position = UDim2.fromOffset(cx, y + h + 30 - bob)
	end
	placeCard(y + h / 2, H)
	avoidOverlap({ x, y, w, h })
	placePortrait()
end

-- ---------------------------------------------------------------------
-- Управление шагами
-- ---------------------------------------------------------------------
local finish: (completed: boolean) -> ()

local function showStep(index: number)
	stepIndex = index
	stepToken += 1
	local token = stepToken
	local step = STEPS[index]
	if not step then
		finish(true)
		return
	end
	clearWorld()
	hideSpotlight()
	enterData = enterData or {}
	stepLabel.Text = string.format("ОБУЧЕНИЕ · ШАГ %d ИЗ %d", index, #STEPS)
	titleLabel.Text = step.Title
	bodyLabel.Text = if compact then step.Short or step.Text else step.Text
	typeToken += 1
	local myType = typeToken
	bodyLabel.MaxVisibleGraphemes = 0
	task.spawn(function()
		local shown = 0
		while myType == typeToken do
			shown += 2
			bodyLabel.MaxVisibleGraphemes = shown
			if shown >= (utf8.len(bodyLabel.ContentText) or 0) then
				bodyLabel.MaxVisibleGraphemes = -1
				return
			end
			task.wait(0.016)
		end
	end)
	local bob = portrait:FindFirstChildOfClass("UIScale")
	if bob then
		bob.Scale = 0.9
		TweenService:Create(bob, TweenInfo.new(0.35, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1 }):Play()
	end
	;(iconBadge:FindFirstChild("Glyph") :: TextLabel).Text = step.Icon
	TweenService:Create(progressFill, TweenInfo.new(0.3), { Size = UDim2.fromScale(index / #STEPS, 1) }):Play()
	nextButton.Visible = step.Manual == true
	nextButton.Text = step.NextText or "Дальше ›"
	waitLabel.Visible = step.Manual ~= true and not compact
	skipStepButton.Visible = step.Manual ~= true
	skipAllButton.Text = index == #STEPS and "" or "Пропустить обучение"
	skipAllButton.Visible = index < #STEPS and not compact

	local scale = cardFrame:FindFirstChildOfClass("UIScale") :: UIScale
	scale.Scale = 0.85
	TweenService:Create(scale, TweenInfo.new(0.25, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1 }):Play()

	if step.OnEnter then
		task.spawn(step.OnEnter)
	end
	if step.World then
		task.spawn(function()
			-- участок может назначиться не сразу
			for _ = 1, 20 do
				if token ~= stepToken then
					return
				end
				local target = (step.World :: () -> Instance?)()
				if target then
					setupWorld(target)
					return
				end
				task.wait(0.5)
			end
		end)
	end
	-- Ожидание выполнения действия
	if step.Done then
		task.spawn(function()
			task.wait(0.4)
			while token == stepToken and active do
				local state = App.State
				if state and (step.Done :: (any) -> boolean)(state) then
					Theme.PlaySound("Step", 0.6)
					showStep(index + 1)
					return
				end
				task.wait(0.2)
			end
		end)
	end
end

finish = function(completed: boolean)
	if not active then
		return
	end
	active = false
	stepToken += 1
	clearWorld()
	hideSpotlight()
	layer.Visible = false
	if renderConn then
		renderConn:Disconnect()
		renderConn = nil
	end
	App.Action("Tutorial", "done")
	if completed then
		Theme.PlaySound("Rebirth", 0.5)
		App.Toast("Обучение пройдено! Кнопка «Помощь» откроет его снова.", "gold")
	else
		App.Toast("Обучение пропущено. Его можно открыть кнопкой «Помощь».", "info")
	end
end

function Tutorial.Start(fromHelp: boolean?)
	if active then
		if fromHelp then
			showStep(1)
		end
		return
	end
	active = true
	enterData = {}
	layer.Visible = true
	renderConn = RunService.RenderStepped:Connect(updateSpotlight)
	showStep(1)
end

function Tutorial.IsActive(): boolean
	return active
end

-- ---------------------------------------------------------------------
-- Построение
-- ---------------------------------------------------------------------
local function build()
	layer = Theme.New("Frame", {
		Name = "Tutorial",
		BackgroundTransparency = 1,
		Size = UDim2.fromScale(1, 1),
		Visible = false,
		ZIndex = 100,
		Parent = overlay,
	})
	for i = 1, 4 do
		dims[i] = Theme.New("Frame", {
			Name = "Dim" .. i,
			BackgroundColor3 = Color3.fromRGB(6, 4, 12),
			BackgroundTransparency = 0.45,
			BorderSizePixel = 0,
			Active = false,
			Visible = false,
			ZIndex = 100,
			Parent = layer,
		})
	end
	ring = Theme.New("Frame", {
		Name = "Ring",
		BackgroundTransparency = 1,
		Visible = false,
		ZIndex = 101,
		Parent = layer,
	})
	Theme.Corner(ring, 14)
	local ringStroke = Theme.Stroke(ring, C.Gold, 4, 0)
	TweenService:Create(ringStroke, TweenInfo.new(0.6, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, true), { Thickness = 7, Transparency = 0.35 }):Play()

	arrow = Theme.Label({
		Name = "Arrow",
		Text = "▼",
		Font = Theme.FontBlack,
		TextColor3 = C.Gold,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Size = UDim2.fromOffset(52, 52),
		ZIndex = 102,
		Parent = layer,
	})
	arrow.Visible = false
	Theme.New("UIStroke", { Color = Color3.fromRGB(60, 30, 0), Thickness = 3, Parent = arrow })

	cardFrame = Theme.New("Frame", {
		Name = "Card",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromOffset(620, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		BackgroundColor3 = C.Bg,
		BackgroundTransparency = 0.02,
		ZIndex = 110,
		Parent = layer,
	})
	Theme.Corner(cardFrame, 18)
	Theme.Stroke(cardFrame, C.Gold, 3, 0)
	Theme.Gradient(cardFrame, Color3.new(1, 1, 1), Color3.fromRGB(175, 170, 195))
	Theme.New("UIScale", { Parent = cardFrame })
	Theme.New("UIPadding", {
		PaddingTop = UDim.new(0, 14),
		PaddingBottom = UDim.new(0, 14),
		PaddingLeft = UDim.new(0, 140),
		PaddingRight = UDim.new(0, 16),
		Parent = cardFrame,
	})
	local list = Theme.List(cardFrame, 8)
	list.VerticalAlignment = Enum.VerticalAlignment.Top

	local head = Theme.New("Frame", { BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 52), LayoutOrder = 1, ZIndex = 111, Parent = cardFrame })
	iconBadge = Theme.IconBadge(head, "🐔", 52, C.Gold, { ZIndex = 112 })
	stepLabel = Theme.Label({
		Text = "",
		Font = Theme.FontBlack,
		TextColor3 = C.Muted,
		Size = UDim2.new(1, -64, 0, 16),
		Position = UDim2.fromOffset(64, 2),
		TextXAlignment = Enum.TextXAlignment.Left,
		MaxTextSize = 12,
		ZIndex = 112,
		Parent = head,
	})
	titleLabel = Theme.Label({
		Text = "",
		Font = Theme.FontBlack,
		TextColor3 = C.Gold,
		Size = UDim2.new(1, -64, 0, 30),
		Position = UDim2.fromOffset(64, 20),
		TextXAlignment = Enum.TextXAlignment.Left,
		MaxTextSize = 22,
		ZIndex = 112,
		Parent = head,
	})

	local barBg = Theme.New("Frame", { BackgroundColor3 = Color3.fromRGB(16, 13, 24), Size = UDim2.new(1, 0, 0, 6), LayoutOrder = 2, ZIndex = 111, Parent = cardFrame })
	Theme.Corner(barBg, 3)
	progressFill = Theme.New("Frame", { BackgroundColor3 = C.Gold, Size = UDim2.fromScale(0, 1), ZIndex = 112, Parent = barBg })
	Theme.Corner(progressFill, 3)

	bodyLabel = Theme.New("TextLabel", {
		BackgroundTransparency = 1,
		Size = UDim2.new(1, 0, 0, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		Font = Theme.Font,
		TextSize = Theme.IsTouch and 19 or 17,
		TextWrapped = true,
		RichText = true,
		TextColor3 = C.Text,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextYAlignment = Enum.TextYAlignment.Top,
		LayoutOrder = 3,
		ZIndex = 111,
		Parent = cardFrame,
	})

	waitLabel = Theme.Label({
		Text = "⏳ Выполните действие — обучение продолжится само",
		Font = Theme.FontBold,
		TextColor3 = C.Gold,
		Size = UDim2.new(1, 0, 0, 18),
		TextXAlignment = Enum.TextXAlignment.Left,
		MaxTextSize = 14,
		LayoutOrder = 4,
		ZIndex = 111,
		Parent = cardFrame,
	})

	local buttonsRow = Theme.New("Frame", { BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 44), LayoutOrder = 5, ZIndex = 111, Parent = cardFrame })
	skipAllButton = Theme.New("TextButton", {
		Text = "Пропустить обучение",
		Font = Theme.FontBold,
		TextColor3 = C.Muted,
		TextSize = 15,
		BackgroundTransparency = 1,
		Size = UDim2.fromOffset(190, 44),
		TextXAlignment = Enum.TextXAlignment.Left,
		ZIndex = 112,
		Parent = buttonsRow,
	})
	skipAllButton.Activated:Connect(function()
		Theme.Click()
		finish(false)
	end)
	skipStepButton = Theme.Button({
		Text = "Пропустить шаг",
		Color = C.PanelLight,
		Size = UDim2.fromOffset(170, 40),
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(1, 0, 0.5, 0),
		MaxTextSize = 15,
		ZIndex = 112,
		Parent = buttonsRow,
		OnClick = function()
			showStep(stepIndex + 1)
		end,
	})
	-- Клуша: курочка-помощница, стоит у левого края карточки
	portrait = Theme.New("Frame", {
		Name = "Tutor",
		AnchorPoint = Vector2.new(0, 1),
		Size = UDim2.fromOffset(170, 200),
		BackgroundTransparency = 1,
		ZIndex = 115,
		Parent = layer,
	})
	Theme.New("UIScale", { Parent = portrait })
	local halo = Theme.New("Frame", {
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.new(0.5, 0, 1, -26),
		Size = UDim2.fromOffset(150, 150),
		BackgroundColor3 = Color3.fromRGB(255, 226, 120),
		ZIndex = 115,
		Parent = portrait,
	})
	Theme.Corner(halo, 75)
	Theme.Stroke(halo, Color3.fromRGB(255, 255, 255), 5, 0)
	Theme.Gradient(halo, Color3.fromRGB(255, 255, 255), Color3.fromRGB(255, 190, 80))
	local view = Theme.New("ViewportFrame", {
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.new(0.5, 0, 1, -18),
		Size = UDim2.fromOffset(190, 200),
		BackgroundTransparency = 1,
		ZIndex = 116,
		Parent = portrait,
	})
	local ok, Scene = pcall(function()
		return require(game:GetService("ReplicatedFirst"):WaitForChild("First"):WaitForChild("Scene")) :: any
	end)
	if ok and Scene then
		Scene.MountTutor(view)
	else
		Theme.Label({ Text = "🐔", Size = UDim2.fromScale(1, 0.8), Parent = view, ZIndex = 116 })
	end
	local nameTag = Theme.Label({
		Text = "Клуша",
		Font = Theme.FontBlack,
		TextColor3 = Color3.new(1, 1, 1),
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.new(0.5, 0, 1, 0),
		Size = UDim2.fromOffset(120, 34),
		MaxTextSize = 20,
		ZIndex = 117,
		Parent = portrait,
	})
	nameTag.BackgroundTransparency = 0
	nameTag.BackgroundColor3 = Color3.fromRGB(226, 72, 60)
	Theme.Corner(nameTag, 17)
	Theme.Stroke(nameTag, Color3.fromRGB(255, 255, 255), 3, 0)

	nextButton = Theme.Button({
		Text = "Дальше ›",
		Color = C.Green,
		Size = UDim2.fromOffset(190, 42),
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(1, 0, 0.5, 0),
		MaxTextSize = 17,
		ZIndex = 112,
		Parent = buttonsRow,
		OnClick = function()
			showStep(stepIndex + 1)
		end,
	})
end

function Tutorial.Init(app: any, hud: any, windows: any, overlayGui: ScreenGui, scaleObj: UIScale)
	App = app
	Hud = hud
	Windows = windows
	overlay = overlayGui
	overlayScale = scaleObj
	build()

	-- Автозапуск для новых игроков.
	local checked = false
	App.OnState(function(state: any)
		if checked then
			return
		end
		checked = true
		if state.TutorialDone ~= true then
			task.spawn(function()
				-- сначала игрок закрывает приветствие кнопкой «Играть!»
				local deadline = os.clock() + 120
				while not player:GetAttribute("CP_Played") and os.clock() < deadline do
					task.wait(0.25)
				end
				task.wait(1.2)
				if not active then
					Tutorial.Start(false)
				end
			end)
		end
	end)
	player.CharacterAdded:Connect(function()
		-- после респавна дорожку нужно привязать к новому персонажу
		if active then
			local step = STEPS[stepIndex]
			if step and step.World then
				task.wait(1)
				showStep(stepIndex)
			end
		end
	end)
end

return Tutorial
