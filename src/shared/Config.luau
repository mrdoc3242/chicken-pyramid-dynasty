--!nonstrict
-- Build your Farm
-- Главный конфиг игры. Весь баланс, предметы, рецепты, уровни и ID монетизации здесь.
-- Экономика фермы крутится вокруг игровых монет. Монеты за Robux не продаются.

local Config = {}

-- =====================================================================
-- 1. МАГАЗИН ЗА ROBUX
-- Впишите реальные ID после создания пропусков и продуктов в Creator Hub.
-- 0 = не настроено (в Studio кнопка работает как тест, в игре показывает «Скоро»).
-- =====================================================================
Config.GamePasses = ({
	VIP_Farmer = 0, -- VIP-фермер: +2 грядки, +2 места в лавке, +1 место в очереди построек, VIP-табличка
	Farm_Helper = 0, -- Помощник фермера: сам собирает продукцию, кормит и моет животных (пока вы в игре)
	Big_Barn = 0, -- Большой амбар: +100 мест
	Vehicle_Skateboard = 0, -- Транспорт: скейтборд
	Vehicle_Scooter = 0, -- Транспорт: самокат
	Vehicle_Tractor = 0, -- Транспорт: маленький трактор (собирает урожай широкой полосой)
} :: any)

-- Транспорт: пропуск, скорость (обычная ходьба 16) и насколько поднимается персонаж.
Config.Vehicles = ({
	{ Id = "Skateboard", Pass = "Vehicle_Skateboard", Icon = "🏁", Title = "Скейтборд", Speed = 26, Lift = 0.55, Pose = "Balance", Desc = "Быстрый и лёгкий: скорость 26." },
	{ Id = "Scooter", Pass = "Vehicle_Scooter", Icon = "🛴", Title = "Самокат", Speed = 30, Lift = 0.6, Pose = "Handle", Desc = "Самый быстрый: скорость 30." },
	{ Id = "Tractor", Pass = "Vehicle_Tractor", Icon = "🚜", Title = "Трактор", Speed = 24, Lift = 0.5, Pose = "Sit", HarvestReach = 7.5, Desc = "Скорость 24 и собирает урожай широкой полосой." },
} :: any)

Config.DevProducts = ({
	Boost_30 = 0, -- Ускоритель: 30 минут всё растёт и готовится в 2 раза быстрее
	Finish_All = 0, -- Готово сейчас: все грядки, постройки и животные (сытые и чистые) завершают работу
	Feed_Pack = 0, -- Мешок корма: по 10 корма каждого открытого вида
	Fertilizer_5 = 0, -- 5 удобрений
	Golden_Hen = 0, -- Редкое животное: золотая курица
	Rainbow_Sheep = 0, -- Редкое животное: радужная овечка
	Decor_Gazebo = 0, -- Эксклюзивный декор: беседка
	Decor_Fountain = 0, -- Эксклюзивный декор: фонтан
	Decor_Balloon = 0, -- Эксклюзивный декор: воздушный шар
	Farm_Expansion = 0, -- Расширение фермы: сразу открывает следующую зону (свинарник → коровник → овчарня)
	Pet_Egg = 0, -- Звёздное яйцо питомца: случайный питомец, шансы видны в окне «Питомцы»
} :: any)

-- Порядок, названия и описания в магазине (без обещаний дохода).
Config.ShopItems = ({
	{ Key = "VIP_Farmer", Kind = "Pass", Icon = "👑", Title = "VIP-фермер", Desc = "+2 грядки, +2 места в лавке, +1 место в очереди каждой постройки и VIP-табличка над фермой." },
	{ Key = "Farm_Helper", Kind = "Pass", Icon = "🤖", Title = "Помощник фермера", Desc = "Пока вы в игре, сам собирает продукцию, кормит животных кормом из амбара и моет их." },
	{ Key = "Big_Barn", Kind = "Pass", Icon = "🏚", Title = "Большой амбар", Desc = "+100 мест в амбаре навсегда." },
	{ Key = "Vehicle_Skateboard", Kind = "Pass", Icon = "🏁", Title = "Скейтборд", Desc = "Катайтесь по ферме быстрее. Сесть и слезть — кнопка «Транспорт»." },
	{ Key = "Vehicle_Scooter", Kind = "Pass", Icon = "🛴", Title = "Самокат", Desc = "Самый быстрый транспорт. Сесть и слезть — кнопка «Транспорт»." },
	{ Key = "Vehicle_Tractor", Kind = "Pass", Icon = "🚜", Title = "Маленький трактор", Desc = "Красный трактор: собирает урожай широкой полосой, когда проезжаете по грядкам." },
	{ Key = "Pet_Egg", Kind = "Product", Icon = "🥚", Title = "Звёздное яйцо питомца", Desc = "Случайный питомец-помощник. Шансы: обычный 40%, редкий 38%, эпический 17%, легендарный 5%." },
	{ Key = "Farm_Expansion", Kind = "Product", Icon = "🗺", Title = "Расширение фермы", Desc = "Сразу открывает следующую зону фермы, не дожидаясь уровня: свинарник → коровник → овчарня." },
	{ Key = "Boost_30", Kind = "Product", Icon = "⚡", Title = "Ускоритель на 30 минут", Desc = "Грядки, постройки и животные работают в 2 раза быстрее." },
	{ Key = "Finish_All", Kind = "Product", Icon = "⏩", Title = "Готово сейчас", Desc = "Все посадки и работы в постройках завершаются сразу. Сытые и чистые животные сразу дают продукцию." },
	{ Key = "Feed_Pack", Kind = "Product", Icon = "🎒", Title = "Мешок корма", Desc = "По 10 корма каждого открытого вида (если хватит места в амбаре)." },
	{ Key = "Fertilizer_5", Kind = "Product", Icon = "🌱", Title = "Удобрение ×5", Desc = "Удобренная грядка даёт в 2 раза больше урожая." },
	{ Key = "Golden_Hen", Kind = "Product", Icon = "🐓", Title = "Золотая курица", Desc = "Редкое животное для курятника. Несёт золотые яйца для дорогих заказов." },
	{ Key = "Rainbow_Sheep", Kind = "Product", Icon = "🌈", Title = "Радужная овечка", Desc = "Редкое животное для овчарни. Даёт радужную шерсть." },
	{ Key = "Decor_Gazebo", Kind = "Product", Icon = "🏡", Title = "Беседка", Desc = "Эксклюзивное украшение фермы с гирляндой." },
	{ Key = "Decor_Fountain", Kind = "Product", Icon = "⛲", Title = "Фонтан", Desc = "Эксклюзивный фонтан со струями воды." },
	{ Key = "Decor_Balloon", Kind = "Product", Icon = "🎈", Title = "Воздушный шар", Desc = "Эксклюзивный воздушный шар парит над фермой." },
} :: any)

