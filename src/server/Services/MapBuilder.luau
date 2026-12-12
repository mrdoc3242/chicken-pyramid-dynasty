--!strict
-- Процедурная генерация карты: торговая площадь (MarketSquare), VIP-стенды,
-- 6 участков с гнездом, кормушкой, корытом для мытья, прилавком и табло фермы.
-- Если в Workspace уже есть HenHavenMap с той же структурой имён — используется она.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Config = require(ReplicatedStorage.Shared.Config)
local Sounds = require(ReplicatedStorage.Shared.Sounds)
local Decor = require(script.Parent.Decor)
local ModelFactory = require(script.Parent.ModelFactory)

local MapBuilder = {}

export type BoothRecord = {
	Model: Model,
	Slots: { [string]: BasePart },
	SlotLabels: { [string]: TextLabel },
	Sign: TextLabel,
	Glow: PointLight,
	Manage: BasePart,
	IsVip: boolean,
}

export type PlotRecord = {
	Index: number,
	Model: Model,
	CFrame: CFrame,
	Booth: BoothRecord,
	Nests: { BasePart },
	Beds: { BasePart },
	ChickSign: BasePart,
	Feeder: BasePart,
	WashTub: BasePart,
	BoardTitle: TextLabel,
	BoardBody: TextLabel,
	Spawn: CFrame,
	OwnerLabel: TextLabel,
}

local function make(className: string, props: { [string]: any }, parent: Instance?): any
	local inst = Instance.new(className)
	for k, v in props do
		(inst :: any)[k] = v
	end
	if inst:IsA("BasePart") then
		inst.Anchored = true
		inst.TopSurface = Enum.SurfaceType.Smooth
		inst.BottomSurface = Enum.SurfaceType.Smooth
	end
	inst.Parent = parent
	return inst
end

local function surfaceText(partInst: BasePart, face: Enum.NormalId, title: string, ppu: number?): (TextLabel, TextLabel)
	local gui = make("SurfaceGui", {
		Name = "Gui",
		Face = face,
		SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud,
		PixelsPerStud = ppu or 40,
		LightInfluence = 0,
		MaxDistance = 150,
	}, partInst)
	local bg = make("Frame", {
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = Color3.fromRGB(30, 22, 16),
		BackgroundTransparency = 0.05,
	}, gui)
	make("UIStroke", { Color = Color3.fromRGB(255, 196, 60), Thickness = 6 }, bg)
	make("UIPadding", {
		PaddingTop = UDim.new(0.05, 0),
		PaddingBottom = UDim.new(0.05, 0),
		PaddingLeft = UDim.new(0.05, 0),
		PaddingRight = UDim.new(0.05, 0),
	}, bg)
	local titleLabel = make("TextLabel", {
		Name = "Title",
		BackgroundTransparency = 1,
		Size = UDim2.fromScale(1, 0.24),
		Font = Enum.Font.GothamBlack,
		TextScaled = true,
		TextColor3 = Color3.fromRGB(255, 210, 90),
		Text = title,
	}, bg)
	local body = make("TextLabel", {
		Name = "Body",
		BackgroundTransparency = 1,
		Position = UDim2.fromScale(0, 0.28),
		Size = UDim2.fromScale(1, 0.72),
		Font = Enum.Font.GothamMedium,
		TextScaled = true,
		TextWrapped = true,
		TextColor3 = Color3.fromRGB(250, 240, 225),
		TextXAlignment = Enum.TextXAlignment.Left,
		TextYAlignment = Enum.TextYAlignment.Top,
		RichText = true,
		Text = "",
	}, bg)
	make("UITextSizeConstraint", { MaxTextSize = 60 }, body)
	return titleLabel, body
end

