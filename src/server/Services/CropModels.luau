--!strict
-- Модельки растений на грядках. Каждая культура выглядит по-своему на трёх стадиях:
-- 1 — росток, 2 — растёт (зелёное), 3 — созрело (цветное, можно собирать).
-- Случайный наклон и рост задаются от позиции грядки, поэтому при перестройке
-- растения не «прыгают».

local CropModels = {}

local GREEN = Color3.fromRGB(86, 168, 64)
local DARK_GREEN = Color3.fromRGB(58, 132, 52)
local LIGHT_GREEN = Color3.fromRGB(140, 196, 80)

local function p(parent: Instance, cf: CFrame, size: Vector3, color: Color3, shape: Enum.PartType?, material: Enum.Material?): BasePart
	local part = Instance.new("Part")
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.CastShadow = false
	part.TopSurface = Enum.SurfaceType.Smooth
	part.BottomSurface = Enum.SurfaceType.Smooth
	if shape == Enum.PartType.Ball and (size.X ~= size.Y or size.Y ~= size.Z) then
		local mesh = Instance.new("SpecialMesh")
		mesh.MeshType = Enum.MeshType.Sphere
		mesh.Parent = part
	elseif shape then
		part.Shape = shape
	end
	part.Size = size
	part.CFrame = cf
	part.Color = color
	part.Material = material or Enum.Material.SmoothPlastic
	part.Parent = parent
	return part
end

local function cyl(parent: Instance, cf: CFrame, length: number, width: number, color: Color3, material: Enum.Material?): BasePart
	-- вертикальный цилиндр с основанием в cf
	return p(parent, cf * CFrame.new(0, length / 2, 0) * CFrame.Angles(0, 0, math.rad(90)), Vector3.new(length, width, width), color, Enum.PartType.Cylinder, material)
end

-- Плоский лист от точки cf под углом tilt (рад), длиной len.
local function leaf(parent: Instance, cf: CFrame, yaw: number, tilt: number, len: number, width: number, color: Color3)
	local base = cf * CFrame.Angles(0, yaw, 0) * CFrame.Angles(tilt, 0, 0)
	p(parent, base * CFrame.new(0, len / 2, 0), Vector3.new(width, len, 0.08), color)
end

local function rngFor(cf: CFrame): Random
	local pos = cf.Position
	return Random.new(math.floor(pos.X * 31 + pos.Z * 17 + pos.Y * 7) % 2147483647)
end

-- Росток: два листика.
local function sprout(parent: Instance, cf: CFrame, r: Random)
	local yaw = r:NextNumber(0, math.pi)
	cyl(parent, cf, 0.5, 0.12, GREEN)
	leaf(parent, cf * CFrame.new(0, 0.45, 0), yaw, math.rad(55), 0.55, 0.32, LIGHT_GREEN)
	leaf(parent, cf * CFrame.new(0, 0.45, 0), yaw + math.pi, math.rad(55), 0.55, 0.32, LIGHT_GREEN)
end

-- Пшеница: кустик из колосьев с изогнутыми зернистыми головками.
local function wheat(parent: Instance, cf: CFrame, stage: number, r: Random)
	local ripe = stage == 3
	local stalkColor = if ripe then Color3.fromRGB(214, 178, 86) else GREEN
	local earColor = if ripe then Color3.fromRGB(240, 198, 92) else LIGHT_GREEN
	local height = if ripe then 2.4 else 1.5
	for i = 1, 3 do
		local yaw = i / 3 * math.pi * 2 + r:NextNumber(-0.4, 0.4)
		local off = Vector3.new(math.cos(yaw) * 0.32, 0, math.sin(yaw) * 0.32)
		local h = height * r:NextNumber(0.85, 1.1)
		local base = cf * CFrame.new(off) * CFrame.Angles(r:NextNumber(-0.16, 0.16), 0, r:NextNumber(-0.16, 0.16))
		cyl(parent, base, h, 0.1, stalkColor)
		-- колос: спелый склоняется, зернистый материал
		local top = base * CFrame.new(0, h - 0.05, 0) * CFrame.Angles(0, yaw, 0) * CFrame.Angles(if ripe then 0.45 else 0.1, 0, 0)
		p(parent, top * CFrame.new(0, 0.42, 0), Vector3.new(0.3, 0.95, 0.24), earColor, Enum.PartType.Ball, if ripe then Enum.Material.Sand else nil)
		if ripe then
			p(parent, top * CFrame.new(0, 1.0, 0), Vector3.new(0.04, 0.45, 0.04), Color3.fromRGB(246, 222, 150))
		end
		if i == 1 then
			leaf(parent, base * CFrame.new(0, h * 0.3, 0), yaw + 1.2, math.rad(42), 0.8, 0.14, if ripe then Color3.fromRGB(196, 166, 80) else DARK_GREEN)
		end
	end
