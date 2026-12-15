--!strict
-- Загрузочный экран Build your Farm и приветственное окно «Играть!».
-- Скрипт лежит в ReplicatedFirst, поэтому показывается раньше всего остального.
-- Когда игра загрузилась и клиент получил данные фермы, экран плавно уходит,
-- а поверх размытого мира появляется карточка приветствия. После «Играть!»
-- у игрока ставится атрибут CP_Played — по нему стартует обучение новичка.

local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local ReplicatedFirst = game:GetService("ReplicatedFirst")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local Scene = require(script.Parent:WaitForChild("Scene"))

pcall(function()
	ReplicatedFirst:RemoveDefaultLoadingScreen()
end)

local player = Players.LocalPlayer
local playerGui = player:WaitForChild("PlayerGui") :: PlayerGui

local BLACK = Enum.Font.GothamBlack
local BOLD = Enum.Font.GothamBold
local LOGO = Enum.Font.FredokaOne

local function new(className: string, props: { [string]: any }, parent: Instance?): any
	local inst = Instance.new(className)
	for k, v in props do
		(inst :: any)[k] = v
	end
	inst.Parent = parent
	return inst
end

local function corner(parent: Instance, r: number)
	new("UICorner", { CornerRadius = UDim.new(0, r) }, parent)
end

local function stroke(parent: Instance, color: Color3, thickness: number, contextual: boolean?)
	new("UIStroke", {
		Color = color,
		Thickness = thickness,
		ApplyStrokeMode = if contextual then Enum.ApplyStrokeMode.Contextual else Enum.ApplyStrokeMode.Border,
		LineJoinMode = Enum.LineJoinMode.Round,
	}, parent)
end

local function tween(inst: Instance, time: number, props: { [string]: any }, style: Enum.EasingStyle?, dir: Enum.EasingDirection?): Tween
	local t = TweenService:Create(inst, TweenInfo.new(time, style or Enum.EasingStyle.Quad, dir or Enum.EasingDirection.Out), props)
	t:Play()
	return t
end

local gui = new("ScreenGui", {
	Name = "HenHavenLoading",
	IgnoreGuiInset = true,
	ResetOnSpawn = false,
	DisplayOrder = 100,
	ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
}, playerGui)

-- Масштаб под экран: макеты рассчитаны на 1280×760.
local fits: { UIScale } = {}
local function fitScale(): number
	local camera = Workspace.CurrentCamera
	if not camera then
		return 1
	end
	local vp = camera.ViewportSize
	return math.clamp(math.min(vp.X / 1280, vp.Y / 760), 0.45, 1.6)
end
local function rescale()
	local k = fitScale()
	for _, f in fits do
		f.Scale = k
	end
end
local camConn = if Workspace.CurrentCamera then Workspace.CurrentCamera:GetPropertyChangedSignal("ViewportSize"):Connect(rescale) else nil

-- Рамка заданного размера по центру экрана, вписанная в экран.
local function fitted(parent: Instance, w: number, h: number, z: number): Frame
	local outer = new("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(w, h), BackgroundTransparency = 1, ZIndex = z }, parent)
	local fit = new("UIScale", { Scale = fitScale() }, outer)
	table.insert(fits, fit)
	return outer
end

-- =====================================================================
-- Загрузочный экран
-- =====================================================================
local root = new("Frame", {
	Name = "Loading",
	Size = UDim2.fromScale(1, 1),
	BackgroundColor3 = Color3.fromRGB(104, 190, 116),
	BorderSizePixel = 0,
	ZIndex = 1,
}, gui)
new("UIGradient", {
	Color = ColorSequence.new(Color3.fromRGB(150, 218, 120), Color3.fromRGB(78, 170, 120)),
	Rotation = 60,
}, root)

-- Узор из плиток с иконками фермы, медленно плывёт по диагонали.
local pattern = new("Frame", { Name = "Pattern", BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), ClipsDescendants = true, ZIndex = 1 }, root)
local ICONS = { "🐔", "🥚", "🌾", "🌻", "🐄", "🐑", "🥕", "🍓", "🎃", "🌽", "🐣", "🧺" }
local TILE = 120
local tiles: { { Frame: Frame, Col: number, Row: number } } = {}
for row = -1, 12 do
	for col = -1, 20 do
		local light = (row + col) % 2 == 0
		local f = new("Frame", {
			Size = UDim2.fromOffset(TILE - 14, TILE - 14),
			AnchorPoint = Vector2.new(0.5, 0.5),
			BackgroundColor3 = if light then Color3.fromRGB(255, 255, 255) else Color3.fromRGB(30, 90, 60),
			BackgroundTransparency = if light then 0.86 else 0.9,
			Rotation = -12,
			ZIndex = 1,
		}, pattern)
		corner(f, 22)
		new("TextLabel", {
			Size = UDim2.fromScale(0.62, 0.62),
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.5),
			BackgroundTransparency = 1,
			Text = ICONS[(row * 5 + col * 3) % #ICONS + 1],
			TextScaled = true,
			TextTransparency = 0.55,
			Rotation = -12,
			ZIndex = 1,
		}, f)
		table.insert(tiles, { Frame = f, Col = col, Row = row })
	end