-- Прилавок (обычный или VIP). cf — центр стойки на земле, LookVector -> к покупателям.
local function buildBooth(parent: Instance, name: string, cf: CFrame, isVip: boolean): Model
	local booth = make("Model", { Name = name }, parent)
	local woodColor = isVip and Color3.fromRGB(30, 20, 50) or Color3.fromRGB(150, 100, 60)
	local accent = isVip and Color3.fromRGB(255, 60, 220) or Color3.fromRGB(230, 70, 60)
	local width = 36

	make("Part", {
		Name = "Counter",
		Size = Vector3.new(width, 3.5, 4),
		CFrame = cf * CFrame.new(0, 1.75, 0),
		Color = woodColor,
		Material = isVip and Enum.Material.SmoothPlastic or Enum.Material.WoodPlanks,
	}, booth)
	make("Part", {
		Name = "CounterTrim",
		Size = Vector3.new(width + 0.4, 0.4, 4.4),
		CFrame = cf * CFrame.new(0, 3.6, 0),
		Color = accent,
		Material = isVip and Enum.Material.Neon or Enum.Material.SmoothPlastic,
	}, booth)
	for _, x in { -width / 2 + 0.5, width / 2 - 0.5 } do
		make("Part", {
			Name = "Post",
			Size = Vector3.new(0.8, 11, 0.8),
			CFrame = cf * CFrame.new(x, 5.5, 2.5),
			Color = woodColor,
			Material = Enum.Material.Wood,
		}, booth)
	end
	local canopy = make("Part", {
		Name = "Canopy",
		Size = Vector3.new(width + 2, 0.6, 7),
		CFrame = cf * CFrame.new(0, 11.2, 0.5) * CFrame.Angles(math.rad(-8), 0, 0),
		Color = accent,
		Material = isVip and Enum.Material.Neon or Enum.Material.Fabric,
	}, booth)
	-- Полосатый тент и зубчатая кромка
	local stripeColor = isVip and Color3.fromRGB(40, 20, 70) or Color3.fromRGB(250, 244, 230)
	for i = 0, 5 do
		local x = -width / 2 - 1 + (i * 2 + 1) * (width + 2) / 12
		make("Part", {
			Name = "CanopyStripe",
			Size = Vector3.new((width + 2) / 12, 0.62, 7.02),
			CFrame = cf * CFrame.new(0, 11.2, 0.5) * CFrame.Angles(math.rad(-8), 0, 0) * CFrame.new(x, 0.02, 0),
			Color = stripeColor,
			Material = isVip and Enum.Material.SmoothPlastic or Enum.Material.Fabric,
			CanCollide = false,
		}, booth)
	end
	for i = 0, 11 do
		local x = -width / 2 - 1 + (i + 0.5) * (width + 2) / 12
		make("WedgePart", {
			Name = "CanopyFlap",
			Size = Vector3.new((width + 2) / 12 - 0.1, 1.1, 0.2),
			CFrame = cf * CFrame.new(0, 11.2, 0.5) * CFrame.Angles(math.rad(-8), 0, 0) * CFrame.new(x, -0.85, -3.45) * CFrame.Angles(math.rad(180), 0, 0),
			Color = i % 2 == 0 and accent or stripeColor,
			Material = isVip and Enum.Material.Neon or Enum.Material.Fabric,
			CanCollide = false,
		}, booth)
	end
	-- Фонарики на стойках
	for _, x in { -width / 2 + 0.5, width / 2 - 0.5 } do
		make("Part", {
			Name = "Lantern",
			Shape = Enum.PartType.Ball,
			Size = Vector3.one * 1.1,
			CFrame = cf * CFrame.new(x, 9.6, 3.4),
			Color = isVip and Color3.fromRGB(255, 120, 240) or Color3.fromRGB(255, 200, 110),
			Material = Enum.Material.Neon,
			CanCollide = false,
		}, booth)
	end

	local signPart = make("Part", {
		Name = "SignBoard",
		Size = Vector3.new(22, 3.2, 0.4),
		CFrame = cf * CFrame.new(0, 13.2, 1.2),
		Color = Color3.fromRGB(30, 22, 16),
	}, booth)
	local signTitle, _ = surfaceText(signPart, Enum.NormalId.Front, isVip and "VIP-прилавок" or "Свободный прилавок", 30)
	signTitle.Size = UDim2.fromScale(1, 1)
	signTitle.Name = "OwnerName"

	make("PointLight", {
		Name = "ChainGlow",
		Color = Color3.fromRGB(255, 190, 60),
		Range = 22,
		Brightness = 0,
		Shadows = false,
	}, canopy)

	local slots = make("Folder", { Name = "Slots" }, booth)
	local xs = { -14, -7, 0, 7, 14 }
	for i, x in xs do
		local ped = make("Part", {
			Name = "Slot_" .. i,
			Size = Vector3.new(4, 0.5, 3),
			CFrame = cf * CFrame.new(x, 3.95, 0),
			Color = i > Config.Booth.BaseSlots and Color3.fromRGB(255, 80, 230) or Color3.fromRGB(240, 230, 210),
			Material = i > Config.Booth.BaseSlots and Enum.Material.Neon or Enum.Material.SmoothPlastic,
		}, slots)
		ped:SetAttribute("SlotKey", tostring(i))
	end
	local manage = make("Part", {
		Name = "ManagePoint",
		Size = Vector3.new(3, 3, 1),
		CFrame = cf * CFrame.new(-width / 2 - 3, 2.5, 1.5),
		Color = Color3.fromRGB(255, 196, 50),
		Material = Enum.Material.Neon,
		Transparency = 0.2,
	}, booth)
	local prompt = make("ProximityPrompt", {
		Name = "ManagePrompt",
		ActionText = "Управлять прилавком",
		ObjectText = "Прилавок",
		HoldDuration = 0,
		MaxActivationDistance = 12,
		RequiresLineOfSight = false,
	}, manage)
	prompt:SetAttribute("Kind", "ManageBooth")

	return booth