-- =====================================================================
-- 2. ДАННЫЕ
-- =====================================================================
Config.Data = {
	-- Новая игра-ферма: сохранения версии с яйцами за Robux не подхватываются.
	StoreName = "HenHavenFarm_Players_v1",
	TopXpStore = "HenHavenFarm_TopXP_v1",
	TopLikesStore = "HenHavenFarm_TopLikes_v1",
	AutosaveInterval = 60,
	SessionLockTimeout = 150,
	LoadRetries = 6,
	MaxProcessedReceipts = 60,
	LeaderboardRefresh = 120,
}

-- =====================================================================
-- 3. РЕЖИМ ТЕСТА В STUDIO: всё быстрее, чтобы не ждать часами
-- =====================================================================
-- Тестировщики на живом сервере: им видна панель отладки (уровни, монеты, земля,
-- быстрые таймеры). Владелец игры и его друзья на Roblox — автоматически.
-- Чтобы выключить для релиза: Enabled = false.
Config.Testers = {
	Enabled = true,
	OwnerAndFriends = true, -- владелец игры (если игра на личном аккаунте) и его друзья
	UserIds = {} :: { number }, -- дополнительные тестировщики по UserId
	FastFactor = 0.1, -- «Быстрое время»: таймеры в 10 раз короче
}

Config.Studio = {
	DebugPanel = true,
	TimeScale = 0.05, -- все таймеры (урожай, постройки, животные) в 20 раз быстрее
	StarveTime = 600, -- смерть от голода через 10 минут
	RotTime = 900, -- яйца протухают через 15 минут
	MiniGameCooldown = 10,
	OrderDelay = 5,
	NpcBuyDelay = 20,
	ForceEvent = "WinterFair", -- событие в Studio всегда включено ("" = по календарю)
	FairOrderDelay = 20,
}

