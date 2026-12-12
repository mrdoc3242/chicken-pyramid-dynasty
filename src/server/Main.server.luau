--!strict
-- Hen Haven — серверная точка входа.

local ServerScriptService = game:GetService("ServerScriptService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

-- Создаём Remote-объекты до запуска сервисов.
require(ReplicatedStorage.Shared.Remotes)

local ServicesFolder = ServerScriptService.Server.Services

local S: any = {
	Data = require(ServicesFolder.DataService),
	Models = require(ServicesFolder.ModelFactory),
	Players = require(ServicesFolder.PlayerService),
	Chickens = require(ServicesFolder.ChickenService),
	Booths = require(ServicesFolder.BoothService),
	Market = require(ServicesFolder.MarketService),
	Farm = require(ServicesFolder.FarmService),
	Rewards = require(ServicesFolder.RewardService),
	MiniGame = require(ServicesFolder.MiniGameService),
}

-- 1. Карта (генерируется, если её нет в Workspace).
local MapBuilder = require(ServicesFolder.MapBuilder)
local map = MapBuilder.Build()
S.Plots = map.Plots
S.VipBooths = map.VipBooths

-- 2. Инициализация сервисов (порядок важен: Players регистрирует Remote Action первым).
S.Data.Init(S)
S.Players.Init(S)
S.Chickens.Init(S)
S.Booths.Init(S)
S.Market.Init(S)
S.Farm.Init(S)
S.Rewards.Init(S)
S.MiniGame.Init(S)

-- 3. Запуск циклов и обработчиков.
S.Chickens.Start()
S.Booths.Start()
S.Farm.Start()
S.Players.Start()

print(string.format("[HenHaven] Сервер запущен. Режим данных: %s. Участков: %d.", S.Data.Mode, #S.Plots))
