--!strict
-- Справочные функции: поиск предметов, рецептов и культур, сроки (с ускорением в Studio),
-- уровни, рисунки на яйцах, форматирование.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Config = require(ReplicatedStorage.Shared.Config)

local GameData = {}

local IS_STUDIO = RunService:IsStudio()

-- Длительности в секундах. В Studio берутся ускоренные значения из Config.Studio.
function GameData.Seconds(kind: string): number
	local override = (Config.Studio :: any)[kind]
	if IS_STUDIO and type(override) == "number" and override > 0 then
		return override
	end
	if kind == "StarveTime" then
		return Config.AnimalStarveTime
	elseif kind == "RotTime" then
		return Config.Egg.RotTime
	elseif kind == "MiniGameCooldown" then
		return Config.MiniGame.Cooldown
	elseif kind == "OrderDelay" then
		return Config.Orders.NextDelay
	elseif kind == "NpcBuyDelay" then
		return Config.Stall.NpcBuyDelay
	elseif kind == "FairOrderDelay" then
		local ev = Config.Events[1]
		return ev and ev.FairOrderDelay or 600
	end
	error("Unknown duration " .. kind)
end

-- Время работы (урожай, рецепт, животное) с учётом ускорения в Studio.
function GameData.Scaled(seconds: number): number
	if IS_STUDIO then
		return math.max(4, math.floor(seconds * Config.Studio.TimeScale))
	end
	return seconds
end

-- ---------------------------------------------------------------------
-- Предметы, культуры, рецепты
-- ---------------------------------------------------------------------
local cropById: { [string]: any } = {}
for _, c in Config.Crops do
	cropById[c.Id] = c
end
local recipeById: { [string]: any } = {}
local recipesByBuilding: { [string]: { any } } = {}
for _, r in Config.Recipes do
	recipeById[r.Id] = r
	recipesByBuilding[r.Building] = recipesByBuilding[r.Building] or {}
	table.insert(recipesByBuilding[r.Building], r)
end
local decorById: { [string]: any } = {}
for _, d in Config.Decor do
	decorById[d.Id] = d
end
local questById: { [string]: any } = {}
for _, q in Config.Quests do
	questById[q.Id] = q
end

function GameData.Item(id: string): any
	return (Config.Items :: any)[id]
end

function GameData.ItemLabel(id: string, count: number?): string
	local item = GameData.Item(id)
	if not item then
		return id
	end
	if count then
		return string.format("%s %s ×%d", item.Icon, item.Name, count)
	end
	return item.Icon .. " " .. item.Name
end

function GameData.Crop(id: string): any
	return cropById[id]
end

function GameData.Recipe(id: string): any
	return recipeById[id]
end

function GameData.RecipesFor(building: string): { any }
	return recipesByBuilding[building] or {}
end

function GameData.Decor(id: string): any
	return decorById[id]
end

function GameData.Quest(id: string): any
	return questById[id]
end

-- Уровень, на котором открывается предмет (культура, рецепт, продукт животного).
function GameData.ItemUnlockLevel(id: string): number
	local crop = cropById[id]
	if crop then
		return crop.Level
	end
	local recipe = recipeById[id]
	if recipe then
		return math.max(recipe.Level, (Config.Buildings :: any)[recipe.Building].Level)
	end
	for _, a in Config.Animals do
		if a.Product == id then
			return a.Level
		end
	end
	return 1
end

-- ---------------------------------------------------------------------
-- Расширения фермы
-- ---------------------------------------------------------------------
local zoneByPen: { [string]: number } = {}
local zoneByBuilding: { [string]: number } = {}
local zoneByFeed: { [string]: number } = {}
for i, e in Config.Expansions do
	zoneByPen[e.Pen] = i
	zoneByBuilding[e.Building] = i
	local animal = (Config.Animals :: any)[(Config.Pens :: any)[e.Pen].Animal]
	zoneByFeed[animal.Feed] = i
end

function GameData.Expansion(index: number): any
	return Config.Expansions[index]
end

-- Номер зоны расширения, к которой относится загон / постройка / рецепт (nil — основной участок).
function GameData.ZoneOfPen(penId: string): number?
	return zoneByPen[penId]