-- =====================================================================
-- 4. ПРЕДМЕТЫ
-- Value — базовая цена в монетах (заказы, лавка), Xp — опыт за производство.
-- =====================================================================
Config.Items = ({
	-- Урожай
	Wheat = { Name = "Пшеница", Icon = "🌾", Value = 2, Xp = 1, Kind = "Crop" },
	Corn = { Name = "Кукуруза", Icon = "🌽", Value = 4, Xp = 1, Kind = "Crop" },
	Carrot = { Name = "Морковь", Icon = "🥕", Value = 7, Xp = 2, Kind = "Crop" },
	Sugarcane = { Name = "Сахарный тростник", Icon = "🎋", Value = 10, Xp = 3, Kind = "Crop" },
	Strawberry = { Name = "Клубника", Icon = "🍓", Value = 14, Xp = 4, Kind = "Crop" },
	Pumpkin = { Name = "Тыква", Icon = "🎃", Value = 18, Xp = 5, Kind = "Crop" },
	Cranberry = { Name = "Клюква", Icon = "🍒", Value = 9, Xp = 3, Kind = "Crop", Event = "WinterFair" },
	-- Корм
	ChickenFeed = { Name = "Корм для кур", Icon = "🍚", Value = 3, Xp = 1, Kind = "Feed" },
	CowFeed = { Name = "Корм для коров", Icon = "🥣", Value = 5, Xp = 2, Kind = "Feed" },
	SheepFeed = { Name = "Корм для овец", Icon = "🥗", Value = 7, Xp = 2, Kind = "Feed" },
	PigFeed = { Name = "Корм для поросят", Icon = "🥔", Value = 5, Xp = 2, Kind = "Feed" },
	-- Продукция животных
	Egg = { Name = "Яйцо", Icon = "🥚", Value = 6, Xp = 2, Kind = "Animal" },
	Milk = { Name = "Молоко", Icon = "🥛", Value = 12, Xp = 3, Kind = "Animal" },
	Wool = { Name = "Шерсть", Icon = "🧶", Value = 20, Xp = 4, Kind = "Animal" },
	GoldenEgg = { Name = "Золотое яйцо", Icon = "🌟", Value = 45, Xp = 6, Kind = "Animal" },
	RainbowWool = { Name = "Радужная шерсть", Icon = "🌈", Value = 60, Xp = 8, Kind = "Animal" },
	Truffle = { Name = "Трюфель", Icon = "🍄", Value = 16, Xp = 3, Kind = "Animal" },
	-- Товары
	Bread = { Name = "Хлеб", Icon = "🍞", Value = 12, Xp = 3, Kind = "Goods" },
	CornBread = { Name = "Кукурузная лепёшка", Icon = "🥞", Value = 22, Xp = 4, Kind = "Goods" },
	Cookie = { Name = "Печенье", Icon = "🍪", Value = 40, Xp = 6, Kind = "Goods" },
	PumpkinPie = { Name = "Тыквенный пирог", Icon = "🥧", Value = 65, Xp = 9, Kind = "Goods" },
	StrawberryCake = { Name = "Клубничный торт", Icon = "🍰", Value = 120, Xp = 14, Kind = "Goods" },
	Cream = { Name = "Сливки", Icon = "🍦", Value = 20, Xp = 3, Kind = "Goods" },
	Butter = { Name = "Масло", Icon = "🍮", Value = 34, Xp = 5, Kind = "Goods" },
	Cheese = { Name = "Сыр", Icon = "🧀", Value = 52, Xp = 7, Kind = "Goods" },
	Sugar = { Name = "Сахар", Icon = "🍬", Value = 16, Xp = 3, Kind = "Goods" },
	Syrup = { Name = "Сироп", Icon = "🍯", Value = 30, Xp = 5, Kind = "Goods" },
	Scarf = { Name = "Шарф", Icon = "🧣", Value = 55, Xp = 7, Kind = "Goods" },
	Sweater = { Name = "Свитер", Icon = "🧥", Value = 90, Xp = 11, Kind = "Goods" },
	RainbowHat = { Name = "Радужная шапка", Icon = "🎩", Value = 150, Xp = 16, Kind = "Goods" },
	Mittens = { Name = "Варежки", Icon = "🧤", Value = 34, Xp = 5, Kind = "Goods" },
	IceCream = { Name = "Мороженое", Icon = "🍨", Value = 75, Xp = 10, Kind = "Goods" },
	TruffleSoup = { Name = "Грибной суп", Icon = "🍲", Value = 42, Xp = 6, Kind = "Goods" },
	TruffleSauce = { Name = "Трюфельный соус", Icon = "🥫", Value = 40, Xp = 6, Kind = "Goods" },
	TrufflePasta = { Name = "Паста с трюфелем", Icon = "🍝", Value = 60, Xp = 8, Kind = "Goods" },
	TrufflePizza = { Name = "Пицца с трюфелем", Icon = "🍕", Value = 130, Xp = 15, Kind = "Goods" },
	CranberryMuffin = { Name = "Клюквенный кекс", Icon = "🧁", Value = 48, Xp = 7, Kind = "Goods", Event = "WinterFair" },
	CranberryDrink = { Name = "Клюквенный морс", Icon = "🍹", Value = 38, Xp = 6, Kind = "Goods", Event = "WinterFair" },
} :: any)

-- Порядок предметов в амбаре.
Config.ItemOrder = {
	"Wheat", "Corn", "Carrot", "Sugarcane", "Strawberry", "Pumpkin", "Cranberry",
	"ChickenFeed", "PigFeed", "CowFeed", "SheepFeed",
	"Egg", "Truffle", "Milk", "Wool", "GoldenEgg", "RainbowWool",
	"Bread", "CornBread", "Cookie", "PumpkinPie", "StrawberryCake", "CranberryMuffin",
	"Sugar", "Syrup", "CranberryDrink",
	"TruffleSoup", "TruffleSauce", "TrufflePasta", "TrufflePizza",
	"Cream", "Butter", "Cheese", "IceCream",
	"Mittens", "Scarf", "Sweater", "RainbowHat",
}

-- =====================================================================
-- 5. ГРЯДКИ
-- Посадка тратит 1 единицу урожая из амбара. Если его нет — семена за монеты (SeedCost).
-- Урожай: Yield штук (удобрение удваивает).
-- =====================================================================
Config.Crops = ({
	{ Id = "Wheat", Level = 1, GrowTime = 2 * 60, Yield = 2, SeedCost = 1, Color = Color3.fromRGB(236, 200, 90) },
	{ Id = "Corn", Level = 1, GrowTime = 5 * 60, Yield = 2, SeedCost = 2, Color = Color3.fromRGB(250, 214, 60) },
	{ Id = "Carrot", Level = 3, GrowTime = 10 * 60, Yield = 2, SeedCost = 4, Color = Color3.fromRGB(245, 130, 40) },
	{ Id = "Sugarcane", Level = 5, GrowTime = 20 * 60, Yield = 2, SeedCost = 6, Color = Color3.fromRGB(150, 210, 90) },
	{ Id = "Strawberry", Level = 9, GrowTime = 30 * 60, Yield = 2, SeedCost = 8, Color = Color3.fromRGB(230, 50, 70) },
	{ Id = "Pumpkin", Level = 11, GrowTime = 45 * 60, Yield = 2, SeedCost = 10, Color = Color3.fromRGB(240, 140, 30) },
	-- Сезонная культура: сажать можно только во время события (Event).
	{ Id = "Cranberry", Level = 1, GrowTime = 15 * 60, Yield = 2, SeedCost = 3, Color = Color3.fromRGB(200, 30, 60), Event = "WinterFair" },
} :: any)

Config.Fields = {
	Base = 6, -- открыто с начала
	Max = 14, -- можно докупить до этого числа
	VipExtra = 2, -- VIP-фермер: ещё 2 грядки сверх Max
	-- Цена и уровень для грядки номер Base+1 .. Max.
	Costs = {
		{ Cost = 60, Level = 2 },
		{ Cost = 120, Level = 3 },
		{ Cost = 200, Level = 4 },
		{ Cost = 300, Level = 5 },
		{ Cost = 450, Level = 6 },
		{ Cost = 650, Level = 8 },
		{ Cost = 900, Level = 10 },
		{ Cost = 1200, Level = 12 },
	},
}

