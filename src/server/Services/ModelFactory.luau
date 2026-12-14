--!strict
-- Процедурные модели: курица (обычная, цыплёнок, золотая), корова, овечка, яйцо, золотая статуя.

local CollectionService = game:GetService("CollectionService")


local ModelFactory = {}

local function part(props: { [string]: any }): BasePart
	local className = props.ClassName or "Part"
	local p = Instance.new(className) :: BasePart
	p.Anchored = true
	p.CanCollide = false
	p.CanTouch = false
	p.CanQuery = props.CanQuery == true
	p.CastShadow = props.CastShadow ~= false
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	for k, v in props do
		if k ~= "ClassName" and k ~= "CanQuery" and k ~= "CastShadow" and k ~= "Mesh" then
			(p :: any)[k] = v
		end
	end
	if props.Mesh then
		local mesh = Instance.new("SpecialMesh")
		mesh.MeshType = props.Mesh
		mesh.Parent = p
	end
	return p
end
ModelFactory.Part = part

export type ChickenStage = "Chick" | "Hen" | "Royal"

-- Строит курицу. root — CFrame точки между лапами (на земле), смотрит по LookVector.
function ModelFactory.BuildChicken(root: CFrame, stage: ChickenStage, options: { Heir: boolean?, Name: string?, Color: Color3? }?): Model
	local opts: any = options or {}
	local model = Instance.new("Model")
	model.Name = "Chicken"

	local s = 1
	local bodyColor = Color3.fromRGB(250, 248, 240)
	if stage == "Chick" then
		s = 0.65
		bodyColor = Color3.fromRGB(255, 226, 92)
	elseif stage == "Royal" then
		s = 1.35
		bodyColor = Color3.fromRGB(255, 244, 214)
	end
	if opts.Heir then
		bodyColor = Color3.fromRGB(176, 112, 64)
	end
	if opts.Color then
		bodyColor = opts.Color
	end

	local legH = 1.0 * s
	local bodyCF = root * CFrame.new(0, legH + 1.1 * s, 0)

	local body = part({
		Name = "Body",
		Size = Vector3.new(2.4, 2.2, 2.9) * s,
		Color = bodyColor,
		Material = Enum.Material.SmoothPlastic,
		CFrame = bodyCF,
		Mesh = Enum.MeshType.Sphere,
		CanQuery = true,
	})
	body.Parent = model
	model.PrimaryPart = body

	local headCF = bodyCF * CFrame.new(0, 1.2 * s, -1.3 * s)
	part({ Name = "Head", Size = Vector3.new(1.4, 1.5, 1.4) * s, Color = bodyColor, Material = Enum.Material.SmoothPlastic, CFrame = headCF, Mesh = Enum.MeshType.Sphere }).Parent = model

	part({
		Name = "Beak",
		ClassName = "WedgePart",
		Size = Vector3.new(0.45, 0.35, 0.6) * s,
		Color = Color3.fromRGB(255, 150, 30),
		CFrame = headCF * CFrame.new(0, -0.05 * s, -0.85 * s) * CFrame.Angles(0, math.pi, 0),
	}).Parent = model

	if stage ~= "Chick" then
		part({ Name = "Comb", Size = Vector3.new(0.25, 0.6, 0.9) * s, Color = Color3.fromRGB(220, 30, 40), CFrame = headCF * CFrame.new(0, 0.85 * s, 0.05 * s), Mesh = Enum.MeshType.Sphere }).Parent = model
		part({ Name = "Wattle", Size = Vector3.new(0.25, 0.45, 0.3) * s, Color = Color3.fromRGB(220, 30, 40), CFrame = headCF * CFrame.new(0, -0.55 * s, -0.6 * s), Mesh = Enum.MeshType.Sphere }).Parent = model
	end

	-- Светлое брюшко
	part({
		Name = "Belly",
		Size = Vector3.new(1.9, 1.6, 1.8) * s,
		Color = bodyColor:Lerp(Color3.new(1, 1, 1), 0.45),
		Material = Enum.Material.SmoothPlastic,
		CFrame = bodyCF * CFrame.new(0, -0.35 * s, -0.7 * s),
		Mesh = Enum.MeshType.Sphere,
	}).Parent = model

	for _, side in { -1, 1 } do
		-- Глаза: белок, зрачок и блик
		local eyeCF = headCF * CFrame.new(side * 0.5 * s, 0.22 * s, -0.42 * s)
		part({ Name = "EyeWhite", Size = Vector3.new(0.42, 0.46, 0.3) * s, Color = Color3.new(1, 1, 1), CFrame = eyeCF, Mesh = Enum.MeshType.Sphere }).Parent = model
		part({ Name = "Eye", Size = Vector3.new(0.26, 0.3, 0.2) * s, Color = Color3.fromRGB(25, 20, 20), CFrame = eyeCF * CFrame.new(side * 0.03 * s, -0.02 * s, -0.1 * s), Mesh = Enum.MeshType.Sphere }).Parent = model
		part({ Name = "EyeShine", Size = Vector3.new(0.09, 0.09, 0.06) * s, Color = Color3.new(1, 1, 1), Material = Enum.Material.Neon, CFrame = eyeCF * CFrame.new(side * 0.06 * s, 0.07 * s, -0.19 * s), Mesh = Enum.MeshType.Sphere }).Parent = model
		-- Румяные щёчки
		part({ Name = "Cheek", Size = Vector3.new(0.34, 0.22, 0.12) * s, Color = Color3.fromRGB(255, 140, 150), CFrame = headCF * CFrame.new(side * 0.55 * s, -0.18 * s, -0.4 * s) * CFrame.Angles(0, side * math.rad(35), 0), Mesh = Enum.MeshType.Sphere }).Parent = model
		part({
			Name = "Wing",
			Size = Vector3.new(0.45, 1.3, 2.0) * s,
			Color = bodyColor:Lerp(Color3.new(0, 0, 0), 0.1),
			CFrame = bodyCF * CFrame.new(side * 1.15 * s, 0.1 * s, 0.1 * s) * CFrame.Angles(math.rad(-10), 0, math.rad(side * 8)),
			Mesh = Enum.MeshType.Sphere,
		}).Parent = model
		part({
			Name = "WingTip",
			Size = Vector3.new(0.35, 0.8, 1.1) * s,
			Color = bodyColor:Lerp(Color3.new(0, 0, 0), 0.22),
			CFrame = bodyCF * CFrame.new(side * 1.22 * s, -0.15 * s, 0.75 * s) * CFrame.Angles(math.rad(-25), 0, math.rad(side * 10)),
			Mesh = Enum.MeshType.Sphere,
		}).Parent = model
		part({
			Name = "Leg",
			ClassName = "Part",
			Shape = Enum.PartType.Cylinder,
			Size = Vector3.new(legH + 0.4 * s, 0.22 * s, 0.22 * s),
			Color = Color3.fromRGB(240, 170, 40),
			CFrame = root * CFrame.new(side * 0.5 * s, (legH + 0.4 * s) / 2, 0) * CFrame.Angles(0, 0, math.rad(90)),
		}).Parent = model
		-- Лапка с тремя пальцами
		for t = -1, 1 do
			part({
				Name = "Toe",
				Size = Vector3.new(0.14, 0.1, 0.55) * s,
				Color = Color3.fromRGB(240, 160, 35),
				CFrame = root * CFrame.new(side * 0.5 * s, 0.05, -0.15 * s) * CFrame.Angles(0, t * math.rad(28), 0) * CFrame.new(0, 0, -0.2 * s),
			}).Parent = model
		end
	end

	if stage == "Chick" then
		-- Хохолок цыплёнка
		for i = -1, 1 do
			part({ Name = "Tuft", Size = Vector3.new(0.18, 0.5, 0.28) * s, Color = bodyColor:Lerp(Color3.fromRGB(255, 180, 40), 0.3), CFrame = headCF * CFrame.new(i * 0.12 * s, 0.82 * s, 0.05 * s) * CFrame.Angles(0, 0, i * math.rad(25)), Mesh = Enum.MeshType.Sphere }).Parent = model
		end
	else
		-- Хвост из трёх перьев веером
		local tailColor = bodyColor:Lerp(Color3.new(0, 0, 0), 0.18)
		if stage == "Royal" then
			tailColor = Color3.fromRGB(70, 60, 150)
		end
		for i = -1, 1 do
			part({
				Name = "Tail",
				Size = Vector3.new(0.4, 1.9, 0.8) * s,
				Color = i == 0 and tailColor or tailColor:Lerp(Color3.fromRGB(40, 140, 110), stage == "Royal" and 0.5 or 0.05),
				CFrame = bodyCF * CFrame.new(i * 0.4 * s, 0.85 * s, 1.35 * s) * CFrame.Angles(math.rad(-30), 0, i * math.rad(-22)),
				Mesh = Enum.MeshType.Sphere,
			}).Parent = model
		end
	end

	if stage == "Royal" then
		local crownCF = headCF * CFrame.new(0, 1.05 * s, 0.1 * s)
		part({ Name = "Crown", Shape = Enum.PartType.Cylinder, Size = Vector3.new(0.45, 1.0, 1.0) * s, Color = Color3.fromRGB(255, 200, 40), Material = Enum.Material.Foil, CFrame = crownCF * CFrame.Angles(0, 0, math.rad(90)) }).Parent = model
		for i = 0, 4 do
			local a = i / 5 * math.pi * 2
			part({ Name = "CrownGem", Size = Vector3.new(0.18, 0.18, 0.18) * s, Color = Color3.fromRGB(255, 60, 90), Material = Enum.Material.Neon, CFrame = crownCF * CFrame.new(math.cos(a) * 0.45 * s, 0.3 * s, math.sin(a) * 0.45 * s), Mesh = Enum.MeshType.Sphere }).Parent = model
		end
		local light = Instance.new("PointLight")
		light.Color = Color3.fromRGB(255, 220, 140)
		light.Range = 10
		light.Brightness = 1.2
		light.Parent = body
		local aura = Instance.new("ParticleEmitter")
		aura.Name = "RoyalAura"
		aura.Texture = "rbxasset://textures/particles/sparkles_main.dds"
		aura.Rate = 4
		aura.Lifetime = NumberRange.new(1.2, 2)
		aura.Speed = NumberRange.new(0.5, 1.5)
		aura.SpreadAngle = Vector2.new(180, 180)
		aura.Color = ColorSequence.new(Color3.fromRGB(255, 225, 120))
		aura.LightEmission = 1
		aura.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.5), NumberSequenceKeypoint.new(1, 0) })
		aura.Parent = body
	end

	if opts.Name then
		local gui = Instance.new("BillboardGui")
		gui.Name = "NameTag"
		gui.Size = UDim2.fromOffset(220, 46)
		gui.StudsOffsetWorldSpace = Vector3.new(0, 3.2 * s + 1, 0)
		gui.AlwaysOnTop = false
		gui.MaxDistance = 80
		gui.LightInfluence = 0
		local label = Instance.new("TextLabel")
		label.BackgroundTransparency = 1
		label.Size = UDim2.fromScale(1, 1)
		label.Font = Enum.Font.GothamBold
		label.TextScaled = true
		label.TextColor3 = Color3.new(1, 1, 1)
		label.TextStrokeTransparency = 0.4
		label.Text = opts.Name
		label.Parent = gui
		gui.Parent = body
	end

	model:SetAttribute("HomeCFrame", model:GetPivot())
	model:SetAttribute("Animating", true)
	CollectionService:AddTag(model, "CP_Chicken")
	return model
