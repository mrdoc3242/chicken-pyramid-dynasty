--!strict
-- Chicken Pyramid: Dynasty of Fortune
-- Главный конфиг игры. Все балансные числа и ID монетизации находятся здесь.

local Config = {}

-- =====================================================================
-- 1. МОНЕТИЗАЦИЯ РАЗРАБОТЧИКА
-- Впишите реальные ID после создания пропусков и продуктов в Creator Hub.
-- 0 = не настроено (кнопка в магазине будет неактивна).
-- =====================================================================
Config.GamePasses = {
	VIP_Booth = 0, -- VIP-место на рынке: неоновый прилавок в центре площади + 2 слота витрины
	Auto_Collect = 0, -- Автосбор яиц из гнезда
}

Config.DevProducts = {
	Buy_Egg = 0, -- Яйцо от фермы (первое яйцо для новичка; цену 100 R$ задайте в Creator Hub)
	Feed_1 = 0, -- Порция корма (хватает на 1 яйцо)
	Feed_5 = 0, -- Мешок корма: 5 порций
	Extra_Egg = 0, -- Улучшение курицы: 6 яиц вместо 5
	Server_Shout = 0, -- Объявление на весь сервер с телепортом к прилавку
}

-- Сколько порций корма даёт каждый продукт.
Config.FeedPacks = {
	Feed_1 = 1,
	Feed_5 = 5,
}

-- Отображаемые названия и описания (без обещаний дохода).
Config.ShopText = {
	VIP_Booth = { Title = "VIP-место на рынке", Desc = "Неоновый прилавок в центре площади и +2 слота витрины." },
	Auto_Collect = { Title = "Автосбор", Desc = "Яйца сами попадают в рюкзак." },
	Buy_Egg = { Title = "Яйцо от фермы", Desc = "Одно яйцо в рюкзак. Из него можно вылупить курицу." },
	Feed_1 = { Title = "Порция корма", Desc = "1 порция: хватает на одно яйцо." },
	Feed_5 = { Title = "Мешок корма", Desc = "5 порций: на всю жизнь обычной курицы." },
	Extra_Egg = { Title = "Крепкая курица", Desc = "Ваша курица снесёт 6 яиц вместо 5. Один раз на курицу." },
	Server_Shout = { Title = "Глашатай", Desc = "Объявление на весь сервер с кнопкой телепорта к вашему прилавку." },
}

-- =====================================================================
-- 2. ДАННЫЕ
-- =====================================================================
Config.Data = {
	-- v2: новая концепция (курица на 5 яиц), старые сохранения v1 не подхватываются.
	StoreName = "ChickenPyramid_Players_v2",
	InboxStoreName = "ChickenPyramid_Inbox_v2",
	AutosaveInterval = 60,
	SessionLockTimeout = 150, -- сек: чужая блокировка старше этого считается брошенной
	LoadRetries = 6,
	MaxProcessedReceipts = 60,
}

-- =====================================================================
-- 3. РЕЖИМ ТЕСТА В STUDIO
-- =====================================================================
Config.Studio = {
	-- Тестовые покупки чужих пропусков в Studio не засчитываются как продажа.
	CountTestPurchasesAsProgress = false,
	-- Панель отладки (видна только в Studio).
	DebugPanel = true,
	-- В Studio можно выставить яйцо без настоящего пропуска, чтобы проверить цикл.
	AllowTestListings = true,
	-- В Studio курица несётся быстрее, чтобы не ждать 2 часа (сек на яйцо; 0 = как в игре).
	LayInterval = 60,
}

-- =====================================================================
-- 4. КУРИЦА И ЯЙЦА
-- =====================================================================
Config.Chicken = {
	LayInterval = 2 * 60 * 60, -- 1 яйцо в 2 часа (таймер идёт, только пока курица сыта и чистая)
	BaseEggs = 5, -- столько яиц курица сносит за жизнь
	ExtraEggs = 1, -- +1 яйцо от улучшения «Крепкая курица»
	MaxEggsInNest = 6,
	OfflineProgress = true, -- таймер идёт и пока игрок не в игре (не больше одного яйца)
}

Config.Egg = {
	Price = 100, -- фиксированная цена яйца на рынке, R$ (цена пропуска продавца должна быть ровно такой)
}

Config.Inventory = {
	MaxEggs = 40,
}