-- =====================================================================
-- 6. ЖИВОТНЫЕ
-- Цикл: животное сытое и чистое → через Time даёт продукцию → снова голодное и грязное.
-- Таймер идёт, только пока животное сыто и чисто (и пока вы не в игре тоже).
-- Без корма StarveTime животное погибает.
-- =====================================================================
-- Свиньи, коровы и овцы живут в зонах расширения (см. Config.Expansions): уровень у них 1,
-- потому что доступ к ним открывает само расширение.
Config.Animals = ({
	Chicken = { Name = "Курица", Icon = "🐔", Pen = "Coop", Feed = "ChickenFeed", Product = "Egg", Time = 20 * 60, Cost = 50, Level = 1 },
	Pig = { Name = "Поросёнок", Icon = "🐷", Pen = "PigPen", Feed = "PigFeed", Product = "Truffle", Time = 40 * 60, Cost = 200, Level = 1 },
	Cow = { Name = "Корова", Icon = "🐄", Pen = "CowBarn", Feed = "CowFeed", Product = "Milk", Time = 60 * 60, Cost = 300, Level = 1 },
	Sheep = { Name = "Овечка", Icon = "🐑", Pen = "SheepPen", Feed = "SheepFeed", Product = "Wool", Time = 2 * 60 * 60, Cost = 500, Level = 1 },
	GoldenHen = { Name = "Золотая курица", Icon = "🐓", Pen = "Coop", Feed = "ChickenFeed", Product = "GoldenEgg", Time = 45 * 60, Cost = 0, Level = 1, Rare = true },
	RainbowSheep = { Name = "Радужная овечка", Icon = "🌈", Pen = "SheepPen", Feed = "SheepFeed", Product = "RainbowWool", Time = 2 * 60 * 60, Cost = 0, Level = 1, Rare = true },
} :: any)

Config.AnimalStarveTime = 12 * 60 * 60 -- 12 часов без корма = гибель

Config.Pens = ({
	Coop = { Name = "Курятник", Icon = "🐔", Capacity = 6, Cost = 0, Level = 1, Animal = "Chicken" },
	PigPen = { Name = "Свинарник", Icon = "🐷", Capacity = 4, Cost = 0, Level = 1, Animal = "Pig" },
	CowBarn = { Name = "Коровник", Icon = "🐄", Capacity = 4, Cost = 0, Level = 1, Animal = "Cow" },
	SheepPen = { Name = "Овчарня", Icon = "🐑", Capacity = 4, Cost = 0, Level = 1, Animal = "Sheep" },
} :: any)
Config.PenOrder = { "Coop", "PigPen", "CowBarn", "SheepPen" }

-- =====================================================================
-- 6б. РАСШИРЕНИЯ ФЕРМЫ
-- Зоны открываются строго по порядку. Открыть зону можно бесплатно, когда игрок
-- достиг уровня Level, или сразу за Robux (продукт Farm_Expansion в магазине).
-- При открытии загон строится сам, а первое животное и немного корма — в подарок.
-- Постройку зоны (Building) игрок строит за монеты.
-- =====================================================================
Config.Expansions = ({
	{ Id = "Pigs", Name = "Свиная полянка", Icon = "🐷", Level = 6, Pen = "PigPen", Building = "TruffleKitchen", GiftFeed = 6,
		Desc = "Поросята ищут в земле трюфели. Из них на трюфельной кухне готовят суп, соус, пасту и пиццу." },
	{ Id = "Cows", Name = "Коровий луг", Icon = "🐄", Level = 10, Pen = "CowBarn", Building = "Dairy", GiftFeed = 6,
		Desc = "Коровы дают молоко. В молочной из него делают сливки, масло, сыр и мороженое." },
	{ Id = "Sheep", Name = "Овечий холм", Icon = "🐑", Level = 14, Pen = "SheepPen", Building = "Loom", GiftFeed = 6,
		Desc = "Овечки дают шерсть. В швейной мастерской из неё вяжут варежки, шарфы и свитеры." },
} :: any)

-- =====================================================================
-- 7. ПОСТРОЙКИ И РЕЦЕПТЫ
-- =====================================================================
Config.Buildings = ({
	FeedMill = { Name = "Кормовой завод", Icon = "🏭", Cost = 0, Level = 1, Color = Color3.fromRGB(200, 140, 70) },
	Bakery = { Name = "Пекарня", Icon = "🥖", Cost = 150, Level = 2, Color = Color3.fromRGB(230, 170, 110) },
	SugarMill = { Name = "Сахарный завод", Icon = "🍬", Cost = 800, Level = 5, Color = Color3.fromRGB(240, 150, 190) },
	-- Постройки в зонах расширения (открываются вместе с зоной)
	TruffleKitchen = { Name = "Трюфельная кухня", Icon = "🍳", Cost = 400, Level = 1, Color = Color3.fromRGB(150, 110, 80) },
	Dairy = { Name = "Молочная", Icon = "🧀", Cost = 600, Level = 1, Color = Color3.fromRGB(120, 170, 230) },
	Loom = { Name = "Швейная мастерская", Icon = "🧵", Cost = 1000, Level = 1, Color = Color3.fromRGB(170, 120, 220) },
} :: any)
Config.BuildingOrder = { "FeedMill", "Bakery", "SugarMill", "TruffleKitchen", "Dairy", "Loom" }
Config.QueueSize = 3 -- работ в очереди одной постройки (VIP +1)
Config.ReadySlots = 6 -- сколько готовых товаров может ждать в постройке