end

local function buildNest(parent: Instance, name: string, cf: CFrame, label: string): BasePart
	local nest = make("Part", {
		Name = name,
		Shape = Enum.PartType.Cylinder,
		Size = Vector3.new(1.2, 9, 9),
		CFrame = cf * CFrame.new(0, 0.6, 0) * CFrame.Angles(0, 0, math.rad(90)),
		Color = Color3.fromRGB(196, 160, 90),
		Material = Enum.Material.Fabric,
	}, parent)
	make("Part", {
		Name = name .. "_Straw",
		Shape = Enum.PartType.Cylinder,
		Size = Vector3.new(0.4, 7.4, 7.4),
		CFrame = cf * CFrame.new(0, 1.3, 0) * CFrame.Angles(0, 0, math.rad(90)),
		Color = Color3.fromRGB(230, 200, 110),
		Material = Enum.Material.Grass,
		CanCollide = false,
	}, parent)
	-- Веточки по краю гнезда
	for i = 1, 12 do
		local a = i / 12 * math.pi * 2
		make("Part", {
			Name = "Twig",
			Shape = Enum.PartType.Cylinder,
			Size = Vector3.new(3.2, 0.45, 0.45),
			CFrame = cf * CFrame.new(math.cos(a) * 4.1, 1.35 + (i % 2) * 0.25, math.sin(a) * 4.1) * CFrame.Angles(0, -a + math.pi / 2 + (i % 3) * 0.2, math.rad((i % 2) * 14 - 7)),
			Color = Color3.fromRGB(130, 92, 52):Lerp(Color3.fromRGB(170, 130, 80), (i % 3) / 3),
			Material = Enum.Material.Wood,
			CanCollide = false,
		}, nest)
	end
	-- Подсветка «яйца готовы» (включается сервером)
	local ready = make("Part", {
		Name = "ReadyRing",
		Shape = Enum.PartType.Cylinder,
		Size = Vector3.new(0.2, 11, 11),
		CFrame = cf * CFrame.new(0, 0.12, 0) * CFrame.Angles(0, 0, math.rad(90)),
		Color = Color3.fromRGB(255, 210, 80),
		Material = Enum.Material.Neon,
		Transparency = 1,
		CanCollide = false,
		CanQuery = false,
		CastShadow = false,
	}, nest)
	local readyFx = make("ParticleEmitter", {
		Name = "ReadySparkle",
		Texture = Decor.SparkleTexture,
		Rate = 6,
		Lifetime = NumberRange.new(1, 1.8),
		Speed = NumberRange.new(1.5, 3),
		SpreadAngle = Vector2.new(20, 20),
		EmissionDirection = Enum.NormalId.Right,
		Color = ColorSequence.new(Color3.fromRGB(255, 230, 140)),
		LightEmission = 1,
		Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.6), NumberSequenceKeypoint.new(1, 0) }),
		Enabled = false,
	}, ready)
	local _ = readyFx
	local countGui = make("BillboardGui", {
		Name = "EggCount",
		Size = UDim2.fromOffset(110, 44),
		StudsOffsetWorldSpace = Vector3.new(0, 6, 0),
		AlwaysOnTop = false,
		LightInfluence = 0,
		MaxDistance = 90,
		Enabled = false,
	}, nest)
	local countFrame = make("Frame", {
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = Color3.fromRGB(26, 22, 36),
		BackgroundTransparency = 0.15,
	}, countGui)
	make("UICorner", { CornerRadius = UDim.new(0.5, 0) }, countFrame)
	make("UIStroke", { Color = Color3.fromRGB(255, 200, 70), Thickness = 2.5 }, countFrame)
	make("TextLabel", {
		Name = "Count",
		BackgroundTransparency = 1,
		Size = UDim2.new(1, -12, 1, -8),
		Position = UDim2.fromOffset(6, 4),
		Font = Enum.Font.GothamBlack,
		TextScaled = true,
		TextColor3 = Color3.fromRGB(255, 230, 150),
		Text = "🥚 x0",
	}, countFrame)

	local signPart = make("Part", {
		Name = name .. "_Sign",
		Size = Vector3.new(7, 1.6, 0.3),
		CFrame = cf * CFrame.new(0, 1.2, -5.2) * CFrame.Angles(math.rad(-25), 0, 0),
		Color = Color3.fromRGB(30, 22, 16),
	}, parent)
	local t, _ = surfaceText(signPart, Enum.NormalId.Front, label, 30)
	t.Size = UDim2.fromScale(1, 1)
	local prompt = make("ProximityPrompt", {
		Name = "CollectPrompt",
		ActionText = "Собрать яйца",
		ObjectText = label,
		HoldDuration = 0,
		MaxActivationDistance = 14,
		RequiresLineOfSight = false,
		Enabled = false,
	}, nest)
	prompt:SetAttribute("Kind", "CollectNest")
	if name == "Nest_1" then
		-- Тихое кудахтанье у главного гнезда
		local ambience = Sounds.Make("ChickenAmbience", 0.22, nest)
		ambience.Looped = true
		ambience.RollOffMinDistance = 8
		ambience.RollOffMaxDistance = 55
		ambience.PlaybackSpeed = 0.95 + math.random() * 0.1
		ambience:Play()
	end
	return nest
