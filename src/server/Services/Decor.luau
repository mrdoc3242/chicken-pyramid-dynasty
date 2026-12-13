--!strict
-- Атмосфера и декор карты: освещение, небо, пост-эффекты, рельеф (трава, пустыня,
-- дюны, оазисы с водой), пальмы, кусты, цветы, камни, факелы, далёкие пирамиды,
-- курятники и ограды участков. Всё генерируется процедурно, без ассетов.

local Lighting = game:GetService("Lighting")
local Workspace = game:GetService("Workspace")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)

local Decor = {}

local rng = Random.new(20261211)

local SPARKLE = "rbxasset://textures/particles/sparkles_main.dds"
local SMOKE = "rbxasset://textures/particles/smoke_main.dds"
Decor.SparkleTexture = SPARKLE
Decor.SmokeTexture = SMOKE

local function part(props: { [string]: any }, parent: Instance?): BasePart
	local className = props.ClassName or "Part"
	local p = Instance.new(className) :: BasePart
	p.Anchored = true
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	for k, v in props do
		if k ~= "ClassName" then
			(p :: any)[k] = v
		end
	end
	p.Parent = parent
	return p
end
Decor.Part = part

local function vary(c: Color3, amount: number): Color3
	local h, s, v = c:ToHSV()
	return Color3.fromHSV((h + rng:NextNumber(-amount, amount) * 0.1) % 1, math.clamp(s + rng:NextNumber(-amount, amount), 0, 1), math.clamp(v + rng:NextNumber(-amount, amount), 0, 1))
end

-- =====================================================================
-- Освещение и пост-эффекты
-- =====================================================================
local function ensure(className: string, name: string, parent: Instance): any
	local existing = parent:FindFirstChild(name)
	if existing and existing.ClassName == className then
		return existing
	end
	local inst = Instance.new(className)
	inst.Name = name
	inst.Parent = parent
	return inst
end

function Decor.SetupLighting()
	-- Старые эффекты прошлой версии карты
	for _, child in Lighting:GetChildren() do
		local name: string = child.Name
		local isOldAtmosphere = child:IsA("Atmosphere") and name ~= "CP_Atmosphere"
		local isOldSky = child:IsA("Sky") and name ~= "CP_Sky"
		if isOldAtmosphere or isOldSky then
			child:Destroy()
		end
	end

	Lighting.ClockTime = 14.6
	Lighting.GeographicLatitude = 23
	Lighting.Brightness = 3
	Lighting.ExposureCompensation = 0.1
	Lighting.Ambient = Color3.fromRGB(44, 38, 46)
	Lighting.OutdoorAmbient = Color3.fromRGB(150, 132, 118)
	Lighting.ColorShift_Top = Color3.fromRGB(255, 236, 205)
	Lighting.ColorShift_Bottom = Color3.fromRGB(0, 0, 0)
	Lighting.EnvironmentDiffuseScale = 1
	Lighting.EnvironmentSpecularScale = 1
	Lighting.GlobalShadows = true
	Lighting.ShadowSoftness = 0.25

	local sky = ensure("Sky", "CP_Sky", Lighting) :: Sky
	sky.SunAngularSize = 14
	sky.MoonAngularSize = 9
	sky.StarCount = 3000
	sky.CelestialBodiesShown = true

	local atm = ensure("Atmosphere", "CP_Atmosphere", Lighting) :: Atmosphere
	atm.Density = 0.3
	atm.Offset = 0.18
	atm.Color = Color3.fromRGB(255, 224, 188)
	atm.Decay = Color3.fromRGB(176, 124, 92)
	atm.Glare = 0.35
	atm.Haze = 1.3

	local bloom = ensure("BloomEffect", "CP_Bloom", Lighting) :: BloomEffect
	bloom.Intensity = 0.55
	bloom.Size = 30
	bloom.Threshold = 1.25

	local cc = ensure("ColorCorrectionEffect", "CP_Color", Lighting) :: ColorCorrectionEffect
	cc.Brightness = 0.02
	cc.Contrast = 0.1
	cc.Saturation = 0.16
	cc.TintColor = Color3.fromRGB(255, 248, 236)

	local rays = ensure("SunRaysEffect", "CP_SunRays", Lighting) :: SunRaysEffect
	rays.Intensity = 0.06
	rays.Spread = 0.55

	local dof = ensure("DepthOfFieldEffect", "CP_Depth", Lighting) :: DepthOfFieldEffect
	dof.FarIntensity = 0.12
	dof.FocusDistance = 80
	dof.InFocusRadius = 160
	dof.NearIntensity = 0
