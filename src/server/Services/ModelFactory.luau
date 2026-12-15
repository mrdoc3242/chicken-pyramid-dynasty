--!strict
-- Процедурные модели: курица (обычная, цыплёнок, золотая), корова, овечка, яйцо, золотая статуя.

local CollectionService = game:GetService("CollectionService")
local BrickModels = require(game:GetService("ReplicatedFirst"):WaitForChild("First"):WaitForChild("BrickModels"))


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

-- Высота таблички над центром главной детали: чуть выше самой верхней детали модели.
local function tagHeight(model: Model, anchor: BasePart): number
	local top = anchor.Position.Y + anchor.Size.Y / 2
	for _, d in model:GetDescendants() do
		if d:IsA("BasePart") then
			top = math.max(top, d.Position.Y + d.Size.Y / 2)
		end
	end
	return top - anchor.Position.Y + 0.8
end

-- Имя животного. Таблица статуса (AnimalService) ставится в ту же точку, но сдвинута вверх
-- на экране (SizeOffset), а имя — вниз, поэтому они не наезжают друг на друга на любом расстоянии.
local function nameTag(model: Model, anchor: BasePart, text: string)
	local y = tagHeight(model, anchor)
	model:SetAttribute("TagY", y)
	local gui = Instance.new("BillboardGui")
	gui.Name = "NameTag"
	gui.Size = UDim2.fromOffset(180, 30)
	gui.StudsOffsetWorldSpace = Vector3.new(0, y, 0)
	gui.SizeOffset = Vector2.new(0, -0.6)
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

	-- Курица из кубиков (стиль конструктора)
	local bricks, colors, unit = BrickModels.Chicken(stage, bodyColor)
	local body = BrickModels.Build(model, bricks, { Root = root, Unit = unit * s, Colors = colors })

	if stage == "Royal" then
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
		nameTag(model, body, opts.Name)
	else
		model:SetAttribute("TagY", tagHeight(model, body))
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

local function finish(model: Model)
	model:SetAttribute("HomeCFrame", model:GetPivot())
	model:SetAttribute("Animating", true)
	CollectionService:AddTag(model, "CP_Chicken")
end

local function brickAnimal(modelName: string, root: CFrame, bricks: { any }, colors: { [string]: Color3 }, unit: number, name: string?): (Model, BasePart)
	local model = Instance.new("Model")
	model.Name = modelName
	local body = BrickModels.Build(model, bricks, { Root = root, Unit = unit, Colors = colors })
	if name then
		nameTag(model, body, name)
	else
		model:SetAttribute("TagY", tagHeight(model, body))
	end
	finish(model)
	return model, body
end

-- Корова из кубиков: белая в чёрных пятнах, рожки, колокольчик.
function ModelFactory.BuildCow(root: CFrame, name: string?): Model
	local bricks, colors, unit = BrickModels.Cow()
	local model = brickAnimal("Cow", root, bricks, colors, unit, name)
	return model
end

-- Овечка из кубиков: шерсть «облачками», тёмная мордочка. rainbow = радужная.
function ModelFactory.BuildSheep(root: CFrame, name: string?, rainbow: boolean?): Model
	local bricks, colors, unit = BrickModels.Sheep(rainbow == true)
	local model, body = brickAnimal("Sheep", root, bricks, colors, unit, name)
	if rainbow then
		CollectionService:AddTag(body, "CP_Rainbow")
	end
	return model
end

-- Поросёнок из кубиков: пятачок, ушки, хвостик-завиток, немного земли на носу (ищет трюфели).
function ModelFactory.BuildPig(root: CFrame, name: string?): Model
	local bricks, colors, unit = BrickModels.Pig()
	local model = brickAnimal("Pig", root, bricks, colors, unit, name)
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