end

-- Кормушка: деревянный жёлоб, зерно появляется, когда курица сыта.
local function buildFeeder(parent: Instance, cf: CFrame): BasePart
	local trough = make("Part", {
		Name = "Feeder",
		Size = Vector3.new(6, 1.6, 2.4),
		CFrame = cf * CFrame.new(0, 0.8, 0),
		Color = Color3.fromRGB(140, 96, 56),
		Material = Enum.Material.WoodPlanks,
	}, parent)
	for _, x in { -3.1, 3.1 } do
		make("Part", {
			Name = "FeederEnd",
			Size = Vector3.new(0.3, 2.2, 2.6),
			CFrame = cf * CFrame.new(x, 1.1, 0),
			Color = Color3.fromRGB(110, 74, 42),
			Material = Enum.Material.Wood,
		}, trough)
	end
	make("Part", {
		Name = "Food",
		Size = Vector3.new(5.6, 0.3, 2),
		CFrame = cf * CFrame.new(0, 1.7, 0),
		Color = Color3.fromRGB(235, 200, 90),
		Material = Enum.Material.Sand,
		Transparency = 1,
		CanCollide = false,
	}, trough)
	local signPart = make("Part", {
		Name = "FeederSign",
		Size = Vector3.new(4.4, 1.2, 0.25),
		CFrame = cf * CFrame.new(0, 3.2, -1.2),
		Color = Color3.fromRGB(30, 22, 16),
	}, trough)
	local t, _ = surfaceText(signPart, Enum.NormalId.Front, "🌾 Кормушка", 30)
	t.Size = UDim2.fromScale(1, 1)
	local prompt = make("ProximityPrompt", {
		Name = "FeedPrompt",
		ActionText = "Покормить",
		ObjectText = "Кормушка",
		HoldDuration = 0.3,
		MaxActivationDistance = 12,
		RequiresLineOfSight = false,
		Enabled = false,
	}, trough)
	prompt:SetAttribute("Kind", "Feed")
	return trough
end

-- Корыто для мытья курицы (бесплатно).
local function buildWashTub(parent: Instance, cf: CFrame): BasePart
	local tub = make("Part", {
		Name = "WashTub",
		Shape = Enum.PartType.Cylinder,
		Size = Vector3.new(1.8, 5, 5),
		CFrame = cf * CFrame.new(0, 0.9, 0) * CFrame.Angles(0, 0, math.rad(90)),
		Color = Color3.fromRGB(170, 175, 185),
		Material = Enum.Material.DiamondPlate,
	}, parent)
	make("Part", {
		Name = "Water",
		Shape = Enum.PartType.Cylinder,
		Size = Vector3.new(0.2, 4.4, 4.4),
		CFrame = cf * CFrame.new(0, 1.7, 0) * CFrame.Angles(0, 0, math.rad(90)),
		Color = Color3.fromRGB(90, 180, 235),
		Material = Enum.Material.Glass,
		Transparency = 0.25,
		CanCollide = false,
	}, tub)
	make("ParticleEmitter", {
		Name = "Splash",
		Texture = Decor.SmokeTexture,
		Rate = 0,
		Lifetime = NumberRange.new(0.5, 0.9),
		Speed = NumberRange.new(6, 10),
		SpreadAngle = Vector2.new(35, 35),
		EmissionDirection = Enum.NormalId.Right,
		Acceleration = Vector3.new(0, -30, 0),
		Color = ColorSequence.new(Color3.fromRGB(200, 240, 255)),
		Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.5), NumberSequenceKeypoint.new(1, 0.1) }),
	}, tub)
	local signPart = make("Part", {
		Name = "WashSign",
		Size = Vector3.new(4.4, 1.2, 0.25),
		CFrame = cf * CFrame.new(0, 3.3, -2.8),
		Color = Color3.fromRGB(30, 22, 16),
	}, tub)
	local t, _ = surfaceText(signPart, Enum.NormalId.Front, "🧼 Мойка", 30)
	t.Size = UDim2.fromScale(1, 1)
	local prompt = make("ProximityPrompt", {
		Name = "WashPrompt",
		ActionText = "Помыть курицу",
		ObjectText = "Мойка (бесплатно)",
		HoldDuration = 0.6,
		MaxActivationDistance = 12,
		RequiresLineOfSight = false,
		Enabled = false,
	}, tub)
	prompt:SetAttribute("Kind", "Wash")
	return tub