end

-- =====================================================================
-- Рельеф
-- =====================================================================
local function plotCFrame(index: number): CFrame
	local angle = (index - 1) / Config.Map.PlotCount * math.pi * 2
	local pos = Vector3.new(math.cos(angle) * Config.Map.PlotRadius, 0, math.sin(angle) * Config.Map.PlotRadius)
	return CFrame.lookAt(pos, Vector3.zero)
end
Decor.PlotCFrame = plotCFrame

local function oasisCenters(): { Vector3 }
	local out = {}
	for i = 1, Config.Map.PlotCount do
		local angle = (i - 0.5) / Config.Map.PlotCount * math.pi * 2
		table.insert(out, Vector3.new(math.cos(angle) * 178, 0, math.sin(angle) * 178))
	end
	return out
end

-- Точка свободна от участков, площади, дорожек и оазисов?
local function isFree(pos: Vector3, margin: number): boolean
	local r = Vector3.new(pos.X, 0, pos.Z).Magnitude
	if r < Config.Map.SquareSize / 2 + 6 + margin then
		return false
	end
	local half = Config.Map.PlotSize / 2 + 4 + margin
	for i = 1, Config.Map.PlotCount do
		local cf = plotCFrame(i)
		local lp = cf:PointToObjectSpace(Vector3.new(pos.X, 0, pos.Z))
		if math.abs(lp.X) < half and math.abs(lp.Z) < half then
			return false
		end
		-- дорожка от участка к площади
		if lp.Z < 0 and math.abs(lp.X) < 9 + margin and r < Config.Map.PlotRadius then
			return false
		end
	end
	for _, c in oasisCenters() do
		if (Vector3.new(pos.X, 0, pos.Z) - c).Magnitude < 22 + margin then
			return false
		end
	end
	return true
end
Decor.IsFree = isFree

function Decor.BuildTerrain()
	local terrain = Workspace.Terrain
	-- Пустыня по краям, зелёная долина в центре.
	terrain:FillBlock(CFrame.new(0, -6, 0), Vector3.new(1500, 10, 1500), Enum.Material.Sand)
	terrain:FillCylinder(CFrame.new(0, -6, 0), 10, 300, Enum.Material.Grass)
	-- Песчаная кайма между травой и пустыней
	for i = 0, 35 do
		local a = i / 36 * math.pi * 2 + rng:NextNumber(-0.05, 0.05)
		local r = rng:NextNumber(286, 306)
		terrain:FillBall(Vector3.new(math.cos(a) * r, -5, math.sin(a) * r), rng:NextNumber(14, 22), Enum.Material.Sand)
	end
	-- Дюны
	for _ = 1, 70 do
		local a = rng:NextNumber(0, math.pi * 2)
		local r = rng:NextNumber(340, 700)
		local size = rng:NextNumber(26, 60)
		terrain:FillBall(Vector3.new(math.cos(a) * r, -size * 0.62, math.sin(a) * r), size, Enum.Material.Sand)
	end
	-- Оазисы между участками
	for _, c in oasisCenters() do
		terrain:FillCylinder(CFrame.new(c.X, -2, c.Z), 2, 16, Enum.Material.Sand)
		terrain:FillCylinder(CFrame.new(c.X, 0, c.Z), 9, 11.5, Enum.Material.Air)
		terrain:FillCylinder(CFrame.new(c.X, -4, c.Z), 4, 11.5, Enum.Material.Water)
		terrain:FillBall(Vector3.new(c.X + 13, -2.5, c.Z + 4), 3.5, Enum.Material.Rock)
	end

	terrain.WaterColor = Color3.fromRGB(36, 168, 186)
	terrain.WaterTransparency = 0.55
	terrain.WaterReflectance = 0.6
	terrain.WaterWaveSize = 0.12
	terrain.WaterWaveSpeed = 8
	pcall(function()
		terrain.Decoration = true
	end)
	pcall(function()
		terrain.GrassLength = 0.6
	end)
	pcall(function()
		terrain:SetMaterialColor(Enum.Material.Grass, Color3.fromRGB(104, 168, 76))
		terrain:SetMaterialColor(Enum.Material.Sand, Color3.fromRGB(226, 196, 140))
	end)

	local clouds = terrain:FindFirstChildOfClass("Clouds") or Instance.new("Clouds")
	clouds.Cover = 0.5
	clouds.Density = 0.55
	clouds.Color = Color3.fromRGB(255, 250, 245)
	clouds.Parent = terrain