Config.Booth = {
	BaseSlots = 3,
	VipExtraSlots = 2,
	PurchasePromptTimeout = 120,
}

Config.PlatformFee = 0.30 -- комиссия Roblox, показывается в UI честно

-- =====================================================================
-- 5. АВТОПОДТЯГИВАНИЕ ПРОПУСКОВ (опционально)
-- Требует Allow HTTP Requests. Ручной ввод ID работает всегда.
-- Каждый найденный ID всё равно проверяется через MarketplaceService.
-- =====================================================================
Config.AutoFetch = {
	Enabled = true, -- без Allow HTTP Requests просто покажет ручной ввод ссылки
	GamePassUrl = "https://apis.roproxy.com/game-passes/v1/users/%d/game-passes?count=100",
	UserGamesUrl = "https://games.roproxy.com/v2/users/%d/games?accessFilter=2&limit=50",
	UniversePassesUrl = "https://games.roproxy.com/v1/games/%d/game-passes?limit=100&sortOrder=Asc",
	TShirtUrl = "https://catalog.roproxy.com/v1/search/items/details?Category=3&CreatorType=1&CreatorTargetId=%d&Limit=30",
	MaxResults = 20,
}

-- =====================================================================
-- 6. ЗВУКИ И МУЗЫКА
-- Бесплатные публичные звуки из Creator Store (Roblox, ProSoundEffects,
-- APM Music и проверенные авторы) — работают в любой игре.
-- Если какой-то звук не загрузится, клиент сам подставит запасной (SoundFallback).
-- =====================================================================
Config.Sounds = {
	Lay = "rbxassetid://15675055424", -- Roblox UI Cute Pop
	Cluck = "rbxassetid://77584650945481", -- chicken cluck
	Collect = "rbxassetid://9116394545", -- мягкий волшебный перезвон
	TierUp = "rbxassetid://1839901345", -- APM Powered Up Chimes (улучшение курицы)
	Sale = "rbxassetid://9113728042", -- кассовый аппарат
	Hatch = "rbxassetid://9113959343", -- треск скорлупы
	Finale = "rbxassetid://1836473422", -- APM Victory Fanfare Sting (обучение пройдено)
	Rebirth = "rbxassetid://1841822723", -- APM Egyptian Mirage (курица ушла на покой)
	Wash = "rbxassetid://9119293555", -- плеск воды (мытьё)
	Button = "rbxassetid://15675059323", -- Roblox UI Bright Click
	Open = "rbxassetid://15674975792", -- Roblox UI Whoosh
	Step = "rbxassetid://9126073001", -- звонкий «динь»
	Error = "rbxassetid://15675032796", -- Roblox UI Small Click
	ChickenAmbience = "rbxassetid://9112824481", -- курятник (фон у гнезда)
	Fountain = "rbxassetid://9119293555", -- журчание фонтана
}

-- Встроенные звуки клиента Roblox: всегда доступны, используются как запасные.
Config.SoundFallback = {
	Lay = "rbxasset://sounds/electronicpingshort.wav",
	Cluck = "rbxasset://sounds/electronicpingshort.wav",
	Collect = "rbxasset://sounds/clickfast.wav",
	TierUp = "rbxasset://sounds/victory.wav",
	Sale = "rbxasset://sounds/electronicpingshort.wav",
	Hatch = "rbxasset://sounds/clickfast.wav",
	Finale = "rbxasset://sounds/victory.wav",
	Rebirth = "rbxasset://sounds/victory.wav",
	Wash = "rbxasset://sounds/swoosh.wav",
	Button = "rbxasset://sounds/button.wav",
	Open = "rbxasset://sounds/swoosh.wav",
	Step = "rbxasset://sounds/electronicpingshort.wav",
	Error = "rbxasset://sounds/button.wav",
}

-- Фоновая музыка (APM Music, бесплатная для игр Roblox). Играет по кругу.
Config.Music = {
	Volume = 0.22,
	Playlist = {
		"rbxassetid://1836357161", -- Sand Dance
		"rbxassetid://1847818444", -- Egyptian Gold A
		"rbxassetid://1836787378", -- Trade Routes
	},
}

Config.Map = {
	PlotCount = 6,
	PlotSize = 100,
	PlotRadius = 165,
	SquareSize = 130,
	ExistingMapName = "ChickenPyramidMap",
}

return Config
