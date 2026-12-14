--!strict
-- Дом фермера: растёт вместе с уровнем игрока (6 ступеней — от домика до замка).
-- Стоит на заднем дворе участка, его видят все гости фермы.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local Decor = require(script.Parent.Decor)

local Showcase = {}

local part = Decor.Part

local WOOD = Color3.fromRGB(176, 120, 72)
local PLASTER = Color3.fromRGB(246, 234, 210)
local STONE = Color3.fromRGB(196, 190, 180)
local ROOF_RED = Color3.fromRGB(176, 60, 48)
local ROOF_BLUE = Color3.fromRGB(70, 100, 170)
local WHITE = Color3.fromRGB(248, 246, 240)
local GOLD = Color3.fromRGB(240, 190, 60)

type Style = { Wall: Color3, WallMat: Enum.Material, Roof: Color3 }

local function block(folder: Instance, cf: CFrame, w: number, h: number, d: number, style: Style)
	part({ Name = "Walls", Size = Vector3.new(w, h, d), CFrame = cf * CFrame.new(0, h / 2, 0), Color = style.Wall, Material = style.WallMat }, folder)
end

-- Двускатная крыша над блоком w×d на высоте y.
local function gable(folder: Instance, cf: CFrame, w: number, d: number, y: number, rise: number, color: Color3)
	local half = d / 2 + 0.6
	part({ ClassName = "WedgePart", Name = "Roof", Size = Vector3.new(w + 1.2, rise, half), CFrame = cf * CFrame.new(0, y + rise / 2, -half / 2), Color = color, Material = Enum.Material.Slate }, folder)
	part({ ClassName = "WedgePart", Name = "Roof", Size = Vector3.new(w + 1.2, rise, half), CFrame = cf * CFrame.new(0, y + rise / 2, half / 2) * CFrame.Angles(0, math.pi, 0), Color = color, Material = Enum.Material.Slate }, folder)
end

local function window(folder: Instance, cf: CFrame, w: number, h: number)
	part({ Name = "Window", Size = Vector3.new(w, h, 0.3), CFrame = cf, Color = Color3.fromRGB(255, 226, 150), Material = Enum.Material.Neon, Transparency = 0.25, CanCollide = false }, folder)
	part({ Name = "Frame", Size = Vector3.new(w + 0.4, 0.3, 0.4), CFrame = cf * CFrame.new(0, -h / 2 - 0.1, -0.05), Color = WHITE }, folder)
	part({ Name = "Frame", Size = Vector3.new(0.25, h, 0.35), CFrame = cf * CFrame.new(0, 0, -0.05), Color = WHITE, CanCollide = false }, folder)
end

local function door(folder: Instance, cf: CFrame, w: number, h: number)
	part({ Name = "Door", Size = Vector3.new(w, h, 0.3), CFrame = cf * CFrame.new(0, h / 2, 0), Color = Color3.fromRGB(110, 70, 40), Material = Enum.Material.WoodPlanks }, folder)
	part({ Name = "Knob", Shape = Enum.PartType.Ball, Size = Vector3.one * 0.35, CFrame = cf * CFrame.new(w / 2 - 0.4, h / 2, -0.25), Color = GOLD, Material = Enum.Material.Metal, CanCollide = false }, folder)
end

local function chimney(folder: Instance, cf: CFrame, h: number)
	local c = part({ Name = "Chimney", Size = Vector3.new(1.4, h, 1.4), CFrame = cf * CFrame.new(0, h / 2, 0), Color = Color3.fromRGB(150, 80, 64), Material = Enum.Material.Brick }, folder)
	local smoke = Instance.new("ParticleEmitter")
	smoke.Texture = Decor.SmokeTexture
	smoke.Rate = 3
	smoke.Lifetime = NumberRange.new(2.5, 3.5)
	smoke.Speed = NumberRange.new(1.5, 2.5)
	smoke.SpreadAngle = Vector2.new(8, 8)
	smoke.EmissionDirection = Enum.NormalId.Top
	smoke.Color = ColorSequence.new(Color3.fromRGB(235, 235, 235))
	smoke.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.45), NumberSequenceKeypoint.new(1, 1) })
	smoke.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.8), NumberSequenceKeypoint.new(1, 2.6) })
	smoke.Parent = c
end