end

-- =====================================================================
-- Растения и предметы
-- =====================================================================
function Decor.Palm(parent: Instance, base: Vector3, height: number?, yaw: number?, lean: number?)
	local model = Instance.new("Model")
	model.Name = "Palm"
	local h = height or rng:NextNumber(14, 22)
	local y = yaw or rng:NextNumber(0, math.pi * 2)
	local tilt = lean or rng:NextNumber(0.15, 0.4)
	local segments = 7
	local segLen = h / segments
	local p = base
	local trunkColor = vary(Color3.fromRGB(150, 112, 72), 0.05)
	for i = 1, segments do
		local a = tilt * (i / segments) ^ 1.4
		local dir = (CFrame.Angles(0, y, 0) * CFrame.Angles(0, 0, -a)).UpVector
		local mid = p + dir * segLen / 2
		part({
			Name = "Trunk",
			Shape = Enum.PartType.Cylinder,
			Size = Vector3.new(segLen + 0.3, 1.9 - i * 0.12, 1.9 - i * 0.12),
			CFrame = CFrame.lookAt(mid, mid + dir) * CFrame.Angles(0, math.pi / 2, 0),
			Color = i % 2 == 0 and trunkColor or trunkColor:Lerp(Color3.new(0, 0, 0), 0.12),
			Material = Enum.Material.Wood,
			CanCollide = i <= 2,
		}, model)
		p += dir * segLen
	end
	local top = p
	local leafColor = vary(Color3.fromRGB(62, 150, 64), 0.06)
	local fronds = 8
	for i = 1, fronds do
		local a = i / fronds * math.pi * 2 + rng:NextNumber(-0.15, 0.15)
		local baseCF = CFrame.new(top) * CFrame.Angles(0, a, 0)
		local up = math.rad(rng:NextNumber(8, 22))
		local seg1 = baseCF * CFrame.Angles(up, 0, 0) * CFrame.new(0, 0, -3.2)
		part({
			Name = "Frond",
			Size = Vector3.new(2.2, 0.2, 6.6),
			CFrame = seg1,
			Color = leafColor,
			Material = Enum.Material.Grass,
			CanCollide = false,
			CastShadow = true,
		}, model)
		local seg2 = baseCF * CFrame.Angles(up, 0, 0) * CFrame.new(0, 0, -6.3) * CFrame.Angles(math.rad(-38), 0, 0) * CFrame.new(0, 0, -2.6)
		part({
			Name = "Frond",
			Size = Vector3.new(1.6, 0.2, 5.4),
			CFrame = seg2,
			Color = leafColor:Lerp(Color3.fromRGB(120, 170, 60), 0.25),
			Material = Enum.Material.Grass,
			CanCollide = false,
		}, model)
	end
	for i = 1, 3 do
		local a = i / 3 * math.pi * 2
		part({
			Name = "Coconut",
			Shape = Enum.PartType.Ball,
			Size = Vector3.one * 1.1,
			CFrame = CFrame.new(top + Vector3.new(math.cos(a) * 0.8, -0.9, math.sin(a) * 0.8)),
			Color = Color3.fromRGB(110, 76, 40),
			Material = Enum.Material.Wood,
			CanCollide = false,
		}, model)
	end
	model.Parent = parent
	return model
