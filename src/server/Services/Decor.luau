--!strict
-- Атмосфера и декор карты: освещение, небо, пост-эффекты, деревенский рельеф (луга,
-- холмы, горы на горизонте, пруды с кувшинками и утками), лес вокруг долины, разные
-- породы деревьев, кусты, цветы, камни, фонари, гирлянды, заборы и украшения ферм.
-- Всё генерируется процедурно из встроенных материалов Roblox, без сторонних моделей.
-- Смену дня и ночи, бабочек, птиц и светлячков делает клиент (client/Atmosphere.luau).

local CollectionService = game:GetService("CollectionService")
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

-- Тег для фонарей: клиент включает их свет вечером и гасит утром.
Decor.LampTag = "CP_Lamp"
Decor.BulbTag = "CP_Bulb"
Decor.SwimTag = "CP_Swim"

local function part(props: { [string]: any }, parent: Instance?): BasePart
	local className = props.ClassName or "Part"
	local p = Instance.new(className) :: BasePart
	p.Anchored = true
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	local ellipsoid = props.Shape == Enum.PartType.Ball and typeof(props.Size) == "Vector3" and (props.Size.X ~= props.Size.Y or props.Size.Y ~= props.Size.Z)
	for k, v in props do
		if k ~= "ClassName" and not (ellipsoid and k == "Shape") then
			(p :: any)[k] = v
		end
	end
	if ellipsoid then
		-- у шара Roblox все стороны равны; «овал» делаем сферой-мешем
		local mesh = Instance.new("SpecialMesh")
		mesh.MeshType = Enum.MeshType.Sphere
		mesh.Parent = p
	end
	p.Parent = parent
	return p
end
Decor.Part = part

-- Мелкая деталь: без коллизий, без тени, не мешает лучам и касаниям.
local function detail(props: { [string]: any }, parent: Instance?): BasePart
	props.CanCollide = false
	props.CanTouch = false
	props.CanQuery = false
	if props.CastShadow == nil then
		props.CastShadow = false
	end
	return part(props, parent)
end

local function vary(c: Color3, amount: number): Color3
	local h, s, v = c:ToHSV()
	return Color3.fromHSV((h + rng:NextNumber(-amount, amount) * 0.1) % 1, math.clamp(s + rng:NextNumber(-amount, amount), 0, 1), math.clamp(v + rng:NextNumber(-amount, amount), 0, 1))
end

local function upright(cf: CFrame): CFrame
	-- Цилиндр Roblox вытянут по X; поворачиваем ось вверх.
	return cf * CFrame.Angles(0, 0, math.rad(90))
end

-- =====================================================================
-- Освещение и пост-эффекты (дневной вид; дальше им управляет клиент)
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

	Lighting.ClockTime = Config.Graphics.FixedClockTime
	Lighting.GeographicLatitude = 35
	Lighting.Brightness = 3.2
	Lighting.ExposureCompensation = 0.15
	Lighting.Ambient = Color3.fromRGB(60, 52, 58)
	Lighting.OutdoorAmbient = Color3.fromRGB(150, 150, 140)
	Lighting.ColorShift_Top = Color3.fromRGB(255, 232, 196)
	Lighting.ColorShift_Bottom = Color3.fromRGB(0, 0, 0)
	Lighting.EnvironmentDiffuseScale = 1
	Lighting.EnvironmentSpecularScale = 1
	Lighting.GlobalShadows = true
	Lighting.ShadowSoftness = 0.2

	local sky = ensure("Sky", "CP_Sky", Lighting) :: Sky
	sky.SunAngularSize = 16
	sky.MoonAngularSize = 11
	sky.StarCount = 5000
	sky.CelestialBodiesShown = true

	local atm = ensure("Atmosphere", "CP_Atmosphere", Lighting) :: Atmosphere
	atm.Density = 0.28
	atm.Offset = 0.22
	atm.Color = Color3.fromRGB(205, 228, 255)
	atm.Decay = Color3.fromRGB(110, 150, 200)
	atm.Glare = 0.3
	atm.Haze = 1.1

	local bloom = ensure("BloomEffect", "CP_Bloom", Lighting) :: BloomEffect
	bloom.Intensity = 0.5
	bloom.Size = 28
	bloom.Threshold = 1.2

	local cc = ensure("ColorCorrectionEffect", "CP_Color", Lighting) :: ColorCorrectionEffect
	cc.Brightness = 0.02
	cc.Contrast = 0.12
	cc.Saturation = 0.2
	cc.TintColor = Color3.fromRGB(255, 247, 234)

	local rays = ensure("SunRaysEffect", "CP_SunRays", Lighting) :: SunRaysEffect
	rays.Intensity = 0.05
	rays.Spread = 0.6

	local dof = ensure("DepthOfFieldEffect", "CP_Depth", Lighting) :: DepthOfFieldEffect
	dof.FarIntensity = 0.1
	dof.FocusDistance = 90
	dof.InFocusRadius = 190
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

local function pondCenters(): { Vector3 }
	local out = {}
	for i = 1, Config.Map.PlotCount do
		local angle = (i - 0.5) / Config.Map.PlotCount * math.pi * 2
		table.insert(out, Vector3.new(math.cos(angle) * 178, 0, math.sin(angle) * 178))
	end
	return out
end

-- Точка свободна от участков, площади, дорожек и прудов?
local function isFree(pos: Vector3, margin: number): boolean
	local r = Vector3.new(pos.X, 0, pos.Z).Magnitude
	if r < Config.Map.SquareSize / 2 + 6 + margin then
		return false
	end
	local half = Config.Map.PlotSize / 2 + 4 + margin
	for i = 1, Config.Map.PlotCount do
		local cf = plotCFrame(i)
		local lp = cf:PointToObjectSpace(Vector3.new(pos.X, 0, pos.Z))
		-- участок вместе с землёй расширений за задним забором
		if math.abs(lp.X) < half and lp.Z > -half and lp.Z < half + Config.Map.ExpansionDepth then
			return false
		end
		-- дорожка от участка к площади
		if lp.Z < 0 and math.abs(lp.X) < 9 + margin and r < Config.Map.PlotRadius then
			return false
		end
	end
	for _, c in pondCenters() do
		if (Vector3.new(pos.X, 0, pos.Z) - c).Magnitude < 22 + margin then
			return false
		end
	end
	return true
end
Decor.IsFree = isFree

-- Высота земли (только рельеф). nil — если там вода или ничего нет.
local groundParams = RaycastParams.new()
groundParams.FilterType = Enum.RaycastFilterType.Include
groundParams.FilterDescendantsInstances = { Workspace.Terrain }
groundParams.IgnoreWater = false

local function groundAt(x: number, z: number): (Vector3?, Vector3?)
	local hit = Workspace:Raycast(Vector3.new(x, 400, z), Vector3.new(0, -500, 0), groundParams)
	if not hit or hit.Material == Enum.Material.Water then
		return nil, nil
	end
	return hit.Position, hit.Normal
end
Decor.GroundAt = groundAt

local function polar(a: number, r: number): (number, number)
	return math.cos(a) * r, math.sin(a) * r
end

