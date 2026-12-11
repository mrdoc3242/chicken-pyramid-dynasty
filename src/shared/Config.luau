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
	VIP_Booth = 0, -- Неоновый прилавок в центре площади + 2 слота витрины
	Auto_Collect = 0, -- Автосбор яиц из гнезда
	Golden_Genes = 0, -- x2 шанс редких мутаций
	Second_Chicken = 0, -- Второе гнездо наследника
}

Config.DevProducts = {
	Extend_Life = 0, -- +3 яйца Вершины перед превращением в памятник
	Server_Shout = 0, -- Объявление на весь сервер с телепортом к прилавку
	Server_Luck = 0, -- 10 минут ускоренной кладки для всего сервера
	Skip_Royalty_Slot = 0, -- Выкуп слота «Яйца Роялти»
}

-- Отображаемые названия и описания (без обещаний дохода).
Config.ShopText = {
	VIP_Booth = { Title = "VIP-прилавок", Desc = "Неоновый прилавок в центре площади и +2 слота витрины." },
	Auto_Collect = { Title = "Автосбор", Desc = "Яйца сами попадают в рюкзак." },
	Golden_Genes = { Title = "Золотые гены", Desc = "Вдвое выше шанс Золотых, Алмазных и Радужных мутаций." },
	Second_Chicken = { Title = "Второе гнездо", Desc = "Ещё одно гнездо наследника на участке." },
	Extend_Life = { Title = "Продлить жизнь", Desc = "Курица на вершине снесёт ещё 3 яйца Вершины." },
	Server_Shout = { Title = "Глашатай", Desc = "Объявление на весь сервер с кнопкой телепорта к вашему прилавку." },
	Server_Luck = { Title = "Удача сервера", Desc = "10 минут ускоренной кладки для всех куриц на сервере." },
	Skip_Royalty_Slot = { Title = "Выкуп роялти", Desc = "Превращает ваше Яйцо Роялти в обычное (или пропускает следующее)." },
}

-- =====================================================================
-- 2. ДАННЫЕ
-- =====================================================================
Config.Data = {
	StoreName = "ChickenPyramid_Players_v1",
	InboxStoreName = "ChickenPyramid_Inbox_v1",
	AutosaveInterval = 60,
	SessionLockTimeout = 150, -- сек: чужая блокировка старше этого считается брошенной
	LoadRetries = 6,
	MaxProcessedReceipts = 60,
}

-- =====================================================================
-- 3. РЕЖИМ ТЕСТА В STUDIO
-- =====================================================================
Config.Studio = {
	-- Тестовые покупки в Studio НЕ двигают пирамиду (требование ТЗ).
	CountTestPurchasesAsProgress = false,
	-- Панель отладки (видна только в Studio).
	DebugPanel = true,
	-- В Studio можно выставить яйцо с ID "test", чтобы проверить цикл без реальных пропусков.
	AllowTestListings = true,
}

-- =====================================================================
-- 4. КЛАДКА
-- =====================================================================
Config.Laying = {
	BaseInterval = 25, -- сек между яйцами при множителе 1
	CircleMultiplier = 1.25, -- x1.25 скорости за каждый круг
	HotChainBonus = 0.30, -- +30% пока цепь горячая
	ServerLuckBonus = 0.50, -- +50% во время «Удачи сервера»
	HeirIntervalMultiplier = 1.4, -- наследники несутся чуть медленнее
	MaxEggsInNest = 6,
}

Config.Inventory = {
	MaxEggs = 40,
	MaxMuseum = 6,
}

Config.Booth = {
	BaseSlots = 3,
	VipExtraSlots = 2,
	PurchasePromptTimeout = 120,
}

Config.Pyramid = {
	Tiers = 10,
	-- Сколько шагов (подтверждённых продаж) нужно на каждый ярус.
	StepsPerTier = { 2, 2, 2, 3, 3, 3, 3, 4, 4, 1 },
	BlockSize = 4,
}

Config.Royalty = {
	EveryNth = 5,
}

Config.Chain = {
	RebirthDuration = 20 * 60,
	SaleExtend = 5 * 60,
	InviteExtend = 2 * 60,
	InviteCooldown = 90,
	FriendJoinExtend = 10 * 60,
	MaxDuration = 60 * 60,
}

Config.Finale = {
	RiseTime = 4,
	ExtendWindow = 30, -- сек на решение «Продлить жизнь»
	ExtendEggs = 3,
	ExtendEggInterval = 3,
}

Config.ServerLuck = {
	Duration = 10 * 60,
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
	Block = "rbxassetid://9125874628", -- камень встаёт на место
	TierUp = "rbxassetid://1839901345", -- APM Powered Up Chimes
	Sale = "rbxassetid://9113728042", -- кассовый аппарат
	Hatch = "rbxassetid://9113959343", -- треск скорлупы
	Finale = "rbxassetid://1836473422", -- APM Victory Fanfare Sting
	Rebirth = "rbxassetid://1841822723", -- APM Egyptian Mirage (sting)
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
	Block = "rbxasset://sounds/collide.wav",
	TierUp = "rbxasset://sounds/victory.wav",
	Sale = "rbxasset://sounds/electronicpingshort.wav",
	Hatch = "rbxasset://sounds/clickfast.wav",
	Finale = "rbxasset://sounds/victory.wav",
	Rebirth = "rbxasset://sounds/victory.wav",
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
