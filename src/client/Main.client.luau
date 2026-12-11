--!strict
-- Chicken Pyramid: Dynasty of Fortune — клиентская точка входа.
-- Весь интерфейс генерируется скриптом (адаптивно для ПК, мобильных и консолей).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Remotes = require(ReplicatedStorage.Shared.Remotes)

local Client = script.Parent
local Theme = require(Client.UI.Theme)
local Hud = require(Client.UI.Hud)
local Windows = require(Client.UI.Windows)
local Effects = require(Client.Effects)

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

-- ---------------------------------------------------------------------
-- ScreenGui + адаптивный масштаб
-- ---------------------------------------------------------------------
local existing = playerGui:FindFirstChild("ChickenPyramidUI")
if existing then
	existing:Destroy()
end
local gui = Theme.New("ScreenGui", {
	Name = "ChickenPyramidUI",
	ResetOnSpawn = false,
	IgnoreGuiInset = false,
	ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
	Parent = playerGui,
}) :: ScreenGui

local uiScale = Theme.New("UIScale", { Parent = gui }) :: UIScale
local function rescale()
	local camera = Workspace.CurrentCamera
	if not camera then
		return
	end
	local vp = camera.ViewportSize
	uiScale.Scale = math.clamp(math.min(vp.X / 1280, vp.Y / 760), 0.5, 1.15)
end
rescale()
if Workspace.CurrentCamera then
	Workspace.CurrentCamera:GetPropertyChangedSignal("ViewportSize"):Connect(rescale)
end

Hud.Init(App, gui)
Windows.Init(App, gui)
Effects.Init(App, Hud, gui)

-- ---------------------------------------------------------------------
-- Сетевые события
-- ---------------------------------------------------------------------
Remotes.Event("State").OnClientEvent:Connect(function(state: any)
	App.State = state
	for _, fn in stateListeners do
		task.spawn(fn, state)
	end
end)

Remotes.Event("Notify").OnClientEvent:Connect(function(text: string, kind: string?)
	Hud.Toast(text, kind)
end)

Remotes.Event("Fx").OnClientEvent:Connect(function(kind: string, payload: any)
	if kind == "OpenBooth" then
		Windows.Open("Booth")
	elseif kind == "HatchChoice" then
		Windows.ShowHatchChoice(payload)
	elseif kind == "FinaleOffer" then
		Windows.ShowFinaleOffer(payload)
	elseif kind == "OpenLetter" then
		task.delay(1.5, function()
			Windows.Open("Letter")
		end)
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