end

function GameData.ZoneOfBuilding(buildingId: string): number?
	return zoneByBuilding[buildingId]
end

function GameData.ZoneOfRecipe(recipe: any): number?
	return zoneByFeed[recipe.Id] or zoneByBuilding[recipe.Building]
end

-- Причина, почему рецепт пока недоступен (nil — доступен). expansions = сколько зон открыто.
function GameData.RecipeLock(level: number, expansions: number, recipe: any, now: number?): string?
	local zone = GameData.ZoneOfRecipe(recipe)
	if zone and expansions < zone then
		local e = Config.Expansions[zone]
		return string.format("🔒 Нужна зона «%s»", e.Name)
	end
	if recipe.Event and not GameData.EventActive(recipe.Event, now) then
		return "❄ Только во время события"
	end
	if level < recipe.Level then
		return string.format("🔒 Откроется на уровне %d", recipe.Level)
	end
	return nil
end

-- ---------------------------------------------------------------------
-- Сезонные события
-- ---------------------------------------------------------------------
local function eventDef(id: string): any
	for _, e in Config.Events do
		if e.Id == id then
			return e
		end
	end
	return nil
end
GameData.EventDef = eventDef

local function dayNumber(month: number, day: number): number
	return month * 100 + day
end

-- Активное событие (или nil). Studio может включить событие принудительно.
function GameData.ActiveEvent(now: number?): any
	local t = now or os.time()
	local force = (Config.Studio :: any).ForceEvent
	if IS_STUDIO and type(force) == "string" and force ~= "" then
		return eventDef(force)
	end
	local d = os.date("!*t", t)
	local today = dayNumber(d.month, d.day)
	for _, e in Config.Events do
		local from = dayNumber(e.From.Month, e.From.Day)
		local to = dayNumber(e.To.Month, e.To.Day)
		local active = if from <= to then (today >= from and today <= to) else (today >= from or today <= to)
		if active then
			return e
		end
	end
	return nil
end

function GameData.EventActive(id: string, now: number?): boolean
	local e = GameData.ActiveEvent(now)
	return e ~= nil and e.Id == id
end

-- Ключ сезона: «WinterFair-2026». Зимнее событие, начавшееся в декабре, в январе имеет тот же ключ.
function GameData.EventSeason(e: any, now: number?): string
	local d = os.date("!*t", now or os.time())
	local year = d.year
	if e.From.Month > e.To.Month and d.month <= e.To.Month then
		year -= 1
	end
	return e.Id .. "-" .. year
end

-- Когда событие закончится (UTC, конец дня To).
function GameData.EventEndsAt(e: any, now: number?): number
	local day = (now or os.time()) // 86400
	for _ = 1, 370 do
		local d = os.date("!*t", day * 86400)
		if d.month == e.To.Month and d.day == e.To.Day then
			return (day + 1) * 86400
		end
		day += 1
	end
	return (now or os.time()) + 86400
end

-- Дом фермера для уровня: номер ступени и описание.
function GameData.FarmhouseTier(level: number): (number, any)
	local tier = 1
	for i, t in Config.Farmhouse do
		if level >= t.Level then
			tier = i
		end
	end
	return tier, Config.Farmhouse[tier]
end

function GameData.XpToNext(level: number): number
	return Config.Levels.XpToNext(level)
end

-- ---------------------------------------------------------------------
-- Рисунок на яйце: строка длиной W*H из цифр 0..#Palette
-- ---------------------------------------------------------------------
function GameData.IsValidDrawing(drawing: any): boolean
	if type(drawing) ~= "string" then
		return false
	end
	if #drawing ~= Config.Egg.DrawWidth * Config.Egg.DrawHeight then
		return false
	end
	local maxDigit = #Config.Egg.Palette
	for i = 1, #drawing do
		local d = string.byte(drawing, i) - 48
		if d < 0 or d > maxDigit then
			return false
		end
	end
	return true
end

function GameData.IsEmptyDrawing(drawing: string): boolean
	return (drawing:match("^0*$")) ~= nil
end