-- Out — что получится, Count — сколько штук, In — что нужно.
Config.Recipes = ({
	{ Id = "ChickenFeed", Building = "FeedMill", Level = 1, Time = 3 * 60, Count = 3, In = { Wheat = 2, Corn = 1 } },
	-- Корм для животных из расширений: доступен, когда открыта их зона.
	{ Id = "PigFeed", Building = "FeedMill", Level = 1, Time = 5 * 60, Count = 3, In = { Corn = 2, Carrot = 1 } },
	{ Id = "CowFeed", Building = "FeedMill", Level = 1, Time = 6 * 60, Count = 3, In = { Corn = 2, Wheat = 1 } },
	{ Id = "SheepFeed", Building = "FeedMill", Level = 1, Time = 10 * 60, Count = 3, In = { Carrot = 2, Corn = 1 } },
	{ Id = "Bread", Building = "Bakery", Level = 2, Time = 5 * 60, Count = 1, In = { Wheat = 3 } },
	{ Id = "CornBread", Building = "Bakery", Level = 3, Time = 10 * 60, Count = 1, In = { Corn = 2, Egg = 1 } },
	{ Id = "Cookie", Building = "Bakery", Level = 6, Time = 20 * 60, Count = 1, In = { Wheat = 2, Egg = 1, Sugar = 1 } },
	{ Id = "PumpkinPie", Building = "Bakery", Level = 11, Time = 40 * 60, Count = 1, In = { Pumpkin = 1, Wheat = 2, Egg = 1 } },
	{ Id = "StrawberryCake", Building = "Bakery", Level = 12, Time = 60 * 60, Count = 1, In = { Strawberry = 2, Cream = 1, Wheat = 2, Egg = 1 } },
	{ Id = "CranberryMuffin", Building = "Bakery", Level = 2, Time = 15 * 60, Count = 1, In = { Cranberry = 2, Wheat = 2, Egg = 1 }, Event = "WinterFair" },
	{ Id = "Sugar", Building = "SugarMill", Level = 5, Time = 10 * 60, Count = 1, In = { Sugarcane = 1 } },
	{ Id = "Syrup", Building = "SugarMill", Level = 8, Time = 20 * 60, Count = 1, In = { Sugarcane = 2 } },
	{ Id = "CranberryDrink", Building = "SugarMill", Level = 5, Time = 15 * 60, Count = 1, In = { Cranberry = 3, Sugar = 1 }, Event = "WinterFair" },
	-- Трюфельная кухня (свиная полянка)
	{ Id = "TruffleSoup", Building = "TruffleKitchen", Level = 1, Time = 15 * 60, Count = 1, In = { Truffle = 1, Carrot = 2, Corn = 1 } },
	{ Id = "TruffleSauce", Building = "TruffleKitchen", Level = 1, Time = 20 * 60, Count = 1, In = { Truffle = 2, Egg = 1 } },
	{ Id = "TrufflePasta", Building = "TruffleKitchen", Level = 8, Time = 30 * 60, Count = 1, In = { Truffle = 1, Wheat = 3, Egg = 1 } },
	{ Id = "TrufflePizza", Building = "TruffleKitchen", Level = 12, Time = 60 * 60, Count = 1, In = { TruffleSauce = 1, Wheat = 3, Cheese = 1 } },
	-- Молочная (коровий луг)
	{ Id = "Cream", Building = "Dairy", Level = 1, Time = 10 * 60, Count = 1, In = { Milk = 1 } },
	{ Id = "Butter", Building = "Dairy", Level = 1, Time = 20 * 60, Count = 1, In = { Milk = 2 } },
	{ Id = "Cheese", Building = "Dairy", Level = 1, Time = 30 * 60, Count = 1, In = { Milk = 3 } },
	{ Id = "IceCream", Building = "Dairy", Level = 11, Time = 40 * 60, Count = 1, In = { Cream = 1, Sugar = 1, Strawberry = 1 } },
	-- Швейная мастерская (овечий холм)
	{ Id = "Mittens", Building = "Loom", Level = 1, Time = 20 * 60, Count = 1, In = { Wool = 1 } },
	{ Id = "Scarf", Building = "Loom", Level = 1, Time = 30 * 60, Count = 1, In = { Wool = 2 } },
	{ Id = "Sweater", Building = "Loom", Level = 16, Time = 60 * 60, Count = 1, In = { Wool = 3, Strawberry = 1 } },
	{ Id = "RainbowHat", Building = "Loom", Level = 1, Time = 60 * 60, Count = 1, In = { RainbowWool = 1, Wool = 1 } },
} :: any)

-- =====================================================================
-- 8. АМБАР, УРОВНИ, ЗАКАЗЫ
-- =====================================================================
Config.Barn = {
	Base = 50,
	Step = 25, -- каждое улучшение
	MaxUpgrades = 10,
	UpgradeCost = function(n: number): number -- n = номер улучшения (1..)
		return 150 + (n - 1) * 150
	end,
	BigBarnBonus = 100,
}

Config.Levels = {
	Max = 30,
	-- Сколько опыта нужно, чтобы перейти с уровня n на n+1.
	-- Уровни 1–5 быстрые (первый час), дальше подъём круче: коровы (ур. 10) примерно
	-- через 4–5 дней игры, овцы (ур. 14) примерно через неделю.
	XpToNext = function(n: number): number
		if n < 5 then
			return math.floor(25 * n ^ 1.45)
		end
		return math.floor(25 * n ^ 1.8)
	end,
	CoinsPerLevel = 50, -- подарок за новый уровень (× номер уровня)
}

