--!strict
-- Справочные данные: имена куриц, подписи яиц, сроки (с ускорением в Studio), форматирование.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Config = require(ReplicatedStorage.Shared.Config)

local GameData = {}

-- Длительности в секундах. В Studio берутся ускоренные значения из Config.Studio.
function GameData.Seconds(kind: string): number
	local studio = RunService:IsStudio()
	local override = (Config.Studio :: any)[kind]
	if studio and type(override) == "number" and override > 0 then
		return override
	end
	if kind == "LayInterval" then
		return Config.Chicken.LayInterval
	elseif kind == "StarveTime" then
		return Config.Chicken.StarveTime
	elseif kind == "RotTime" then
		return Config.Egg.RotTime
	elseif kind == "GrowTime" then
		return Config.Farm.GrowTime
	elseif kind == "MiniGameCooldown" then
		return Config.MiniGame.Cooldown
	end
	error("Unknown duration " .. kind)
end

-- Проверка рисунка на яйце: строка длиной W*H из цифр 0..#Palette.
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

export type Rarity = {
	Id: string,
	Name: string,
	Color: Color3,
}

-- Редкостей больше нет: все яйца одинаковые. Таблица оставлена для внешнего вида яйца.
GameData.Rarities = {
	Common = { Id = "Common", Name = "Яйцо", Color = Color3.fromRGB(245, 238, 220) },
} :: { [string]: Rarity }

GameData.ChickenNames = {
	"Пеструшка", "Ряба", "Хохлатка", "Зорька", "Клара", "Брунгильда", "Чернушка", "Злата",
	"Маруся", "Кудахта", "Матильда", "Пушинка", "Агафья", "Беляна", "Царица Нут", "Нефертити",
}

export type Egg = {
	EggId: string,
	CreatorUserId: number,
	CreatorName: string,
	Source: string, -- "Laid" | "Bought" | "Shop" | "Test"
	PurchasedFrom: string?,
	LaidAt: number,
	Drawing: string?,
}

function GameData.GetEggDisplayName(egg: any): string
	if egg.Source == "Shop" then
		return "Яйцо от фермы"
	end
	return "Яйцо от " .. tostring(egg.CreatorName)
end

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

return GameData