end

-- Грядка: земля с бортиками, подпись и подсказка «Посадить / Собрать».
local function buildBed(parent: Instance, index: number, cf: CFrame): BasePart
	local bed = make("Part", {
		Name = "Bed_" .. index,
		Size = Vector3.new(9, 1, 5.4),
		CFrame = cf * CFrame.new(0, 0.5, 0),
		Color = Color3.fromRGB(96, 66, 42),
		Material = Enum.Material.Ground,
	}, parent)
	for _, z in { -2.9, 2.9 } do
		make("Part", {
			Name = "BedBorder",
			Size = Vector3.new(9.6, 1.2, 0.4),
			CFrame = cf * CFrame.new(0, 0.6, z),
			Color = Color3.fromRGB(130, 92, 56),
			Material = Enum.Material.WoodPlanks,
		}, bed)
	end
	local gui = make("BillboardGui", {
		Name = "Label",
		Size = UDim2.fromOffset(170, 36),
		StudsOffsetWorldSpace = Vector3.new(0, 5, 0),
		LightInfluence = 0,
		MaxDistance = 60,
		Enabled = false,
	}, bed)
	local frame = make("Frame", { Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.fromRGB(26, 22, 36), BackgroundTransparency = 0.2 }, gui)
	make("UICorner", { CornerRadius = UDim.new(0.5, 0) }, frame)
	make("TextLabel", {
		Name = "Text",
		BackgroundTransparency = 1,
		Size = UDim2.new(1, -12, 1, -6),
		Position = UDim2.fromOffset(6, 3),
		Font = Enum.Font.GothamBold,
		TextScaled = true,
		TextColor3 = Color3.new(1, 1, 1),
		Text = "",
	}, frame)
	local prompt = make("ProximityPrompt", {
		Name = "GardenPrompt",
		ActionText = "Посадить",
		ObjectText = "Грядка",
		HoldDuration = 0.4,
		MaxActivationDistance = 10,
		RequiresLineOfSight = false,
		Enabled = false,
	}, bed)
	prompt:SetAttribute("Kind", "Garden")
	prompt:SetAttribute("Bed", index)
	return bed
end

-- Табличка мини-игры.
local function buildChickSign(parent: Instance, cf: CFrame): BasePart
	for _, x in { -2.6, 2.6 } do
		make("Part", {
			Name = "SignLeg",
			Size = Vector3.new(0.5, 4, 0.5),
			CFrame = cf * CFrame.new(x, 2, 0),
			Color = Color3.fromRGB(110, 76, 46),
			Material = Enum.Material.Wood,
		}, parent)
	end
	local board = make("Part", {
		Name = "ChickSign",
		Size = Vector3.new(6.4, 2.8, 0.3),
		CFrame = cf * CFrame.new(0, 4.6, 0),
		Color = Color3.fromRGB(30, 22, 16),
	}, parent)
	local t, body = surfaceText(board, Enum.NormalId.Front, "🐥 Сбежавшие цыплята", 30)
	body.Text = "Поймайте цыплят за монеты!"
	local _ = t
	local prompt = make("ProximityPrompt", {
		Name = "MiniGamePrompt",
		ActionText = "Начать мини-игру",
		ObjectText = "Сбежавшие цыплята",
		HoldDuration = 0.3,
		MaxActivationDistance = 12,
		RequiresLineOfSight = false,
	}, board)
	prompt:SetAttribute("Kind", "MiniGame")
	return board
end