-- Особые награды на некоторых уровнях (сверх монет). Decor = украшение в подарок,
-- BarnUpgrade = бесплатное улучшение амбара. Новые зоны и дом фермера показываются сами.
Config.LevelRewards = ({
	[2] = { Fertilizer = 1 },
	[3] = { Items = { ChickenFeed = 6 }, Fertilizer = 1 },
	[4] = { Fertilizer = 2 },
	[5] = { Coins = 200, Items = { Wheat = 10, Corn = 10 } },
	[6] = { Fertilizer = 2 },
	[7] = { Decor = "Flowerbed" },
	[8] = { BarnUpgrade = 1 },
	[9] = { Fertilizer = 3 },
	[10] = { Coins = 500 },
	[12] = { BarnUpgrade = 1, Fertilizer = 3 },
	[13] = { Decor = "Lanterns" },
	[15] = { Coins = 800, Fertilizer = 5 },
	[18] = { BarnUpgrade = 1 },
	[20] = { Coins = 1200, Decor = "Statue" },
	[25] = { Coins = 2000, Fertilizer = 10 },
	[30] = { Coins = 5000, Decor = "GoldenStatue" },
} :: any)

-- Дом фермера: растёт вместе с уровнем, его видят все гости фермы.
Config.Farmhouse = ({
	{ Level = 1, Name = "Домик фермера" },
	{ Level = 5, Name = "Фермерский дом" },
	{ Level = 10, Name = "Большой дом" },
	{ Level = 15, Name = "Усадьба" },
	{ Level = 20, Name = "Поместье" },
	{ Level = 25, Name = "Замок фермера" },
} :: any)

Config.Orders = {
	-- Сколько мест на доске заказов в зависимости от уровня.
	Slots = { { Level = 1, Count = 3 }, { Level = 3, Count = 4 }, { Level = 5, Count = 5 }, { Level = 8, Count = 6 } },
	CoinMultiplier = 1.6, -- награда = ценность товаров × множитель
	XpMultiplier = 0.5,
	NextDelay = 30, -- новый заказ после выполнения, сек
	DiscardDelay = 90, -- новый заказ после отказа, сек
	Customers = { "Бабушка Нина", "Дядя Фёдор", "Почтальон Пётр", "Тётя Маша", "Кузнец Иван", "Пекарь Алёна", "Учитель Борис", "Повар Лиза", "Рыбак Степан", "Мэр Василий" },
}

-- =====================================================================
-- 9. ЛАВКА: торговля между игроками за монеты
-- =====================================================================
Config.Stall = {
	Slots = 4,
	VipExtra = 2,
	MaxQty = 10,
	MaxPriceMultiplier = 3, -- цена не выше ценности × 3
	NpcBuyDelay = 4 * 60, -- если никто не купил, через столько сек товар может забрать покупатель-сосед
	NpcMaxMultiplier = 1.5, -- соседи покупают только если цена не выше ценности × 1.5
	NpcNames = { "Соседка Марта", "Фермер Гоша", "Тётушка Роза", "Повар Лиза", "Дед Михей" },
}

-- =====================================================================
-- 10. ЯЙЦА: протухание и рисунки
-- =====================================================================
Config.Egg = {
	RotTime = 3 * 24 * 60 * 60, -- обычные яйца в амбаре портятся через 3 дня → удобрение
	FertilizerPerEgg = 1,
	MaxPainted = 8, -- расписных яиц в галерее
	DrawWidth = 10,
	DrawHeight = 12,
	Palette = {
		Color3.fromRGB(30, 30, 36),
		Color3.fromRGB(235, 70, 70),
		Color3.fromRGB(255, 160, 40),
		Color3.fromRGB(255, 220, 60),
		Color3.fromRGB(80, 190, 90),
		Color3.fromRGB(70, 150, 240),
		Color3.fromRGB(160, 90, 230),
		Color3.fromRGB(255, 255, 255),
	},
}

-- =====================================================================
-- 11. СТАРТ И УКРАШЕНИЯ
-- =====================================================================
Config.Start = {
	Coins = 150,
	Items = { Wheat = 6, Corn = 4, ChickenFeed = 3 },
	Chickens = 2,
	Fertilizer = 1,
}

-- Украшения за монеты (Robux = только эксклюзивные из магазина). Likes — сколько «уюта» добавляет.
Config.Decor = ({
	{ Id = "Flowerbed", Title = "Клумба", Icon = "🌷", Cost = 80, Level = 1 },
	{ Id = "Scarecrow", Title = "Пугало", Icon = "🎃", Cost = 150, Level = 2 },
	{ Id = "Lanterns", Title = "Фонари", Icon = "🏮", Cost = 250, Level = 3 },
	{ Id = "Bench", Title = "Скамейка", Icon = "💺", Cost = 200, Level = 4 },
	{ Id = "AppleTree", Title = "Яблоня", Icon = "🍎", Cost = 400, Level = 5 },
	{ Id = "Windmill", Title = "Мельница", Icon = "🌀", Cost = 900, Level = 6 },
	{ Id = "Pond", Title = "Пруд с утками", Icon = "🦆", Cost = 1500, Level = 8 },
	{ Id = "Gazebo", Title = "Беседка", Icon = "🏡", Robux = "Decor_Gazebo" },
	{ Id = "Fountain", Title = "Фонтан", Icon = "⛲", Robux = "Decor_Fountain" },
	{ Id = "Balloon", Title = "Воздушный шар", Icon = "🎈", Robux = "Decor_Balloon" },
	-- Награды: за уровни и за сезонные события (не продаются)
	{ Id = "Statue", Title = "Статуя курицы", Icon = "🗿", Reward = "Уровень 20" },
	{ Id = "GoldenStatue", Title = "Золотая статуя", Icon = "🏆", Reward = "Уровень 30" },
	{ Id = "XmasTree", Title = "Праздничная ёлка", Icon = "🎄", Reward = "Зимняя ярмарка" },
	{ Id = "Snowman", Title = "Снеговик", Icon = "⛄", Reward = "Зимняя ярмарка" },
	{ Id = "Sleigh", Title = "Сани с подарками", Icon = "🛷", Reward = "Зимняя ярмарка" },
} :: any)