function Decor.BuildTerrain()
	local terrain = Workspace.Terrain
	-- Зелёная долина
	terrain:FillBlock(CFrame.new(0, -6, 0), Vector3.new(1800, 10, 1800), Enum.Material.Grass)

	-- Пологие холмы за лесом
	for _ = 1, 80 do
		local x, z = polar(rng:NextNumber(0, math.pi * 2), rng:NextNumber(300, 600))
		local size = rng:NextNumber(30, 75)
		local mat = if rng:NextNumber() < 0.7 then Enum.Material.Grass else Enum.Material.LeafyGrass
		terrain:FillBall(Vector3.new(x, -size * 0.72, z), size, mat)
	end

	-- Горы на горизонте: травяное подножие, скалы и снежные шапки
	local mountains = 22
	for i = 1, mountains do
		local a = (i + rng:NextNumber(-0.3, 0.3)) / mountains * math.pi * 2
		local x, z = polar(a, rng:NextNumber(640, 760))
		local h = rng:NextNumber(85, 150)
		terrain:FillBall(Vector3.new(x, -h * 0.25, z), h * 0.92, Enum.Material.Grass)
		terrain:FillBall(Vector3.new(x + rng:NextNumber(-12, 12), h * 0.3, z + rng:NextNumber(-12, 12)), h * 0.58, Enum.Material.Rock)
		if h > 105 then
			terrain:FillBall(Vector3.new(x, h * 0.74, z), h * 0.26, Enum.Material.Snow)
		end
	end

	-- Пруды между фермами: песчаный берег, мелководье, камни
	for _, c in pondCenters() do
		terrain:FillCylinder(CFrame.new(c.X, -2, c.Z), 2, 16, Enum.Material.Sand)
		terrain:FillCylinder(CFrame.new(c.X, -2.2, c.Z), 2, 13.5, Enum.Material.Mud)
		terrain:FillCylinder(CFrame.new(c.X, 0, c.Z), 9, 11.5, Enum.Material.Air)
		terrain:FillCylinder(CFrame.new(c.X, -4, c.Z), 4, 11.5, Enum.Material.Water)
		terrain:FillBall(Vector3.new(c.X + 13, -2.5, c.Z + 4), 3.5, Enum.Material.Rock)
		terrain:FillBall(Vector3.new(c.X - 9, -3, c.Z - 11), 2.6, Enum.Material.Rock)
	end

	terrain.WaterColor = Color3.fromRGB(42, 150, 170)
	terrain.WaterTransparency = 0.6
	terrain.WaterReflectance = 0.7
	terrain.WaterWaveSize = 0.1
	terrain.WaterWaveSpeed = 6
	pcall(function()
		terrain.Decoration = true
	end)
	pcall(function()
		terrain.GrassLength = 0.7
	end)
	pcall(function()
		terrain:SetMaterialColor(Enum.Material.Grass, Color3.fromRGB(106, 178, 70))
		terrain:SetMaterialColor(Enum.Material.LeafyGrass, Color3.fromRGB(86, 156, 58))
		terrain:SetMaterialColor(Enum.Material.Sand, Color3.fromRGB(226, 206, 156))
		terrain:SetMaterialColor(Enum.Material.Mud, Color3.fromRGB(110, 86, 62))
		terrain:SetMaterialColor(Enum.Material.Rock, Color3.fromRGB(128, 124, 120))
		terrain:SetMaterialColor(Enum.Material.Snow, Color3.fromRGB(244, 248, 255))
	end)

	local clouds = terrain:FindFirstChildOfClass("Clouds") or Instance.new("Clouds")
	clouds.Cover = 0.55
	clouds.Density = 0.6
	clouds.Color = Color3.fromRGB(255, 252, 248)
	clouds.Parent = terrain
end

-- =====================================================================
-- Деревья
-- =====================================================================
local LEAF_GREENS = {
	Color3.fromRGB(78, 156, 62),
	Color3.fromRGB(96, 170, 64),
	Color3.fromRGB(66, 140, 70),
	Color3.fromRGB(120, 178, 66),
}

