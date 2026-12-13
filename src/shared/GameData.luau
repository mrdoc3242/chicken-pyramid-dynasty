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

return GameData