-- =====================================================================
-- 12. ЕЖЕДНЕВНЫЕ НАГРАДЫ, ЗАДАНИЯ, СОСЕДИ
-- =====================================================================
Config.Daily = {
	Rewards = {
		{ Coins = 50 },
		{ Coins = 75, Items = { ChickenFeed = 3 } },
		{ Coins = 100 },
		{ Coins = 125, Fertilizer = 1 },
		{ Coins = 150, Items = { Wheat = 5, Corn = 5 } },
		{ Coins = 200 },
		{ Coins = 300, Fertilizer = 2 },
	},
	QuestsPerDay = 3,
}

Config.Quests = ({
	{ Id = "Harvest", Title = "Соберите урожай", Goal = 8, Coins = 50 },
	{ Id = "Plant", Title = "Посадите грядки", Goal = 6, Coins = 30 },
	{ Id = "Feed", Title = "Покормите животных", Goal = 4, Coins = 50 },
	{ Id = "Wash", Title = "Помойте животных", Goal = 4, Coins = 40 },
	{ Id = "Collect", Title = "Соберите продукцию животных", Goal = 4, Coins = 50 },
	{ Id = "Produce", Title = "Сделайте товары в постройках", Goal = 3, Coins = 60 },
	{ Id = "Order", Title = "Выполните заказы", Goal = 2, Coins = 80 },
	{ Id = "Catch", Title = "Поймайте сбежавших цыплят", Goal = 10, Coins = 60 },
	{ Id = "Draw", Title = "Распишите яйцо", Goal = 1, Coins = 40 },
	{ Id = "Like", Title = "Поставьте лайк ферме соседа", Goal = 1, Coins = 30 },
	{ Id = "Sell", Title = "Продайте товар в лавке", Goal = 1, Coins = 50 },
	{ Id = "Help", Title = "Помогите соседу с заказом", Goal = 1, Coins = 60 },
} :: any)

-- Недельные цели: 5 больших целей на неделю (новые каждый понедельник) и сундук за все.
Config.Weekly = ({
	Count = 5,
	Chest = { Coins = 1500, Fertilizer = 5, Xp = 150 },
	Pool = {
		{ Id = "Harvest", Title = "Соберите урожай", Goal = 120, Coins = 250, Xp = 30 },
		{ Id = "Plant", Title = "Посадите грядки", Goal = 90, Coins = 200, Xp = 25 },
		{ Id = "Order", Title = "Выполните заказы", Goal = 20, Coins = 450, Xp = 50 },
		{ Id = "Produce", Title = "Сделайте товары в постройках", Goal = 35, Coins = 350, Xp = 40 },
		{ Id = "Collect", Title = "Соберите продукцию животных", Goal = 50, Coins = 300, Xp = 35 },
		{ Id = "Feed", Title = "Покормите животных", Goal = 50, Coins = 250, Xp = 30 },
		{ Id = "Help", Title = "Помогите соседям с заказами", Goal = 3, Coins = 400, Xp = 40 },
		{ Id = "Like", Title = "Поставьте лайки фермам", Goal = 7, Coins = 200, Xp = 20 },
		{ Id = "Sell", Title = "Продайте товары в лавке", Goal = 6, Coins = 300, Xp = 30 },
		{ Id = "Catch", Title = "Поймайте сбежавших цыплят", Goal = 40, Coins = 250, Xp = 25 },
	},
} :: any)

-- =====================================================================
-- 12б. СЕЗОННЫЕ СОБЫТИЯ
-- Событие идёт с From по To (месяц, день; по UTC). Если To раньше From, событие
-- переходит через Новый год. Studio: Config.Studio.ForceEvent включает событие всегда.
-- Очки события (Currency) дают ярмарочные заказы, обычные заказы и помощь соседям.
-- За очки по шкале Track выдаются награды, в том числе сезонные украшения.
-- =====================================================================
Config.Events = ({
	{
		Id = "WinterFair",
		Name = "Зимняя ярмарка",
		Icon = "❄",
		From = { Month = 12, Day = 1 },
		To = { Month = 1, Day = 15 },
		Currency = "Снежинки",
		CurrencyIcon = "❄",
		Desc = "Сажайте клюкву, пеките клюквенные кексы и варите морс. Выполняйте ярмарочные заказы и собирайте снежинки!",
		PerOrder = 2, -- снежинок за любой обычный заказ
		PerHelp = 3, -- снежинок за помощь соседу
		FairOrders = 3, -- сколько ярмарочных заказов одновременно
		FairOrderDelay = 10 * 60, -- новый ярмарочный заказ после выполнения, сек
		Track = {
			{ Points = 15, Coins = 150 },
			{ Points = 40, Decor = "XmasTree" },
			{ Points = 80, Coins = 300, Fertilizer = 3 },
			{ Points = 130, Decor = "Snowman" },
			{ Points = 200, Coins = 600, Items = { Cranberry = 10 } },
			{ Points = 300, Decor = "Sleigh" },
			{ Points = 450, Coins = 1500, Fertilizer = 6 },
		},
	},
} :: any)