local function buildPlot(parent: Instance, index: number, cf: CFrame): Model
	local plot = make("Model", { Name = "Plot_" .. index }, parent)
	plot:SetAttribute("PlotIndex", index)
	local size = Config.Map.PlotSize

	make("Part", {
		Name = "Base",
		Size = Vector3.new(size, 2, size),
		CFrame = cf * CFrame.new(0, -1, 0),
		Color = Color3.fromRGB(96, 168, 80),
		Material = Enum.Material.Grass,
	}, plot)
	make("Part", {
		Name = "Border",
		Size = Vector3.new(size + 2, 1.6, size + 2),
		CFrame = cf * CFrame.new(0, -1.3, 0),
		Color = Color3.fromRGB(170, 140, 100),
		Material = Enum.Material.Cobblestone,
	}, plot)
	buildBooth(plot, "Booth", cf * CFrame.new(0, 0, -40), false)
	buildNest(plot, "Nest_1", cf * CFrame.new(-22, 0, -12), "Гнездо")
	buildNest(plot, "Nest_2", cf * CFrame.new(-38, 0, 12), "Гнездо")
	buildNest(plot, "Nest_3", cf * CFrame.new(-22, 0, 18), "Гнездо")
	buildFeeder(plot, cf * CFrame.new(-11, 0, -14))
	buildWashTub(plot, cf * CFrame.new(-22, 0, 3))

	-- Табло фермы
	local boardPart = make("Part", {
		Name = "FarmBoard",
		Size = Vector3.new(16, 10, 0.6),
		CFrame = cf * CFrame.new(-36, 7, -26),
		Color = Color3.fromRGB(30, 22, 16),
	}, plot)
	for _, x in { -7.5, 7.5 } do
		make("Part", {
			Name = "BoardLeg",
			Size = Vector3.new(0.8, 2.2, 0.8),
			CFrame = cf * CFrame.new(-36 + x, 1.1, -26),
			Color = Color3.fromRGB(80, 60, 40),
			Material = Enum.Material.Wood,
		}, plot)
	end
	surfaceText(boardPart, Enum.NormalId.Front, "Ферма", 30)

	-- Огород: грядки для удобрения из протухших яиц
	for i, x in { 12, 24, 36 } do
		buildBed(plot, i, cf * CFrame.new(x, 0, 16))
	end
	Decor.HayBale(plot, cf * CFrame.new(24, 0, 28) * CFrame.Angles(0, math.rad(15), 0))

	-- Табличка мини-игры «Сбежавшие цыплята»
	buildChickSign(plot, cf * CFrame.new(14, 0, -28))

	make("Part", {
		Name = "SpawnPoint",
		Size = Vector3.new(1, 1, 1),
		CFrame = cf * CFrame.new(0, 4, -26),
		Transparency = 1,
		CanCollide = false,
		CanQuery = false,
	}, plot)

	Decor.DecoratePlot(plot, cf)

	return plot
end

