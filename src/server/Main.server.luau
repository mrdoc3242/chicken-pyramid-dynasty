--!strict
-- Build your Farm — серверная точка входа.

local ServerScriptService = game:GetService("ServerScriptService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

-- Создаём Remote-объекты до запуска сервисов.
require(ReplicatedStorage.Shared.Remotes)

local ServicesFolder = ServerScriptService.Server.Services

local S: any = {
	Data = require(ServicesFolder.DataService),
	Models = require(ServicesFolder.ModelFactory),
	Players = require(ServicesFolder.PlayerService),
	Farm = require(ServicesFolder.FarmService),
	Animals = require(ServicesFolder.AnimalService),
	Production = require(ServicesFolder.ProductionService),
	Orders = require(ServicesFolder.OrderService),
	Stall = require(ServicesFolder.StallService),
	Shop = require(ServicesFolder.ShopService),
	Leaderboard = require(ServicesFolder.LeaderboardService),
	Rewards = require(ServicesFolder.RewardService),
	MiniGame = require(ServicesFolder.MiniGameService),
	Expansion = require(ServicesFolder.ExpansionService),
	Events = require(ServicesFolder.EventService),
	Social = require(ServicesFolder.SocialService),
	Pets = require(ServicesFolder.PetService),
	Trade = require(ServicesFolder.TradeService),
	Vehicles = require(ServicesFolder.VehicleService),
}

-- 1. Карта (генерируется, если её нет в Workspace).
local MapBuilder = require(ServicesFolder.MapBuilder)
local map = MapBuilder.Build()
S.Plots = map.Plots
S.Map = map

-- 2. Инициализация сервисов (порядок важен: Data до Leaderboard, Players регистрирует Remote первым).
S.Data.Init(S)
S.Players.Init(S)
S.Farm.Init(S)
S.Animals.Init(S)
S.Production.Init(S)
S.Orders.Init(S)
S.Stall.Init(S)
S.Shop.Init(S)
S.Leaderboard.Init(S)
S.Rewards.Init(S)
S.MiniGame.Init(S)
S.Expansion.Init(S)
S.Events.Init(S)
S.Social.Init(S)
S.Pets.Init(S)
S.Trade.Init(S)
S.Vehicles.Init(S)

-- 3. Циклы и обработчики.
S.Farm.Start()
S.Animals.Start()
S.Production.Run()
S.Orders.Start()
S.Stall.Start()
S.Leaderboard.Start()
S.Events.Start()
S.Players.Start()

print(string.format("[HenHaven] Ферма запущена. Режим данных: %s. Участков: %d.", S.Data.Mode, #S.Plots))
