--!strict
-- Справочные данные: редкости, ярусы, материалы кругов, титулы.

local GameData = {}

export type Rarity = {
	Id: string,
	Name: string,
	Weight: number,
	Color: Color3,
	BonusSteps: number,
	IsMutation: boolean,
}

GameData.Rarities = {
	Common = { Id = "Common", Name = "Обычное", Weight = 850, Color = Color3.fromRGB(245, 238, 220), BonusSteps = 0, IsMutation = false },
	Golden = { Id = "Golden", Name = "Золотое", Weight = 100, Color = Color3.fromRGB(255, 196, 40), BonusSteps = 0, IsMutation = true },
	Diamond = { Id = "Diamond", Name = "Алмазное", Weight = 40, Color = Color3.fromRGB(110, 220, 255), BonusSteps = 1, IsMutation = true },
	Rainbow = { Id = "Rainbow", Name = "Радужное", Weight = 10, Color = Color3.fromRGB(255, 90, 200), BonusSteps = 1, IsMutation = true },
	Deathbed = { Id = "Deathbed", Name = "Предсмертное", Weight = 0, Color = Color3.fromRGB(40, 30, 20), BonusSteps = 2, IsMutation = false },
	Apex = { Id = "Apex", Name = "Яйцо Вершины", Weight = 0, Color = Color3.fromRGB(255, 240, 160), BonusSteps = 2, IsMutation = false },
} :: { [string]: Rarity }

GameData.RollOrder = { "Rainbow", "Diamond", "Golden", "Common" }

-- Минимальная цена и рекомендованный максимум яйца по ярусу (Robux).
GameData.TierPrices = {
	{ Min = 5, Max = 15 },
	{ Min = 7, Max = 15 },
	{ Min = 10, Max = 15 },
	{ Min = 20, Max = 40 },
	{ Min = 35, Max = 60 },
	{ Min = 50, Max = 80 },
	{ Min = 70, Max = 100 },
	{ Min = 150, Max = 300 },
	{ Min = 250, Max = 500 },
	{ Min = 500, Max = 1000 },
}

GameData.SpecialMinPrice = {
	Deathbed = 500,
	Apex = 750,
}

export type CircleStyle = {
	Name: string,
	Material: Enum.Material,
	Color: Color3,
	Title: string,
}

GameData.Circles = {
	{ Name = "Песчаник", Material = Enum.Material.Sandstone, Color = Color3.fromRGB(214, 184, 128), Title = "Песчаный Основатель" },
	{ Name = "Мрамор", Material = Enum.Material.Marble, Color = Color3.fromRGB(236, 236, 242), Title = "Мраморный Наследник" },
	{ Name = "Золото", Material = Enum.Material.Foil, Color = Color3.fromRGB(255, 200, 60), Title = "Золотой Патриарх" },
	{ Name = "Обсидиан", Material = Enum.Material.Basalt, Color = Color3.fromRGB(32, 24, 40), Title = "Обсидиановый Хранитель" },
	{ Name = "Неон", Material = Enum.Material.Neon, Color = Color3.fromRGB(0, 255, 200), Title = "Неоновый Владыка" },
	{ Name = "Космос", Material = Enum.Material.Glass, Color = Color3.fromRGB(90, 40, 170), Title = "Космический Прародитель" },
} :: { CircleStyle }

GameData.ChickenNames = {
	"Пеструшка", "Ряба", "Хохлатка", "Зорька", "Клара", "Брунгильда", "Чернушка", "Злата",
	"Маруся", "Кудахта", "Матильда", "Пушинка", "Агафья", "Беляна", "Царица Нут", "Нефертити",
}

local ROMAN = { "I", "II", "III", "IV", "V", "VI", "VII", "VIII", "IX", "X", "XI", "XII", "XIII", "XIV", "XV" }

function GameData.Roman(n: number): string
	return ROMAN[n] or tostring(n)
end

function GameData.GetCircleStyle(circle: number): CircleStyle
	local list = GameData.Circles
	if circle <= #list then
		return list[math.max(circle, 1)]
	end
	-- После «Космоса» материал остаётся космическим, но оттенок смещается.
	local base = list[#list]
	local h, s, v = base.Color:ToHSV()
	local shifted = Color3.fromHSV((h + (circle - #list) * 0.11) % 1, s, v)
	return {
		Name = "Космос " .. GameData.Roman(circle - #list + 1),
		Material = base.Material,
		Color = shifted,
		Title = base.Title .. " " .. GameData.Roman(circle - #list + 1),
	}
end

function GameData.GetTitle(circle: number): string
	return GameData.GetCircleStyle(circle).Title
end

function GameData.GetTierPrice(tier: number): { Min: number, Max: number }
	return GameData.TierPrices[math.clamp(tier, 1, #GameData.TierPrices)]
end

export type Egg = {
	EggId: string,
	Rarity: string,
	Tier: number,
	CreatorUserId: number,
	CreatorName: string,
	AncestorUserId: number,
	AncestorName: string,
	AncestorAssetId: number,
	AncestorAssetType: string,
	Generation: number,
	IsRoyalty: boolean,
	Purchased: boolean,
	PurchasedFrom: string?,
	LaidAt: number,
}

function GameData.GetEggMinPrice(egg: Egg): number
	local special = GameData.SpecialMinPrice[egg.Rarity]
	if special then
		return special
	end
	return GameData.GetTierPrice(egg.Tier).Min
end

function GameData.GetEggDisplayName(egg: Egg): string
	local rarity = GameData.Rarities[egg.Rarity]
	local name = rarity and rarity.Name or egg.Rarity
	if egg.IsRoyalty then
		return "Яйцо Роялти · " .. name
	end
	if egg.Rarity == "Deathbed" or egg.Rarity == "Apex" then
		return name .. " яйцо"
	end
	return name .. " яйцо (ярус " .. egg.Tier .. ")"
end

function GameData.StepsForTier(stepsPerTier: { number }, tier: number): number
	return stepsPerTier[math.clamp(tier, 1, #stepsPerTier)]
end

function GameData.FormatTime(seconds: number): string
	seconds = math.max(0, math.floor(seconds))
	local m = seconds // 60
	local s = seconds % 60
	return string.format("%d:%02d", m, s)
end

function GameData.FormatNumber(n: number): string
	local s = tostring(math.floor(n))
	local formatted = s:reverse():gsub("(%d%d%d)", "%1 "):reverse()
	return (formatted:gsub("^ ", ""))
end

return GameData