end

local content = new("Frame", { Name = "Content", BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), ZIndex = 2 }, fitted(root, 1280, 760, 2))
new("UIScale", {}, content).Name = "Pop"

-- Фото-карточка с картинкой фермы
local shadow = new("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0.5, 10, 0, 388), Size = UDim2.fromOffset(780, 470), BackgroundColor3 = Color3.fromRGB(20, 60, 40), BackgroundTransparency = 0.7, ZIndex = 2 }, content)
corner(shadow, 14)
local photo = new("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromOffset(640, 378), Size = UDim2.fromOffset(780, 470), BackgroundColor3 = Color3.fromRGB(255, 253, 248), ZIndex = 3 }, content)
corner(photo, 12)
local sky = new("Frame", { Position = UDim2.fromOffset(22, 22), Size = UDim2.new(1, -44, 1, -44), BackgroundColor3 = Color3.new(1, 1, 1), ClipsDescendants = true, ZIndex = 3 }, photo)
corner(sky, 8)
new("UIGradient", { Color = ColorSequence.new(Color3.fromRGB(120, 196, 255), Color3.fromRGB(255, 226, 190)), Rotation = 90 }, sky)
-- солнце
local sun = new("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.82, 0.2), Size = UDim2.fromOffset(90, 90), BackgroundColor3 = Color3.fromRGB(255, 236, 140), ZIndex = 3 }, sky)
corner(sun, 45)
new("UIStroke", { Color = Color3.fromRGB(255, 250, 210), Thickness = 10, Transparency = 0.5 }, sun)
local photoView = new("ViewportFrame", { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, ZIndex = 4 }, sky)
local stopPhoto = Scene.Mount(photoView, Scene.Farm, true)

-- Логотип с курочками
local trioView = new("ViewportFrame", { AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.fromOffset(640, 150), Size = UDim2.fromOffset(420, 160), BackgroundTransparency = 1, ZIndex = 5 }, content)
local stopTrio = Scene.Mount(trioView, Scene.Trio, false)
local logo = new("TextLabel", {
	AnchorPoint = Vector2.new(0.5, 0.5),
	Position = UDim2.fromOffset(640, 172),
	Size = UDim2.fromOffset(700, 104),
	BackgroundTransparency = 1,
	Font = LOGO,
	Text = "BUILD YOUR FARM",
	TextScaled = true,
	TextColor3 = Color3.fromRGB(255, 214, 70),
	Rotation = -2,
	ZIndex = 6,
}, content)
stroke(logo, Color3.fromRGB(150, 70, 20), 7, true)
new("UIGradient", { Color = ColorSequence.new(Color3.fromRGB(255, 255, 255), Color3.fromRGB(255, 196, 60)), Rotation = 90 }, logo)
local tag = new("TextLabel", {
	AnchorPoint = Vector2.new(0.5, 0.5),
	Position = UDim2.fromOffset(640, 236),
	Size = UDim2.fromOffset(250, 38),
	BackgroundColor3 = Color3.fromRGB(226, 72, 60),
	Font = BLACK,
	Text = "ФЕРМА МЕЧТЫ",
	TextSize = 22,
	TextColor3 = Color3.new(1, 1, 1),
	Rotation = -2,
	ZIndex = 6,
}, content)
corner(tag, 19)
stroke(tag, Color3.fromRGB(255, 255, 255), 3)

-- Строка загрузки: качающееся яйцо, текст и полоска
local egg = new("TextLabel", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromOffset(420, 680), Size = UDim2.fromOffset(78, 78), BackgroundTransparency = 1, Text = "🥚", TextScaled = true, ZIndex = 6 }, content)
local status = new("TextLabel", {
	AnchorPoint = Vector2.new(0, 0.5),
	Position = UDim2.fromOffset(470, 664),
	Size = UDim2.fromOffset(460, 44),
	BackgroundTransparency = 1,
	Font = BLACK,
	Text = "Загружаем ферму",
	TextSize = 36,
	TextColor3 = Color3.new(1, 1, 1),
	TextXAlignment = Enum.TextXAlignment.Left,
	ZIndex = 6,
}, content)
stroke(status, Color3.fromRGB(30, 100, 60), 3, true)
local barBg = new("Frame", { Position = UDim2.fromOffset(472, 696), Size = UDim2.fromOffset(400, 14), BackgroundColor3 = Color3.fromRGB(30, 100, 60), BackgroundTransparency = 0.4, ZIndex = 6 }, content)
corner(barBg, 7)
local barFill = new("Frame", { Size = UDim2.fromScale(0.05, 1), BackgroundColor3 = Color3.fromRGB(255, 220, 80), ZIndex = 7 }, barBg)
corner(barFill, 7)

local TIPS = {
	"Совет: созревшие грядки собирайте сразу — освободится место для новых.",
	"Совет: сытые и чистые животные приносят продукты.",
	"Совет: выполняйте заказы жителей — это лучший заработок.",
	"Совет: гнилые яйца превращаются в удобрение для грядок.",
	"Совет: лайкайте фермы соседей — им будет приятно!",
}
new("TextLabel", {
	AnchorPoint = Vector2.new(0.5, 0.5),
	Position = UDim2.fromOffset(640, 735),
	Size = UDim2.fromOffset(900, 26),
	BackgroundTransparency = 1,
	Font = BOLD,
	Text = TIPS[math.random(1, #TIPS)],
	TextSize = 18,
	TextColor3 = Color3.fromRGB(236, 255, 230),
	ZIndex = 6,
}, content)

-- Анимация экрана загрузки
local t0 = os.clock()
local progress = 0.05
local loaded = false
local animConn = RunService.RenderStepped:Connect(function(dt)
	local t = os.clock() - t0
	local shift = (t * 18) % TILE
	for _, tileInfo in tiles do
		tileInfo.Frame.Position = UDim2.fromOffset(tileInfo.Col * TILE + shift + (tileInfo.Row % 2) * TILE / 2, tileInfo.Row * TILE * 0.9 + shift * 0.5)
	end
	egg.Rotation = math.sin(t * 6) * 14
	egg.Position = UDim2.fromOffset(420, 680 - math.abs(math.sin(t * 3)) * 10)
	status.Text = "Загружаем ферму" .. string.rep(".", math.floor(t * 2.5) % 4)
	local goal = if loaded then 1 else 0.9
	progress += (goal - progress) * math.min(1, dt * (if loaded then 6 else 0.6))
	barFill.Size = UDim2.fromScale(progress, 1)
	logo.Rotation = -2 + math.sin(t * 1.6) * 1.2
end)

-- Эффект «появления»
local pop = content:FindFirstChild("Pop") :: UIScale
pop.Scale = 0.9
tween(pop, 0.5, { Scale = 1 }, Enum.EasingStyle.Back)

-- =====================================================================
-- Ожидание загрузки
-- =====================================================================
if not game:IsLoaded() then
	game.Loaded:Wait()
end
local deadline = os.clock() + 25
while not player:GetAttribute("CP_StateReady") and os.clock() < deadline do
	task.wait(0.2)
end
-- немного подождём, чтобы карта и персонаж успели появиться
task.wait(0.6)
while os.clock() - t0 < 2.8 do
	task.wait(0.1)
end
loaded = true
status.Text = "Готово!"
task.wait(0.5)

-- =====================================================================
-- Приветствие поверх размытого мира
-- =====================================================================
local blur = Instance.new("BlurEffect")
blur.Name = "CP_WelcomeBlur"
blur.Size = 20
blur.Parent = Lighting

local fade = tween(root, 0.45, { BackgroundTransparency = 1 })
for _, d in root:GetDescendants() do
	if d:IsA("GuiObject") then
		if d:IsA("TextLabel") then
			tween(d, 0.35, { TextTransparency = 1, BackgroundTransparency = 1 })
		elseif d:IsA("ViewportFrame") then
			tween(d, 0.35, { ImageTransparency = 1 })
		else
			tween(d, 0.35, { BackgroundTransparency = 1 })
		end
	elseif d:IsA("UIStroke") then
		tween(d, 0.35, { Transparency = 1 })
	end
end
fade.Completed:Wait()
animConn:Disconnect()
stopPhoto()
stopTrio()
root:Destroy()

local dim = new("Frame", { Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.fromRGB(20, 40, 60), BackgroundTransparency = 0.55, BorderSizePixel = 0, ZIndex = 10 }, gui)
local cardHolder = fitted(gui, 560, 640, 11)
local card = new("Frame", {
	Name = "Welcome",
	Size = UDim2.fromScale(1, 1),
	BackgroundColor3 = Color3.fromRGB(255, 253, 246),
	ZIndex = 11,
}, cardHolder)
corner(card, 26)
stroke(card, Color3.fromRGB(255, 214, 90), 6)
local cardScale = new("UIScale", { Scale = 0.6 }, card)

local title = new("TextLabel", {
	Position = UDim2.fromOffset(20, 14),
	Size = UDim2.new(1, -40, 0, 84),
	BackgroundTransparency = 1,
	Font = LOGO,
	Text = "BUILD YOUR FARM",
	TextScaled = true,
	TextColor3 = Color3.fromRGB(255, 196, 50),
	ZIndex = 12,
}, card)
stroke(title, Color3.fromRGB(150, 70, 20), 5, true)

local picture = new("Frame", { Position = UDim2.fromOffset(24, 104), Size = UDim2.new(1, -48, 0, 290), BackgroundColor3 = Color3.new(1, 1, 1), ClipsDescendants = true, ZIndex = 12 }, card)
corner(picture, 16)
new("UIGradient", { Color = ColorSequence.new(Color3.fromRGB(120, 196, 255), Color3.fromRGB(255, 226, 190)), Rotation = 90 }, picture)
local pictureView = new("ViewportFrame", { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, ZIndex = 13 }, picture)
local stopPicture = Scene.Mount(pictureView, Scene.Farm, true)
-- уголки «видоискателя»
for _, c in { { 0, 0 }, { 1, 0 }, { 0, 1 }, { 1, 1 } } do
	local x, y = c[1], c[2]
	local holder = new("Frame", { AnchorPoint = Vector2.new(x, y), Position = UDim2.new(x, x == 0 and 12 or -12, y, y == 0 and 12 or -12), Size = UDim2.fromOffset(34, 34), BackgroundTransparency = 1, ZIndex = 14 }, picture)
	new("Frame", { AnchorPoint = Vector2.new(x, y), Position = UDim2.fromScale(x, y), Size = UDim2.new(1, 0, 0, 5), BackgroundColor3 = Color3.new(1, 1, 1), BorderSizePixel = 0, ZIndex = 14 }, holder)
	new("Frame", { AnchorPoint = Vector2.new(x, y), Position = UDim2.fromScale(x, y), Size = UDim2.new(0, 5, 1, 0), BackgroundColor3 = Color3.new(1, 1, 1), BorderSizePixel = 0, ZIndex = 14 }, holder)
end

new("TextLabel", {
	Position = UDim2.fromOffset(24, 404),
	Size = UDim2.new(1, -48, 0, 34),
	BackgroundTransparency = 1,
	Font = BLACK,
	Text = "Добро пожаловать на ферму!",
	TextScaled = true,
	TextColor3 = Color3.fromRGB(70, 150, 70),
	ZIndex = 12,
}, card)
new("TextLabel", {
	Position = UDim2.fromOffset(28, 442),
	Size = UDim2.new(1, -56, 0, 64),
	BackgroundTransparency = 1,
	Font = Enum.Font.GothamMedium,
	Text = "Сажай урожай, ухаживай за курочками и коровами, выполняй заказы соседей и построй самую уютную ферму на сервере.",
	TextWrapped = true,
	TextSize = 18,
	TextColor3 = Color3.fromRGB(90, 80, 70),
	ZIndex = 12,
}, card)

-- «Что нового»: появляется по кнопке со свитком
local news = new("Frame", {
	Position = UDim2.fromOffset(24, 404),
	Size = UDim2.new(1, -48, 0, 104),
	BackgroundColor3 = Color3.fromRGB(255, 244, 214),
	Visible = false,
	ZIndex = 15,
}, card)
corner(news, 14)
new("TextLabel", {
	Position = UDim2.fromOffset(16, 8),
	Size = UDim2.new(1, -32, 1, -16),
	BackgroundTransparency = 1,
	Font = BOLD,
	Text = "Что нового:\n🌙 смена дня и ночи, фонари и светлячки\n🌾 новые растения на грядках\n🐔 курочка Клуша помогает новичкам",
	TextSize = 17,
	TextWrapped = true,
	TextXAlignment = Enum.TextXAlignment.Left,
	TextYAlignment = Enum.TextYAlignment.Top,
	TextColor3 = Color3.fromRGB(110, 70, 30),
	ZIndex = 16,
}, news)

local function bigButton(text: string, color: Color3, darker: Color3, pos: UDim2, size: UDim2, textSize: number): TextButton
	local base = new("Frame", { Position = pos, Size = size, BackgroundColor3 = darker, ZIndex = 12 }, card)
	corner(base, 16)
	local button = new("TextButton", {
		Size = UDim2.new(1, 0, 1, -8),
		BackgroundColor3 = color,
		AutoButtonColor = true,
		Font = BLACK,
		Text = text,
		TextSize = textSize,
		TextColor3 = Color3.new(1, 1, 1),
		ZIndex = 13,
	}, base)
	corner(button, 16)
	stroke(button, darker, 3, true)
	return button
end

local play = bigButton("Играть!", Color3.fromRGB(76, 200, 90), Color3.fromRGB(40, 140, 60), UDim2.fromOffset(24, 530), UDim2.new(1, -140, 0, 86), 46)
local newsButton = bigButton("📜", Color3.fromRGB(255, 150, 50), Color3.fromRGB(200, 100, 30), UDim2.new(1, -106, 0, 530), UDim2.fromOffset(82, 86), 40)
newsButton.Activated:Connect(function()
	news.Visible = not news.Visible
end)

tween(cardScale, 0.45, { Scale = 1 }, Enum.EasingStyle.Back)

-- Кнопка «Играть!» мягко пульсирует
local pulseScale = new("UIScale", {}, play)
TweenService:Create(pulseScale, TweenInfo.new(0.7, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, true), { Scale = 1.04 }):Play()

play.Activated:Connect(function()
	play.Active = false
	tween(cardScale, 0.25, { Scale = 0.7 }, Enum.EasingStyle.Back, Enum.EasingDirection.In)
	tween(dim, 0.35, { BackgroundTransparency = 1 })
	tween(blur, 0.5, { Size = 0 })
	task.wait(0.25)
	card.Visible = false
	task.wait(0.3)
	stopPicture()
	blur:Destroy()
	if camConn then
		camConn:Disconnect()
	end
	gui:Destroy()
	player:SetAttribute("CP_Played", true)
end)
