--!strict
-- Build your Farm — клиентская точка входа.
-- Весь интерфейс генерируется скриптом (адаптивно для ПК, мобильных и консолей).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Remotes = require(ReplicatedStorage.Shared.Remotes)

local Client = script.Parent
local Theme = require(Client.UI.Theme)
local Hud = require(Client.UI.Hud)
local Windows = require(Client.UI.Windows)
local Tutorial = require(Client.UI.Tutorial)
local Effects = require(Client.Effects)
local Music = require(Client.Music)
local Atmosphere = require(Client.Atmosphere)
local Creatures = require(Client.Creatures)
local Vehicles = require(Client.Vehicles)
local EggGallery = require(Client.EggGallery)
local Sounds = require(ReplicatedStorage.Shared.Sounds)

local player = Players.LocalPlayer
local playerGui = player:WaitForChild("PlayerGui") :: PlayerGui

local ActionFn = Remotes.Function("Action")

-- ---------------------------------------------------------------------
-- App: общее состояние и шина событий для модулей UI
-- ---------------------------------------------------------------------
local stateListeners: { (state: any) -> () } = {}

local App: any = {
	State = nil,
}

function App.OnState(fn: (state: any) -> ())
	table.insert(stateListeners, fn)
	if App.State then
		task.spawn(fn, App.State)
	end
end

function App.Action(name: string, payload: any?): (boolean, string?, any?)
	local ok, a, b, c = pcall(function()
		return ActionFn:InvokeServer(name, payload)
	end)
	if not ok then
		return false, "Нет связи с сервером", nil
	end
	return a == true, b, c
end

function App.Toast(text: string, kind: string?)
	Hud.Toast(text, kind)
end

function App.Open(name: string, arg: any?)
	Windows.Open(name, arg)
end

function App.Close(name: string)
	Windows.Close(name)
end

-- ---------------------------------------------------------------------
-- ScreenGui + адаптивный масштаб
-- ---------------------------------------------------------------------
local existing = playerGui:FindFirstChild("HenHavenUI")
if existing then
	existing:Destroy()
end
local gui = Theme.New("ScreenGui", {
	Name = "HenHavenUI",
	ResetOnSpawn = false,
	IgnoreGuiInset = false,
	ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
	Parent = playerGui,
}) :: ScreenGui

local uiScale = Theme.New("UIScale", { Parent = gui }) :: UIScale

-- Отдельный слой поверх интерфейса: подсказки и обучение.
local existingOverlay = playerGui:FindFirstChild("HenHavenOverlay")
if existingOverlay then
	existingOverlay:Destroy()
end
local overlay = Theme.New("ScreenGui", {
	Name = "HenHavenOverlay",
	ResetOnSpawn = false,
	IgnoreGuiInset = false,
	DisplayOrder = 10,
	ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
	Parent = playerGui,
}) :: ScreenGui
local overlayScale = Theme.New("UIScale", { Parent = overlay }) :: UIScale
Theme.SetOverlay(overlay, overlayScale)

local function rescale()
	local camera = Workspace.CurrentCamera
	if not camera then
		return
	end
	local vp = camera.ViewportSize
	local scale: number
	if Theme.IsTouch then
		-- на телефонах крупнее, чтобы текст и кнопки было удобно нажимать
		scale = math.clamp(math.min(vp.X / 1100, vp.Y / 600), 0.55, 1.1)
	else
		scale = math.clamp(math.min(vp.X / 1280, vp.Y / 760), 0.5, 1.15)
	end
	uiScale.Scale = scale
	overlayScale.Scale = scale
end
rescale()
if Workspace.CurrentCamera then
	Workspace.CurrentCamera:GetPropertyChangedSignal("ViewportSize"):Connect(rescale)
end
Workspace:GetPropertyChangedSignal("CurrentCamera"):Connect(function()
	rescale()
	if Workspace.CurrentCamera then
		Workspace.CurrentCamera:GetPropertyChangedSignal("ViewportSize"):Connect(rescale)
	end
end)

App.Music = Music

-- Окно чата перенесено вниз слева в default.project.json (ChatWindowConfiguration).

function App.StartTutorial(fromHelp: boolean?)
	Windows.CloseAll()
	Tutorial.Start(fromHelp)
end

Hud.Init(App, gui)
Windows.Init(App, gui)
Tutorial.Init(App, Hud, Windows, overlay, overlayScale)
Effects.Init(App, Hud, gui)
Sounds.InitClient()
Music.Init()
Atmosphere.Init()
Creatures.Init()
Vehicles.Init()
EggGallery.Init(App)

-- ---------------------------------------------------------------------
-- Сетевые события
-- ---------------------------------------------------------------------
Remotes.Event("State").OnClientEvent:Connect(function(state: any)
	App.State = state
	if not player:GetAttribute("CP_StateReady") then
		player:SetAttribute("CP_StateReady", true) -- загрузочный экран ждёт этого
	end
	for _, fn in stateListeners do
		task.spawn(fn, state)
	end
end)

Remotes.Event("Notify").OnClientEvent:Connect(function(text: string, kind: string?)
	Hud.Toast(text, kind)
end)

Remotes.Event("Fx").OnClientEvent:Connect(function(kind: string, payload: any)
	if kind == "Open" and type(payload) == "table" then
		Windows.Open(payload.Name, payload.Arg)
	end
	Effects.OnFx(kind, payload)
end)

Remotes.Event("Global").OnClientEvent:Connect(function(kind: string, payload: any)
	Effects.OnGlobal(kind, payload)
end)

-- Запрашиваем стартовое состояние (на случай, если сервер отправил его раньше подписки).
task.spawn(function()
	for _ = 1, 20 do
		if App.State then
			break
		end
		App.Action("GetState")
		task.wait(1)
	end
end)
