--!strict
-- Процедурные модели: курица (3 стадии роста), яйца всех редкостей, золотая статуя.

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local GameData = require(ReplicatedStorage.Shared.GameData)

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

function ModelFactory.StageForTier(completedTiers: number): ChickenStage
	if completedTiers >= 7 then
		return "Royal"
	elseif completedTiers >= 3 then
		return "Hen"
	end
	return "Chick"
end

-- Строит курицу. root — CFrame точки между лапами (на земле), смотрит по LookVector.
function ModelFactory.BuildChicken(root: CFrame, stage: ChickenStage, options: { Heir: boolean?, Name: string? }?): Model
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

function ModelFactory.ApplyRarityLook(p: BasePart, rarityId: string)
	local rarity = GameData.Rarities[rarityId]
	p.Color = rarity and rarity.Color or Color3.new(1, 1, 1)
	p.Material = Enum.Material.SmoothPlastic
	p.Reflectance = 0
	if rarityId == "Golden" then
		p.Material = Enum.Material.Foil
		p.Reflectance = 0.2
	elseif rarityId == "Diamond" then
		p.Material = Enum.Material.Glass
		p.Transparency = 0.15
		p.Reflectance = 0.3
	elseif rarityId == "Rainbow" then
		p.Material = Enum.Material.Neon
		CollectionService:AddTag(p, "CP_Rainbow")
	elseif rarityId == "Deathbed" then
		p.Material = Enum.Material.Slate
	elseif rarityId == "Apex" then
		p.Material = Enum.Material.Neon
	end
end

-- Физическое яйцо (гнездо / витрина / музей).
function ModelFactory.BuildEgg(cf: CFrame, rarityId: string, isRoyalty: boolean?, scale: number?): Model
	local k = scale or 1
	local model = Instance.new("Model")
	model.Name = "Egg"
	local egg = part({
		Name = "Shell",
		Size = Vector3.new(1.4, 1.8, 1.4) * k,
		CFrame = cf * CFrame.new(0, 0.9 * k, 0),
		Mesh = Enum.MeshType.Sphere,
		CanQuery = true,
	})
	ModelFactory.ApplyRarityLook(egg, rarityId)
	egg.Parent = model
	model.PrimaryPart = egg

	if rarityId == "Deathbed" then
		part({ Name = "Band", Size = Vector3.new(1.45, 0.25, 1.45) * k, Color = Color3.fromRGB(255, 200, 60), Material = Enum.Material.Neon, CFrame = cf * CFrame.new(0, 0.95 * k, 0), Mesh = Enum.MeshType.Sphere }).Parent = model
	end
	if rarityId ~= "Common" then
		local sparkle = Instance.new("ParticleEmitter")
		sparkle.Name = "Sparkle"
		sparkle.Texture = "rbxasset://textures/particles/sparkles_main.dds"
		sparkle.Rate = rarityId == "Golden" and 3 or 6
		sparkle.Lifetime = NumberRange.new(0.8, 1.4)
		sparkle.Speed = NumberRange.new(0.4, 1.2)
		sparkle.SpreadAngle = Vector2.new(180, 180)
		sparkle.Color = ColorSequence.new(egg.Color:Lerp(Color3.new(1, 1, 1), 0.3))
		sparkle.LightEmission = 1
		sparkle.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.35 * k), NumberSequenceKeypoint.new(1, 0) })
		sparkle.Parent = egg
	end
	-- Пятнышки на обычных яйцах
	if rarityId == "Common" then
		for i = 1, 3 do
			local a = i * 2.1
			part({
				Name = "Speck",
				Size = Vector3.new(0.22, 0.22, 0.08) * k,
				Color = Color3.fromRGB(205, 180, 140),
				CFrame = CFrame.lookAt(egg.Position + Vector3.new(math.cos(a) * 0.68 * k, (i - 2) * 0.35 * k, math.sin(a) * 0.68 * k), egg.Position) * CFrame.new(0, 0, 0.02),
				Mesh = Enum.MeshType.Sphere,
			}).Parent = model
		end
	end
	if isRoyalty then
		local ring = part({
			Name = "RoyaltyRing",
			Shape = Enum.PartType.Cylinder,
			Size = Vector3.new(0.15, 2.4 * k, 2.4 * k),
			Color = Color3.fromRGB(255, 200, 40),
			Material = Enum.Material.Neon,
			CFrame = cf * CFrame.new(0, 0.08, 0) * CFrame.Angles(0, 0, math.rad(90)),
		})
		ring.Parent = model
		local light = Instance.new("PointLight")
		light.Color = Color3.fromRGB(255, 200, 40)
		light.Range = 8
		light.Brightness = 1.5
		light.Parent = egg
	end
	return model
end

return ModelFactory
