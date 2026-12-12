--!strict
-- Справочные данные: внешний вид яйца, имена куриц, форматирование.

local GameData = {}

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
	if h > 0 then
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
