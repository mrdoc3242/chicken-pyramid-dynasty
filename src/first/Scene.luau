--!strict
-- Маленькие 3D-сцены для интерфейса (рисуются во ViewportFrame): картинка фермы
-- на загрузочном экране и в приветствии, и курочка Клуша — помощница новичков.
-- Всё собрано из простых деталей, без загружаемых картинок и моделей.

local RunService = game:GetService("RunService")

local Scene = {}

local function part(parent: Instance, props: { [string]: any }): BasePart
	local p = Instance.new(props.ClassName or "Part") :: BasePart
	p.Anchored = true
	p.CanCollide = false
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Material = Enum.Material.SmoothPlastic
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

local function ball(parent: Instance, cf: CFrame, size: Vector3, color: Color3): BasePart
	return part(parent, { Shape = Enum.PartType.Ball, CFrame = cf, Size = size, Color = color })
end

local function cylY(parent: Instance, cf: CFrame, height: number, diameter: number, color: Color3): BasePart
	return part(parent, { Shape = Enum.PartType.Cylinder, CFrame = cf * CFrame.Angles(0, 0, math.rad(90)), Size = Vector3.new(height, diameter, diameter), Color = color })
end

-- Курочка. Смотрит вдоль -Z. hat = соломенная шляпка с цветком (Клуша).
function Scene.Hen(parent: Instance, cf: CFrame, scale: number, hat: boolean?, color: Color3?): Model
	local m = Instance.new("Model")
	m.Name = "Hen"
	local k = scale
	local body = color or Color3.fromRGB(252, 250, 244)
	local root = ball(m, cf * CFrame.new(0, 1.2 * k, 0), Vector3.new(1.9, 1.7, 2.2) * k, body)
	m.PrimaryPart = root
	-- хвост
	ball(m, cf * CFrame.new(0, 1.75 * k, 0.95 * k) * CFrame.Angles(-0.5, 0, 0), Vector3.new(1, 1.1, 0.7) * k, body)
	-- крылья
	for _, s in { -1, 1 } do
		ball(m, cf * CFrame.new(s * 0.9 * k, 1.25 * k, 0.1 * k) * CFrame.Angles(0, 0, s * 0.25), Vector3.new(0.35, 1.05, 1.4) * k, body:Lerp(Color3.fromRGB(230, 220, 200), 0.6))
	end
	-- голова
	local head = cf * CFrame.new(0, 2.45 * k, -0.75 * k)
	ball(m, head, Vector3.new(1.15, 1.2, 1.15) * k, body)
	-- гребешок
	for i = -1, 1 do
		ball(m, head * CFrame.new(0, 0.62 * k, i * 0.22 * k), Vector3.new(0.18, 0.42, 0.3) * k, Color3.fromRGB(232, 52, 52))
	end
	-- клюв и бородка
	part(m, { ClassName = "WedgePart", CFrame = head * CFrame.new(0, -0.05 * k, -0.68 * k) * CFrame.Angles(math.rad(-90), 0, 0), Size = Vector3.new(0.38, 0.4, 0.22) * k, Color = Color3.fromRGB(255, 170, 40) })
	ball(m, head * CFrame.new(0, -0.38 * k, -0.52 * k), Vector3.new(0.22, 0.34, 0.2) * k, Color3.fromRGB(232, 52, 52))
	-- глаза с бликом и румянец
	for _, s in { -1, 1 } do
		ball(m, head * CFrame.new(s * 0.27 * k, 0.15 * k, -0.5 * k), Vector3.new(0.24, 0.32, 0.18) * k, Color3.fromRGB(30, 26, 30))
		ball(m, head * CFrame.new(s * 0.25 * k, 0.24 * k, -0.585 * k), Vector3.new(0.09, 0.09, 0.05) * k, Color3.new(1, 1, 1))
		ball(m, head * CFrame.new(s * 0.42 * k, -0.12 * k, -0.4 * k), Vector3.new(0.1, 0.16, 0.22) * k, Color3.fromRGB(255, 160, 170))
	end
	-- лапки
	for _, s in { -1, 1 } do
		cylY(m, cf * CFrame.new(s * 0.38 * k, 0.2 * k, 0), 0.5 * k, 0.16 * k, Color3.fromRGB(255, 170, 40))
		part(m, { CFrame = cf * CFrame.new(s * 0.38 * k, 0.04 * k, -0.15 * k), Size = Vector3.new(0.4, 0.08, 0.5) * k, Color = Color3.fromRGB(255, 170, 40) })
	end
	if hat then
		local hatCF = head * CFrame.new(0, 0.68 * k, 0.05 * k) * CFrame.Angles(math.rad(-8), 0, math.rad(6))
		cylY(m, hatCF, 0.1 * k, 2.1 * k, Color3.fromRGB(238, 204, 110))
		cylY(m, hatCF * CFrame.new(0, 0.28 * k, 0), 0.5 * k, 1.05 * k, Color3.fromRGB(238, 204, 110))
		cylY(m, hatCF * CFrame.new(0, 0.1 * k, 0), 0.16 * k, 1.1 * k, Color3.fromRGB(226, 80, 100))
		ball(m, hatCF * CFrame.new(0.5 * k, 0.2 * k, -0.2 * k), Vector3.new(0.34, 0.34, 0.34) * k, Color3.fromRGB(255, 220, 70))
		for i = 0, 4 do
			local a = i / 5 * math.pi * 2
			ball(m, hatCF * CFrame.new(0.5 * k + math.cos(a) * 0.22 * k, 0.2 * k, -0.2 * k + math.sin(a) * 0.22 * k), Vector3.new(0.22, 0.2, 0.22) * k, Color3.fromRGB(255, 255, 255))
		end
	end
	m.Parent = parent
	return m