GameData.AnimalNames = {
	Chicken = { "Пеструшка", "Ряба", "Хохлатка", "Зорька", "Клара", "Чернушка", "Маруся", "Кудахта", "Матильда", "Пушинка", "Агафья", "Беляна" },
	Cow = { "Бурёнка", "Милка", "Зорька", "Ромашка", "Пятнышко", "Марта", "Дуся" },
	Sheep = { "Барашек", "Облачко", "Кудряшка", "Зефирка", "Пушок", "Снежок" },
	Pig = { "Хрюша", "Пятачок", "Персик", "Булочка", "Пончик", "Розочка", "Фунтик" },
	GoldenHen = { "Злата", "Солнышко", "Искорка" },
	RainbowSheep = { "Радуга", "Сказка", "Карамелька" },
}

-- ---------------------------------------------------------------------
-- Форматирование
-- ---------------------------------------------------------------------
function GameData.FormatTime(seconds: number): string
	seconds = math.max(0, math.floor(seconds))
	local h = seconds // 3600
	local m = (seconds % 3600) // 60
	local s = seconds % 60
	if h >= 24 then
		return string.format("%d д %d ч", h // 24, h % 24)
	elseif h > 0 then
		return string.format("%d:%02d:%02d", h, m, s)
	end
	return string.format("%d:%02d", m, s)
end

-- «2 ч», «1 мин» — для подсказок.
function GameData.FormatDuration(seconds: number): string
	seconds = math.max(0, math.floor(seconds))
	if seconds >= 3600 and seconds % 3600 == 0 then
		return string.format("%d ч", seconds // 3600)
	elseif seconds >= 3600 then
		return string.format("%d ч %d мин", seconds // 3600, (seconds % 3600) // 60)
	elseif seconds >= 60 then
		return string.format("%d мин", seconds // 60)
	end
	return string.format("%d с", seconds)
end

function GameData.FormatNumber(n: number): string
	local s = tostring(math.floor(n))
	local formatted = s:reverse():gsub("(%d%d%d)", "%1 "):reverse()
	return (formatted:gsub("^ ", ""))
end

-- «Пшеница ×2, Кукуруза ×1»
function GameData.FormatItems(items: { [string]: number }): string
	local parts = {}
	for _, id in Config.ItemOrder do
		local n = items[id]
		if n and n > 0 then
			local item = GameData.Item(id)
			table.insert(parts, string.format("%s×%d", item.Icon, n))
		end
	end
	return table.concat(parts, " ")
end

-- ---------------------------------------------------------------------
-- Питомцы
-- ---------------------------------------------------------------------
function GameData.PetType(id: string): any
	for _, t in Config.Pets.Types do
		if t.Id == id then
			return t
		end
	end
	return nil
end

function GameData.PetRarity(id: string): (any, number)
	for i, r in Config.Pets.Rarities do
		if r.Id == id then
			return r, i
		end
	end
	return Config.Pets.Rarities[1], 1
end

-- «🐱 Котик · Редкий»
function GameData.PetLabel(pet: any): string
	local t = GameData.PetType(pet.Type)
	local r = GameData.PetRarity(pet.Rarity)
	return string.format("%s %s · %s", t and t.Icon or "🐾", t and t.Name or pet.Type, r.Name)
end

-- Описание шансов яйца: «обычный 70% · редкий 24% · …»
function GameData.EggOdds(egg: any): string
	local parts = {}
	for _, r in Config.Pets.Rarities do
		table.insert(parts, string.format("%s %s%%", r.Name, tostring(egg.Odds[r.Id] or 0)))
	end
	return table.concat(parts, " · ")
end

-- Суммарные бусты от взятых с собой питомцев: { Crops = 0.15, ... }
function GameData.PetBoosts(pets: { any }, equipped: { string }): { [string]: number }
	local out: { [string]: number } = {}
	for _, id in equipped do
		for _, p in pets do
			if p.Id == id then
				local t = GameData.PetType(p.Type)
				local r = GameData.PetRarity(p.Rarity)
				if t then
					out[t.Boost] = math.min(Config.Pets.MaxBoost, (out[t.Boost] or 0) + r.Boost)
				end
				break
			end
		end
	end
	return out
end

return GameData
