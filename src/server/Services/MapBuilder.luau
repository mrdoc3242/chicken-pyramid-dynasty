--!strict
-- Процедурная генерация карты: деревенская площадь с рейтингами и 6 участков-ферм.
-- На участке: 16 грядок, 3 места под загоны, 5 мест под постройки, амбар, лавка,
-- доска заказов, табличка фермы (лайки), галерея расписных яиц и табличка мини-игры.
-- Сами загоны и постройки строит сервис фермы, когда игрок их покупает.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Config = require(ReplicatedStorage.Shared.Config)
local Sounds = require(ReplicatedStorage.Shared.Sounds)
local Decor = require(script.Parent.Decor)
local ModelFactory = require(script.Parent.ModelFactory)

local MapBuilder = {}

-- Локальные координаты участка (-Z смотрит на площадь).
local Layout = {
	Fields = {} :: { Vector3 },
	Pens = {
		Coop = Vector3.new(-31, 0, -24),
		-- загоны в зонах расширения (за задним забором)
		PigPen = Vector3.new(-33, 0, 74),
		CowBarn = Vector3.new(3, 0, 74),
		SheepPen = Vector3.new(39, 0, 74),
	},
	PenSize = Vector2.new(26, 14),
	Buildings = {
		FeedMill = Vector3.new(-40, 0, 42),
		Bakery = Vector3.new(-20, 0, 42),
		SugarMill = Vector3.new(20, 0, 42),
		TruffleKitchen = Vector3.new(-36, 0, 95),
		Dairy = Vector3.new(0, 0, 95),
		Loom = Vector3.new(36, 0, 95),
	},
	-- Зоны расширения: центр по X (в порядке Config.Expansions) и табличка «Продаётся».
	Zones = { -36, 0, 36 },
	ZoneSignZ = 63,
	Farmhouse = Vector3.new(42, 0, 43),
	Barn = Vector3.new(28, 0, 19),
	Stall = Vector3.new(26, 0, -44),
	OrderBoard = Vector3.new(-24, 0, -46),
	Sign = Vector3.new(0, 0, -52),
	Gallery = Vector3.new(-17, 0, -53), -- в линии переднего забора, лицом к дорожке
	ChickSign = Vector3.new(-11, 0, -36),
	Spawn = Vector3.new(0, 4, -40),
}
for row = 0, 3 do
	for col = 0, 3 do
		table.insert(Layout.Fields, Vector3.new(14 + col * 10, 0, -30 + row * 10))
	end
end
MapBuilder.Layout = Layout

export type PlotRecord = {
	Index: number,
	Model: Model,
	CFrame: CFrame,
	Fields: { BasePart },
	PenLots: { [string]: BasePart },
	BuildingLots: { [string]: BasePart },
	Barn: BasePart,
	Stall: Model,
	StallSlots: { BasePart },
	OrderBoard: BasePart,
	Sign: BasePart,
	OwnerLabel: TextLabel,
	SignInfo: TextLabel,
	Gallery: BasePart,
	ChickSign: BasePart,
	Spawn: CFrame,
	Dynamic: Folder,
	Zones: { ZoneRecord },
}