local function tower(folder: Instance, cf: CFrame, radius: number, h: number, wall: Color3, roof: Color3, flag: Color3?)
	part({ Name = "Tower", Shape = Enum.PartType.Cylinder, Size = Vector3.new(h, radius * 2, radius * 2), CFrame = cf * CFrame.new(0, h / 2, 0) * CFrame.Angles(0, 0, math.rad(90)), Color = wall, Material = Enum.Material.Cobblestone }, folder)
	-- конусная крыша из сужающихся дисков
	for i = 0, 5 do
		local k = 1 - i / 6
		part({ Name = "Spire", Shape = Enum.PartType.Cylinder, Size = Vector3.new(0.9, radius * 2.4 * k + 0.2, radius * 2.4 * k + 0.2), CFrame = cf * CFrame.new(0, h + 0.45 + i * 0.85, 0) * CFrame.Angles(0, 0, math.rad(90)), Color = roof, Material = Enum.Material.Slate, CanCollide = false }, folder)
	end
	window(folder, cf * CFrame.new(0, h * 0.62, -radius - 0.05), 1.2, 1.8)
	if flag then
		local top = cf * CFrame.new(0, h + 5.4, 0)
		part({ Name = "FlagPole", Size = Vector3.new(0.2, 3, 0.2), CFrame = top * CFrame.new(0, 1.5, 0), Color = WHITE, Material = Enum.Material.Metal, CanCollide = false }, folder)
		part({ Name = "Flag", Size = Vector3.new(0.1, 1.2, 2), CFrame = top * CFrame.new(0, 2.4, 1.05), Color = flag, Material = Enum.Material.Fabric, CanCollide = false }, folder)
	end
end

local function nameplate(folder: Instance, cf: CFrame, width: number, title: string, owner: string)
	local plate = part({ Name = "Nameplate", Size = Vector3.new(width, 1.6, 0.3), CFrame = cf, Color = Color3.fromRGB(252, 240, 210), Material = Enum.Material.WoodPlanks, CanCollide = false }, folder)
	local gui = Instance.new("SurfaceGui")
	gui.Face = Enum.NormalId.Front
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = 40
	gui.LightInfluence = 0.2
	gui.Parent = plate
	local label = Instance.new("TextLabel")
	label.BackgroundTransparency = 1
	label.Size = UDim2.new(1, -16, 1, -6)
	label.Position = UDim2.fromOffset(8, 3)
	label.Font = Enum.Font.GothamBlack
	label.TextScaled = true
	label.TextColor3 = Color3.fromRGB(110, 60, 30)
	label.Text = string.format("%s · %s", title, owner)
	label.Parent = gui
end

