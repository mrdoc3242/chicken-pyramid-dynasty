--!strict
-- Процедурная генерация карты: торговая площадь (MarketSquare), VIP-стенды,
-- 6 участков с гнёздами, прилавками, местом под пирамиду, музеем, аллеей памяти
-- и табло «Зал Династии». Если в Workspace уже есть ChickenPyramidMap с той же
-- структурой имён — используется она.

local Lighting = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Config = require(ReplicatedStorage.Shared.Config)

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
	MainNest: BasePart,
	HeirNests: { BasePart },
	PyramidOrigin: CFrame,
	PyramidFolder: Folder,
	BoardTitle: TextLabel,
	BoardBody: TextLabel,
	MuseumSpots: { BasePart },
	MemorialSpots: { BasePart },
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

local function buildTree(parent: Instance, cf: CFrame)
	local trunkH = math.random(9, 14)
	make("Part", {
		Name = "Trunk",
		Shape = Enum.PartType.Cylinder,
		Size = Vector3.new(trunkH, 1.6, 1.6),
		CFrame = cf * CFrame.new(0, trunkH / 2, 0) * CFrame.Angles(0, 0, math.rad(90)),
		Color = Color3.fromRGB(110, 75, 45),
		Material = Enum.Material.Wood,
	}, parent)
	for i = 1, 3 do
		make("Part", {
			Name = "Leaves",
			Shape = Enum.PartType.Ball,
			Size = Vector3.one * (8 - i),
			CFrame = cf * CFrame.new(math.random(-1, 1), trunkH + i * 1.6, math.random(-1, 1)),
			Color = Color3.fromRGB(70, 150 + i * 15, 70),
			Material = Enum.Material.Grass,
		}, parent)
	end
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
	local pedestal = make("Part", {
		Name = "Slot_P",
		Shape = Enum.PartType.Cylinder,
		Size = Vector3.new(6, 4, 4),
		CFrame = cf * CFrame.new(width / 2 + 4, 3, 0) * CFrame.Angles(0, 0, math.rad(90)),
		Color = Color3.fromRGB(40, 30, 25),
		Material = Enum.Material.Slate,
	}, slots)
	pedestal:SetAttribute("SlotKey", "P")
	make("Part", {
		Name = "PedestalTop",
		Size = Vector3.new(4.6, 0.3, 4.6),
		CFrame = cf * CFrame.new(width / 2 + 4, 6.1, 0),
		Color = Color3.fromRGB(255, 196, 50),
		Material = Enum.Material.Foil,
	}, booth)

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
	return nest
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
	-- Песчаная площадка под пирамиду
	make("Part", {
		Name = "PyramidGround",
		Size = Vector3.new(46, 0.2, 46),
		CFrame = cf * CFrame.new(18, 0.1, 18),
		Color = Color3.fromRGB(226, 200, 150),
		Material = Enum.Material.Sand,
	}, plot)
	make("Part", {
		Name = "PyramidOrigin",
		Size = Vector3.new(1, 1, 1),
		CFrame = cf * CFrame.new(18, 0.2, 18),
		Transparency = 1,
		CanCollide = false,
		CanQuery = false,
	}, plot)
	make("Folder", { Name = "Pyramid" }, plot)

	buildBooth(plot, "Booth", cf * CFrame.new(0, 0, -40), false)
	buildNest(plot, "MainNest", cf * CFrame.new(-22, 0, -12), "Гнездо династии")
	buildNest(plot, "HeirNest_1", cf * CFrame.new(-36, 0, 10), "Гнездо наследника")
	buildNest(plot, "HeirNest_2", cf * CFrame.new(-18, 0, 10), "Гнездо наследника II")

	-- Табло «Зал Династии»
	local boardPart = make("Part", {
		Name = "DynastyBoard",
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
	surfaceText(boardPart, Enum.NormalId.Front, "Зал Династии", 30)

	-- Музей купленных яиц
	local shelf = make("Part", {
		Name = "MuseumShelf",
		Size = Vector3.new(26, 4, 4),
		CFrame = cf * CFrame.new(-30, 2, 34),
		Color = Color3.fromRGB(120, 80, 50),
		Material = Enum.Material.WoodPlanks,
	}, plot)
	local museumSign = make("Part", {
		Name = "MuseumSign",
		Size = Vector3.new(12, 2, 0.3),
		CFrame = cf * CFrame.new(-30, 6.5, 35.8),
		Color = Color3.fromRGB(30, 22, 16),
	}, plot)
	local mt, _ = surfaceText(museumSign, Enum.NormalId.Front, "Музей яиц", 30)
	mt.Size = UDim2.fromScale(1, 1)
	local museumSpots = make("Folder", { Name = "MuseumSpots" }, plot)
	for i = 1, Config.Inventory.MaxMuseum do
		make("Part", {
			Name = "Spot" .. i,
			Size = Vector3.new(1, 0.2, 1),
			CFrame = shelf.CFrame * CFrame.new(-11 + (i - 1) * 4.4, 2.1, 0),
			Transparency = 1,
			CanCollide = false,
		}, museumSpots)
	end

	-- Аллея памяти
	local memorials = make("Folder", { Name = "MemorialSpots" }, plot)
	for i = 1, 8 do
		local spotCF = cf * CFrame.new(-42 + (i - 1) * 12, 0, 45)
		make("Part", {
			Name = "Spot" .. i,
			Size = Vector3.new(4, 1, 4),
			CFrame = spotCF * CFrame.new(0, 0.5, 0),
			Color = Color3.fromRGB(200, 190, 170),
			Material = Enum.Material.Marble,
		}, memorials)
	end

	make("Part", {
		Name = "SpawnPoint",
		Size = Vector3.new(1, 1, 1),
		CFrame = cf * CFrame.new(0, 4, -26),
		Transparency = 1,
		CanCollide = false,
		CanQuery = false,
	}, plot)

	-- Деревья по краям
	buildTree(plot, cf * CFrame.new(44, 0, -44))
	buildTree(plot, cf * CFrame.new(-46, 0, 6))
	buildTree(plot, cf * CFrame.new(46, 0, 46))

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

local function setupLighting()
	Lighting.ClockTime = 15.5
	Lighting.Brightness = 2.2
	Lighting.EnvironmentDiffuseScale = 0.6
	Lighting.EnvironmentSpecularScale = 0.6
	Lighting.GlobalShadows = true
	if not Lighting:FindFirstChildOfClass("Atmosphere") then
		local atm = Instance.new("Atmosphere")
		atm.Density = 0.28
		atm.Haze = 1.2
		atm.Color = Color3.fromRGB(255, 225, 190)
		atm.Decay = Color3.fromRGB(200, 150, 110)
		atm.Parent = Lighting
	end
	if not Lighting:FindFirstChild("CP_Bloom") then
		local bloom = Instance.new("BloomEffect")
		bloom.Name = "CP_Bloom"
		bloom.Intensity = 0.5
		bloom.Size = 30
		bloom.Threshold = 1.6
		bloom.Parent = Lighting
	end
end

local function plotCFrame(index: number): CFrame
	local angle = (index - 1) / Config.Map.PlotCount * math.pi * 2
	local pos = Vector3.new(math.cos(angle) * Config.Map.PlotRadius, 0, math.sin(angle) * Config.Map.PlotRadius)
	return CFrame.lookAt(pos, Vector3.zero)
end

local function build(): Model
	local map = make("Model", { Name = Config.Map.ExistingMapName }, nil)

	if not Workspace:FindFirstChild("Baseplate") then
		make("Part", {
			Name = "Ground",
			Size = Vector3.new(900, 4, 900),
			CFrame = CFrame.new(0, -4, 0),
			Color = Color3.fromRGB(110, 170, 90),
			Material = Enum.Material.Grass,
		}, map)
	end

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
		make("Part", {
			Name = "Path_" .. i,
			Size = Vector3.new(12, 0.4, length + 4),
			CFrame = CFrame.lookAt(Vector3.new(mid.X, -0.1, mid.Z), Vector3.new(to.X, -0.1, to.Z)),
			Color = Color3.fromRGB(190, 170, 130),
			Material = Enum.Material.Pebble,
		}, paths)
	end

	setupLighting()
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
		local boardTitle, boardBody = boardLabels(plot:FindFirstChild("DynastyBoard") :: BasePart)

		local museum: { BasePart } = {}
		for m = 1, Config.Inventory.MaxMuseum do
			table.insert(museum, (plot:FindFirstChild("MuseumSpots") :: Folder):FindFirstChild("Spot" .. m) :: BasePart)
		end
		local memorial: { BasePart } = {}
		for m = 1, 8 do
			table.insert(memorial, (plot:FindFirstChild("MemorialSpots") :: Folder):FindFirstChild("Spot" .. m) :: BasePart)
		end

		local booth = resolveBooth(plot:FindFirstChild("Booth") :: Model, false)
		table.insert(plotsOut, {
			Index = i,
			Model = plot,
			CFrame = cf,
			Booth = booth,
			MainNest = plot:FindFirstChild("MainNest") :: BasePart,
			HeirNests = { plot:FindFirstChild("HeirNest_1") :: BasePart, plot:FindFirstChild("HeirNest_2") :: BasePart },
			PyramidOrigin = (plot:FindFirstChild("PyramidOrigin") :: BasePart).CFrame,
			PyramidFolder = plot:FindFirstChild("Pyramid") :: Folder,
			BoardTitle = boardTitle,
			BoardBody = boardBody,
			MuseumSpots = museum,
			MemorialSpots = memorial,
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