export type ZoneRecord = {
	Index: number,
	Folder: Folder,
	Overgrowth: Folder,
	Sign: Model,
	Title: TextLabel,
	Body: TextLabel,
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

local function prompt(parent: Instance, name: string, kind: string, action: string, objectText: string, props: { [string]: any }?): ProximityPrompt
	local p = make("ProximityPrompt", {
		Name = name,
		ActionText = action,
		ObjectText = objectText,
		HoldDuration = 0.25,
		MaxActivationDistance = 11,
		RequiresLineOfSight = false,
	}, parent)
	p:SetAttribute("Kind", kind)
	if props then
		for k, v in props do
			p:SetAttribute(k, v)
		end
	end
	return p
end

local function billboard(parent: BasePart, name: string, height: number, width: number?): TextLabel
	local gui = make("BillboardGui", {
		Name = name,
		-- Компактная подпись постоянного размера; видна только вблизи.
		Size = UDim2.fromOffset(math.floor((width or 190) * 0.7), 28),
		StudsOffsetWorldSpace = Vector3.new(0, height, 0),
		LightInfluence = 0,
		MaxDistance = 45,
	}, parent)
	local frame = make("Frame", { Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.fromRGB(26, 22, 36), BackgroundTransparency = 0.2 }, gui)
	make("UICorner", { CornerRadius = UDim.new(0.5, 0) }, frame)
	return make("TextLabel", {
		Name = "Text",
		BackgroundTransparency = 1,
		Size = UDim2.new(1, -14, 1, -6),
		Position = UDim2.fromOffset(7, 3),
		Font = Enum.Font.GothamBold,
		TextScaled = true,
		RichText = true,
		TextColor3 = Color3.new(1, 1, 1),
		Text = "",
	}, frame)
end

-- Грядка: вскопанная земля с деревянными бортиками.
local function buildField(parent: Instance, index: number, cf: CFrame): BasePart
	local field = make("Part", {
		Name = "Field_" .. index,
		Size = Vector3.new(8.4, 1, 8.4),
		CFrame = cf * CFrame.new(0, 0.5, 0),
		Color = Color3.fromRGB(110, 74, 46),
		Material = Enum.Material.Ground,
	}, parent)
	field:SetAttribute("FieldIndex", index)
	for _, d in { { 0, -4.35, 9, 0.35 }, { 0, 4.35, 9, 0.35 }, { -4.35, 0, 0.35, 8.3 }, { 4.35, 0, 0.35, 8.3 } } do
		make("Part", {
			Name = "Border",
			Size = Vector3.new(d[3], if d[3] < 1 then 1.2 else 1.25, d[4]),
			CFrame = cf * CFrame.new(d[1], if d[3] < 1 then 0.6 else 0.62, d[2]),
			Color = Color3.fromRGB(140, 100, 62),
			Material = Enum.Material.WoodPlanks,
		}, field)
	end
	-- борозды
	for i = -1, 1 do
		make("Part", {
			Name = "Furrow",
			Size = Vector3.new(7.6, 0.2, 0.7),
			CFrame = cf * CFrame.new(0, 1.05, i * 2.4),
			Color = Color3.fromRGB(88, 58, 36),
			Material = Enum.Material.Ground,
			CanCollide = false,
		}, field)
	end
	billboard(field, "Label", 4.5, 170)
	prompt(field, "FieldPrompt", "Field", "Посадить", "Грядка", { Index = index })
	return field
end

-- Площадка под загон или постройку: каменный фундамент и табличка «Купить».
local function buildLot(parent: Instance, name: string, cf: CFrame, size: Vector2, kind: string, id: string, title: string): BasePart
	local lot = make("Part", {
		Name = name,
		Size = Vector3.new(size.X, 0.4, size.Y),
		CFrame = cf * CFrame.new(0, 0.2, 0),
		Color = Color3.fromRGB(150, 140, 120),
		Material = Enum.Material.Cobblestone,
		Transparency = 0.15,
	}, parent)
	lot:SetAttribute("LotId", id)
	-- Отдельная точка для подсказок: у края площадки, со стороны дорожки.
	local station = make("Part", {
		Name = "Station",
		Size = Vector3.new(1, 1, 1),
		CFrame = cf * CFrame.new(0, 2.5, -size.Y / 2 + 1),
		Transparency = 1,
		CanCollide = false,
		CanQuery = false,
	}, lot)
	if kind == "Pen" then
		station.CFrame = cf * CFrame.new(size.X / 2 + 0.5, 2.5, 0)
	end
	billboard(station, "Label", 6, 230)
	prompt(station, "LotPrompt", kind, "Открыть", title, { Id = id })
	return lot
end

local function buildBarn(parent: Instance, cf: CFrame): BasePart
	local model = make("Model", { Name = "BarnModel" }, parent)
	local red = Color3.fromRGB(186, 52, 44)
	local white = Color3.fromRGB(245, 240, 230)
	local body = make("Part", { Name = "Barn", Size = Vector3.new(16, 10, 10), CFrame = cf * CFrame.new(0, 5, 0), Color = red, Material = Enum.Material.WoodPlanks }, model)
	make("WedgePart", { Name = "RoofL", Size = Vector3.new(10.6, 5, 8.4), CFrame = cf * CFrame.new(-4.1, 12.5, 0) * CFrame.Angles(0, math.rad(90), 0), Color = Color3.fromRGB(70, 60, 60), Material = Enum.Material.Slate }, model)
	make("WedgePart", { Name = "RoofR", Size = Vector3.new(10.6, 5, 8.4), CFrame = cf * CFrame.new(4.1, 12.5, 0) * CFrame.Angles(0, math.rad(-90), 0), Color = Color3.fromRGB(70, 60, 60), Material = Enum.Material.Slate }, model)
	make("Part", { Name = "Door", Size = Vector3.new(6, 7, 0.4), CFrame = cf * CFrame.new(0, 3.5, -5.1), Color = Color3.fromRGB(120, 34, 30), Material = Enum.Material.WoodPlanks }, model)
	for _, r in { 45, -45 } do
		make("Part", { Name = "DoorX", Size = Vector3.new(0.4, 8.6, 0.2), CFrame = cf * CFrame.new(0, 3.5, -5.35) * CFrame.Angles(0, 0, math.rad(r)), Color = white, CanCollide = false }, model)
	end
	make("Part", { Name = "DoorFrame", Size = Vector3.new(6.6, 0.5, 0.3), CFrame = cf * CFrame.new(0, 7.2, -5.2), Color = white }, model)
	local sign = make("Part", { Name = "BarnSign", Size = Vector3.new(7, 1.6, 0.3), CFrame = cf * CFrame.new(0, 8.8, -5.25), Color = white }, model)
	local gui = make("SurfaceGui", { Face = Enum.NormalId.Front, SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud, PixelsPerStud = 40, LightInfluence = 0 }, sign)
	make("TextLabel", { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Font = Enum.Font.GothamBlack, TextScaled = true, TextColor3 = Color3.fromRGB(150, 40, 34), Text = "АМБАР" }, gui)
	local station = make("Part", { Name = "BarnStation", Size = Vector3.one, CFrame = cf * CFrame.new(0, 3, -6.5), Transparency = 1, CanCollide = false, CanQuery = false }, model)
	billboard(station, "Label", 9, 200)
	prompt(station, "BarnPrompt", "Barn", "Открыть амбар", "Амбар")
	return body
end

-- Табличка с именем: заголовок, имя (крупно, всегда влезает) и строка-инфо.
-- Отступы по краям нужны, потому что TextScaled у жирных шрифтов слегка вылезает за рамку.
local function nameSign(partInst: BasePart, title: string, name: string, accent: Color3): (SurfaceGui, TextLabel, TextLabel)
	local gui = make("SurfaceGui", { Name = "Gui", Face = Enum.NormalId.Front, SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud, PixelsPerStud = 50, LightInfluence = 0.3, MaxDistance = 220 }, partInst)
	local board = make("Frame", { Name = "Board", Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.fromRGB(252, 240, 210), BorderSizePixel = 0 }, gui)
	make("UICorner", { CornerRadius = UDim.new(0.12, 0) }, board)
	make("UIStroke", { Color = Color3.fromRGB(120, 76, 40), Thickness = 8 }, board)
	make("UIPadding", { PaddingLeft = UDim.new(0.08, 0), PaddingRight = UDim.new(0.08, 0), PaddingTop = UDim.new(0.06, 0), PaddingBottom = UDim.new(0.06, 0) }, board)
	local banner = make("TextLabel", { Name = "Title", Size = UDim2.fromScale(1, 0.26), BackgroundTransparency = 1, Font = Enum.Font.GothamBlack, TextScaled = true, TextColor3 = accent, Text = title }, board)
	make("UITextSizeConstraint", { MaxTextSize = 60 }, banner)
	local owner = make("TextLabel", { Name = "OwnerName", Size = UDim2.fromScale(1, 0.44), Position = UDim2.fromScale(0, 0.27), BackgroundTransparency = 1, Font = Enum.Font.GothamBlack, TextScaled = true, TextColor3 = Color3.fromRGB(96, 52, 22), Text = name }, board)
	make("UIStroke", { Color = Color3.fromRGB(255, 255, 255), Thickness = 3 }, owner)
	local info = make("TextLabel", { Name = "Info", Size = UDim2.fromScale(1, 0.26), Position = UDim2.fromScale(0, 0.73), BackgroundTransparency = 1, Font = Enum.Font.GothamBold, TextScaled = true, TextColor3 = Color3.fromRGB(150, 90, 50), Text = "" }, board)
	return gui, owner, info
end

-- Лавка у дороги: прилавок с 6 местами для товаров.
local function buildStall(parent: Instance, cf: CFrame): (Model, { BasePart })
	local stall = make("Model", { Name = "Stall" }, parent)
	local wood = Color3.fromRGB(160, 110, 66)
	local width = 20
	make("Part", { Name = "Counter", Size = Vector3.new(width, 3.4, 4), CFrame = cf * CFrame.new(0, 1.7, 0), Color = wood, Material = Enum.Material.WoodPlanks }, stall)
	make("Part", { Name = "CounterTop", Size = Vector3.new(width + 0.4, 0.4, 4.4), CFrame = cf * CFrame.new(0, 3.6, 0), Color = Color3.fromRGB(230, 80, 70) }, stall)
	for _, x in { -width / 2 + 0.5, width / 2 - 0.5 } do
		make("Part", { Name = "Post", Size = Vector3.new(0.7, 10, 0.7), CFrame = cf * CFrame.new(x, 5, 2.2), Color = wood, Material = Enum.Material.Wood }, stall)
	end
	make("Part", { Name = "Canopy", Size = Vector3.new(width + 2, 0.5, 6.5), CFrame = cf * CFrame.new(0, 10.2, 0.4) * CFrame.Angles(math.rad(-10), 0, 0), Color = Color3.fromRGB(230, 80, 70), Material = Enum.Material.Fabric }, stall)
	for i = 0, 4 do
		local x = -width / 2 - 1 + (i * 2 + 1) * (width + 2) / 10
		make("Part", { Name = "Stripe", Size = Vector3.new((width + 2) / 10, 0.52, 6.52), CFrame = cf * CFrame.new(0, 10.2, 0.4) * CFrame.Angles(math.rad(-10), 0, 0) * CFrame.new(x, 0.02, 0), Color = Color3.fromRGB(250, 244, 230), Material = Enum.Material.Fabric, CanCollide = false }, stall)
	end
	local signPart = make("Part", { Name = "SignBoard", Size = Vector3.new(11, 2.8, 0.3), CFrame = cf * CFrame.new(0, 7.9, -0.6), Color = Color3.fromRGB(250, 240, 220), Material = Enum.Material.WoodPlanks }, stall)
	nameSign(signPart, "🧺 ЛАВКА", "свободна", Color3.fromRGB(200, 70, 60))
	local slots: { BasePart } = {}
	local slotFolder = make("Folder", { Name = "Slots" }, stall)
	for i = 1, Config.Stall.Slots + Config.Stall.VipExtra do
		local x = -width / 2 + 1.6 + (i - 1) * ((width - 3.2) / (Config.Stall.Slots + Config.Stall.VipExtra - 1))
		local slot = make("Part", {
			Name = "Slot_" .. i,
			Size = Vector3.new(2.4, 0.3, 2.4),
			CFrame = cf * CFrame.new(x, 3.95, 0),
			Color = Color3.fromRGB(250, 236, 200),
			Material = Enum.Material.Fabric,
			CanCollide = false,
		}, slotFolder)
		slot:SetAttribute("Slot", i)
		table.insert(slots, slot)
	end
	local station = make("Part", { Name = "StallStation", Size = Vector3.one, CFrame = cf * CFrame.new(0, 3, -3), Transparency = 1, CanCollide = false, CanQuery = false }, stall)
	prompt(station, "StallPrompt", "Stall", "Лавка", "Лавка")
	return stall, slots
end

local function buildBoard(parent: Instance, name: string, cf: CFrame, w: number, h: number, title: string): (BasePart, TextLabel)
	local board = make("Part", { Name = name, Size = Vector3.new(w, h, 0.6), CFrame = cf * CFrame.new(0, h / 2 + 2, 0), Color = Color3.fromRGB(70, 46, 28), Material = Enum.Material.WoodPlanks }, parent)
	for _, x in { -w / 2 + 0.6, w / 2 - 0.6 } do
		make("Part", { Name = "Leg", Size = Vector3.new(0.8, 2.2, 0.8), CFrame = cf * CFrame.new(x, 1.1, 0), Color = Color3.fromRGB(90, 60, 36), Material = Enum.Material.Wood }, board)
	end
	make("Part", { Name = "BoardRoof", Size = Vector3.new(w + 1.5, 0.6, 2.4), CFrame = cf * CFrame.new(0, h + 2.4, 0), Color = Color3.fromRGB(196, 58, 48), Material = Enum.Material.Slate }, board)
	local _, body = surfaceText(board, Enum.NormalId.Front, title, 30)
	return board, body
end

-- Арка-табличка над входом: имя фермера, уровень и лайки.
local function buildSign(parent: Instance, cf: CFrame): (BasePart, TextLabel, TextLabel)
	local wood = Color3.fromRGB(120, 80, 48)
	for _, x in { -7, 7 } do
		make("Part", { Name = "ArchPost", Size = Vector3.new(1.2, 12, 1.2), CFrame = cf * CFrame.new(x, 6, 0), Color = wood, Material = Enum.Material.Wood }, parent)
	end
	local sign = make("Part", { Name = "FarmSign", Size = Vector3.new(15.4, 4.6, 0.6), CFrame = cf * CFrame.new(0, 11.2, 0), Color = Color3.fromRGB(250, 236, 200), Material = Enum.Material.WoodPlanks }, parent)
	local gui, owner, info = nameSign(sign, "🌻 ФЕРМА 🌻", "свободна", Color3.fromRGB(70, 140, 60))
	-- копия надписи на обратной стороне (видно изнутри фермы)
	local back = gui:Clone()
	back.Face = Enum.NormalId.Back
	back.Parent = sign
	local station = make("Part", { Name = "SignStation", Size = Vector3.one, CFrame = cf * CFrame.new(5, 3, 0), Transparency = 1, CanCollide = false, CanQuery = false }, parent)
	local p = prompt(station, "LikePrompt", "Like", "❤ Нравится", "Ферма")
	p.MaxActivationDistance = 14
	return sign, owner, info
end

-- Земля расширений за задним забором: дорожки, забор и три заросшие зоны с табличками.
local function buildExpansions(plot: Model, cf: CFrame)
	local size = Config.Map.PlotSize
	local depth = Config.Map.ExpansionDepth
	local half = size / 2
	local folder = make("Folder", { Name = "Expansions" }, plot)
	local zCenter = half + depth / 2
	make("Part", { Name = "ExpansionGround", Size = Vector3.new(size, 2, depth), CFrame = cf * CFrame.new(0, -1, zCenter), Color = Color3.fromRGB(100, 170, 66), Material = Enum.Material.Grass }, folder)
	make("Part", { Name = "ExpansionBorder", Size = Vector3.new(size + 2, 1.6, depth + 2), CFrame = cf * CFrame.new(0, -1.3, zCenter), Color = Color3.fromRGB(130, 100, 64), Material = Enum.Material.Ground }, folder)
	local pathColor = Color3.fromRGB(196, 164, 116)
	-- дорожка от заднего двора к калитке и поперечная дорожка вдоль зон
	make("Part", { Name = "GatePath", Size = Vector3.new(8, 0.3, 26), CFrame = cf * CFrame.new(0, 0.18, 48), Color = pathColor, Material = Enum.Material.Ground, CanCollide = false }, folder)
	make("Part", { Name = "ZonePath", Size = Vector3.new(104, 0.3, 5), CFrame = cf * CFrame.new(0, 0.14, half + 6), Color = pathColor, Material = Enum.Material.Ground, CanCollide = false }, folder)
	local function w(x: number, z: number): Vector3
		return (cf * CFrame.new(x, 0, z)).Position
	end
	local fence = make("Folder", { Name = "Fence" }, folder)
	Decor.Wall(fence, w(-half + 1, half + depth - 1), w(half - 1, half + depth - 1))
	Decor.Wall(fence, w(-half + 1, half + 1), w(-half + 1, half + depth - 1))
	Decor.Wall(fence, w(half - 1, half + 1), w(half - 1, half + depth - 1))

	for i, x in Layout.Zones do
		local def = Config.Expansions[i]
		local zone = make("Folder", { Name = "Zone_" .. i }, folder)
		zone:SetAttribute("ZoneIndex", i)
		-- заросли: высокая трава, кусты, камни и пеньки
		local over = make("Folder", { Name = "Overgrowth" }, zone)
		local zFrom, zTo = half + 10, half + depth - 3
		make("Part", { Name = "Weeds", Size = Vector3.new(33, 0.3, zTo - zFrom), CFrame = cf * CFrame.new(x, 0.1, (zFrom + zTo) / 2), Color = Color3.fromRGB(70, 120, 46), Material = Enum.Material.LeafyGrass, CanCollide = false }, over)
		local rng = Random.new(1000 + i * 77)
		for _ = 1, 9 do
			Decor.Bush(over, w(x + rng:NextNumber(-14, 14), rng:NextNumber(zFrom + 2, zTo - 2)), rng:NextNumber(0.9, 1.5))
		end
		for _ = 1, 4 do
			Decor.Rock(over, w(x + rng:NextNumber(-14, 14), rng:NextNumber(zFrom + 2, zTo - 2)) + Vector3.new(0, 0.2, 0), rng:NextNumber(1.2, 2.2))
		end
		for _ = 1, 3 do
			local p = cf * CFrame.new(x + rng:NextNumber(-13, 13), 0, rng:NextNumber(zFrom + 3, zTo - 3))
			make("Part", { Name = "Stump", Shape = Enum.PartType.Cylinder, Size = Vector3.new(1.4, 2.2, 2.2), CFrame = p * CFrame.new(0, 0.7, 0) * CFrame.Angles(0, 0, math.rad(90)), Color = Color3.fromRGB(120, 84, 50), Material = Enum.Material.Wood }, over)
		end
		-- табличка «Новая земля»
		local signModel = make("Model", { Name = "SaleSign" }, zone)
		local signCF = cf * CFrame.new(x, 0, Layout.ZoneSignZ)
		for _, sx in { -4.2, 4.2 } do
			make("Part", { Name = "SignLeg", Size = Vector3.new(0.6, 5, 0.6), CFrame = signCF * CFrame.new(sx, 2.5, 0), Color = Color3.fromRGB(110, 76, 46), Material = Enum.Material.Wood }, signModel)
		end
		local board = make("Part", { Name = "SignBoard", Size = Vector3.new(10, 4.4, 0.4), CFrame = signCF * CFrame.new(0, 6, 0), Color = Color3.fromRGB(30, 22, 16) }, signModel)
		local title, body = surfaceText(board, Enum.NormalId.Front, def.Icon .. " " .. def.Name, 30)
		body.Text = ""
		local p = prompt(board, "ExpansionPrompt", "Expansion", "Новая земля", def.Name, { Id = i })
		p.MaxActivationDistance = 14
		signModel.PrimaryPart = board
		local _ = title
	end
end

local function buildPlot(parent: Instance, index: number, cf: CFrame): Model
	local plot = make("Model", { Name = "Plot_" .. index }, parent)
	plot:SetAttribute("PlotIndex", index)
	local size = Config.Map.PlotSize
	local function at(v: Vector3): CFrame
		return cf * CFrame.new(v)
	end

	make("Part", { Name = "Base", Size = Vector3.new(size, 2, size), CFrame = cf * CFrame.new(0, -1, 0), Color = Color3.fromRGB(106, 178, 70), Material = Enum.Material.Grass }, plot)
	make("Part", { Name = "Border", Size = Vector3.new(size + 2, 1.6, size + 2), CFrame = cf * CFrame.new(0, -1.3, 0), Color = Color3.fromRGB(130, 100, 64), Material = Enum.Material.Ground }, plot)
	make("Part", { Name = "PlotPath", Size = Vector3.new(9, 0.3, 84), CFrame = cf * CFrame.new(0, 0.1, -12), Color = Color3.fromRGB(196, 164, 116), Material = Enum.Material.Ground, CanCollide = false }, plot)
	make("Part", { Name = "BackPath", Size = Vector3.new(96, 0.3, 6), CFrame = cf * CFrame.new(0, 0.14, 32), Color = Color3.fromRGB(196, 164, 116), Material = Enum.Material.Ground, CanCollide = false }, plot)

	local fields = make("Folder", { Name = "Fields" }, plot)
	for i, pos in Layout.Fields do
		buildField(fields, i, at(pos))
	end

	local lots = make("Folder", { Name = "Lots" }, plot)
	for _, id in Config.PenOrder do
		local def = (Config.Pens :: any)[id]
		buildLot(lots, "Pen_" .. id, at((Layout.Pens :: any)[id]), Layout.PenSize, "Pen", id, def.Name)
	end
	for _, id in Config.BuildingOrder do
		local def = (Config.Buildings :: any)[id]
		buildLot(lots, "Building_" .. id, at((Layout.Buildings :: any)[id]), Vector2.new(15, 11), "Building", id, def.Name)
	end

	buildBarn(plot, at(Layout.Barn))
	buildStall(plot, at(Layout.Stall))
	local _, orderBody = buildBoard(plot, "OrderBoard", at(Layout.OrderBoard), 12, 7, "📋 Заказы")
	orderBody.Text = "Подойдите и нажмите E, чтобы посмотреть заказы жителей."
	prompt(plot:FindFirstChild("OrderBoard") :: BasePart, "OrderPrompt", "Orders", "Заказы", "Доска заказов").MaxActivationDistance = 14
	buildSign(plot, at(Layout.Sign))

	-- Галерея расписных яиц: стенд с полочками у входа на ферму, лицом к дорожке.
	-- Яйца ставит StallService в слоты Slot1..8 (вложения в основании стенда).
	local gcf = at(Layout.Gallery)
	local woodDark = Color3.fromRGB(120, 80, 48)
	local stand = make("Model", { Name = "GalleryStand" }, plot)
	local gbase = make("Part", { Name = "GalleryBase", Size = Vector3.new(11, 0.8, 3.8), CFrame = gcf * CFrame.new(0, 0.4, 0), Color = woodDark, Material = Enum.Material.WoodPlanks }, stand)
	make("Part", { Name = "Shelf", Size = Vector3.new(11, 2.8, 1.9), CFrame = gcf * CFrame.new(0, 2.2, 0.95), Color = Color3.fromRGB(150, 104, 62), Material = Enum.Material.WoodPlanks }, stand)
	for _, x in { -5.3, 5.3 } do
		make("Part", { Name = "Post", Size = Vector3.new(0.6, 10.4, 0.6), CFrame = gcf * CFrame.new(x, 5.2, 1.6), Color = woodDark, Material = Enum.Material.Wood }, stand)
	end
	make("Part", { Name = "Awning", Size = Vector3.new(11.8, 0.4, 4.6), CFrame = gcf * CFrame.new(0, 10.6, 0) * CFrame.Angles(math.rad(-8), 0, 0), Color = Color3.fromRGB(80, 140, 200), Material = Enum.Material.Slate }, stand)
	for k = 0, 5 do
		make("Part", { Name = "AwningStripe", Size = Vector3.new(1, 0.42, 4.62), CFrame = gcf * CFrame.new(-4.9 + k * 1.96, 10.6, 0) * CFrame.Angles(math.rad(-8), 0, 0), Color = Color3.fromRGB(250, 246, 236), Material = Enum.Material.Slate }, stand)
	end
	local gallery = make("Part", { Name = "Gallery", Size = Vector3.new(10, 2.4, 0.4), CFrame = gcf * CFrame.new(0, 8.4, 1.6), Color = Color3.fromRGB(250, 240, 220), Material = Enum.Material.WoodPlanks }, plot)
	local slot = 0
	for row = 1, 2 do
		for col = 0, 3 do
			slot += 1
			local x = -3.9 + col * 2.6
			local y = if row == 1 then 0.8 else 3.6
			local z = if row == 1 then -0.95 else 0.95
			make("Part", { Name = "Cup", Shape = Enum.PartType.Cylinder, Size = Vector3.new(0.35, 1.5, 1.5), CFrame = gcf * CFrame.new(x, y + 0.17, z) * CFrame.Angles(0, 0, math.rad(90)), Color = Color3.fromRGB(240, 196, 70), Material = Enum.Material.SmoothPlastic }, stand)
			local a = Instance.new("Attachment")
			a.Name = "Slot" .. slot
			a.CFrame = gbase.CFrame:ToObjectSpace(gcf * CFrame.new(x, y + 0.2 + 1.4, z))
			a.Parent = gbase
		end
	end
	prompt(gallery, "GalleryPrompt", "Gallery", "Расписать яйцо", "Галерея яиц").MaxActivationDistance = 14

	-- Табличка мини-игры
	local signCF = at(Layout.ChickSign) * CFrame.Angles(0, math.rad(-90), 0)
	for _, x in { -2.6, 2.6 } do
		make("Part", { Name = "SignLeg", Size = Vector3.new(0.5, 4, 0.5), CFrame = signCF * CFrame.new(x, 2, 0), Color = Color3.fromRGB(110, 76, 46), Material = Enum.Material.Wood }, plot)
	end
	local chickSign = make("Part", { Name = "ChickSign", Size = Vector3.new(6.4, 2.8, 0.3), CFrame = signCF * CFrame.new(0, 4.6, 0), Color = Color3.fromRGB(30, 22, 16) }, plot)
	local _, chickBody = surfaceText(chickSign, Enum.NormalId.Front, "🐥 Сбежавшие цыплята", 30)
	chickBody.Text = "Поймайте цыплят за монеты!"
	prompt(chickSign, "MiniGamePrompt", "MiniGame", "Начать мини-игру", "Сбежавшие цыплята").MaxActivationDistance = 12

	make("Part", { Name = "SpawnPoint", Size = Vector3.one, CFrame = at(Layout.Spawn), Transparency = 1, CanCollide = false, CanQuery = false }, plot)
	make("Folder", { Name = "Dynamic" }, plot)
	buildExpansions(plot, cf)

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
		Color = Color3.fromRGB(238, 228, 208),
		Material = Enum.Material.Marble,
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
		Color = Color3.fromRGB(214, 206, 192),
		Material = Enum.Material.Marble,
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

	-- Доски рейтинга между дорожками
	local boards = make("Folder", { Name = "Leaderboards" }, square)
	for _, info in { { Name = "TopXp", Title = "🏆 Лучшие фермеры", Slot = 0.5 }, { Name = "TopLikes", Title = "❤ Самые уютные фермы", Slot = 3.5 } } do
		local angle = info.Slot / Config.Map.PlotCount * math.pi * 2
		local pos = Vector3.new(math.cos(angle) * 50, 0, math.sin(angle) * 50)
		local cf = CFrame.lookAt(pos, Vector3.new(0, 0, 0))
		local board = make("Part", {
			Name = info.Name,
			Size = Vector3.new(16, 18, 0.8),
			CFrame = cf * CFrame.new(0, 11, 0),
			Color = Color3.fromRGB(70, 46, 28),
			Material = Enum.Material.WoodPlanks,
		}, boards)
		for _, x in { -7.2, 7.2 } do
			make("Part", {
				Name = "Leg",
				Size = Vector3.new(1, 2.2, 1),
				CFrame = cf * CFrame.new(x, 1.1, 0),
				Color = Color3.fromRGB(90, 60, 36),
				Material = Enum.Material.Wood,
			}, boards)
		end
		make("Part", {
			Name = "Roof",
			Size = Vector3.new(18, 1, 3),
			CFrame = cf * CFrame.new(0, 20.5, 0),
			Color = Color3.fromRGB(196, 58, 48),
			Material = Enum.Material.Slate,
		}, boards)
		local _, body = surfaceText(board, Enum.NormalId.Front, info.Title, 25)
		body.Text = "Загрузка…"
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

	map:SetAttribute("MapVersion", Config.Map.MapVersion)
	local baseplate = Workspace:FindFirstChild("Baseplate")
	if baseplate then
		baseplate:Destroy()
	end
	-- Карты прошлых версий игры
	for _, old in { "HenHavenMap", "ChickenPyramidMap" } do
		local m = Workspace:FindFirstChild(old)
		if m then
			m:Destroy()
		end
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
			Color = Color3.fromRGB(200, 170, 124),
			Material = Enum.Material.Ground,
		}, paths)
		for _, side in { -1, 1 } do
			make("Part", {
				Name = "PathBorder",
				Size = Vector3.new(1, 1.4, length + 4),
				CFrame = pathCF * CFrame.new(side * 6.4, 0.1, 0),
				Color = Color3.fromRGB(150, 150, 140),
				Material = Enum.Material.Cobblestone,
			}, paths)
		end
	end

	Decor.BuildEnvironment(map)
	map.Parent = Workspace
	return map
