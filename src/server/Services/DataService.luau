--!strict
-- Сохранение прогресса фермы: DataStore с блокировкой сессии, автосейв, BindToClose
-- и безопасный fallback в память для локального теста без API Services.

local DataStoreService = game:GetService("DataStoreService")
local HttpService = game:GetService("HttpService")
local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local GameData = require(ReplicatedStorage.Shared.GameData)

local DataService = {}
DataService.Mode = "DataStore" -- или "Memory"

local store: DataStore? = nil
local memoryProfiles: { [number]: any } = {}

local function deepCopy(value: any): any
	if type(value) ~= "table" then
		return value
	end
	local out = {}
	for k, v in value do
		out[k] = deepCopy(v)
	end
	return out
end
DataService.DeepCopy = deepCopy

local function randomName(kind: string): string
	local names = GameData.AnimalNames[kind] or GameData.AnimalNames.Chicken
	return names[math.random(1, #names)]
end
DataService.RandomName = randomName

-- Новое животное. Сытое и чистое = сразу начинает работать.
function DataService.NewAnimal(kind: string, fedAndClean: boolean?): any
	local now = os.time()
	return {
		Type = kind,
		Name = randomName(kind),
		Progress = 0,
		Fed = fedAndClean == true,
		Clean = fedAndClean == true,
		Ready = false,
		HungrySince = now,
		LastTick = now,
	}
end

function DataService.Default(): any
	local animals = {}
	for i = 1, Config.Start.Chickens do
		animals[i] = DataService.NewAnimal("Chicken", true)
	end
	local fields = {}
	for i = 1, Config.Fields.Base do
		fields[tostring(i)] = {}
	end
	-- две грядки пшеницы уже растут, чтобы новичку было что собрать
	fields["1"] = { Crop = "Wheat", PlantedAt = os.time() - 10000, Duration = 1, Fertilized = false }
	fields["2"] = { Crop = "Wheat", PlantedAt = os.time() - 10000, Duration = 1, Fertilized = false }
	return {
		Version = 1,
		Coins = Config.Start.Coins,
		Xp = 0, -- опыт внутри текущего уровня
		TotalXp = 0,
		Level = 1,
		Items = table.clone(Config.Start.Items),
		EggBatches = {}, -- { {Count, LaidAt} } — для протухания обычных яиц
		Fertilizer = Config.Start.Fertilizer,
		BarnUpgrades = 0,
		Fields = fields, -- ["1".."16"] = {} пусто | { Crop, PlantedAt, Duration, Fertilized }
		Pens = { Coop = { Animals = animals } }, -- построенные загоны
		Buildings = { FeedMill = { Queue = {}, Ready = {} } }, -- построенные постройки
		Decor = {}, -- [Id] = true
		Orders = {},
		Stall = {}, -- выставленные товары
		Painted = {}, -- расписные яйца { Id, Drawing, At }
		NextId = 1,
		PendingAnimals = {}, -- редкие животные, которым не хватило места
		BoostUntil = 0,
		Likes = 0,
		LikesGiven = { Day = 0, Count = 0, Farms = {} },
		Daily = { LastDay = 0, Streak = 0 },
		Quests = { Day = 0, List = {} },
		TutorialDone = false,
		ProcessedReceipts = {},
		Expansions = 0, -- сколько зон расширения открыто (по порядку Config.Expansions)
		Weekly = { Week = 0, List = {}, Chest = false }, -- недельные цели
		Event = { Season = "", Points = 0, Claimed = 0, Orders = {} }, -- сезонное событие
		HelpsGiven = { Day = 0, Count = 0 }, -- помощь соседям с заказами за день
		Visitors = {}, -- журнал гостей { Name, Kind, At }
		Pets = {}, -- питомцы { Id, Type, Rarity, At }
		PetsEquipped = {}, -- Id питомцев, взятых с собой
		Stats = {
			Harvests = 0,
			Orders = 0,
			Produced = 0,
			AnimalsStarved = 0,
			EggsRotted = 0,
			ChicksCaught = 0,
			Sold = 0,
			Helps = 0,
		},
	}
end

-- Добавляет недостающие поля (миграция старых сохранений).
local function reconcile(data: any, template: any)
	for key, value in template do
		if data[key] == nil then
			data[key] = deepCopy(value)
		elseif type(value) == "table" and type(data[key]) == "table" and next(value) ~= nil and #value == 0 then
			reconcile(data[key], value)
		end
	end
end

local function migrate(data: any)
	data.Items = data.Items or {}
	for _, pen in data.Pens do
		pen.Animals = pen.Animals or {}
	end
	-- Коровник и овчарня теперь стоят в зонах расширения: у старых ферм, где они
	-- (или молочная / швейная) уже построены, нужные зоны открываются сразу.
	local need = 0
	for i, e in Config.Expansions do
		if data.Pens[e.Pen] or data.Buildings[e.Building] then
			need = i
		end
	end
	if (data.Expansions or 0) < need then
		data.Expansions = need
	end
end

function DataService.Init(_services: any)
	local ok, err = pcall(function()
		store = DataStoreService:GetDataStore(Config.Data.StoreName)
		if RunService:IsStudio() then
			-- В Studio без включённого «Enable Studio Access to API Services» это бросит ошибку.
			(store :: DataStore):GetAsync("__probe")
		end
	end)
	if not ok then
		DataService.Mode = "Memory"
		store = nil
		warn("[HenHaven] DataStore недоступен, включён режим памяти (прогресс не сохранится): " .. tostring(err))
	else
		DataService.Mode = "DataStore"
	end
end

local function waitForBudget(requestType: Enum.DataStoreRequestType)
	local deadline = os.clock() + 8
	while DataStoreService:GetRequestBudgetForRequestType(requestType) < 1 and os.clock() < deadline do
		task.wait(0.5)
	end
end

local function lockId(): string
	if game.JobId ~= "" then
		return game.JobId
	end
	return "studio-" .. tostring(game.PlaceId)
end

-- Загружает профиль и ставит блокировку сессии. Возвращает данные или nil + причину.
function DataService.Load(userId: number): (any?, string?)
	if DataService.Mode == "Memory" or not store then
		local existing = memoryProfiles[userId]
		local data = existing and deepCopy(existing) or DataService.Default()
		reconcile(data, DataService.Default())
		migrate(data)
		return data, nil
	end

	local key = "u_" .. userId
	local myLock = lockId()
	local lastErr: string? = nil

	for attempt = 1, Config.Data.LoadRetries do
		local lockedByOther = false
		local loaded: any = nil
		waitForBudget(Enum.DataStoreRequestType.UpdateAsync)
		local ok, err = pcall(function()
			(store :: DataStore):UpdateAsync(key, function(old: any)
				old = old or {}
				local lock = old.Lock
				if lock and lock.JobId ~= myLock and (os.time() - (lock.Time or 0)) < Config.Data.SessionLockTimeout then
					lockedByOther = true
					return nil -- отмена записи
				end
				old.Lock = { JobId = myLock, Time = os.time() }
				old.Data = old.Data or DataService.Default()
				loaded = old.Data
				return old
			end)
		end)
		if ok and loaded then
			reconcile(loaded, DataService.Default())
			migrate(loaded)
			return loaded, nil
		end
		if not ok then
			lastErr = tostring(err)
			warn(string.format("[HenHaven] Ошибка загрузки %d (попытка %d): %s", userId, attempt, tostring(err)))
		elseif lockedByOther then
			lastErr = "Профиль открыт на другом сервере"
		end
		task.wait(math.min(2 ^ attempt, 15))
	end

	return nil, lastErr or "Не удалось загрузить профиль"
end

-- Сохраняет профиль. release = true снимает блокировку (выход игрока).
function DataService.Save(userId: number, data: any, release: boolean?): boolean
	if DataService.Mode == "Memory" or not store then
		memoryProfiles[userId] = deepCopy(data)
		return true
	end

	local key = "u_" .. userId
	local myLock = lockId()
	local stolen = false
	waitForBudget(Enum.DataStoreRequestType.UpdateAsync)
	local ok, err = pcall(function()
		(store :: DataStore):UpdateAsync(key, function(old: any)
			old = old or {}
			local lock = old.Lock
			if lock and lock.JobId ~= myLock and (os.time() - (lock.Time or 0)) < Config.Data.SessionLockTimeout then
				stolen = true
				return nil
			end
			old.Data = data
			if release then
				old.Lock = nil
			else
				old.Lock = { JobId = myLock, Time = os.time() }
			end
			return old
		end)
	end)
	if not ok then
		warn("[HenHaven] Ошибка сохранения " .. userId .. ": " .. tostring(err))
		return false
	end
	if stolen then
		warn("[HenHaven] Профиль " .. userId .. " занят другим сервером, сохранение пропущено")
		return false
	end
	return true
end

function DataService.NewId(data: any): string
	local n = data.NextId or 1
	data.NextId = n + 1
	return tostring(n) .. "-" .. string.sub(HttpService:GenerateGUID(false), 1, 4)
end

return DataService