end

local function tree(parent: Instance, pos: Vector3, h: number, color: Color3)
	cylY(parent, CFrame.new(pos + Vector3.new(0, h * 0.3, 0)), h * 0.6, 0.6, Color3.fromRGB(120, 84, 54))
	ball(parent, CFrame.new(pos + Vector3.new(0, h * 0.7, 0)), Vector3.one * h * 0.55, color)
	ball(parent, CFrame.new(pos + Vector3.new(h * 0.18, h * 0.85, 0.2)), Vector3.one * h * 0.4, color:Lerp(Color3.fromRGB(220, 240, 140), 0.2))
end

-- Уютная картинка фермы: холмы, амбар, курочка с яйцами, пшеница, деревья.
function Scene.Farm(parent: Instance): (Model, CFrame)
	local m = Instance.new("Model")
	m.Name = "FarmScene"
	-- земля и холмы
	cylY(m, CFrame.new(0, -0.5, 0), 1, 60, Color3.fromRGB(118, 196, 78))
	ball(m, CFrame.new(-18, -6, 22), Vector3.new(34, 18, 20), Color3.fromRGB(96, 176, 70))
	ball(m, CFrame.new(14, -8, 26), Vector3.new(40, 22, 22), Color3.fromRGB(108, 186, 74))
	ball(m, CFrame.new(0, -12, 34), Vector3.new(70, 30, 20), Color3.fromRGB(140, 200, 96))
	-- дорожка
	part(m, { CFrame = CFrame.new(1.5, 0.02, -4) * CFrame.Angles(0, 0.15, 0), Size = Vector3.new(3, 0.1, 14), Color = Color3.fromRGB(226, 196, 140) })
	-- амбар
	local barn = CFrame.new(-6, 0, 6) * CFrame.Angles(0, math.rad(20), 0)
	part(m, { CFrame = barn * CFrame.new(0, 2.6, 0), Size = Vector3.new(7, 5.2, 6), Color = Color3.fromRGB(206, 58, 50) })
	part(m, { ClassName = "WedgePart", CFrame = barn * CFrame.new(-1.9, 6.4, 0) * CFrame.Angles(0, math.rad(90), 0), Size = Vector3.new(6.6, 2.4, 3.9), Color = Color3.fromRGB(90, 70, 70) })
	part(m, { ClassName = "WedgePart", CFrame = barn * CFrame.new(1.9, 6.4, 0) * CFrame.Angles(0, math.rad(-90), 0), Size = Vector3.new(6.6, 2.4, 3.9), Color = Color3.fromRGB(90, 70, 70) })
	part(m, { CFrame = barn * CFrame.new(0, 1.8, -3.02), Size = Vector3.new(2.8, 3.6, 0.1), Color = Color3.fromRGB(250, 244, 232) })
	part(m, { CFrame = barn * CFrame.new(0, 1.8, -3.06), Size = Vector3.new(2.4, 3.2, 0.1), Color = Color3.fromRGB(150, 40, 36) })
	part(m, { CFrame = barn * CFrame.new(0, 1.8, -3.1) * CFrame.Angles(0, 0, math.rad(50)), Size = Vector3.new(0.25, 4, 0.05), Color = Color3.fromRGB(250, 244, 232) })
	part(m, { CFrame = barn * CFrame.new(0, 4.4, -3.02), Size = Vector3.new(1.2, 1.2, 0.1), Color = Color3.fromRGB(250, 244, 232) })
	-- деревья
	tree(m, Vector3.new(-12, 0, 2), 7, Color3.fromRGB(86, 168, 70))
	tree(m, Vector3.new(9, 0, 10), 8, Color3.fromRGB(78, 156, 64))
	tree(m, Vector3.new(13, 0, 3), 5, Color3.fromRGB(255, 180, 205))
	-- пшеница
	for x = 0, 5 do
		for z = 0, 2 do
			local pos = Vector3.new(4 + x * 0.9, 0, -1 + z * 1.1)
			cylY(m, CFrame.new(pos + Vector3.new(0, 0.7, 0)), 1.4, 0.12, Color3.fromRGB(214, 178, 86))
			ball(m, CFrame.new(pos + Vector3.new(0.1, 1.55, 0)) * CFrame.Angles(0, 0, -0.3), Vector3.new(0.3, 0.75, 0.3), Color3.fromRGB(244, 204, 96))
		end
	end
	-- забор
	for i = 0, 7 do
		local x = -4 + i * 1.5
		part(m, { CFrame = CFrame.new(x, 0.6, -8), Size = Vector3.new(0.25, 1.2, 0.25), Color = Color3.fromRGB(250, 246, 236) })
	end
	part(m, { CFrame = CFrame.new(1.25, 0.85, -8), Size = Vector3.new(10.8, 0.2, 0.15), Color = Color3.fromRGB(250, 246, 236) })
	-- курочки и яйца
	Scene.Hen(m, CFrame.new(-1.2, 0, -3.5) * CFrame.Angles(0, math.rad(25), 0), 1.05, false)
	Scene.Hen(m, CFrame.new(2.2, 0, -2.2) * CFrame.Angles(0, math.rad(-30), 0), 0.75, false, Color3.fromRGB(196, 120, 60))
	for i, c in { Color3.fromRGB(255, 250, 238), Color3.fromRGB(150, 210, 255), Color3.fromRGB(255, 190, 210) } do
		ball(m, CFrame.new(-3.4 + i * 0.6, 0.35, -5.2), Vector3.new(0.55, 0.7, 0.55), c)
	end
	m.Parent = parent
	return m, CFrame.lookAt(Vector3.new(4, 6.5, -21), Vector3.new(0, 2.6, 2))