-- =====================================================================
-- 12в. СОСЕДИ И ДРУЗЬЯ: помощь с заказами
-- Гость может выполнить заказ на доске соседа своими товарами. Гость получает
-- награду заказа, хозяин — бонусный опыт, а заказ на доске сменяется новым.
-- =====================================================================
-- =====================================================================
-- ПИТОМЦЫ-ПОМОЩНИКИ: бегают за игроком и ускоряют ферму. Чем выше редкость, тем сильнее буст.
-- =====================================================================
Config.Pets = ({
	Level = 3, -- с какого уровня открываются питомцы
	MaxOwned = 60, -- сколько питомцев можно хранить
	Slots = 3, -- сколько питомцев можно взять с собой (их бусты складываются)
	VipSlots = 1, -- +1 место для VIP-фермера
	MaxBoost = 0.6, -- предел одного буста (60%)
	Rarities = {
		{ Id = "Common", Name = "Обычный", Color = Color3.fromRGB(200, 205, 215), Boost = 0.05, Release = 150 },
		{ Id = "Rare", Name = "Редкий", Color = Color3.fromRGB(80, 170, 255), Boost = 0.10, Release = 500 },
		{ Id = "Epic", Name = "Эпический", Color = Color3.fromRGB(190, 110, 255), Boost = 0.20, Release = 1500 },
		{ Id = "Legendary", Name = "Легендарный", Color = Color3.fromRGB(255, 200, 50), Boost = 0.35, Release = 5000 },
	},
	-- Boost: Crops — грядки растут быстрее, Animals — животные быстрее дают продукцию,
	-- Production — постройки работают быстрее, Coins — больше монет за заказы, Xp — больше опыта за заказы.
	Types = {
		{ Id = "Cat", Name = "Котик", Icon = "🐱", Boost = "Crops", Color = Color3.fromRGB(245, 160, 70) },
		{ Id = "Dog", Name = "Пёсик", Icon = "🐶", Boost = "Animals", Color = Color3.fromRGB(190, 140, 90) },
		{ Id = "Bear", Name = "Мишка", Icon = "🐻", Boost = "Production", Color = Color3.fromRGB(140, 95, 60) },
		{ Id = "Fox", Name = "Лисичка", Icon = "🦊", Boost = "Coins", Color = Color3.fromRGB(240, 110, 40) },
		{ Id = "Owl", Name = "Совёнок", Icon = "🦉", Boost = "Xp", Color = Color3.fromRGB(170, 150, 120) },
	},
	BoostNames = {
		Crops = "🌾 Грядки растут быстрее",
		Animals = "🐔 Животные быстрее дают продукцию",
		Production = "🏭 Постройки работают быстрее",
		Coins = "💰 Больше монет за заказы",
		Xp = "⭐ Больше опыта за заказы",
	},
	-- Яйца. Шансы в процентах, порядок как в Rarities. Шансы всегда показываются игроку.
	Eggs = {
		{ Id = "Basic", Name = "Яйцо питомца", Icon = "🥚", Price = 6000, Odds = { Common = 70, Rare = 24, Epic = 5, Legendary = 1 } },
		{ Id = "Star", Name = "Звёздное яйцо питомца", Icon = "🌟", Product = "Pet_Egg", Odds = { Common = 40, Rare = 38, Epic = 17, Legendary = 5 } },
	},
	-- Обмен между игроками: только питомцы и монеты, обе стороны подтверждают.
	Trade = {
		Level = 3,
		MaxPets = 8, -- питомцев с одной стороны
		MaxCoins = 1000000,
		Countdown = 3, -- секунды после «Готов» у обоих, за которые можно отменить
		InviteCooldown = 8,
	},
} :: any)

Config.Social = {
	HelpsPerDay = 5, -- сколько раз в день можно помочь соседям
	HostXp = 10, -- опыт хозяину фермы за помощь гостя
	VisitorLog = 12, -- сколько последних визитов помнит ферма
}

Config.Likes = {
	PerDay = 10, -- сколько лайков игрок может поставить за день
	CoinsForLiker = 5,
	XpForOwner = 3,
}

-- =====================================================================
-- 13. МИНИ-ИГРА «СБЕЖАВШИЕ ЦЫПЛЯТА»
-- =====================================================================
Config.MiniGame = {
	Chicks = 8,
	Duration = 40,
	CoinsPerChick = 5,
	BonusAllCaught = 20,
	Cooldown = 3 * 60,
	Speed = 7,
}

Config.Boost = {
	Duration = 30 * 60,
	Multiplier = 2,
}

-- =====================================================================
-- 9. ЗВУКИ И МУЗЫКА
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
	PlotSize = 110,
	PlotRadius = 175,
	SquareSize = 130,
	ExistingMapName = "HenHavenFarmMap",
	MapVersion = 3, -- карта из файла другой версии пересобирается
	ExpansionDepth = 50, -- глубина земли расширений за задним забором участка
}

-- Графика: смена дня и ночи, живность вокруг игрока.
Config.Graphics = {
	DayNight = true, -- false = всегда солнечный день (FixedClockTime)
	FixedClockTime = 14.5,
	DayMinutes = 16, -- сколько реальных минут длится день (06:00–19:30)
	NightMinutes = 4, -- и ночь (19:30–06:00), ночь короче и остаётся светлой
	Butterflies = 10,
	Birds = 6,
	LampsOnAt = 18.6, -- фонари зажигаются вечером…
	LampsOffAt = 6.4, -- …и гаснут утром
}

return Config