end

-- Кукуруза: высокий стебель, длинные листья, початки в обёртке.
local function corn(parent: Instance, cf: CFrame, stage: number, r: Random)
	local ripe = stage == 3
	local h = if ripe then 3.4 else 2.2
	cyl(parent, cf, h, 0.28, GREEN)
	for i = 1, 4 do
		local y = h * (0.2 + i * 0.16)
		leaf(parent, cf * CFrame.new(0, y, 0), i * 2.1 + r:NextNumber(-0.3, 0.3), math.rad(58), 1.3, 0.26, if i % 2 == 0 then DARK_GREEN else GREEN)
	end
	-- метёлка
	for i = 1, 3 do
		p(parent, cf * CFrame.new(0, h + 0.25, 0) * CFrame.Angles(0, i * 2.1, 0.4) * CFrame.new(0, 0.25, 0), Vector3.new(0.06, 0.55, 0.06), Color3.fromRGB(220, 200, 120))
	end
	if ripe then
		local cobCF = cf * CFrame.new(0, h * 0.55, 0) * CFrame.Angles(0, r:NextNumber(0, 6.28), 0) * CFrame.new(0.28, 0, 0) * CFrame.Angles(0, 0, -0.35)
		p(parent, cobCF * CFrame.new(0, 0.1, 0), Vector3.new(0.42, 1.1, 0.42), Color3.fromRGB(250, 212, 60), Enum.PartType.Ball)
		leaf(parent, cobCF * CFrame.new(0, -0.35, 0), 0, math.rad(12), 0.9, 0.36, LIGHT_GREEN)
		leaf(parent, cobCF * CFrame.new(0, -0.35, 0), math.pi, math.rad(12), 0.9, 0.36, LIGHT_GREEN)
		p(parent, cobCF * CFrame.new(0, 0.75, 0), Vector3.new(0.08, 0.3, 0.08), Color3.fromRGB(170, 110, 60))
	end
end

-- Морковь: пышная ботва и оранжевый «плечик» из земли.
local function carrot(parent: Instance, cf: CFrame, stage: number, r: Random)
	local ripe = stage == 3
	local len = if ripe then 1.4 else 1
	for i = 1, 6 do
		leaf(parent, cf * CFrame.new(0, 0.2, 0), i / 6 * math.pi * 2 + r:NextNumber(-0.2, 0.2), math.rad(r:NextNumber(15, 35)), len, 0.22, if i % 2 == 0 then GREEN else LIGHT_GREEN)
	end
	if ripe then
		p(parent, cf * CFrame.new(0, 0.05, 0), Vector3.new(0.7, 0.55, 0.7), Color3.fromRGB(245, 128, 40), Enum.PartType.Ball)
	end
end

-- Сахарный тростник: несколько коленчатых стеблей.
local function sugarcane(parent: Instance, cf: CFrame, stage: number, r: Random)
	local ripe = stage == 3
	local caneColor = if ripe then Color3.fromRGB(176, 200, 96) else GREEN
	local segs = if ripe then 4 else 2
	for c = 1, 3 do
		local a = c / 3 * math.pi * 2 + r:NextNumber(-0.3, 0.3)
		local base = cf * CFrame.new(math.cos(a) * 0.35, 0, math.sin(a) * 0.35) * CFrame.Angles(r:NextNumber(-0.1, 0.1), 0, r:NextNumber(-0.1, 0.1))
		for s = 0, segs - 1 do
			cyl(parent, base * CFrame.new(0, s * 0.8, 0), 0.78, 0.24, caneColor)
			cyl(parent, base * CFrame.new(0, s * 0.8 + 0.74, 0), 0.08, 0.3, caneColor:Lerp(Color3.fromRGB(110, 120, 60), 0.4))
		end
		leaf(parent, base * CFrame.new(0, segs * 0.8, 0), a, math.rad(45), 1.2, 0.18, DARK_GREEN)
		leaf(parent, base * CFrame.new(0, segs * 0.8, 0), a + 2.5, math.rad(35), 1, 0.18, GREEN)
	end
end