end

-- Три курочки выглядывают из-за логотипа.
function Scene.Trio(parent: Instance): (Model, CFrame)
	local m = Instance.new("Model")
	m.Name = "Trio"
	Scene.Hen(m, CFrame.new(-2.6, 0, 0) * CFrame.Angles(0, math.pi + 0.35, 0.1), 0.9, false, Color3.fromRGB(214, 136, 70))
	Scene.Hen(m, CFrame.new(0, 0.3, -0.4) * CFrame.Angles(0, math.pi, 0), 1.1, true)
	Scene.Hen(m, CFrame.new(2.6, 0, 0) * CFrame.Angles(0, math.pi - 0.35, -0.1), 0.9, false, Color3.fromRGB(60, 56, 64))
	m.Parent = parent
	return m, CFrame.lookAt(Vector3.new(0, 2.4, 9.5), Vector3.new(0, 2, 0))
end

-- Показать модель во ViewportFrame. sway — лёгкое покачивание камеры.
function Scene.Mount(viewport: ViewportFrame, build: (parent: Instance) -> (Model, CFrame), sway: boolean?): () -> ()
	local world = Instance.new("WorldModel")
	world.Parent = viewport
	local _, camCF = build(world)
	local camera = Instance.new("Camera")
	camera.FieldOfView = 40
	camera.CFrame = camCF
	camera.Parent = viewport
	viewport.CurrentCamera = camera
	viewport.LightDirection = Vector3.new(-0.6, -1, 0.4)
	viewport.Ambient = Color3.fromRGB(170, 170, 180)
	viewport.LightColor = Color3.fromRGB(255, 246, 228)
	local conn: RBXScriptConnection? = nil
	if sway then
		local t0 = os.clock()
		local center = Vector3.new(0, 2.6, 2)
		conn = RunService.RenderStepped:Connect(function()
			local t = os.clock() - t0
			local offset = camCF.Position - center
			local rotated = CFrame.Angles(0, math.sin(t * 0.25) * 0.18, 0) * offset
			camera.CFrame = CFrame.lookAt(center + rotated + Vector3.new(0, math.sin(t * 0.4) * 0.4, 0), center)
		end)
	end
	return function()
		if conn then
			conn:Disconnect()
		end
	end
end

-- Портрет Клуши (голова и плечи), моргает и покачивается.
function Scene.MountTutor(viewport: ViewportFrame): () -> ()
	local world = Instance.new("WorldModel")
	world.Parent = viewport
	local hen = Scene.Hen(world, CFrame.Angles(0, math.pi, 0), 1, true, Color3.fromRGB(255, 252, 245))
	local camera = Instance.new("Camera")
	camera.FieldOfView = 30
	camera.CFrame = CFrame.lookAt(Vector3.new(0.6, 2.9, 7.6), Vector3.new(0, 2.15, 0))
	camera.Parent = viewport
	viewport.CurrentCamera = camera
	viewport.LightDirection = Vector3.new(-0.5, -1, -0.6)
	viewport.Ambient = Color3.fromRGB(190, 185, 190)
	local home = hen:GetPivot()
	local t0 = os.clock()
	local conn = RunService.RenderStepped:Connect(function()
		local t = os.clock() - t0
		hen:PivotTo(home * CFrame.new(0, math.abs(math.sin(t * 2.4)) * 0.08, 0) * CFrame.Angles(0, math.sin(t * 0.9) * 0.18, math.sin(t * 1.3) * 0.04))
	end)
	return function()
		conn:Disconnect()
	end
end

return Scene