local function buildSquare(parent: Instance): Model
	local square = make("Model", { Name = "MarketSquare" }, parent)
	local size = Config.Map.SquareSize
	make("Part", {
		Name = "Floor",
		Shape = Enum.PartType.Cylinder,
		Size = Vector3.new(2, size, size),
		CFrame = CFrame.new(0, -0.5, 0) * CFrame.Angles(0, 0, math.rad(90)),
		Color = Color3.fromRGB(205, 190, 165),
		Material = Enum.Material.Cobblestone,
	}, square)
	make("Part", {
		Name = "FountainBase",
		Shape = Enum.PartType.Cylinder,
		Size = Vector3.new(2.5, 18, 18),
		CFrame = CFrame.new(0, 1.25, 0) * CFrame.Angles(0, 0, math.rad(90)),
		Color = Color3.fromRGB(235, 230, 220),
		Material = Enum.Material.Marble,
	}, square)
	make("Part", {
		Name = "FountainWater",
		Shape = Enum.PartType.Cylinder,
		Size = Vector3.new(0.4, 15, 15),
		CFrame = CFrame.new(0, 2.4, 0) * CFrame.Angles(0, 0, math.rad(90)),
		Color = Color3.fromRGB(80, 170, 230),
		Material = Enum.Material.Glass,
		Transparency = 0.3,
		CanCollide = false,
	}, square)
	local obelisk = make("Part", {
		Name = "Obelisk",
		Size = Vector3.new(3, 14, 3),
		CFrame = CFrame.new(0, 9, 0),
		Color = Color3.fromRGB(255, 200, 60),
		Material = Enum.Material.Foil,
	}, square)
	local emitter = make("ParticleEmitter", {
		Name = "Sparkle",
		Rate = 6,
		Lifetime = NumberRange.new(2, 3),
		Speed = NumberRange.new(2, 4),
		SpreadAngle = Vector2.new(180, 180),
		Color = ColorSequence.new(Color3.fromRGB(255, 220, 120)),
		LightEmission = 1,
		Size = NumberSequence.new(0.4, 0),
	}, obelisk)
	emitter.Enabled = true
	emitter.Texture = Decor.SparkleTexture

	-- Мозаичное кольцо вокруг фонтана
	make("Part", {
		Name = "FloorInlay",
		Shape = Enum.PartType.Cylinder,
		Size = Vector3.new(0.2, 46, 46),
		CFrame = CFrame.new(0, 0.55, 0) * CFrame.Angles(0, 0, math.rad(90)),
		Color = Color3.fromRGB(236, 222, 190),
		Material = Enum.Material.Marble,
		CanCollide = false,
	}, square)
	make("Part", {
		Name = "FloorInlayRing",
		Shape = Enum.PartType.Cylinder,
		Size = Vector3.new(0.22, 50, 50),
		CFrame = CFrame.new(0, 0.54, 0) * CFrame.Angles(0, 0, math.rad(90)),
		Color = Color3.fromRGB(200, 150, 60),
		Material = Enum.Material.Sandstone,
		CanCollide = false,
	}, square)
	make("Part", {
		Name = "FountainRim",
		Shape = Enum.PartType.Cylinder,
		Size = Vector3.new(0.6, 19, 19),
		CFrame = CFrame.new(0, 2.7, 0) * CFrame.Angles(0, 0, math.rad(90)),
		Color = Color3.fromRGB(255, 200, 70),
		Material = Enum.Material.Foil,
		CanCollide = false,
	}, square)
	local fountainSound = Sounds.Make("Fountain", 0.35, square:FindFirstChild("FountainWater"))
	fountainSound.Looped = true
	fountainSound.RollOffMinDistance = 10
	fountainSound.RollOffMaxDistance = 70
	fountainSound:Play()
	-- Струи фонтана
	for i = 1, 6 do
		local a = i / 6 * math.pi * 2
		local nozzle = make("Part", {
			Name = "Nozzle",
			Size = Vector3.new(0.6, 0.6, 0.6),
			CFrame = CFrame.lookAt(Vector3.new(math.cos(a) * 6.8, 2.8, math.sin(a) * 6.8), Vector3.new(0, 9, 0)),
			Transparency = 1,
			CanCollide = false,
			CanQuery = false,
		}, square)
		make("ParticleEmitter", {
			Name = "Spray",
			Texture = Decor.SmokeTexture,
			EmissionDirection = Enum.NormalId.Front,
			Rate = 40,
			Lifetime = NumberRange.new(0.9, 1.2),
			Speed = NumberRange.new(13, 15),
			SpreadAngle = Vector2.new(4, 4),
			Acceleration = Vector3.new(0, -32, 0),
			Color = ColorSequence.new(Color3.fromRGB(200, 240, 255)),
			Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.4), NumberSequenceKeypoint.new(1, 1) }),
			Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.5), NumberSequenceKeypoint.new(1, 1.2) }),
			LightEmission = 0.3,
		}, nozzle)
	end
	-- Золотая курица на вершине обелиска
	make("Part", {
		Name = "ObeliskCap",
		Size = Vector3.new(4, 0.8, 4),
		CFrame = CFrame.new(0, 16.4, 0),
		Color = Color3.fromRGB(255, 205, 70),
		Material = Enum.Material.Foil,
	}, square)
	local statue = ModelFactory.BuildChicken(CFrame.new(0, 16.8, 0) * CFrame.Angles(0, math.pi, 0), "Royal", {})
	ModelFactory.MakeStatue(statue)
	statue.Name = "GoldenChicken"
	statue.Parent = square

	make("SpawnLocation", {
		Name = "SquareSpawn",
		Size = Vector3.new(12, 1, 12),
		CFrame = CFrame.new(0, 0.5, 30),
		Color = Color3.fromRGB(255, 200, 60),
		Material = Enum.Material.Neon,
		Transparency = 0.4,
		Neutral = true,
		Duration = 0,
	}, square)

	local vipFolder = make("Folder", { Name = "VipStands" }, square)
	for i = 1, Config.Map.PlotCount do
		local angle = (i - 0.5) / Config.Map.PlotCount * math.pi * 2
		local pos = Vector3.new(math.cos(angle) * 44, 0, math.sin(angle) * 44)
		-- прилавок смотрит наружу, к покупателям на площади
		local cf = CFrame.lookAt(pos, pos * 2)
		buildBooth(vipFolder, "VipStand_" .. i, cf, true)
	end
	return square
end

local function plotCFrame(index: number): CFrame
	local angle = (index - 1) / Config.Map.PlotCount * math.pi * 2
	local pos = Vector3.new(math.cos(angle) * Config.Map.PlotRadius, 0, math.sin(angle) * Config.Map.PlotRadius)
	return CFrame.lookAt(pos, Vector3.zero)
end