-- Клубника: кустик и спелые ягоды.
local function strawberry(parent: Instance, cf: CFrame, stage: number, r: Random)
	local ripe = stage == 3
	for i = 1, 5 do
		local a = i / 5 * math.pi * 2 + r:NextNumber(-0.2, 0.2)
		local leafCF = cf * CFrame.new(math.cos(a) * 0.4, 0.35, math.sin(a) * 0.4)
		p(parent, leafCF, Vector3.new(0.6, 0.25, 0.6), if i % 2 == 0 then GREEN else DARK_GREEN, Enum.PartType.Ball)
	end
	p(parent, cf * CFrame.new(0, 0.5, 0), Vector3.new(0.7, 0.35, 0.7), LIGHT_GREEN, Enum.PartType.Ball)
	if ripe then
		for i = 1, 4 do
			local a = i / 4 * math.pi * 2 + 0.4
			local berryCF = cf * CFrame.new(math.cos(a) * 0.65, 0.3, math.sin(a) * 0.65)
			p(parent, berryCF, Vector3.new(0.38, 0.46, 0.38), Color3.fromRGB(226, 40, 60), Enum.PartType.Ball)
			p(parent, berryCF * CFrame.new(0, 0.22, 0), Vector3.new(0.3, 0.06, 0.3), DARK_GREEN)
		end
	else
		for i = 1, 3 do
			local a = i / 3 * math.pi * 2
			p(parent, cf * CFrame.new(math.cos(a) * 0.5, 0.65, math.sin(a) * 0.5), Vector3.new(0.18, 0.18, 0.18), Color3.fromRGB(250, 250, 245), Enum.PartType.Ball)
		end
	end
end

-- Тыква: плети с листьями и ребристая тыква.
local function pumpkin(parent: Instance, cf: CFrame, stage: number, r: Random)
	local ripe = stage == 3
	for i = 1, 3 do
		local a = i / 3 * math.pi * 2 + r:NextNumber(-0.3, 0.3)
		p(parent, cf * CFrame.new(math.cos(a) * 0.7, 0.25, math.sin(a) * 0.7) * CFrame.Angles(0, a, 0) * CFrame.Angles(0, 0, math.rad(90) + 0.3), Vector3.new(0.1, 0.85, 0.85), if i == 2 then DARK_GREEN else GREEN, Enum.PartType.Cylinder)
	end
	local size = if ripe then 1.5 else 0.6
	local color = if ripe then Color3.fromRGB(240, 138, 30) else Color3.fromRGB(150, 190, 70)
	local body = cf * CFrame.new(0.1, size * 0.38, 0.05) * CFrame.Angles(0, r:NextNumber(0, 6.28), 0)
	for k = 0, 2 do
		p(parent, body * CFrame.Angles(0, k * math.pi / 3, 0), Vector3.new(size, size * 0.72, size * 0.62), if k == 1 then color:Lerp(Color3.new(0, 0, 0), 0.08) else color, Enum.PartType.Ball)
	end
	cyl(parent, body * CFrame.new(0, size * 0.3, 0), 0.3, 0.14, Color3.fromRGB(100, 120, 50))
end

-- Клюква: низкий кустик с мелкими листиками и россыпью красных ягод.
local function cranberry(parent: Instance, cf: CFrame, stage: number, r: Random)
	local ripe = stage == 3
	for i = 1, 6 do
		local a = i / 6 * math.pi * 2 + r:NextNumber(-0.3, 0.3)
		p(parent, cf * CFrame.new(math.cos(a) * 0.45, 0.22 + (i % 2) * 0.08, math.sin(a) * 0.45), Vector3.new(0.5, 0.2, 0.5), if i % 2 == 0 then DARK_GREEN else GREEN, Enum.PartType.Ball)
	end
	local n = if ripe then 7 else 3
	for i = 1, n do
		local a = i / n * math.pi * 2 + r:NextNumber(-0.2, 0.2)
		local rad = r:NextNumber(0.15, 0.6)
		p(parent, cf * CFrame.new(math.cos(a) * rad, 0.38, math.sin(a) * rad), Vector3.one * (if ripe then 0.26 else 0.18), if ripe then Color3.fromRGB(200, 24, 50) else Color3.fromRGB(240, 200, 200), Enum.PartType.Ball)
	end
end

local BUILDERS: { [string]: (Instance, CFrame, number, Random) -> () } = {
	Cranberry = cranberry,
	Wheat = wheat,
	Corn = corn,
	Carrot = carrot,
	Sugarcane = sugarcane,
	Strawberry = strawberry,
	Pumpkin = pumpkin,
}

-- base — центр поверхности грядки. stage 1..3.
function CropModels.Build(folder: Instance, base: CFrame, cropId: string, stage: number)
	local builder = BUILDERS[cropId] or wheat
	for gx = -1, 1 do
		for gz = -1, 1 do
			local spot = base * CFrame.new(gx * 2.5, 0, gz * 2.4)
			local r = rngFor(spot)
			spot *= CFrame.new(r:NextNumber(-0.25, 0.25), 0, r:NextNumber(-0.25, 0.25)) * CFrame.Angles(0, r:NextNumber(0, 6.28), 0)
			if stage <= 1 then
				sprout(folder, spot, r)
			else
				builder(folder, spot, stage, r)
			end
		end
	end
end

return CropModels