end

-- Превращает курицу в золотую статую.
function ModelFactory.MakeStatue(model: Model)
	model:SetAttribute("Animating", false)
	CollectionService:RemoveTag(model, "CP_Chicken")
	for _, d in model:GetDescendants() do
		if d:IsA("BasePart") then
			d.Color = Color3.fromRGB(255, 196, 50)
			d.Material = Enum.Material.Foil
			d.Reflectance = 0.15
		elseif d:IsA("PointLight") then
			d.Color = Color3.fromRGB(255, 210, 90)
			d.Range = 14
			d.Brightness = 2
		end
	end
	model.Name = "Statue"
end

-- Простое яйцо (гнездо, галерея).
function ModelFactory.BuildEgg(cf: CFrame, color: Color3?, scale: number?): Model
	local k = scale or 1
	local model = Instance.new("Model")
	model.Name = "Egg"
	local egg = part({
		Name = "Shell",
		Size = Vector3.new(1.4, 1.8, 1.4) * k,
		CFrame = cf * CFrame.new(0, 0.9 * k, 0),
		Mesh = Enum.MeshType.Sphere,
		Color = color or Color3.fromRGB(245, 238, 220),
		Material = Enum.Material.SmoothPlastic,
		CanQuery = true,
	})
	egg.Parent = model
	model.PrimaryPart = egg
	return model