end

local function label(part: BasePart, path: { string }): TextLabel
	local node: Instance = part
	for _, name in path do
		node = node:FindFirstChild(name) :: Instance
	end
	return node :: TextLabel
end

function MapBuilder.Build(): { Plots: { PlotRecord }, Square: Model }
	Decor.SetupLighting()
	local map = Workspace:FindFirstChild(Config.Map.ExistingMapName) :: Model?
	if map and map:GetAttribute("MapVersion") ~= Config.Map.MapVersion then
		-- карта, сохранённая в файле старой версией игры: пересобираем
		map:Destroy()
		map = nil
	end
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
		local fields: { BasePart } = {}
		local fieldFolder = plot:FindFirstChild("Fields") :: Folder
		for f = 1, #Layout.Fields do
			fields[f] = fieldFolder:FindFirstChild("Field_" .. f) :: BasePart
		end
		local lots = plot:FindFirstChild("Lots") :: Folder
		local penLots: { [string]: BasePart } = {}
		for _, id in Config.PenOrder do
			penLots[id] = lots:FindFirstChild("Pen_" .. id) :: BasePart
		end
		local buildingLots: { [string]: BasePart } = {}
		for _, id in Config.BuildingOrder do
			buildingLots[id] = lots:FindFirstChild("Building_" .. id) :: BasePart
		end
		local stall = plot:FindFirstChild("Stall") :: Model
		local slots: { BasePart } = {}
		local slotFolder = stall:FindFirstChild("Slots") :: Folder
		for s = 1, Config.Stall.Slots + Config.Stall.VipExtra do
			slots[s] = slotFolder:FindFirstChild("Slot_" .. s) :: BasePart
		end
		local sign = plot:FindFirstChild("FarmSign") :: BasePart
		local zones: { ZoneRecord } = {}
		local expFolder = plot:FindFirstChild("Expansions") :: Folder
		for z = 1, #Config.Expansions do
			local zf = expFolder:FindFirstChild("Zone_" .. z) :: Folder
			local signModel = zf:FindFirstChild("SaleSign") :: Model
			local board = signModel:FindFirstChild("SignBoard") :: BasePart
			zones[z] = {
				Index = z,
				Folder = zf,
				Overgrowth = zf:FindFirstChild("Overgrowth") :: Folder,
				Sign = signModel,
				Title = label(board, { "Gui", "Frame", "Title" }),
				Body = label(board, { "Gui", "Frame", "Body" }),
			}
		end
		table.insert(plotsOut, {
			Index = i,
			Model = plot,
			CFrame = cf,
			Fields = fields,
			PenLots = penLots,
			BuildingLots = buildingLots,
			Barn = (plot:FindFirstChild("BarnModel") :: Model):FindFirstChild("Barn") :: BasePart,
			Stall = stall,
			StallSlots = slots,
			OrderBoard = plot:FindFirstChild("OrderBoard") :: BasePart,
			Sign = sign,
			OwnerLabel = label(sign, { "Gui", "Board", "OwnerName" }),
			SignInfo = label(sign, { "Gui", "Board", "Info" }),
			Gallery = plot:FindFirstChild("Gallery") :: BasePart,
			ChickSign = plot:FindFirstChild("ChickSign") :: BasePart,
			Spawn = (plot:FindFirstChild("SpawnPoint") :: BasePart).CFrame,
			Dynamic = plot:FindFirstChild("Dynamic") :: Folder,
			Zones = zones,
		})
	end

	return { Plots = plotsOut, Square = mapModel:FindFirstChild("MarketSquare") :: Model }
end

return MapBuilder