local function build(): Model
	local map = make("Model", { Name = Config.Map.ExistingMapName }, nil)

	local baseplate = Workspace:FindFirstChild("Baseplate")
	if baseplate then
		baseplate:Destroy()
	end
	Decor.BuildTerrain()

	buildSquare(map)
	local plots = make("Folder", { Name = "Plots" }, map)
	local paths = make("Folder", { Name = "Paths" }, map)
	for i = 1, Config.Map.PlotCount do
		local cf = plotCFrame(i)
		buildPlot(plots, i, cf)
		local from = cf.Position + cf.LookVector * (Config.Map.PlotSize / 2)
		local to = -cf.LookVector * (Config.Map.SquareSize / 2 - 4)
		local mid = (from + to) / 2
		local length = (from - to).Magnitude
		local pathCF = CFrame.lookAt(Vector3.new(mid.X, -0.5, mid.Z), Vector3.new(to.X, -0.5, to.Z))
		make("Part", {
			Name = "Path_" .. i,
			Size = Vector3.new(12, 1.2, length + 4),
			CFrame = pathCF,
			Color = Color3.fromRGB(214, 190, 146),
			Material = Enum.Material.Pavement,
		}, paths)
		for _, side in { -1, 1 } do
			make("Part", {
				Name = "PathBorder",
				Size = Vector3.new(1.2, 1.4, length + 4),
				CFrame = pathCF * CFrame.new(side * 6.4, 0.1, 0),
				Color = Color3.fromRGB(176, 150, 108),
				Material = Enum.Material.Sandstone,
			}, paths)
		end
	end

	Decor.BuildEnvironment(map)
	map.Parent = Workspace
	return map
end

local function resolveBooth(model: Model, isVip: boolean): BoothRecord
	local slots: { [string]: BasePart } = {}
	local labels: { [string]: TextLabel } = {}
	for _, child in (model:FindFirstChild("Slots") :: Folder):GetChildren() do
		if child:IsA("BasePart") then
			local key = child:GetAttribute("SlotKey") :: string
			slots[key] = child
		end
	end
	local signPart = model:FindFirstChild("SignBoard") :: BasePart
	local signFrame = (signPart:FindFirstChild("Gui") :: SurfaceGui):FindFirstChildOfClass("Frame") :: Frame
	local sign = signFrame:FindFirstChild("OwnerName") :: TextLabel
	return {
		Model = model,
		Slots = slots,
		SlotLabels = labels,
		Sign = sign,
		Glow = (model:FindFirstChild("Canopy") :: BasePart):FindFirstChild("ChainGlow") :: PointLight,
		Manage = model:FindFirstChild("ManagePoint") :: BasePart,
		IsVip = isVip,
	}
end

local function boardLabels(p: BasePart): (TextLabel, TextLabel)
	local frame = (p:FindFirstChild("Gui") :: SurfaceGui):FindFirstChildOfClass("Frame") :: Frame
	return frame:FindFirstChild("Title") :: TextLabel, frame:FindFirstChild("Body") :: TextLabel
end

function MapBuilder.Build(): { Plots: { PlotRecord }, VipBooths: { BoothRecord } }
	Decor.SetupLighting()
	local map = Workspace:FindFirstChild(Config.Map.ExistingMapName) :: Model?
	if not map then
		map = build()
	end
	local mapModel = map :: Model

	local plotsOut: { PlotRecord } = {}
	local plotsFolder = mapModel:FindFirstChild("Plots") :: Folder
	for i = 1, Config.Map.PlotCount do
		local plot = plotsFolder:FindFirstChild("Plot_" .. i) :: Model
		local base = plot:FindFirstChild("Base") :: BasePart
		local cf = base.CFrame * CFrame.new(0, 1, 0)
		local boardTitle, boardBody = boardLabels(plot:FindFirstChild("FarmBoard") :: BasePart)

		local booth = resolveBooth(plot:FindFirstChild("Booth") :: Model, false)
		table.insert(plotsOut, {
			Index = i,
			Model = plot,
			CFrame = cf,
			Booth = booth,
			Nests = { plot:FindFirstChild("Nest_1") :: BasePart, plot:FindFirstChild("Nest_2") :: BasePart, plot:FindFirstChild("Nest_3") :: BasePart },
			Beds = { plot:FindFirstChild("Bed_1") :: BasePart, plot:FindFirstChild("Bed_2") :: BasePart, plot:FindFirstChild("Bed_3") :: BasePart },
			ChickSign = plot:FindFirstChild("ChickSign") :: BasePart,
			Feeder = plot:FindFirstChild("Feeder") :: BasePart,
			WashTub = plot:FindFirstChild("WashTub") :: BasePart,
			BoardTitle = boardTitle,
			BoardBody = boardBody,
			Spawn = (plot:FindFirstChild("SpawnPoint") :: BasePart).CFrame,
			OwnerLabel = booth.Sign,
		})
	end

	local vip: { BoothRecord } = {}
	local vipFolder = (mapModel:FindFirstChild("MarketSquare") :: Model):FindFirstChild("VipStands") :: Folder
	for i = 1, Config.Map.PlotCount do
		local stand = vipFolder:FindFirstChild("VipStand_" .. i) :: Model?
		if stand then
			table.insert(vip, resolveBooth(stand, true))
		end
	end

	return { Plots = plotsOut, VipBooths = vip }
end

return MapBuilder