-- Круглое лиственное дерево (иногда с яблоками или цветущее).
function Decor.Tree(parent: Instance, base: Vector3, height: number?, apples: boolean?, blossom: boolean?): Model
	local model = Instance.new("Model")
	model.Name = "Tree"
	local h = height or rng:NextNumber(10, 16)
	local bark = vary(Color3.fromRGB(116, 82, 54), 0.05)
	part({
		Name = "Trunk",
		Shape = Enum.PartType.Cylinder,
		Size = Vector3.new(h * 0.62, 1.7, 1.7),
		CFrame = upright(CFrame.new(base + Vector3.new(0, h * 0.31, 0))),
		Color = bark,
		Material = Enum.Material.Wood,
	}, model)
	-- корни-утолщение у земли
	detail({
		Name = "Root",
		Shape = Enum.PartType.Cylinder,
		Size = Vector3.new(0.8, 2.5, 2.5),
		CFrame = upright(CFrame.new(base + Vector3.new(0, 0.3, 0))),
		Color = bark:Lerp(Color3.new(0, 0, 0), 0.1),
		Material = Enum.Material.Wood,
	}, model)
	local leaf = if blossom then vary(Color3.fromRGB(255, 176, 200), 0.04) else vary(LEAF_GREENS[rng:NextInteger(1, #LEAF_GREENS)], 0.05)
	local light = leaf:Lerp(Color3.fromRGB(230, 240, 150), 0.18)
	local dark = leaf:Lerp(Color3.fromRGB(20, 50, 30), 0.25)
	local top = base + Vector3.new(0, h * 0.66, 0)
	local k = h / 13
	-- нижний тёмный ярус, основная крона и светлые макушки
	local blobs = {
		{ Vector3.new(0, -0.6, 0), 7.4, dark },
		{ Vector3.new(2.2, 0.4, 0.8), 5.6, leaf },
		{ Vector3.new(-2, 0.6, -1), 5.8, leaf },
		{ Vector3.new(0.4, 0.2, 2.3), 5.2, leaf },
		{ Vector3.new(-0.6, 2.2, 0.2), 5, light },
		{ Vector3.new(1.4, 2.6, -1.4), 3.8, light },
	}
	for _, b in blobs do
		local off = (b[1] :: Vector3) * k
		local jitter = Vector3.new(rng:NextNumber(-0.5, 0.5), rng:NextNumber(-0.3, 0.3), rng:NextNumber(-0.5, 0.5))
		part({
			Name = "Leaves",
			Shape = Enum.PartType.Ball,
			Size = Vector3.one * (b[2] :: number) * k * rng:NextNumber(0.9, 1.1),
			CFrame = CFrame.new(top + off + jitter),
			Color = b[3] :: Color3,
			Material = Enum.Material.Grass,
			CanCollide = false,
			CanQuery = false,
		}, model)
	end
	if apples then
		for i = 1, 9 do
			local a = i / 9 * math.pi * 2
			detail({
				Name = "Apple",
				Shape = Enum.PartType.Ball,
				Size = Vector3.one * 0.8,
				CFrame = CFrame.new(top + Vector3.new(math.cos(a) * 3.4 * k, rng:NextNumber(-1.6, 1.4), math.sin(a) * 3.4 * k)),
				Color = Color3.fromRGB(222, 38, 44),
				Material = Enum.Material.SmoothPlastic,
			}, model)
		end
	end
	model.Parent = parent
	return model
end

-- Ель: ствол и ярусы-«юбки», сужающиеся кверху.
function Decor.Pine(parent: Instance, base: Vector3, height: number?): Model
	local model = Instance.new("Model")
	model.Name = "Pine"
	local h = height or rng:NextNumber(16, 26)
	part({
		Name = "Trunk",
		Shape = Enum.PartType.Cylinder,
		Size = Vector3.new(h * 0.5, 1.4, 1.4),
		CFrame = upright(CFrame.new(base + Vector3.new(0, h * 0.25, 0))),
		Color = vary(Color3.fromRGB(96, 66, 44), 0.05),
		Material = Enum.Material.Wood,
	}, model)
	local green = vary(Color3.fromRGB(46, 112, 70), 0.05)
	local tiers = 5
	for i = 0, tiers - 1 do
		local f = i / (tiers - 1)
		local radius = (h * 0.34) * (1 - f * 0.78)
		local y = h * 0.22 + f * h * 0.66
		part({
			Name = "Needles",
			Shape = Enum.PartType.Cylinder,
			Size = Vector3.new(h * 0.13, radius * 2, radius * 2),
			CFrame = upright(CFrame.new(base + Vector3.new(0, y, 0)) * CFrame.Angles(0, rng:NextNumber(0, 6.28), 0)),
			Color = green:Lerp(Color3.fromRGB(120, 170, 90), f * 0.25),
			Material = Enum.Material.Grass,
			CanCollide = i == 0,
			CanQuery = false,
		}, model)
	end
	detail({
		Name = "Tip",
		Shape = Enum.PartType.Ball,
		Size = Vector3.one * h * 0.1,
		CFrame = CFrame.new(base + Vector3.new(0, h * 0.95, 0)),
		Color = green:Lerp(Color3.fromRGB(120, 170, 90), 0.3),
		Material = Enum.Material.Grass,
	}, model)
	model.Parent = parent
	return model
end

-- Берёза: белый ствол с тёмными полосками, светлая золотисто-зелёная крона.
function Decor.Birch(parent: Instance, base: Vector3, height: number?): Model
	local model = Instance.new("Model")
	model.Name = "Birch"
	local h = height or rng:NextNumber(14, 20)
	part({
		Name = "Trunk",
		Shape = Enum.PartType.Cylinder,
		Size = Vector3.new(h * 0.75, 1.1, 1.1),
		CFrame = upright(CFrame.new(base + Vector3.new(0, h * 0.375, 0))),
		Color = Color3.fromRGB(236, 232, 222),
		Material = Enum.Material.SmoothPlastic,
	}, model)
	for i = 1, 4 do
		detail({
			Name = "Stripe",
			Size = Vector3.new(1.16, 0.25, 0.5),
			CFrame = CFrame.new(base + Vector3.new(0, h * (0.12 + i * 0.13), 0)) * CFrame.Angles(0, rng:NextNumber(0, 6.28), 0) * CFrame.new(0, 0, 0.35),
			Color = Color3.fromRGB(50, 46, 44),
			Material = Enum.Material.SmoothPlastic,
		}, model)
	end
	local leaf = vary(Color3.fromRGB(150, 196, 74), 0.05)
	local top = base + Vector3.new(0, h * 0.75, 0)
	for i = 1, 4 do
		local off = if i == 1 then Vector3.zero else Vector3.new(rng:NextNumber(-1.8, 1.8), rng:NextNumber(-2.2, 1.5), rng:NextNumber(-1.8, 1.8))
		part({
			Name = "Leaves",
			Shape = Enum.PartType.Ball,
			Size = Vector3.new(4.6, 6, 4.6) * rng:NextNumber(0.85, 1.1),
			CFrame = CFrame.new(top + off),
			Color = if i % 2 == 0 then leaf:Lerp(Color3.fromRGB(240, 220, 90), 0.2) else leaf,
			Material = Enum.Material.Grass,
			CanCollide = false,
			CanQuery = false,
		}, model)
	end
	model.Parent = parent
	return model
end

-- Случайное дерево (для леса и долины).
function Decor.RandomTree(parent: Instance, base: Vector3, pineShare: number?): Model
	local roll = rng:NextNumber()
	local pines = pineShare or 0.3
	if roll < pines then
		return Decor.Pine(parent, base)
	elseif roll < pines + 0.2 then
		return Decor.Birch(parent, base)
	end
	return Decor.Tree(parent, base, nil, false, rng:NextNumber() < 0.06)
end

-- Раньше на карте были пальмы, теперь деревенские деревья.
function Decor.Palm(parent: Instance, base: Vector3, height: number?, _yaw: number?, _lean: number?)
	return Decor.Tree(parent, base, height and height * 0.75 or nil, false)
end

-- =====================================================================
-- Растения и предметы
-- =====================================================================
function Decor.Bush(parent: Instance, pos: Vector3, scale: number?)
	local k = scale or rng:NextNumber(0.8, 1.4)
	local color = vary(Color3.fromRGB(72, 140, 62), 0.07)
	local berries = rng:NextNumber() < 0.25
	for i = 1, 3 do
		local s = rng:NextNumber(2.6, 4.2) * k
		local c = pos + Vector3.new(rng:NextNumber(-1.4, 1.4) * k, s * 0.3 - 0.4, rng:NextNumber(-1.4, 1.4) * k)
		part({
			Name = "Bush",
			Shape = Enum.PartType.Ball,
			Size = Vector3.one * s,
			CFrame = CFrame.new(c),
			Color = i == 2 and color:Lerp(Color3.fromRGB(150, 190, 80), 0.2) or color,
			Material = Enum.Material.Grass,
			CanCollide = false,
			CanQuery = false,
		}, parent)
		if berries and i == 1 then
			for j = 1, 4 do
				local a = j / 4 * math.pi * 2 + rng:NextNumber(-0.4, 0.4)
				detail({
					Name = "Berry",
					Shape = Enum.PartType.Ball,
					Size = Vector3.one * 0.45,
					CFrame = CFrame.new(c + Vector3.new(math.cos(a) * s * 0.47, rng:NextNumber(-0.2, 0.8), math.sin(a) * s * 0.47)),
					Color = Color3.fromRGB(200, 40, 80),
					Material = Enum.Material.SmoothPlastic,
				}, parent)
			end
		end
	end
end

local FLOWER_COLORS = {
	Color3.fromRGB(255, 110, 150),
	Color3.fromRGB(255, 220, 70),
	Color3.fromRGB(250, 250, 250),
	Color3.fromRGB(180, 120, 255),
	Color3.fromRGB(255, 140, 60),
	Color3.fromRGB(110, 170, 255),
}

function Decor.Flowers(parent: Instance, pos: Vector3, count: number?)
	local color = FLOWER_COLORS[rng:NextInteger(1, #FLOWER_COLORS)]
	for _ = 1, count or 6 do
		local p = pos + Vector3.new(rng:NextNumber(-2.2, 2.2), 0, rng:NextNumber(-2.2, 2.2))
		local stem = rng:NextNumber(0.8, 1.3)
		detail({
			Name = "Stem",
			Size = Vector3.new(0.15, stem, 0.15),
			CFrame = CFrame.new(p + Vector3.new(0, stem / 2, 0)),
			Color = Color3.fromRGB(60, 130, 50),
			Material = Enum.Material.SmoothPlastic,
		}, parent)
		detail({
			Name = "Bloom",
			Shape = Enum.PartType.Ball,
			Size = Vector3.new(0.8, 0.45, 0.8),
			CFrame = CFrame.new(p + Vector3.new(0, stem + 0.1, 0)),
			Color = vary(color, 0.04),
			Material = Enum.Material.SmoothPlastic,
		}, parent)
		detail({
			Name = "Center",
			Shape = Enum.PartType.Ball,
			Size = Vector3.one * 0.3,
			CFrame = CFrame.new(p + Vector3.new(0, stem + 0.3, 0)),
			Color = Color3.fromRGB(255, 200, 40),
			Material = Enum.Material.SmoothPlastic,
		}, parent)
	end
end

function Decor.Rock(parent: Instance, pos: Vector3, scale: number?)
	local k = scale or rng:NextNumber(1, 3)
	local color = vary(Color3.fromRGB(140, 134, 126), 0.05)
	local cf = CFrame.new(pos) * CFrame.Angles(rng:NextNumber(-0.3, 0.3), rng:NextNumber(0, 6.28), rng:NextNumber(-0.3, 0.3))
	part({
		Name = "Rock",
		Size = Vector3.new(rng:NextNumber(2, 3.5), rng:NextNumber(1.2, 2.4), rng:NextNumber(2, 3.5)) * k,
		CFrame = cf,
		Color = color,
		Material = Enum.Material.Rock,
	}, parent)
	-- второй камень поменьше и мох сверху
	part({
		Name = "Rock",
		Size = Vector3.new(rng:NextNumber(1.2, 2), rng:NextNumber(0.8, 1.6), rng:NextNumber(1.2, 2)) * k,
		CFrame = cf * CFrame.new(1.4 * k, -0.2 * k, 0.8 * k) * CFrame.Angles(0, 0.7, 0.2),
		Color = color:Lerp(Color3.new(1, 1, 1), 0.08),
		Material = Enum.Material.Rock,
	}, parent)
	if k > 1.6 then
		detail({
			Name = "Moss",
			Size = Vector3.new(1.6, 0.3, 1.4) * k,
			CFrame = cf * CFrame.new(-0.2 * k, 0.55 * k, 0),
			Color = Color3.fromRGB(90, 140, 60),
			Material = Enum.Material.Grass,
		}, parent)
	end
end

-- Фонарный столб с подвесным фонарём. Свет включается вечером (тег CP_Lamp).
-- Имя Torch оставлено, чтобы старые украшения («Фонарики») строились по-новому.
function Decor.Torch(parent: Instance, pos: Vector3, height: number?)
	local h = (height or 7) + 1.5
	local model = Instance.new("Model")
	model.Name = "Lamp"
	local wood = Color3.fromRGB(70, 50, 36)
	local iron = Color3.fromRGB(44, 42, 40)
	part({ Name = "Base", Size = Vector3.new(1.8, 0.8, 1.8), CFrame = CFrame.new(pos + Vector3.new(0, 0.4, 0)), Color = Color3.fromRGB(140, 136, 128), Material = Enum.Material.Cobblestone }, model)
	part({ Name = "Post", Size = Vector3.new(0.7, h, 0.7), CFrame = CFrame.new(pos + Vector3.new(0, 0.8 + h / 2, 0)), Color = wood, Material = Enum.Material.Wood }, model)
	local yaw = CFrame.Angles(0, rng:NextNumber(0, 6.28), 0)
	local top = CFrame.new(pos + Vector3.new(0, 0.8 + h, 0)) * yaw
	detail({ Name = "Arm", Size = Vector3.new(0.35, 0.35, 2.4), CFrame = top * CFrame.new(0, -0.2, -1), Color = iron, Material = Enum.Material.Metal }, model)
	detail({ Name = "Cap", Size = Vector3.new(0.9, 0.9, 0.9), CFrame = top * CFrame.new(0, 0.25, 0), Color = iron, Material = Enum.Material.Metal }, model)
	local hang = top * CFrame.new(0, -0.2, -2)
	detail({ Name = "Chain", Size = Vector3.new(0.12, 0.6, 0.12), CFrame = hang * CFrame.new(0, -0.3, 0), Color = iron, Material = Enum.Material.Metal }, model)
	detail({ ClassName = "WedgePart", Name = "Roof", Size = Vector3.new(1.4, 0.5, 0.7), CFrame = hang * CFrame.new(0, -0.8, -0.35), Color = iron, Material = Enum.Material.Metal }, model)
	detail({ ClassName = "WedgePart", Name = "Roof", Size = Vector3.new(1.4, 0.5, 0.7), CFrame = hang * CFrame.new(0, -0.8, 0.35) * CFrame.Angles(0, math.pi, 0), Color = iron, Material = Enum.Material.Metal }, model)
	local glass = detail({
		Name = "Glass",
		Size = Vector3.new(0.95, 1.2, 0.95),
		CFrame = hang * CFrame.new(0, -1.7, 0),
		Color = Color3.fromRGB(255, 214, 140),
		Material = Enum.Material.Glass,
		Transparency = 0.25,
	}, model)
	detail({ Name = "Bottom", Size = Vector3.new(1.1, 0.25, 1.1), CFrame = hang * CFrame.new(0, -2.4, 0), Color = iron, Material = Enum.Material.Metal }, model)
	local light = Instance.new("PointLight")
	light.Color = Color3.fromRGB(255, 186, 110)
	light.Range = 18
	light.Brightness = 1.4
	light.Shadows = false
	light.Enabled = false
	light.Parent = glass
	CollectionService:AddTag(glass, Decor.LampTag)
	model.Parent = parent
	return model
end

function Decor.HayBale(parent: Instance, cf: CFrame)
	local bale = part({
		Name = "HayBale",
		Shape = Enum.PartType.Cylinder,
		Size = Vector3.new(3.4, 3, 3),
		CFrame = cf * CFrame.new(0, 1.5, 0),
		Color = Color3.fromRGB(226, 194, 100),
		Material = Enum.Material.Grass,
	}, parent)
	for _, x in { -0.9, 0.9 } do
		detail({
			Name = "Band",
			Shape = Enum.PartType.Cylinder,
			Size = Vector3.new(0.2, 3.08, 3.08),
			CFrame = bale.CFrame * CFrame.new(x, 0, 0),
			Color = Color3.fromRGB(170, 120, 60),
			Material = Enum.Material.Fabric,
		}, parent)
	end
end

-- Деревянный забор (от a до b на земле).
function Decor.Wall(parent: Instance, a: Vector3, b: Vector3)
	local length = (b - a).Magnitude
	local mid = (a + b) / 2
	local cf = CFrame.lookAt(mid, b)
	local wood = Color3.fromRGB(240, 232, 214)
	for _, y in { 1.2, 2.6 } do
		part({ Name = "Rail", Size = Vector3.new(0.3, 0.5, length), CFrame = cf * CFrame.new(0, y, 0), Color = wood, Material = Enum.Material.WoodPlanks }, parent)
	end
	local posts = math.max(1, math.floor(length / 5))
	for i = 0, posts do
		local p = a:Lerp(b, i / posts)
		local postCF = CFrame.lookAt(p, b)
		part({ Name = "Post", Size = Vector3.new(0.6, 3.6, 0.6), CFrame = postCF * CFrame.new(0, 1.8, 0), Color = wood:Lerp(Color3.new(0, 0, 0), 0.08), Material = Enum.Material.Wood }, parent)
		detail({ Name = "PostCap", Size = Vector3.new(0.75, 0.25, 0.75), CFrame = postCF * CFrame.new(0, 3.7, 0), Color = Color3.fromRGB(196, 72, 56), Material = Enum.Material.WoodPlanks }, parent)
	end
end

-- Флаг на шесте.
function Decor.Banner(parent: Instance, pos: Vector3, facing: Vector3, color: Color3)
	part({
		Name = "Pole",
		Shape = Enum.PartType.Cylinder,
		Size = Vector3.new(16, 0.6, 0.6),
		CFrame = upright(CFrame.new(pos + Vector3.new(0, 8, 0))),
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

-- Гирлянда лампочек между двумя точками с провисанием.
local BULB_COLORS = {
	Color3.fromRGB(255, 120, 110),
	Color3.fromRGB(255, 214, 100),
	Color3.fromRGB(130, 220, 140),
	Color3.fromRGB(120, 190, 255),
	Color3.fromRGB(255, 160, 230),
}
function Decor.StringLights(parent: Instance, a: Vector3, b: Vector3, bulbs: number, sag: number)
	local function at(t: number): Vector3
		return a:Lerp(b, t) - Vector3.new(0, sag * 4 * t * (1 - t), 0)
	end
	local segments = bulbs + 1
	for i = 0, segments - 1 do
		local p0, p1 = at(i / segments), at((i + 1) / segments)
		detail({
			Name = "Wire",
			Size = Vector3.new(0.08, 0.08, (p1 - p0).Magnitude),
			CFrame = CFrame.lookAt((p0 + p1) / 2, p1),
			Color = Color3.fromRGB(40, 36, 34),
			Material = Enum.Material.SmoothPlastic,
		}, parent)
	end
	for i = 1, bulbs do
		local bulb = detail({
			Name = "Bulb",
			Shape = Enum.PartType.Ball,
			Size = Vector3.new(0.5, 0.65, 0.5),
			CFrame = CFrame.new(at(i / segments) - Vector3.new(0, 0.35, 0)),
			Color = BULB_COLORS[(i - 1) % #BULB_COLORS + 1],
			Material = Enum.Material.SmoothPlastic,
		}, parent)
		CollectionService:AddTag(bulb, Decor.BulbTag)
	end
end

-- Утка, плавающая по кругу (анимирует клиент по тегу CP_Swim).
function Decor.Duck(parent: Instance, center: Vector3, radius: number, speed: number, phase: number, color: Color3?)
	local model = Instance.new("Model")
	model.Name = "Duck"
	local body = color or Color3.fromRGB(250, 250, 245)
	local root = detail({ Name = "Body", Shape = Enum.PartType.Ball, Size = Vector3.new(1.3, 1, 1.9), CFrame = CFrame.new(center), Color = body, Material = Enum.Material.SmoothPlastic }, model)
	detail({ Name = "Head", Shape = Enum.PartType.Ball, Size = Vector3.one * 0.8, CFrame = CFrame.new(center + Vector3.new(0, 0.75, -0.75)), Color = if color then Color3.fromRGB(40, 110, 60) else body, Material = Enum.Material.SmoothPlastic }, model)
	detail({ Name = "Beak", Size = Vector3.new(0.35, 0.15, 0.45), CFrame = CFrame.new(center + Vector3.new(0, 0.7, -1.25)), Color = Color3.fromRGB(255, 160, 40), Material = Enum.Material.SmoothPlastic }, model)
	detail({ Name = "Tail", ClassName = "WedgePart", Size = Vector3.new(0.6, 0.45, 0.5), CFrame = CFrame.new(center + Vector3.new(0, 0.35, 1)), Color = body, Material = Enum.Material.SmoothPlastic }, model)
	model.PrimaryPart = root
	model:SetAttribute("SwimCenter", center)
	model:SetAttribute("SwimRadius", radius)
	model:SetAttribute("SwimSpeed", speed)
	model:SetAttribute("SwimPhase", phase)
	CollectionService:AddTag(model, Decor.SwimTag)
	model.Parent = parent
	return model
end

-- Пруд: кувшинки, камыши, мостки и утки.
local function decoratePond(folder: Instance, c: Vector3)
	local waterY = -2
	for _ = 1, 7 do
		local a = rng:NextNumber(0, math.pi * 2)
		local r = rng:NextNumber(2, 9)
		local p = Vector3.new(c.X + math.cos(a) * r, waterY + 0.05, c.Z + math.sin(a) * r)
		local s = rng:NextNumber(1.6, 2.6)
		detail({
			Name = "LilyPad",
			Shape = Enum.PartType.Cylinder,
			Size = Vector3.new(0.1, s, s),
			CFrame = upright(CFrame.new(p)),
			Color = vary(Color3.fromRGB(70, 150, 70), 0.05),
			Material = Enum.Material.SmoothPlastic,
		}, folder)
		if rng:NextNumber() < 0.4 then
			detail({ Name = "Lotus", Shape = Enum.PartType.Ball, Size = Vector3.new(0.7, 0.5, 0.7), CFrame = CFrame.new(p + Vector3.new(0.2, 0.25, 0.1)), Color = Color3.fromRGB(255, 180, 210), Material = Enum.Material.SmoothPlastic }, folder)
		end
	end
	-- камыши у берега
	for _ = 1, 4 do
		local a = rng:NextNumber(0, math.pi * 2)
		local base = Vector3.new(c.X + math.cos(a) * 11, waterY, c.Z + math.sin(a) * 11)
		for _ = 1, 5 do
			local h = rng:NextNumber(2.5, 4)
			local p = base + Vector3.new(rng:NextNumber(-1, 1), h / 2, rng:NextNumber(-1, 1))
			detail({ Name = "Reed", Size = Vector3.new(0.15, h, 0.15), CFrame = CFrame.new(p) * CFrame.Angles(rng:NextNumber(-0.15, 0.15), 0, rng:NextNumber(-0.15, 0.15)), Color = Color3.fromRGB(90, 140, 60), Material = Enum.Material.SmoothPlastic }, folder)
			if rng:NextNumber() < 0.5 then
				detail({ Name = "Cattail", Size = Vector3.new(0.35, 0.9, 0.35), CFrame = CFrame.new(p + Vector3.new(0, h / 2, 0)), Color = Color3.fromRGB(110, 70, 40), Material = Enum.Material.Fabric }, folder)
			end
		end
	end
	-- мостки
	local outward = Vector3.new(c.X, 0, c.Z).Unit
	local dockCF = CFrame.lookAt(c + outward * 13, c) * CFrame.new(0, waterY + 0.7, -3)
	local plank = Color3.fromRGB(150, 108, 70)
	part({ Name = "Dock", Size = Vector3.new(3.6, 0.35, 8), CFrame = dockCF, Color = plank, Material = Enum.Material.WoodPlanks }, folder)
	for _, x in { -1.6, 1.6 } do
		for _, z in { -3.6, 0, 3.6 } do
			detail({ Name = "Pile", Size = Vector3.new(0.45, 2.6, 0.45), CFrame = dockCF * CFrame.new(x, -1.1, z), Color = plank:Lerp(Color3.new(0, 0, 0), 0.3), Material = Enum.Material.Wood }, folder)
		end
	end
	-- утки
	local ducks = rng:NextInteger(1, 3)
	for i = 1, ducks do
		local drake = i == 1 and rng:NextNumber() < 0.5
		Decor.Duck(folder, Vector3.new(c.X, waterY + 0.25, c.Z), rng:NextNumber(4, 7.5), rng:NextNumber(0.12, 0.22) * (if i % 2 == 0 then -1 else 1), rng:NextNumber(0, 6.28), if drake then Color3.fromRGB(150, 120, 90) else nil)
	end
end

-- =====================================================================
-- Сборка окружения
-- =====================================================================
function Decor.BuildEnvironment(map: Model)
	local folder = Instance.new("Folder")
	folder.Name = "Decor"
	folder.Parent = map

	-- Пруды: деревья, кусты, кувшинки, утки
	local ponds = Instance.new("Folder")
	ponds.Name = "Ponds"
	ponds.Parent = folder
	for _, c in pondCenters() do
		for i = 1, 3 do
			local a = i / 3 * math.pi * 2 + rng:NextNumber(-0.3, 0.3)
			local p = c + Vector3.new(math.cos(a) * 18, -1, math.sin(a) * 18)
			if i == 2 then
				Decor.Birch(ponds, p)
			else
				Decor.Tree(ponds, p, rng:NextNumber(12, 15))
			end
		end
		Decor.Flowers(ponds, c + Vector3.new(-15, -1, -6), 8)
		Decor.Flowers(ponds, c + Vector3.new(6, -1, 15), 6)
		Decor.Bush(ponds, c + Vector3.new(10, -1, -13))
		decoratePond(ponds, c)
	end

	-- Фонари вдоль дорожек
	local lamps = Instance.new("Folder")
	lamps.Name = "Lamps"
	lamps.Parent = folder
	for i = 1, Config.Map.PlotCount do
		local cf = plotCFrame(i)
		local dir = cf.LookVector
		local right = cf.RightVector
		for _, dist in { 62, 92 } do
			local base = cf.Position + dir * dist
			local center = Vector3.new(base.X, 0, base.Z)
			for _, side in { -1, 1 } do
				Decor.Torch(lamps, center + right * side * 9 + Vector3.new(0, -0.6, 0), 6)
			end
		end
	end

	-- Площадь: деревья, флаги и гирлянды от памятника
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
			Decor.Tree(square, Vector3.new(math.cos(a) * 60, 0.5, math.sin(a) * 60), rng:NextNumber(12, 15), false, i % 2 == 0)
		end
		local mid = (i - 0.5) / Config.Map.PlotCount * math.pi * 2
		local p = Vector3.new(math.cos(mid) * 63, 0.5, math.sin(mid) * 63)
		Decor.Banner(square, p, Vector3.new(math.cos(mid), 0, math.sin(mid)), bannerColors[i] or bannerColors[1])
	end
	local strands = Config.Map.PlotCount * 2
	for i = 1, strands do
		local a = (i - 0.5) / strands * math.pi * 2
		local postPos = Vector3.new(math.cos(a) * 40, 0.5, math.sin(a) * 40)
		Decor.Torch(square, postPos, 6)
		local from = Vector3.new(math.cos(a) * 1.6, 14.5, math.sin(a) * 1.6)
		Decor.StringLights(square, from, postPos + Vector3.new(0, 8.2, 0), 9, 2.2)
	end

	-- Лес вокруг долины и деревья на холмах
	local forest = Instance.new("Folder")
	forest.Name = "Forest"
	forest.Parent = folder
	local planted = 0
	local tries = 0
	while planted < 260 and tries < 3000 do
		tries += 1
		local a = rng:NextNumber(0, math.pi * 2)
		local r = 262 + (rng:NextNumber() ^ 1.6) * 330
		local x, z = polar(a, r)
		if isFree(Vector3.new(x, 0, z), 6) then
			local hit, normal = groundAt(x, z)
			if hit and normal and normal.Y > 0.82 then
				planted += 1
				Decor.RandomTree(forest, hit - Vector3.new(0, 0.4, 0), if r > 380 then 0.55 else 0.3)
				if rng:NextNumber() < 0.25 then
					Decor.Bush(forest, hit + Vector3.new(rng:NextNumber(-5, 5), -0.6, rng:NextNumber(-5, 5)))
				end
			end
		end
	end

	-- Случайная растительность в долине
	local nature = Instance.new("Folder")
	nature.Name = "Nature"
	nature.Parent = folder
	local placed = 0
	tries = 0
	while placed < 150 and tries < 2500 do
		tries += 1
		local a = rng:NextNumber(0, math.pi * 2)
		local r = rng:NextNumber(72, 285)
		local pos = Vector3.new(math.cos(a) * r, -1, math.sin(a) * r)
		local hit = if isFree(pos, 2) then groundAt(pos.X, pos.Z) else nil
		if hit then
			pos = hit
			placed += 1
			local roll = rng:NextNumber()
			if roll < 0.34 then
				Decor.Bush(nature, pos)
			elseif roll < 0.68 then
				Decor.Flowers(nature, pos, rng:NextInteger(4, 8))
			elseif roll < 0.84 then
				Decor.Rock(nature, pos + Vector3.new(0, 0.2, 0))
			else
				Decor.RandomTree(nature, pos, 0.15)
			end
		end
	end
	-- Валуны на холмах
	for _ = 1, 45 do
		local x, z = polar(rng:NextNumber(0, math.pi * 2), rng:NextNumber(300, 560))
		local hit = groundAt(x, z)
		if hit then
			Decor.Rock(nature, hit, rng:NextNumber(2, 4.5))
		end
	end
end

-- Постоянный декор участка: забор, деревья, цветы, сено, фонари у входа.
function Decor.DecoratePlot(plot: Model, cf: CFrame)
	local folder = Instance.new("Folder")
	folder.Name = "PlotDecor"
	folder.Parent = plot
	local half = Config.Map.PlotSize / 2
	local function w(x: number, z: number): Vector3
		return (cf * CFrame.new(x, 0, z)).Position
	end
	-- Забор по периметру, вход спереди открыт
	-- задний забор с калиткой к расширениям
	Decor.Wall(folder, w(-half + 1, half - 1), w(-5, half - 1))
	Decor.Wall(folder, w(5, half - 1), w(half - 1, half - 1))
	Decor.Wall(folder, w(-half + 1, -half + 1), w(-half + 1, half - 1))
	Decor.Wall(folder, w(half - 1, -half + 1), w(half - 1, half - 1))
	-- слева от ворот в заборе стоит стенд с расписными яйцами (x от -22.5 до -11.5)
	Decor.Wall(folder, w(-half + 1, -half + 1), w(-23, -half + 1))
	Decor.Wall(folder, w(9, -half + 1), w(half - 1, -half + 1))
	-- Фонари у ворот
	Decor.Torch(folder, w(-10.5, -half - 1.5) - Vector3.new(0, 0.6, 0), 6)
	Decor.Torch(folder, w(10.5, -half - 1.5) - Vector3.new(0, 0.6, 0), 6)
	-- Деревья по углам и сено
	Decor.Tree(folder, w(-50, -50), 12)
	Decor.Tree(folder, w(50, -32), 13)
	Decor.Birch(folder, w(-50, 28), 15)
	Decor.Pine(folder, w(50, 8), 16)
	Decor.HayBale(folder, cf * CFrame.new(40, 0, 14) * CFrame.Angles(0, math.rad(20), 0))
	Decor.HayBale(folder, cf * CFrame.new(43, 0, 16) * CFrame.Angles(0, math.rad(-35), 0))
	Decor.HayBale(folder, cf * CFrame.new(41.5, 3, 15) * CFrame.Angles(0, math.rad(80), 0))
	Decor.Flowers(folder, w(-12, -50), 6)
	Decor.Flowers(folder, w(12, -50), 6)
	Decor.Bush(folder, w(-50, -14))
	Decor.Bush(folder, w(52, 42))
end

-- =====================================================================
-- Украшения, которые игрок покупает (за монеты или эксклюзивные)
-- =====================================================================
local DECOR_BUILDERS: { [string]: (folder: Instance, cf: CFrame) -> () } = {
	Flowerbed = function(folder, cf)
		local base = cf * CFrame.new(10, 0, -47)
		part({ Shape = Enum.PartType.Cylinder, Size = Vector3.new(0.8, 7, 7), CFrame = base * CFrame.new(0, 0.4, 0) * CFrame.Angles(0, 0, math.rad(90)), Color = Color3.fromRGB(110, 80, 50), Material = Enum.Material.Ground }, folder)
		Decor.Flowers(folder, (base * CFrame.new(0, 0.6, 0)).Position, 14)
		local base2 = cf * CFrame.new(-10, 0, -47)
		part({ Shape = Enum.PartType.Cylinder, Size = Vector3.new(0.8, 7, 7), CFrame = base2 * CFrame.new(0, 0.4, 0) * CFrame.Angles(0, 0, math.rad(90)), Color = Color3.fromRGB(110, 80, 50), Material = Enum.Material.Ground }, folder)
		Decor.Flowers(folder, (base2 * CFrame.new(0, 0.6, 0)).Position, 14)
	end,
	Scarecrow = function(folder, cf)
		local base = cf * CFrame.new(50, 0, -12)
		part({ Size = Vector3.new(0.6, 8, 0.6), CFrame = base * CFrame.new(0, 4, 0), Color = Color3.fromRGB(120, 85, 50), Material = Enum.Material.Wood }, folder)
		part({ Size = Vector3.new(6, 0.5, 0.5), CFrame = base * CFrame.new(0, 5.8, 0), Color = Color3.fromRGB(120, 85, 50), Material = Enum.Material.Wood }, folder)
		part({ Size = Vector3.new(2.6, 3, 1.4), CFrame = base * CFrame.new(0, 5, 0), Color = Color3.fromRGB(190, 70, 60), Material = Enum.Material.Fabric }, folder)
		part({ Shape = Enum.PartType.Ball, Size = Vector3.one * 2, CFrame = base * CFrame.new(0, 7.6, 0), Color = Color3.fromRGB(240, 200, 120), Material = Enum.Material.Fabric }, folder)
		part({ Shape = Enum.PartType.Cylinder, Size = Vector3.new(0.2, 3.6, 3.6), CFrame = base * CFrame.new(0, 8.4, 0) * CFrame.Angles(0, 0, math.rad(90)), Color = Color3.fromRGB(200, 170, 90), Material = Enum.Material.Fabric }, folder)
		part({ Shape = Enum.PartType.Cylinder, Size = Vector3.new(1.2, 1.6, 1.6), CFrame = base * CFrame.new(0, 9, 0) * CFrame.Angles(0, 0, math.rad(90)), Color = Color3.fromRGB(200, 170, 90), Material = Enum.Material.Fabric }, folder)
	end,
	Lanterns = function(folder, cf)
		for _, z in { -44, -28, -12, 4, 20 } do
			for _, x in { -6, 6 } do
				Decor.Torch(folder, (cf * CFrame.new(x, 0, z)).Position, 5)
			end
		end
	end,
	Bench = function(folder, cf)
		local base = cf * CFrame.new(-9, 0, 2) * CFrame.Angles(0, math.rad(-90), 0)
		local wood = Color3.fromRGB(150, 100, 60)
		part({ Size = Vector3.new(6, 0.4, 2), CFrame = base * CFrame.new(0, 1.6, 0), Color = wood, Material = Enum.Material.WoodPlanks }, folder)
		part({ Size = Vector3.new(6, 1.6, 0.3), CFrame = base * CFrame.new(0, 2.6, 0.9), Color = wood, Material = Enum.Material.WoodPlanks }, folder)
		for _, x in { -2.6, 2.6 } do
			part({ Size = Vector3.new(0.4, 1.6, 1.8), CFrame = base * CFrame.new(x, 0.8, 0), Color = Color3.fromRGB(60, 60, 60), Material = Enum.Material.Metal }, folder)
		end
	end,
	AppleTree = function(folder, cf)
		Decor.Tree(folder, (cf * CFrame.new(10, 0, 26)).Position, 13, true)
	end,
	Windmill = function(folder, cf)
		local base = cf * CFrame.new(48, 0, 26)
		part({ Shape = Enum.PartType.Cylinder, Size = Vector3.new(16, 7, 7), CFrame = base * CFrame.new(0, 8, 0) * CFrame.Angles(0, 0, math.rad(90)), Color = Color3.fromRGB(235, 225, 205), Material = Enum.Material.Plaster }, folder)
		part({ ClassName = "WedgePart", Size = Vector3.new(8, 4, 4), CFrame = base * CFrame.new(0, 18, 2), Color = Color3.fromRGB(170, 70, 55), Material = Enum.Material.WoodPlanks }, folder)
		part({ ClassName = "WedgePart", Size = Vector3.new(8, 4, 4), CFrame = base * CFrame.new(0, 18, -2) * CFrame.Angles(0, math.pi, 0), Color = Color3.fromRGB(170, 70, 55), Material = Enum.Material.WoodPlanks }, folder)
		local hubCF = base * CFrame.new(0, 15, -4.2)
		local blades = Instance.new("Model")
		blades.Name = "Blades"
		local hub = part({ Shape = Enum.PartType.Cylinder, Size = Vector3.new(1, 1.6, 1.6), CFrame = hubCF * CFrame.Angles(0, math.rad(90), 0), Color = Color3.fromRGB(90, 60, 40), Material = Enum.Material.Wood, CanCollide = false }, blades)
		blades.PrimaryPart = hub
		hub.PivotOffset = CFrame.Angles(0, math.rad(-90), 0)
		for i = 0, 3 do
			part({ Size = Vector3.new(1.4, 9, 0.2), CFrame = hubCF * CFrame.Angles(0, 0, i * math.pi / 2) * CFrame.new(0, 5, -0.3), Color = Color3.fromRGB(245, 240, 225), Material = Enum.Material.Fabric, CanCollide = false }, blades)
		end
		blades:SetAttribute("SpinHome", hubCF)
		blades:SetAttribute("SpinSpeed", 0.8)
		blades:AddTag("CP_Spin")
		blades.Parent = folder
	end,
	Pond = function(folder, cf)
		local base = cf * CFrame.new(47, 0, -46)
		part({ Shape = Enum.PartType.Cylinder, Size = Vector3.new(0.6, 12, 12), CFrame = base * CFrame.new(0, 0.1, 0) * CFrame.Angles(0, 0, math.rad(90)), Color = Color3.fromRGB(140, 120, 90), Material = Enum.Material.Slate }, folder)
		part({ Shape = Enum.PartType.Cylinder, Size = Vector3.new(0.3, 10, 10), CFrame = base * CFrame.new(0, 0.3, 0) * CFrame.Angles(0, 0, math.rad(90)), Color = Color3.fromRGB(70, 160, 220), Material = Enum.Material.Glass, Transparency = 0.2, CanCollide = false }, folder)
		for i, offset in { Vector3.new(-2, 0, 1), Vector3.new(2.5, 0, -1.5) } do
			local d = base * CFrame.new(offset) * CFrame.Angles(0, i * 1.7, 0)
			part({ Shape = Enum.PartType.Ball, Size = Vector3.new(1.4, 1.4, 1.4), CFrame = d * CFrame.new(0, 0.9, 0), Color = Color3.new(1, 1, 1), CanCollide = false }, folder)
			part({ Shape = Enum.PartType.Ball, Size = Vector3.one * 0.8, CFrame = d * CFrame.new(0, 1.6, -0.6), Color = Color3.fromRGB(60, 130, 70), CanCollide = false }, folder)
			part({ Size = Vector3.new(0.3, 0.2, 0.5), CFrame = d * CFrame.new(0, 1.5, -1.1), Color = Color3.fromRGB(255, 170, 40), CanCollide = false }, folder)
		end
	end,
	Gazebo = function(folder, cf)
		local base = cf * CFrame.new(-45, 0, -45)
		local white = Color3.fromRGB(245, 242, 235)
		part({ Shape = Enum.PartType.Cylinder, Size = Vector3.new(0.8, 11, 11), CFrame = base * CFrame.new(0, 0.4, 0) * CFrame.Angles(0, 0, math.rad(90)), Color = Color3.fromRGB(200, 190, 175), Material = Enum.Material.Marble }, folder)
		for i = 0, 5 do
			local a = i / 6 * math.pi * 2
			part({ Size = Vector3.new(0.6, 7, 0.6), CFrame = base * CFrame.new(math.cos(a) * 4.6, 4.3, math.sin(a) * 4.6), Color = white, Material = Enum.Material.Wood }, folder)
		end
		part({ Shape = Enum.PartType.Cylinder, Size = Vector3.new(0.6, 12, 12), CFrame = base * CFrame.new(0, 8, 0) * CFrame.Angles(0, 0, math.rad(90)), Color = Color3.fromRGB(80, 140, 110), Material = Enum.Material.Slate }, folder)
		part({ Shape = Enum.PartType.Ball, Size = Vector3.new(9, 4, 9), CFrame = base * CFrame.new(0, 8.6, 0), Color = Color3.fromRGB(80, 140, 110), Material = Enum.Material.Slate }, folder)
		for i = 0, 11 do
			local a = i / 12 * math.pi * 2
			local bulb = part({ Shape = Enum.PartType.Ball, Size = Vector3.one * 0.5, CFrame = base * CFrame.new(math.cos(a) * 5.8, 7.4, math.sin(a) * 5.8), Color = Color3.fromRGB(255, 220, 140), Material = Enum.Material.Neon, CanCollide = false }, folder)
			if i % 4 == 0 then
				local light = Instance.new("PointLight")
				light.Color = Color3.fromRGB(255, 210, 140)
				light.Range = 10
				light.Parent = bulb
			end
		end
	end,
	Fountain = function(folder, cf)
		local base = cf * CFrame.new(-11, 0, 18)
		part({ Shape = Enum.PartType.Cylinder, Size = Vector3.new(1.6, 8, 8), CFrame = base * CFrame.new(0, 0.8, 0) * CFrame.Angles(0, 0, math.rad(90)), Color = Color3.fromRGB(230, 226, 220), Material = Enum.Material.Marble }, folder)
		part({ Shape = Enum.PartType.Cylinder, Size = Vector3.new(0.3, 6.8, 6.8), CFrame = base * CFrame.new(0, 1.6, 0) * CFrame.Angles(0, 0, math.rad(90)), Color = Color3.fromRGB(80, 170, 230), Material = Enum.Material.Glass, Transparency = 0.25, CanCollide = false }, folder)
		local pillar = part({ Size = Vector3.new(1, 4, 1), CFrame = base * CFrame.new(0, 3, 0), Color = Color3.fromRGB(230, 226, 220), Material = Enum.Material.Marble }, folder)
		local spray = Instance.new("ParticleEmitter")
		spray.Texture = SMOKE
		spray.EmissionDirection = Enum.NormalId.Top
		spray.Rate = 40
		spray.Lifetime = NumberRange.new(0.8, 1.1)
		spray.Speed = NumberRange.new(9, 11)
		spray.SpreadAngle = Vector2.new(12, 12)
		spray.Acceleration = Vector3.new(0, -30, 0)
		spray.Color = ColorSequence.new(Color3.fromRGB(200, 240, 255))
		spray.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.4), NumberSequenceKeypoint.new(1, 1) })
		spray.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.4), NumberSequenceKeypoint.new(1, 1) })
		spray.Parent = pillar
	end,
	Balloon = function(folder, cf)
		local base = cf * CFrame.new(-30, 0, 6)
		local model = Instance.new("Model")
		model.Name = "Balloon"
		local colors = { Color3.fromRGB(240, 70, 70), Color3.fromRGB(255, 210, 60), Color3.fromRGB(70, 150, 240) }
		for i = 0, 5 do
			part({ Shape = Enum.PartType.Ball, Size = Vector3.new(12, 14, 12) * (1 - i * 0.002), CFrame = base * CFrame.new(0, 34, 0) * CFrame.Angles(0, i * math.pi / 6, 0), Color = colors[i % 3 + 1], Material = Enum.Material.Fabric, CanCollide = false, Transparency = i > 0 and 0.02 or 0 }, model)
		end
		part({ Size = Vector3.new(3, 2.4, 3), CFrame = base * CFrame.new(0, 23, 0), Color = Color3.fromRGB(140, 96, 56), Material = Enum.Material.WoodPlanks, CanCollide = false }, model)
		for _, x in { -1.2, 1.2 } do
			for _, z in { -1.2, 1.2 } do
				part({ Size = Vector3.new(0.12, 5, 0.12), CFrame = base * CFrame.new(x, 26.6, z), Color = Color3.fromRGB(80, 60, 40), CanCollide = false }, model)
			end
		end
		model.Parent = folder
	end,
}

-- Статуя курицы на постаменте (камень или золото).
local function chickenStatue(folder: Instance, base: CFrame, gold: boolean)
	local stone = if gold then Color3.fromRGB(255, 200, 60) else Color3.fromRGB(200, 196, 188)
	local mat = if gold then Enum.Material.Foil else Enum.Material.Marble
	part({ Size = Vector3.new(6, 1, 6), CFrame = base * CFrame.new(0, 0.5, 0), Color = Color3.fromRGB(150, 146, 140), Material = Enum.Material.Cobblestone }, folder)
	part({ Size = Vector3.new(4.4, 3, 4.4), CFrame = base * CFrame.new(0, 2.5, 0), Color = Color3.fromRGB(225, 220, 210), Material = Enum.Material.Marble }, folder)
	local top = base * CFrame.new(0, 4, 0)
	part({ Shape = Enum.PartType.Ball, Size = Vector3.new(3.6, 3.2, 4.4), CFrame = top * CFrame.new(0, 1.7, 0), Color = stone, Material = mat }, folder)
	part({ Shape = Enum.PartType.Ball, Size = Vector3.one * 2.2, CFrame = top * CFrame.new(0, 3.9, -1.5), Color = stone, Material = mat }, folder)
	part({ ClassName = "WedgePart", Size = Vector3.new(0.6, 0.7, 0.8), CFrame = top * CFrame.new(0, 3.8, -2.9) * CFrame.Angles(math.rad(-90), 0, 0), Color = stone, Material = mat }, folder)
	part({ Size = Vector3.new(0.5, 1, 1.4), CFrame = top * CFrame.new(0, 5.2, -1.4), Color = stone, Material = mat }, folder)
	part({ ClassName = "WedgePart", Size = Vector3.new(1.4, 2, 1.6), CFrame = top * CFrame.new(0, 3.2, 2.2), Color = stone, Material = mat }, folder)
	if gold then
		local sparkle = Instance.new("ParticleEmitter")
		sparkle.Texture = SPARKLE
		sparkle.Rate = 6
		sparkle.Lifetime = NumberRange.new(1, 1.6)
		sparkle.Speed = NumberRange.new(0.5, 1.5)
		sparkle.SpreadAngle = Vector2.new(180, 180)
		sparkle.Color = ColorSequence.new(Color3.fromRGB(255, 230, 120))
		sparkle.Size = NumberSequence.new(0.5)
		sparkle.Parent = folder:FindFirstChildWhichIsA("BasePart", false) or folder
		local light = Instance.new("PointLight")
		light.Color = Color3.fromRGB(255, 210, 110)
		light.Range = 12
		light.Brightness = 1.2
		light.Parent = sparkle.Parent
	end
end

local function giftBox(folder: Instance, cf: CFrame, size: number, color: Color3)
	part({ Size = Vector3.one * size, CFrame = cf * CFrame.new(0, size / 2, 0), Color = color, Material = Enum.Material.SmoothPlastic }, folder)
	detail({ Size = Vector3.new(size + 0.05, size + 0.05, size * 0.18), CFrame = cf * CFrame.new(0, size / 2, 0), Color = Color3.fromRGB(255, 230, 120) }, folder)
	detail({ Size = Vector3.new(size * 0.18, size + 0.05, size + 0.05), CFrame = cf * CFrame.new(0, size / 2, 0), Color = Color3.fromRGB(255, 230, 120) }, folder)
end

local EXTRA_BUILDERS: { [string]: (folder: Instance, cf: CFrame) -> () } = {
	Statue = function(folder, cf)
		chickenStatue(folder, cf * CFrame.new(-44, 0, 14), false)
	end,
	GoldenStatue = function(folder, cf)
		local f = Instance.new("Folder")
		f.Name = "GoldenStatue"
		f.Parent = folder
		chickenStatue(f, cf * CFrame.new(-46, 0, 0), true)
	end,
	XmasTree = function(folder, cf)
		local base = cf * CFrame.new(-37, 0, -4)
		part({ Shape = Enum.PartType.Cylinder, Size = Vector3.new(3, 1.6, 1.6), CFrame = base * CFrame.new(0, 1.5, 0) * CFrame.Angles(0, 0, math.rad(90)), Color = Color3.fromRGB(110, 76, 46), Material = Enum.Material.Wood }, folder)
		local tiers = { { 2.5, 9 }, { 5.5, 7.4 }, { 8.4, 5.6 }, { 11, 3.8 } }
		for i, t in tiers do
			part({ Shape = Enum.PartType.Ball, Size = Vector3.new(t[2], 3.6, t[2]), CFrame = base * CFrame.new(0, t[1] + 1, 0), Color = Color3.fromRGB(40, 120 + i * 6, 60), Material = Enum.Material.Grass }, folder)
		end
		local colors = { Color3.fromRGB(230, 50, 60), Color3.fromRGB(255, 200, 40), Color3.fromRGB(70, 150, 240), Color3.fromRGB(240, 240, 255) }
		local n = 0
		for i, t in tiers do
			for k = 1, 6 do
				n += 1
				local a = k / 6 * math.pi * 2 + i
				local r = t[2] * 0.47
				local bulb = detail({ Shape = Enum.PartType.Ball, Size = Vector3.one * 0.7, CFrame = base * CFrame.new(math.cos(a) * r, t[1] + 0.6, math.sin(a) * r), Color = colors[n % #colors + 1], Material = Enum.Material.Neon }, folder)
				bulb:AddTag(Decor.BulbTag)
			end
		end
		local star = detail({ Shape = Enum.PartType.Ball, Size = Vector3.one * 1.4, CFrame = base * CFrame.new(0, 14.4, 0), Color = Color3.fromRGB(255, 220, 60), Material = Enum.Material.Neon }, folder)
		local light = Instance.new("PointLight")
		light.Color = Color3.fromRGB(255, 220, 120)
		light.Range = 16
		light.Parent = star
		for i, c in { Color3.fromRGB(220, 60, 70), Color3.fromRGB(80, 150, 230), Color3.fromRGB(120, 200, 90) } do
			giftBox(folder, base * CFrame.new(-3 + i * 1.8, 0, -4.2) * CFrame.Angles(0, i, 0), 1.3, c)
		end
	end,
	Snowman = function(folder, cf)
		local base = cf * CFrame.new(-23, 0, -6)
		local snow = Color3.fromRGB(245, 248, 255)
		part({ Shape = Enum.PartType.Ball, Size = Vector3.one * 4.4, CFrame = base * CFrame.new(0, 2, 0), Color = snow, Material = Enum.Material.Snow }, folder)
		part({ Shape = Enum.PartType.Ball, Size = Vector3.one * 3.3, CFrame = base * CFrame.new(0, 5.2, 0), Color = snow, Material = Enum.Material.Snow }, folder)
		part({ Shape = Enum.PartType.Ball, Size = Vector3.one * 2.4, CFrame = base * CFrame.new(0, 7.6, 0), Color = snow, Material = Enum.Material.Snow }, folder)
		detail({ ClassName = "WedgePart", Size = Vector3.new(0.4, 0.4, 1.4), CFrame = base * CFrame.new(0, 7.6, -1.6) * CFrame.Angles(0, math.pi, 0), Color = Color3.fromRGB(250, 130, 40) }, folder)
		for _, x in { -0.45, 0.45 } do
			detail({ Shape = Enum.PartType.Ball, Size = Vector3.one * 0.35, CFrame = base * CFrame.new(x, 8, -1.05), Color = Color3.fromRGB(20, 20, 24) }, folder)
		end
		for i = 0, 2 do
			detail({ Shape = Enum.PartType.Ball, Size = Vector3.one * 0.4, CFrame = base * CFrame.new(0, 4.6 + i * 0.6, -1.6), Color = Color3.fromRGB(20, 20, 24) }, folder)
		end
		part({ Shape = Enum.PartType.Cylinder, Size = Vector3.new(0.2, 2.6, 2.6), CFrame = base * CFrame.new(0, 8.7, 0) * CFrame.Angles(0, 0, math.rad(90)), Color = Color3.fromRGB(200, 40, 50) }, folder)
		part({ Shape = Enum.PartType.Cylinder, Size = Vector3.new(1.2, 1.6, 1.6), CFrame = base * CFrame.new(0, 9.3, 0) * CFrame.Angles(0, 0, math.rad(90)), Color = Color3.fromRGB(200, 40, 50) }, folder)
		detail({ Shape = Enum.PartType.Ball, Size = Vector3.one * 0.6, CFrame = base * CFrame.new(0, 10.1, 0), Color = snow }, folder)
		detail({ Shape = Enum.PartType.Cylinder, Size = Vector3.new(0.6, 2.6, 2.6), CFrame = base * CFrame.new(0, 6.6, 0) * CFrame.Angles(0, 0, math.rad(90)), Color = Color3.fromRGB(60, 140, 220), Material = Enum.Material.Fabric }, folder)
		for _, side in { -1, 1 } do
			detail({ Size = Vector3.new(0.25, 0.25, 3), CFrame = base * CFrame.new(side * 2.4, 5.8, 0) * CFrame.Angles(0, math.rad(90), math.rad(side * 30)), Color = Color3.fromRGB(110, 76, 46), Material = Enum.Material.Wood }, folder)
		end
	end,
	Sleigh = function(folder, cf)
		local base = cf * CFrame.new(-28, 0, 14) * CFrame.Angles(0, math.rad(20), 0)
		local red = Color3.fromRGB(200, 40, 50)
		local gold = Color3.fromRGB(240, 190, 60)
		for _, x in { -1.6, 1.6 } do
			part({ Size = Vector3.new(0.3, 0.3, 7), CFrame = base * CFrame.new(x, 0.3, 0), Color = gold, Material = Enum.Material.Metal }, folder)
			part({ Size = Vector3.new(0.3, 1.6, 0.3), CFrame = base * CFrame.new(x, 1, -3.2), Color = gold, Material = Enum.Material.Metal }, folder)
			part({ Size = Vector3.new(0.3, 1, 0.3), CFrame = base * CFrame.new(x, 0.8, 2), Color = gold, Material = Enum.Material.Metal }, folder)
		end
		part({ Size = Vector3.new(3.6, 1.6, 5.6), CFrame = base * CFrame.new(0, 2, 0), Color = red, Material = Enum.Material.WoodPlanks }, folder)
		part({ Size = Vector3.new(3.6, 2, 0.6), CFrame = base * CFrame.new(0, 3.4, 2.5), Color = red, Material = Enum.Material.WoodPlanks }, folder)
		part({ Size = Vector3.new(3.7, 0.25, 5.7), CFrame = base * CFrame.new(0, 2.85, 0), Color = gold, Material = Enum.Material.Metal }, folder)
		local colors = { Color3.fromRGB(80, 150, 230), Color3.fromRGB(120, 200, 90), Color3.fromRGB(240, 120, 170), Color3.fromRGB(255, 200, 60) }
		for i, c in colors do
			giftBox(folder, base * CFrame.new(if i % 2 == 0 then 0.8 else -0.8, 2.8 + (if i > 2 then 1.2 else 0), -1.4 + (i % 2) * 1.6), 1.1, c)
		end
	end,
}

function Decor.BuildItem(id: string, folder: Instance, plotCF: CFrame)
	local extra = EXTRA_BUILDERS[id]
	if extra then
		extra(folder, plotCF)
		return
	end
	local builder = DECOR_BUILDERS[id]
	if builder then
		builder(folder, plotCF)
	end
end

return Decor