end

function Decor.Bush(parent: Instance, pos: Vector3, scale: number?)
	local k = scale or rng:NextNumber(0.8, 1.4)
	local color = vary(Color3.fromRGB(72, 140, 62), 0.07)
	for i = 1, 3 do
		local s = rng:NextNumber(2.6, 4.2) * k
		part({
			Name = "Bush",
			Shape = Enum.PartType.Ball,
			Size = Vector3.one * s,
			CFrame = CFrame.new(pos + Vector3.new(rng:NextNumber(-1.4, 1.4) * k, s * 0.3 - 0.4, rng:NextNumber(-1.4, 1.4) * k)),
			Color = i == 2 and color:Lerp(Color3.fromRGB(150, 190, 80), 0.2) or color,
			Material = Enum.Material.Grass,
			CanCollide = false,
		}, parent)
	end
end

local FLOWER_COLORS = {
	Color3.fromRGB(255, 110, 150),
	Color3.fromRGB(255, 220, 70),
	Color3.fromRGB(250, 250, 250),
	Color3.fromRGB(180, 120, 255),
	Color3.fromRGB(255, 140, 60),
}

function Decor.Flowers(parent: Instance, pos: Vector3, count: number?)
	local color = FLOWER_COLORS[rng:NextInteger(1, #FLOWER_COLORS)]
	for _ = 1, count or 6 do
		local p = pos + Vector3.new(rng:NextNumber(-2.2, 2.2), 0, rng:NextNumber(-2.2, 2.2))
		part({
			Name = "Stem",
			Size = Vector3.new(0.15, 1, 0.15),
			CFrame = CFrame.new(p + Vector3.new(0, 0.5, 0)),
			Color = Color3.fromRGB(60, 130, 50),
			Material = Enum.Material.SmoothPlastic,
			CanCollide = false,
			CastShadow = false,
		}, parent)
		part({
			Name = "Bloom",
			Shape = Enum.PartType.Ball,
			Size = Vector3.one * 0.7,
			CFrame = CFrame.new(p + Vector3.new(0, 1.1, 0)),
			Color = color,
			Material = Enum.Material.SmoothPlastic,
			CanCollide = false,
			CastShadow = false,
		}, parent)
	end
end

function Decor.Rock(parent: Instance, pos: Vector3, scale: number?)
	local k = scale or rng:NextNumber(1, 3)
	part({
		Name = "Rock",
		Size = Vector3.new(rng:NextNumber(2, 3.5), rng:NextNumber(1.2, 2.4), rng:NextNumber(2, 3.5)) * k,
		CFrame = CFrame.new(pos) * CFrame.Angles(rng:NextNumber(-0.3, 0.3), rng:NextNumber(0, 6.28), rng:NextNumber(-0.3, 0.3)),
		Color = vary(Color3.fromRGB(150, 136, 118), 0.05),
		Material = Enum.Material.Rock,
	}, parent)
end

function Decor.Torch(parent: Instance, pos: Vector3, height: number?)
	local h = height or 7
	local model = Instance.new("Model")
	model.Name = "Torch"
	part({
		Name = "Base",
		Size = Vector3.new(2, 1, 2),
		CFrame = CFrame.new(pos + Vector3.new(0, 0.5, 0)),
		Color = Color3.fromRGB(196, 164, 112),
		Material = Enum.Material.Sandstone,
	}, model)
	part({
		Name = "Column",
		Size = Vector3.new(1.1, h, 1.1),
		CFrame = CFrame.new(pos + Vector3.new(0, 1 + h / 2, 0)),
		Color = Color3.fromRGB(214, 184, 128),
		Material = Enum.Material.Sandstone,
	}, model)
	local bowl = part({
		Name = "Bowl",
		Shape = Enum.PartType.Cylinder,
		Size = Vector3.new(0.8, 2.4, 2.4),
		CFrame = CFrame.new(pos + Vector3.new(0, 1.4 + h, 0)) * CFrame.Angles(0, 0, math.rad(90)),
		Color = Color3.fromRGB(255, 196, 60),
		Material = Enum.Material.Foil,
	}, model)
	local fire = Instance.new("Fire")
	fire.Size = 3
	fire.Heat = 7
	fire.Color = Color3.fromRGB(255, 140, 40)
	fire.SecondaryColor = Color3.fromRGB(255, 220, 90)
	fire.Parent = bowl
	local light = Instance.new("PointLight")
	light.Color = Color3.fromRGB(255, 168, 80)
	light.Range = 18
	light.Brightness = 1.6
	light.Shadows = false
	light.Parent = bowl
	model.Parent = parent
	return model
end

-- Далёкая ступенчатая пирамида на горизонте.
function Decor.GiantPyramid(parent: Instance, center: Vector3, base: number, height: number, goldTop: boolean)
	local model = Instance.new("Model")
	model.Name = "GiantPyramid"
	local steps = 14
	local stepH = height / steps
	for i = 0, steps - 1 do
		local w = base * (1 - i / steps)
		part({
			Name = "Step",
			Size = Vector3.new(w, stepH + 0.05, w),
			CFrame = CFrame.new(center + Vector3.new(0, i * stepH + stepH / 2, 0)),
			Color = Color3.fromRGB(214, 184, 128):Lerp(Color3.fromRGB(190, 150, 100), (i % 2) * 0.25),
			Material = Enum.Material.Sandstone,
			CastShadow = false,
		}, model)
	end
	if goldTop then
		local cap = part({
			Name = "Cap",
			Size = Vector3.new(base / steps, stepH * 1.2, base / steps),
			CFrame = CFrame.new(center + Vector3.new(0, height + stepH * 0.6, 0)),
			Color = Color3.fromRGB(255, 205, 70),
			Material = Enum.Material.Foil,
			CastShadow = false,
		}, model)
		local light = Instance.new("PointLight")
		light.Color = Color3.fromRGB(255, 210, 120)
		light.Range = 40
		light.Brightness = 1
		light.Parent = cap
	end
	model.Parent = parent
end

-- Деревянный курятник с красной крышей.
function Decor.Coop(parent: Instance, cf: CFrame)
	local model = Instance.new("Model")
	model.Name = "Coop"
	local wood = Color3.fromRGB(176, 120, 72)
	part({ Name = "Floor", Size = Vector3.new(8, 1, 7), CFrame = cf * CFrame.new(0, 1.5, 0), Color = wood:Lerp(Color3.new(0, 0, 0), 0.2), Material = Enum.Material.WoodPlanks }, model)
	for _, x in { -3.6, 3.6 } do
		for _, z in { -3.1, 3.1 } do
			part({ Name = "Leg", Size = Vector3.new(0.7, 1.5, 0.7), CFrame = cf * CFrame.new(x, 0.75, z), Color = wood:Lerp(Color3.new(0, 0, 0), 0.3), Material = Enum.Material.Wood }, model)
		end
	end
	part({ Name = "Back", Size = Vector3.new(8, 5, 0.5), CFrame = cf * CFrame.new(0, 4.5, 3.25), Color = wood, Material = Enum.Material.WoodPlanks }, model)
	part({ Name = "SideL", Size = Vector3.new(0.5, 5, 7), CFrame = cf * CFrame.new(-3.75, 4.5, 0), Color = wood, Material = Enum.Material.WoodPlanks }, model)
	part({ Name = "SideR", Size = Vector3.new(0.5, 5, 7), CFrame = cf * CFrame.new(3.75, 4.5, 0), Color = wood, Material = Enum.Material.WoodPlanks }, model)
	part({ Name = "FrontL", Size = Vector3.new(2.6, 5, 0.5), CFrame = cf * CFrame.new(-2.7, 4.5, -3.25), Color = wood, Material = Enum.Material.WoodPlanks }, model)
	part({ Name = "FrontR", Size = Vector3.new(2.6, 5, 0.5), CFrame = cf * CFrame.new(2.7, 4.5, -3.25), Color = wood, Material = Enum.Material.WoodPlanks }, model)
	part({ Name = "FrontTop", Size = Vector3.new(2.8, 1.6, 0.5), CFrame = cf * CFrame.new(0, 6.2, -3.25), Color = wood, Material = Enum.Material.WoodPlanks }, model)
	part({ Name = "Door", Size = Vector3.new(2.8, 3.4, 0.2), CFrame = cf * CFrame.new(0, 3.7, -3.1), Color = Color3.fromRGB(40, 26, 16), Material = Enum.Material.SmoothPlastic }, model)
	local roofColor = Color3.fromRGB(196, 58, 48)
	part({ ClassName = "WedgePart", Name = "RoofL", Size = Vector3.new(8.8, 3, 4.4), CFrame = cf * CFrame.new(-2.2, 8.5, 0) * CFrame.Angles(0, math.rad(90), 0), Color = roofColor, Material = Enum.Material.Slate }, model)
	part({ ClassName = "WedgePart", Name = "RoofR", Size = Vector3.new(8.8, 3, 4.4), CFrame = cf * CFrame.new(2.2, 8.5, 0) * CFrame.Angles(0, math.rad(-90), 0), Color = roofColor, Material = Enum.Material.Slate }, model)
	part({ ClassName = "WedgePart", Name = "Ramp", Size = Vector3.new(2.4, 1.5, 3), CFrame = cf * CFrame.new(0, 0.75, -5) * CFrame.Angles(0, math.pi, 0), Color = wood, Material = Enum.Material.WoodPlanks }, model)
	model.Parent = parent
end

function Decor.HayBale(parent: Instance, cf: CFrame)
	part({
		Name = "HayBale",
		Shape = Enum.PartType.Cylinder,
		Size = Vector3.new(3.4, 3, 3),
		CFrame = cf * CFrame.new(0, 1.5, 0),
		Color = Color3.fromRGB(226, 194, 100),
		Material = Enum.Material.Grass,
	}, parent)
end

-- Невысокая ограда из песчаника (от a до b на земле участка).
function Decor.Wall(parent: Instance, a: Vector3, b: Vector3)
	local length = (b - a).Magnitude
	local mid = (a + b) / 2
	local cf = CFrame.lookAt(mid, b)
	part({
		Name = "Wall",
		Size = Vector3.new(1.4, 2.6, length),
		CFrame = cf * CFrame.new(0, 1.3, 0),
		Color = Color3.fromRGB(214, 184, 128),
		Material = Enum.Material.Sandstone,
	}, parent)
	part({
		Name = "WallCap",
		Size = Vector3.new(1.8, 0.4, length),
		CFrame = cf * CFrame.new(0, 2.8, 0),
		Color = Color3.fromRGB(236, 214, 170),
		Material = Enum.Material.Sandstone,
	}, parent)
	local posts = math.floor(length / 12)
	for i = 0, posts do
		local p = a:Lerp(b, posts == 0 and 0.5 or i / posts)
		part({
			Name = "Post",
			Size = Vector3.new(2, 3.6, 2),
			CFrame = CFrame.lookAt(p, b) * CFrame.new(0, 1.8, 0),
			Color = Color3.fromRGB(196, 164, 112),
			Material = Enum.Material.Sandstone,
		}, parent)
		part({
			Name = "PostCap",
			Shape = Enum.PartType.Ball,
			Size = Vector3.one * 1.4,
			CFrame = CFrame.new(p + Vector3.new(0, 4, 0)),
			Color = Color3.fromRGB(255, 200, 70),
			Material = Enum.Material.Foil,
		}, parent)
	end
end

-- Флаг на шесте.
function Decor.Banner(parent: Instance, pos: Vector3, facing: Vector3, color: Color3)
	part({
		Name = "Pole",
		Shape = Enum.PartType.Cylinder,
		Size = Vector3.new(16, 0.6, 0.6),
		CFrame = CFrame.new(pos + Vector3.new(0, 8, 0)) * CFrame.Angles(0, 0, math.rad(90)),
		Color = Color3.fromRGB(90, 60, 40),
		Material = Enum.Material.Wood,
	}, parent)
	part({
		Name = "PoleTop",
		Shape = Enum.PartType.Ball,
		Size = Vector3.one * 1.2,
		CFrame = CFrame.new(pos + Vector3.new(0, 16.4, 0)),
		Color = Color3.fromRGB(255, 200, 70),
		Material = Enum.Material.Foil,
	}, parent)
	local cf = CFrame.lookAt(pos, pos + facing)
	part({
		Name = "Cloth",
		Size = Vector3.new(0.15, 6, 3.6),
		CFrame = cf * CFrame.new(0, 12, -2.1) * CFrame.Angles(0, math.rad(90), 0),
		Color = color,
		Material = Enum.Material.Fabric,
		CanCollide = false,
	}, parent)
	part({
		ClassName = "WedgePart",
		Name = "ClothTip",
		Size = Vector3.new(0.15, 1.4, 3.6),
		CFrame = cf * CFrame.new(0, 8.3, -2.1) * CFrame.Angles(math.rad(180), math.rad(90), 0),
		Color = color,
		Material = Enum.Material.Fabric,
		CanCollide = false,
	}, parent)
end

-- =====================================================================
-- Сборка окружения
-- =====================================================================
function Decor.BuildEnvironment(map: Model)
	local folder = Instance.new("Folder")
	folder.Name = "Decor"
	folder.Parent = map

	-- Далёкие пирамиды
	local giants = Instance.new("Folder")
	giants.Name = "Horizon"
	giants.Parent = folder
	local defs: { { any } } = {
		{ 25, 560, 180, 120, true },
		{ 95, 520, 120, 80, false },
		{ 160, 600, 210, 140, true },
		{ 230, 540, 130, 88, false },
		{ 300, 580, 160, 108, false },
	}
	for _, d in defs do
		local a = math.rad(d[1] :: number)
		local r = d[2] :: number
		Decor.GiantPyramid(giants, Vector3.new(math.cos(a) * r, -4, math.sin(a) * r), d[3] :: number, d[4] :: number, d[5] :: boolean)
	end

	-- Оазисы: пальмы и камни вокруг воды
	local oasis = Instance.new("Folder")
	oasis.Name = "Oases"
	oasis.Parent = folder
	for _, c in oasisCenters() do
		for i = 1, 4 do
			local a = i / 4 * math.pi * 2 + rng:NextNumber(-0.3, 0.3)
			local p = c + Vector3.new(math.cos(a) * 16, -1, math.sin(a) * 16)
			Decor.Palm(oasis, p, rng:NextNumber(15, 21), a + math.pi, rng:NextNumber(0.25, 0.45))
		end
		Decor.Flowers(oasis, c + Vector3.new(-14, -1, -6), 7)
		Decor.Bush(oasis, c + Vector3.new(10, -1, -12))
	end

	-- Факелы вдоль дорожек
	local torches = Instance.new("Folder")
	torches.Name = "Torches"
	torches.Parent = folder
	for i = 1, Config.Map.PlotCount do
		local cf = plotCFrame(i)
		local dir = cf.LookVector
		local right = cf.RightVector
		for _, dist in { 62, 92 } do
			local base = cf.Position + dir * dist
			local center = Vector3.new(base.X, 0, base.Z)
			for _, side in { -1, 1 } do
				Decor.Torch(torches, center + right * side * 9 + Vector3.new(0, -0.6, 0), 6)
			end
		end
	end

	-- Пальмы и флаги по краю площади
	local square = Instance.new("Folder")
	square.Name = "SquareDecor"
	square.Parent = folder
	local bannerColors = {
		Color3.fromRGB(200, 50, 60),
		Color3.fromRGB(40, 110, 200),
		Color3.fromRGB(255, 190, 40),
		Color3.fromRGB(60, 170, 90),
		Color3.fromRGB(150, 80, 220),
		Color3.fromRGB(240, 120, 40),
	}
	for i = 1, Config.Map.PlotCount do
		local angle = (i - 1) / Config.Map.PlotCount * math.pi * 2
		for _, offset in { -0.2, 0.2 } do
			local a = angle + offset
			Decor.Palm(square, Vector3.new(math.cos(a) * 60, 0.5, math.sin(a) * 60), rng:NextNumber(16, 20), a + math.pi, 0.18)
		end
		local mid = (i - 0.5) / Config.Map.PlotCount * math.pi * 2
		local p = Vector3.new(math.cos(mid) * 63, 0.5, math.sin(mid) * 63)
		Decor.Banner(square, p, Vector3.new(math.cos(mid), 0, math.sin(mid)), bannerColors[i] or bannerColors[1])
	end

	-- Случайная растительность в долине
	local nature = Instance.new("Folder")
	nature.Name = "Nature"
	nature.Parent = folder
	local placed = 0
	local tries = 0
	while placed < 150 and tries < 2500 do
		tries += 1
		local a = rng:NextNumber(0, math.pi * 2)
		local r = rng:NextNumber(72, 285)
		local pos = Vector3.new(math.cos(a) * r, -1, math.sin(a) * r)
		if isFree(pos, 2) then
			placed += 1
			local roll = rng:NextNumber()
			if roll < 0.38 then
				Decor.Bush(nature, pos)
			elseif roll < 0.7 then
				Decor.Flowers(nature, pos, rng:NextInteger(4, 8))
			elseif roll < 0.86 then
				Decor.Rock(nature, pos + Vector3.new(0, 0.2, 0))
			else
				Decor.Palm(nature, pos)
			end
		end
	end
	-- Камни и кактусы в пустыне
	for _ = 1, 40 do
		local a = rng:NextNumber(0, math.pi * 2)
		local r = rng:NextNumber(320, 520)
		Decor.Rock(nature, Vector3.new(math.cos(a) * r, -1.5, math.sin(a) * r), rng:NextNumber(2, 5))
	end
end

-- Декор внутри участка: курятник, сено, ограда, пальмы, цветы, факелы.
function Decor.DecoratePlot(plot: Model, cf: CFrame)
	local folder = Instance.new("Folder")
	folder.Name = "PlotDecor"
	folder.Parent = plot
	local half = Config.Map.PlotSize / 2
	local function w(x: number, z: number): Vector3
		return (cf * CFrame.new(x, 0, z)).Position
	end
	-- Ограда: задняя сторона и бока (перед открыт к площади)
	Decor.Wall(folder, w(-half + 1, half - 1), w(half - 1, half - 1))
	Decor.Wall(folder, w(-half + 1, -half + 14), w(-half + 1, half - 1))
	Decor.Wall(folder, w(half - 1, -half + 14), w(half - 1, half - 1))
	-- Курятник у главного гнезда
	Decor.Coop(folder, cf * CFrame.new(-41, 0, -6) * CFrame.Angles(0, math.rad(-90), 0))
	Decor.HayBale(folder, cf * CFrame.new(-8, 0, 22) * CFrame.Angles(0, math.rad(20), 0))
	Decor.HayBale(folder, cf * CFrame.new(-11, 0, 25) * CFrame.Angles(0, math.rad(-35), 0))
	Decor.HayBale(folder, cf * CFrame.new(-9.5, 3, 23.5) * CFrame.Angles(0, math.rad(80), 0))
	-- Пальмы и клумбы
	Decor.Palm(folder, w(44, -44), 18, nil, 0.3)
	Decor.Palm(folder, w(46, 30), 20, nil, 0.25)
	Decor.Palm(folder, w(-46, 24), 16, nil, 0.2)
	Decor.Flowers(folder, w(36, -22), 8)
	Decor.Flowers(folder, w(42, -14), 6)
	Decor.Bush(folder, w(44, -30))
	Decor.Bush(folder, w(30, -28))
	Decor.Flowers(folder, w(-44, -38), 6)
	-- Факелы у входа
	Decor.Torch(folder, w(-half + 3, -half + 3), 6)
	Decor.Torch(folder, w(half - 3, -half + 3), 6)
end

return Decor
