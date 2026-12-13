--!strict
-- Сохранение прогресса: DataStore с блокировкой сессии, автосейв, BindToClose,
-- «почтовый ящик» для начислений игрокам, которых нет на этом сервере,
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
local inboxStore: DataStore? = nil
local memoryProfiles: { [number]: any } = {}
local memoryInbox: { [number]: any } = {}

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

local function randomChickenName(): string
	local names = GameData.ChickenNames
	return names[math.random(1, #names)]
end
DataService.RandomChickenName = randomChickenName

function DataService.NewChicken(generation: number?): any
	return {
		Name = randomChickenName(),
		Generation = generation or 1,
		EggsLaid = 0,
		State = "Alive", -- Alive | Finale | Dead
		ExtendEggsLeft = 0,
		BornAt = os.time(),
	}
end

function DataService.Default(): any
	return {
		Version = 1,
		Circle = 1,
		PyramidTier = 0,
		PyramidSteps = 0,
		TotalRobuxEarned = 0,
		RoyaltyRobuxEarned = 0,
		EggsSold = 0,
		EggsLaid = 0,
		NextEggSerial = 1,
		Inventory = {},
		Museum = {},
		Listings = {},
		ActiveChicken = DataService.NewChicken(1),
		HeirChickens = {},
		AncestorData = {
			DescendantsHatched = 0,
			RoyaltyEggsSold = 0,
		},
		MemorialList = {},
		ChainExpiresAt = 0,
		PendingLetter = false,
		ExtendCredits = 0,
		BankedSteps = 0,
		RoyaltySkipCredits = 0,
		TutorialDone = false,
		ProcessedReceipts = {},
		Stats = {
			EggsHatched = 0,
			EggsBought = 0,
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

function DataService.Init(_services: any)
	local ok, err = pcall(function()
		store = DataStoreService:GetDataStore(Config.Data.StoreName)
		inboxStore = DataStoreService:GetDataStore(Config.Data.InboxStoreName)
		if RunService:IsStudio() then
			-- В Studio без включённого «Enable Studio Access to API Services» это бросит ошибку.
			(store :: DataStore):GetAsync("__probe")
		end
	end)
	if not ok then
		DataService.Mode = "Memory"
		store = nil
		inboxStore = nil
		warn("[ChickenPyramid] DataStore недоступен, включён режим памяти (прогресс не сохранится): " .. tostring(err))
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
			return loaded, nil
		end
		if not ok then
			lastErr = tostring(err)
			warn(string.format("[ChickenPyramid] Ошибка загрузки %d (попытка %d): %s", userId, attempt, tostring(err)))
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
		warn("[ChickenPyramid] Ошибка сохранения " .. userId .. ": " .. tostring(err))
		return false
	end
	if stolen then
		warn("[ChickenPyramid] Профиль " .. userId .. " занят другим сервером, сохранение пропущено")
		return false
	end
	return true
end

export type InboxDelta = {
	Robux: number?,
	Royalty: number?,
	Steps: number?,
	Sold: number?,
	RoyaltySold: number?,
	ChainSeconds: number?,
	Descendants: number?,
}

local INBOX_KEYS = { "Robux", "Royalty", "Steps", "Sold", "RoyaltySold", "ChainSeconds", "Descendants" }

-- Начисление игроку, которого нет на этом сервере (роялти предку, продажа после выхода).
function DataService.AddToInbox(userId: number, delta: InboxDelta): boolean
	if DataService.Mode == "Memory" or not inboxStore then
		local box = memoryInbox[userId] or {}
		for _, k in INBOX_KEYS do
			box[k] = (box[k] or 0) + ((delta :: any)[k] or 0)
		end
		memoryInbox[userId] = box
		return true
	end
	waitForBudget(Enum.DataStoreRequestType.UpdateAsync)
	local ok, err = pcall(function()
		(inboxStore :: DataStore):UpdateAsync("u_" .. userId, function(old: any)
			old = old or {}
			for _, k in INBOX_KEYS do
				old[k] = (old[k] or 0) + ((delta :: any)[k] or 0)
			end
			return old
		end)
	end)
	if not ok then
		warn("[ChickenPyramid] Inbox write failed: " .. tostring(err))
	end
	return ok
end

-- Забирает накопленные начисления (атомарно обнуляет ящик).
function DataService.ClaimInbox(userId: number): InboxDelta?
	if DataService.Mode == "Memory" or not inboxStore then
		local box = memoryInbox[userId]
		memoryInbox[userId] = nil
		return box
	end
	local claimed: any = nil
	waitForBudget(Enum.DataStoreRequestType.UpdateAsync)
	local ok, err = pcall(function()
		(inboxStore :: DataStore):UpdateAsync("u_" .. userId, function(old: any)
			if not old then
				return nil
			end
			local hasAny = false
			for _, k in INBOX_KEYS do
				if (old[k] or 0) ~= 0 then
					hasAny = true
				end
			end
			if not hasAny then
				return nil
			end
			claimed = old
			return {}
		end)
	end)
	if not ok then
		warn("[ChickenPyramid] Inbox claim failed: " .. tostring(err))
		return nil
	end
	return claimed
end

function DataService.NewEggId(data: any, userId: number): string
	local serial = data.NextEggSerial or 1
	data.NextEggSerial = serial + 1
	return string.format("%d-%d-%s", userId, serial, string.sub(HttpService:GenerateGUID(false), 1, 6))
end

return DataService