end

local function nameTag(model: Model, anchor: BasePart, text: string, height: number)
	local gui = Instance.new("BillboardGui")
	gui.Name = "NameTag"
	gui.Size = UDim2.fromOffset(220, 46)
	gui.StudsOffsetWorldSpace = Vector3.new(0, height, 0)
	gui.MaxDistance = 80
	gui.LightInfluence = 0
	local label = Instance.new("TextLabel")
	label.BackgroundTransparency = 1
	label.Size = UDim2.fromScale(1, 1)
	label.Font = Enum.Font.GothamBold
	label.TextScaled = true
	label.TextColor3 = Color3.new(1, 1, 1)
	label.TextStrokeTransparency = 0.4
	label.Text = text
	label.Parent = gui
	gui.Parent = anchor
end

local function finish(model: Model)
	model:SetAttribute("HomeCFrame", model:GetPivot())
	model:SetAttribute("Animating", true)
	CollectionService:AddTag(model, "CP_Chicken")
end

-- Корова: белое тело с чёрными пятнами, розовый нос, рожки.
function ModelFactory.BuildCow(root: CFrame, name: string?): Model
	local model = Instance.new("Model")
	model.Name = "Cow"
	local white = Color3.fromRGB(248, 246, 240)
	local black = Color3.fromRGB(40, 36, 36)
	local bodyCF = root * CFrame.new(0, 3.2, 0)
	local body = part({ Name = "Body", Size = Vector3.new(3.4, 3, 5.4), Color = white, CFrame = bodyCF, Mesh = Enum.MeshType.Sphere, CanQuery = true })
	body.Parent = model
	model.PrimaryPart = body
	for i, off in { Vector3.new(1.2, 0.6, 0.8), Vector3.new(-1.3, 0.3, -1.2), Vector3.new(0.6, 1.1, -1.8), Vector3.new(-0.9, 0.9, 1.6) } do
		part({ Name = "Spot" .. i, Size = Vector3.new(1.6, 1.3, 1.6), Color = black, CFrame = bodyCF * CFrame.new(off * Vector3.new(0.98, 0.98, 0.98)), Mesh = Enum.MeshType.Sphere }).Parent = model
	end
	local headCF = bodyCF * CFrame.new(0, 0.9, -3)
	part({ Name = "Head", Size = Vector3.new(2, 2, 2.2), Color = white, CFrame = headCF, Mesh = Enum.MeshType.Sphere }).Parent = model
	part({ Name = "Snout", Size = Vector3.new(1.7, 1.1, 1), Color = Color3.fromRGB(255, 175, 180), CFrame = headCF * CFrame.new(0, -0.45, -1), Mesh = Enum.MeshType.Sphere }).Parent = model
	for _, side in { -1, 1 } do
		part({ Name = "Eye", Size = Vector3.new(0.3, 0.36, 0.2), Color = Color3.fromRGB(20, 20, 20), CFrame = headCF * CFrame.new(side * 0.55, 0.35, -0.95), Mesh = Enum.MeshType.Sphere }).Parent = model
		part({ Name = "Horn", Size = Vector3.new(0.25, 0.7, 0.25), Color = Color3.fromRGB(240, 225, 190), CFrame = headCF * CFrame.new(side * 0.6, 1.1, 0.2) * CFrame.Angles(0, 0, side * math.rad(-25)) }).Parent = model
		part({ Name = "Ear", Size = Vector3.new(0.9, 0.3, 0.5), Color = white, CFrame = headCF * CFrame.new(side * 1.15, 0.5, 0.2), Mesh = Enum.MeshType.Sphere }).Parent = model
		for _, z in { -1.7, 1.7 } do
			part({ Name = "Leg", Size = Vector3.new(0.6, 2.2, 0.6), Color = white, CFrame = root * CFrame.new(side * 1, 1.1, z) }).Parent = model
			part({ Name = "Hoof", Size = Vector3.new(0.65, 0.35, 0.65), Color = black, CFrame = root * CFrame.new(side * 1, 0.18, z) }).Parent = model
		end
	end
	part({ Name = "Udder", Size = Vector3.new(1.2, 0.7, 1.2), Color = Color3.fromRGB(255, 175, 180), CFrame = bodyCF * CFrame.new(0, -1.4, 0.9), Mesh = Enum.MeshType.Sphere }).Parent = model
	part({ Name = "Tail", Size = Vector3.new(0.2, 1.8, 0.2), Color = white, CFrame = bodyCF * CFrame.new(0, -0.2, 2.75) * CFrame.Angles(math.rad(15), 0, 0) }).Parent = model
	if name then
		nameTag(model, body, name, 3.5)
	end
	finish(model)
	return model