-- Строит дом фермера ступени tier (1..#Config.Farmhouse). cf — центр площадки, фасад смотрит на -Z.
function Showcase.BuildFarmhouse(folder: Instance, cf: CFrame, tier: number, ownerName: string): BasePart
	local def = Config.Farmhouse[tier] or Config.Farmhouse[1]
	local woodStyle: Style = { Wall = WOOD, WallMat = Enum.Material.WoodPlanks, Roof = ROOF_RED }
	local plasterStyle: Style = { Wall = PLASTER, WallMat = Enum.Material.Plaster, Roof = ROOF_RED }
	local stoneStyle: Style = { Wall = STONE, WallMat = Enum.Material.Cobblestone, Roof = ROOF_BLUE }
	local front: number -- z фасада
	local plateY: number
	if tier <= 1 then
		block(folder, cf, 9, 6, 7, woodStyle)
		gable(folder, cf, 9, 7, 6, 3, ROOF_RED)
		door(folder, cf * CFrame.new(0, 0, -3.6), 2.4, 4)
		window(folder, cf * CFrame.new(-3, 3.3, -3.6), 1.6, 1.6)
		window(folder, cf * CFrame.new(3, 3.3, -3.6), 1.6, 1.6)
		chimney(folder, cf * CFrame.new(2.6, 6, 1.6), 4)
		front, plateY = -3.6, 5.3
	elseif tier == 2 then
		block(folder, cf, 13, 7, 8, plasterStyle)
		gable(folder, cf, 13, 8, 7, 3.6, ROOF_RED)
		door(folder, cf * CFrame.new(0, 0, -4.1), 2.6, 4.6)
		for _, x in { -4.2, 4.2 } do
			window(folder, cf * CFrame.new(x, 3.8, -4.1), 2, 2)
		end
		-- крыльцо с навесом
		part({ Name = "Porch", Size = Vector3.new(7, 0.6, 2.6), CFrame = cf * CFrame.new(0, 0.3, -5.3), Color = WOOD, Material = Enum.Material.WoodPlanks }, folder)
		part({ Name = "Awning", Size = Vector3.new(7.4, 0.3, 2.8), CFrame = cf * CFrame.new(0, 5.4, -5.3) * CFrame.Angles(math.rad(-12), 0, 0), Color = ROOF_RED, Material = Enum.Material.Slate }, folder)
		chimney(folder, cf * CFrame.new(4, 7, 1.8), 5)
		front, plateY = -4.1, 6.3
	elseif tier == 3 then
		block(folder, cf, 15, 11, 9, plasterStyle)
		part({ Name = "Beam", Size = Vector3.new(15.2, 0.5, 9.2), CFrame = cf * CFrame.new(0, 5.6, 0), Color = WOOD, Material = Enum.Material.Wood }, folder)
		gable(folder, cf, 15, 9, 11, 4, ROOF_RED)
		door(folder, cf * CFrame.new(0, 0, -4.6), 2.8, 4.6)
		for _, x in { -5, 5 } do
			window(folder, cf * CFrame.new(x, 3, -4.6), 2, 2)
			window(folder, cf * CFrame.new(x, 8.2, -4.6), 2, 2)
		end
		-- балкон
		part({ Name = "Balcony", Size = Vector3.new(5, 0.4, 1.8), CFrame = cf * CFrame.new(0, 6.6, -5.4), Color = WOOD, Material = Enum.Material.WoodPlanks }, folder)
		part({ Name = "Rail", Size = Vector3.new(5, 1.2, 0.2), CFrame = cf * CFrame.new(0, 7.4, -6.2), Color = WHITE }, folder)
		window(folder, cf * CFrame.new(0, 8.3, -4.6), 1.8, 2.6)
		chimney(folder, cf * CFrame.new(4.6, 11, 2), 5)
		front, plateY = -4.6, 5.1
	else
		local style = if tier >= 6 then stoneStyle else plasterStyle
		local roof = if tier >= 6 then ROOF_BLUE else ROOF_RED
		-- главный корпус
		block(folder, cf, 12, 12, 9, style)
		gable(folder, cf, 12, 9, 12, 4.4, roof)
		door(folder, cf * CFrame.new(0, 0, -4.6), 3, 5)
		for _, x in { -3.8, 3.8 } do
			window(folder, cf * CFrame.new(x, 3.4, -4.6), 1.8, 2.2)
			window(folder, cf * CFrame.new(x, 8.6, -4.6), 1.8, 2.2)
		end
		window(folder, cf * CFrame.new(0, 8.6, -4.6), 1.8, 2.2)
		-- колонны у входа
		part({ Name = "Steps", Size = Vector3.new(6, 0.6, 2.4), CFrame = cf * CFrame.new(0, 0.3, -5.8), Color = STONE, Material = Enum.Material.Marble }, folder)
		for _, x in { -2.4, 2.4 } do
			part({ Name = "Column", Shape = Enum.PartType.Cylinder, Size = Vector3.new(5.6, 0.9, 0.9), CFrame = cf * CFrame.new(x, 3.4, -6.4) * CFrame.Angles(0, 0, math.rad(90)), Color = WHITE, Material = Enum.Material.Marble }, folder)
		end
		part({ Name = "Pediment", Size = Vector3.new(6.4, 0.6, 2.6), CFrame = cf * CFrame.new(0, 6.4, -5.9), Color = WHITE, Material = Enum.Material.Marble }, folder)
		-- боковые крылья
		for _, side in { -1, 1 } do
			local wing = cf * CFrame.new(side * 7.2, 0, 1)
			block(folder, wing, 4, 8, 7, style)
			gable(folder, wing, 4, 7, 8, 2.6, roof)
			window(folder, wing * CFrame.new(0, 4, -3.6), 1.6, 2)
		end
		if tier >= 5 then
			tower(folder, cf * CFrame.new(-7.2, 0, 4.2), 1.8, 15, if tier >= 6 then STONE else PLASTER, roof, Color3.fromRGB(230, 60, 60))
		end
		if tier >= 6 then
			tower(folder, cf * CFrame.new(7.2, 0, 4.2), 1.8, 15, STONE, roof, Color3.fromRGB(60, 140, 230))
			-- золотой герб-курица над входом
			part({ Name = "Crest", Shape = Enum.PartType.Ball, Size = Vector3.new(0.6, 2, 2), CFrame = cf * CFrame.new(0, 11, -4.75), Color = GOLD, Material = Enum.Material.Foil, CanCollide = false }, folder)
			local glow = Instance.new("PointLight")
			glow.Color = Color3.fromRGB(255, 210, 120)
			glow.Range = 18
			glow.Brightness = 1.4
			glow.Parent = folder:FindFirstChild("Crest")
		else
			chimney(folder, cf * CFrame.new(3.6, 12, 2), 5)
		end
		front, plateY = -4.6, 7.2
		if tier >= 5 then
			plateY = 7.2
		end
	end
	nameplate(folder, cf * CFrame.new(0, plateY, front - 0.25), if tier <= 1 then 7 else 9, def.Name, ownerName)
	-- точка для подсказки у входа
	local station = part({ Name = "FarmhouseStation", Size = Vector3.one, CFrame = cf * CFrame.new(0, 3, front - 2.5), Transparency = 1, CanCollide = false, CanQuery = false }, folder)
	-- клумбы у фасада
	for _, x in { -3.4, 3.4 } do
		Decor.Flowers(folder, (cf * CFrame.new(x * (if tier >= 4 then 1.6 else 1.2), 0, front - 1.4)).Position, 4)
	end
	return station
end

return Showcase