end

-- Овечка: пушистое тело из шариков шерсти, тёмная мордочка. rainbow = радужная.
function ModelFactory.BuildSheep(root: CFrame, name: string?, rainbow: boolean?): Model
	local model = Instance.new("Model")
	model.Name = "Sheep"
	local wool = Color3.fromRGB(250, 250, 246)
	local face = Color3.fromRGB(60, 50, 50)
	local bodyCF = root * CFrame.new(0, 2.6, 0)
	local body = part({ Name = "Body", Size = Vector3.new(3.2, 2.8, 4.2), Color = wool, CFrame = bodyCF, Mesh = Enum.MeshType.Sphere, CanQuery = true, Material = Enum.Material.Fabric })
	body.Parent = model
	model.PrimaryPart = body
	local rainbowColors = { Color3.fromRGB(255, 90, 90), Color3.fromRGB(255, 190, 60), Color3.fromRGB(110, 220, 110), Color3.fromRGB(90, 160, 255), Color3.fromRGB(190, 110, 255) }
	for i = 1, 8 do
		local a = i / 8 * math.pi * 2
		local puff = part({
			Name = "Puff",
			Size = Vector3.new(1.6, 1.6, 1.6),
			Color = if rainbow then rainbowColors[(i - 1) % #rainbowColors + 1] else wool,
			Material = Enum.Material.Fabric,
			CFrame = bodyCF * CFrame.new(math.cos(a) * 1.3, 0.9 + math.sin(i) * 0.2, math.sin(a) * 1.7),
			Mesh = Enum.MeshType.Sphere,
		})
		puff.Parent = model
	end
	if rainbow then
		CollectionService:AddTag(body, "CP_Rainbow")
	end
	local headCF = bodyCF * CFrame.new(0, 0.6, -2.4)
	part({ Name = "Head", Size = Vector3.new(1.4, 1.6, 1.6), Color = face, CFrame = headCF, Mesh = Enum.MeshType.Sphere }).Parent = model
	part({ Name = "HeadWool", Size = Vector3.new(1.4, 0.8, 1.2), Color = wool, Material = Enum.Material.Fabric, CFrame = headCF * CFrame.new(0, 0.75, 0.2), Mesh = Enum.MeshType.Sphere }).Parent = model
	for _, side in { -1, 1 } do
		part({ Name = "Eye", Size = Vector3.new(0.3, 0.32, 0.2), Color = Color3.new(1, 1, 1), CFrame = headCF * CFrame.new(side * 0.4, 0.15, -0.7), Mesh = Enum.MeshType.Sphere }).Parent = model
		part({ Name = "Pupil", Size = Vector3.new(0.16, 0.18, 0.12), Color = Color3.fromRGB(10, 10, 10), CFrame = headCF * CFrame.new(side * 0.4, 0.13, -0.8), Mesh = Enum.MeshType.Sphere }).Parent = model
		part({ Name = "Ear", Size = Vector3.new(0.9, 0.3, 0.45), Color = face, CFrame = headCF * CFrame.new(side * 0.85, 0.2, 0.1) * CFrame.Angles(0, 0, side * math.rad(-20)), Mesh = Enum.MeshType.Sphere }).Parent = model
		for _, z in { -1.3, 1.3 } do
			part({ Name = "Leg", Size = Vector3.new(0.45, 1.6, 0.45), Color = face, CFrame = root * CFrame.new(side * 0.85, 0.8, z) }).Parent = model
		end
	end
	if name then
		nameTag(model, body, name, 3)
	end
	finish(model)
	return model
end

-- Поросёнок: розовое круглое тело, пятачок, ушки-треугольники и хвостик-завиток.
function ModelFactory.BuildPig(root: CFrame, name: string?): Model
	local model = Instance.new("Model")
	model.Name = "Pig"
	local pink = Color3.fromRGB(255, 182, 190)
	local dark = Color3.fromRGB(235, 130, 150)
	local bodyCF = root * CFrame.new(0, 2, 0)
	local body = part({ Name = "Body", Size = Vector3.new(2.8, 2.5, 3.8), Color = pink, CFrame = bodyCF, Mesh = Enum.MeshType.Sphere, CanQuery = true })
	body.Parent = model
	model.PrimaryPart = body
	local headCF = bodyCF * CFrame.new(0, 0.4, -1.9)
	part({ Name = "Head", Size = Vector3.new(2, 1.9, 1.8), Color = pink, CFrame = headCF, Mesh = Enum.MeshType.Sphere }).Parent = model
	part({ Name = "Snout", Shape = Enum.PartType.Cylinder, Size = Vector3.new(0.5, 0.9, 0.9), Color = dark, CFrame = headCF * CFrame.new(0, -0.15, -0.95) * CFrame.Angles(0, math.rad(90), 0) }).Parent = model
	for _, side in { -1, 1 } do
		part({ Name = "Nostril", Size = Vector3.new(0.14, 0.22, 0.1), Color = Color3.fromRGB(150, 60, 80), CFrame = headCF * CFrame.new(side * 0.18, -0.15, -1.21), Mesh = Enum.MeshType.Sphere }).Parent = model
		part({ Name = "Eye", Size = Vector3.new(0.26, 0.3, 0.18), Color = Color3.fromRGB(20, 20, 20), CFrame = headCF * CFrame.new(side * 0.5, 0.35, -0.8), Mesh = Enum.MeshType.Sphere }).Parent = model
		part({ Name = "Cheek", Size = Vector3.new(0.4, 0.25, 0.12), Color = Color3.fromRGB(255, 140, 160), CFrame = headCF * CFrame.new(side * 0.68, -0.05, -0.72), Mesh = Enum.MeshType.Sphere }).Parent = model
		part({ Name = "Ear", ClassName = "WedgePart", Size = Vector3.new(0.2, 0.7, 0.6), Color = dark, CFrame = headCF * CFrame.new(side * 0.6, 1, 0) * CFrame.Angles(math.rad(-20), 0, side * math.rad(-15)) }).Parent = model
		for _, z in { -1.1, 1.1 } do
			part({ Name = "Leg", Size = Vector3.new(0.55, 1, 0.55), Color = pink, CFrame = root * CFrame.new(side * 0.8, 0.5, z) }).Parent = model
			part({ Name = "Hoof", Size = Vector3.new(0.6, 0.22, 0.6), Color = Color3.fromRGB(120, 80, 70), CFrame = root * CFrame.new(side * 0.8, 0.11, z) }).Parent = model
		end
	end
	for i = 0, 2 do
		part({ Name = "Tail", Size = Vector3.new(0.18, 0.18, 0.45), Color = dark, CFrame = bodyCF * CFrame.new(math.sin(i * 2) * 0.18, 0.4 + i * 0.16, 1.95 + i * 0.08) * CFrame.Angles(0, i * 1.6, 0) }).Parent = model
	end
	-- немного земли на пятачке: свинка ищет трюфели
	part({ Name = "Dirt", Size = Vector3.new(0.5, 0.15, 0.3), Color = Color3.fromRGB(110, 80, 50), CFrame = headCF * CFrame.new(0.2, -0.55, -1.1), Mesh = Enum.MeshType.Sphere }).Parent = model
	if name then
		nameTag(model, body, name, 2.8)
	end
	finish(model)
	return model
end

-- Модель животного по типу из Config.Animals.
function ModelFactory.BuildAnimal(kind: string, root: CFrame, name: string?): Model
	if kind == "Pig" then
		return ModelFactory.BuildPig(root, name)
	elseif kind == "Cow" then
		return ModelFactory.BuildCow(root, name)
	elseif kind == "Sheep" then
		return ModelFactory.BuildSheep(root, name, false)
	elseif kind == "RainbowSheep" then
		return ModelFactory.BuildSheep(root, name, true)
	elseif kind == "GoldenHen" then
		local m = ModelFactory.BuildChicken(root, "Royal", { Name = name, Color = Color3.fromRGB(255, 205, 70) })
		for _, d in m:GetDescendants() do
			if d:IsA("BasePart") and (d.Name == "Body" or d.Name == "Head" or d.Name == "Wing") then
				d.Material = Enum.Material.Foil
			end
		end
		return m
	end
	return ModelFactory.BuildChicken(root, "Hen", { Name = name })
end

return ModelFactory
