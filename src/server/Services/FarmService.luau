--!strict
-- Ядро фермы: монеты, опыт и уровни, амбар (предметы и протухание яиц), грядки,
-- покупка грядок, загонов, построек, улучшение амбара, украшения и ускоритель.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local GameData = require(ReplicatedStorage.Shared.GameData)
local Decor = require(script.Parent.Decor)
local CropModels = require(script.Parent.CropModels)
local Showcase = require(script.Parent.Showcase)

local FarmService = {}
local S: any = nil

-- ---------------------------------------------------------------------
-- Монеты, опыт, ускоритель
-- ---------------------------------------------------------------------
function FarmService.AddCoins(session: any, amount: number, reason: string?)
	if amount == 0 then
		return
	end
	session.Data.Coins += amount
	S.Players.Fx(session.Player, "Coins", { Amount = amount, Reason = reason })
	S.Leaderboard.UpdateStats(session)
	S.Players.MarkDirty(session)
end

function FarmService.Spend(session: any, amount: number): boolean
	if session.Data.Coins < amount then
		return false
	end
	session.Data.Coins -= amount
	S.Players.MarkDirty(session)
	return true
end

function FarmService.AddXp(session: any, amount: number)
	local data = session.Data
	if amount <= 0 then
		return
	end
	data.TotalXp += amount
	if data.Level >= Config.Levels.Max then
		return
	end
	data.Xp += amount
	local leveled = false
	while data.Level < Config.Levels.Max and data.Xp >= GameData.XpToNext(data.Level) do
		data.Xp -= GameData.XpToNext(data.Level)
		data.Level += 1
		leveled = true
		local gift = Config.Levels.CoinsPerLevel * data.Level
		data.Coins += gift
		local rewards = FarmService.GrantLevelReward(session, data.Level)
		local tier, house = GameData.FarmhouseTier(data.Level)
		S.Players.Fx(session.Player, "LevelUp", {
			Level = data.Level,
			Coins = gift,
			Rewards = rewards,
			Unlocks = FarmService.UnlocksAt(data.Level),
			House = if house.Level == data.Level and tier > 1 then house.Name else nil,
		})
	end
	if leveled then
		S.Orders.EnsureSlots(session)
		FarmService.RenderAll(session)
		S.Expansion.OnLevelUp(session)
		S.Players.SaveSoon(session)
	end
	S.Leaderboard.UpdateStats(session)
	S.Players.MarkDirty(session)
end

-- Особая награда уровня из Config.LevelRewards. Возвращает список строк для окна нового уровня.
function FarmService.GrantLevelReward(session: any, level: number): { string }
	local r = (Config.LevelRewards :: any)[level]
	local out = {}
	if not r then
		return out
	end
	local data = session.Data
	if r.Coins then
		data.Coins += r.Coins
		table.insert(out, string.format("💰 +%d бонус", r.Coins))
	end
	if r.Fertilizer then
		data.Fertilizer += r.Fertilizer
		table.insert(out, string.format("🌱 Удобрение ×%d", r.Fertilizer))
	end
	if r.Items then
		FarmService.AddItems(session, r.Items, true)
		table.insert(out, GameData.FormatItems(r.Items))
	end
	if r.BarnUpgrade and data.BarnUpgrades < Config.Barn.MaxUpgrades then
		data.BarnUpgrades = math.min(Config.Barn.MaxUpgrades, data.BarnUpgrades + r.BarnUpgrade)
		table.insert(out, string.format("🏚 Амбар +%d мест", Config.Barn.Step * r.BarnUpgrade))
	end
	if r.Decor and not data.Decor[r.Decor] then
		data.Decor[r.Decor] = true
		local d = GameData.Decor(r.Decor)
		table.insert(out, string.format("%s %s", d and d.Icon or "🎁", d and d.Title or r.Decor))
	end
	return out
end

-- Что открывается на уровне (для баннера).
function FarmService.UnlocksAt(level: number): { string }
	local out = {}
	for _, e in Config.Expansions do
		if e.Level == level then
			table.insert(out, string.format("%s Новая земля: %s", e.Icon, e.Name))
		end
	end
	for _, c in Config.Crops do
		if c.Level == level then
			table.insert(out, GameData.ItemLabel(c.Id))
		end
	end
	for _, id in Config.BuildingOrder do
		local b = (Config.Buildings :: any)[id]
		if b.Level == level then
			table.insert(out, b.Icon .. " " .. b.Name)
		end
	end
	for _, id in Config.PenOrder do
		local p = (Config.Pens :: any)[id]
		if p.Level == level then
			table.insert(out, p.Icon .. " " .. p.Name)
		end
	end
	for _, r in Config.Recipes do
		if r.Level == level and (Config.Buildings :: any)[r.Building].Level < level then
			table.insert(out, GameData.ItemLabel(r.Id))
		end
	end
	for _, d in Config.Decor do
		if d.Level == level then
			table.insert(out, d.Icon .. " " .. d.Title)
		end
	end
	for i, h in Config.Farmhouse do
		if i > 1 and h.Level == level then
			table.insert(out, "🏡 " .. h.Name)
		end
	end
	return out
end

function FarmService.BoostActive(session: any): boolean
	return (session.Data.BoostUntil or 0) > os.time()
end

-- Длительность работы с учётом Studio и ускорителя.
function FarmService.Duration(session: any, base: number, kind: string?): number
	local d = GameData.Scaled(base)
	if kind then
		d *= S.Pets.TimeFactor(session, kind)
	end
	if session.FastTimers then
		d = math.max(2, math.floor(d * Config.Testers.FastFactor))
	end
	if FarmService.BoostActive(session) then
		d = math.max(2, math.floor(d / Config.Boost.Multiplier))
	end
	return math.max(2, math.floor(d))
end

-- ---------------------------------------------------------------------
-- Амбар
-- ---------------------------------------------------------------------
function FarmService.BarnCapacity(session: any): number
	local cap = Config.Barn.Base + Config.Barn.Step * (session.Data.BarnUpgrades or 0)
	if session.Owns.Big_Barn then
		cap += Config.Barn.BigBarnBonus
	end
	return cap
end

function FarmService.BarnUsed(session: any): number
	local n = 0
	for _, count in session.Data.Items do
		n += count
	end
	return n
end

function FarmService.Count(session: any, id: string): number
	return session.Data.Items[id] or 0
end

function FarmService.Has(session: any, items: { [string]: number }): boolean
	for id, n in items do
		if FarmService.Count(session, id) < n then
			return false
		end
	end
	return true
end

-- Чего не хватает: «🌾×2 🌽×1»
function FarmService.Missing(session: any, items: { [string]: number }): string
	local miss = {}
	for id, n in items do
		local have = FarmService.Count(session, id)
		if have < n then
			miss[id] = n - have
		end
	end
	return GameData.FormatItems(miss)
end

function FarmService.FreeSpace(session: any): number
	return FarmService.BarnCapacity(session) - FarmService.BarnUsed(session)
end

-- Добавляет предметы. Без force проверяет место в амбаре.
function FarmService.AddItems(session: any, items: { [string]: number }, force: boolean?): (boolean, string?)
	local total = 0
	for _, n in items do
		total += n
	end
	if not force and total > FarmService.FreeSpace(session) then
		return false, "В амбаре нет места. Улучшите амбар или продайте лишнее."
	end
	local data = session.Data
	for id, n in items do
		if n > 0 and GameData.Item(id) then
			data.Items[id] = (data.Items[id] or 0) + n
			if id == "Egg" then
				table.insert(data.EggBatches, { Count = n, LaidAt = os.time() })
			end
		end
	end
	S.Players.MarkDirty(session)
	return true
end

-- Списывает предметы (проверьте Has заранее). Яйца списываются начиная с самых старых.
function FarmService.RemoveItems(session: any, items: { [string]: number }): boolean
	if not FarmService.Has(session, items) then
		return false
	end
	local data = session.Data
	for id, n in items do
		data.Items[id] -= n
		if data.Items[id] <= 0 then
			data.Items[id] = nil
		end
		if id == "Egg" then
			local left = n
			while left > 0 and #data.EggBatches > 0 do
				local batch = data.EggBatches[1]
				local take = math.min(batch.Count, left)
				batch.Count -= take
				left -= take
				if batch.Count <= 0 then
					table.remove(data.EggBatches, 1)
				end
			end
		end
	end
	S.Players.MarkDirty(session)
	return true
end

-- Сверка партий яиц с количеством (на случай старых данных).
local function syncEggBatches(data: any)
	local total = 0
	for _, b in data.EggBatches do
		total += b.Count
	end
	local have = data.Items.Egg or 0
	if total < have then
		table.insert(data.EggBatches, { Count = have - total, LaidAt = os.time() })
	elseif total > have then
		local extra = total - have
		while extra > 0 and #data.EggBatches > 0 do
			local b = data.EggBatches[1]
			local take = math.min(b.Count, extra)
			b.Count -= take
			extra -= take
			if b.Count <= 0 then
				table.remove(data.EggBatches, 1)
			end
		end
	end
end

-- Обычные яйца портятся через RotTime и превращаются в удобрение.
function FarmService.RotEggs(session: any)
	local data = session.Data
	local rotTime = GameData.Seconds("RotTime")
	local now = os.time()
	local rotted = 0
	while #data.EggBatches > 0 and now - data.EggBatches[1].LaidAt >= rotTime do
		local b = table.remove(data.EggBatches, 1)
		rotted += b.Count
	end
	if rotted > 0 then
		data.Items.Egg = math.max(0, (data.Items.Egg or 0) - rotted)
		if data.Items.Egg == 0 then
			data.Items.Egg = nil
		end
		data.Fertilizer += rotted * Config.Egg.FertilizerPerEgg
		data.Stats.EggsRotted += rotted
		S.Players.Notify(session.Player, string.format("🥚 Протухло яиц: %d. Они стали удобрением (+%d 🌱).", rotted, rotted * Config.Egg.FertilizerPerEgg), "info")
		S.Players.MarkDirty(session)
	end
end

-- Когда протухнет самая старая партия (для подсказок).
function FarmService.NextRotAt(session: any): number
	local b = session.Data.EggBatches[1]
	if not b then
		return 0
	end
	return b.LaidAt + GameData.Seconds("RotTime")
end

function FarmService.UpgradeBarn(session: any): (boolean, string?)
	local data = session.Data
	if data.BarnUpgrades >= Config.Barn.MaxUpgrades then
		return false, "Амбар уже максимального размера"
	end
	local cost = Config.Barn.UpgradeCost(data.BarnUpgrades + 1)
	if not FarmService.Spend(session, cost) then
		return false, string.format("Нужно %d монет", cost)
	end
	data.BarnUpgrades += 1
	FarmService.RenderBarn(session)
	S.Players.Fx(session.Player, "Upgrade", { Name = "Амбар больше" })
	S.Players.SaveSoon(session)
	return true, string.format("Амбар вмещает %d предметов", FarmService.BarnCapacity(session))
end

-- ---------------------------------------------------------------------
-- Грядки
-- ---------------------------------------------------------------------
function FarmService.FieldCount(session: any): number
	local n = 0
	for _ in session.Data.Fields do
		n += 1
	end
	return n
end

function FarmService.MaxFields(session: any): number
	return Config.Fields.Max + (if session.Owns.VIP_Farmer then Config.Fields.VipExtra else 0)
end

-- VIP-грядки (15–16) открываются пропуском без покупки.
local function syncVipFields(session: any)
	local data = session.Data
	if session.Owns.VIP_Farmer then
		for i = Config.Fields.Max + 1, Config.Fields.Max + Config.Fields.VipExtra do
			if not data.Fields[tostring(i)] then
				data.Fields[tostring(i)] = {}
			end
		end
	end
end
FarmService.SyncVipFields = syncVipFields

function FarmService.NextFieldCost(session: any): (any, number?)
	local count = 0
	for i = 1, Config.Fields.Max do
		if session.Data.Fields[tostring(i)] then
			count += 1
		end
	end
	if count >= Config.Fields.Max then
		return nil, nil
	end
	return Config.Fields.Costs[count - Config.Fields.Base + 1], count + 1
end

function FarmService.BuyField(session: any): (boolean, string?)
	local def, index = FarmService.NextFieldCost(session)
	if not def then
		return false, "Все грядки уже куплены"
	end
	if session.Data.Level < def.Level then
		return false, string.format("Нужен уровень %d", def.Level)
	end
	if not FarmService.Spend(session, def.Cost) then
		return false, string.format("Нужно %d монет", def.Cost)
	end
	session.Data.Fields[tostring(index)] = {}
	FarmService.RenderField(session, index :: number)
	S.Players.Fx(session.Player, "Upgrade", { Name = "Новая грядка" })
	S.Players.SaveSoon(session)
	return true, "Новая грядка готова к посадке"
end

export type FieldState = "Locked" | "Empty" | "Growing" | "Ripe"

function FarmService.FieldState(session: any, index: number): (FieldState, any?)
	local f = session.Data.Fields[tostring(index)]
	if not f then
		return "Locked", nil
	end
	if not f.Crop then
		return "Empty", f
	end
	if os.time() >= f.PlantedAt + f.Duration then
		return "Ripe", f
	end
	return "Growing", f
end

function FarmService.Plant(session: any, index: number, cropId: string, fertilize: boolean?): (boolean, string?)
	local state, f = FarmService.FieldState(session, index)
	if state == "Locked" then
		return false, "Эта грядка ещё не куплена"
	elseif state ~= "Empty" then
		return false, "Грядка занята"
	end
	local crop = GameData.Crop(cropId)
	if not crop then
		return false, "Неизвестная культура"
	end
	if crop.Event and not GameData.EventActive(crop.Event) then
		return false, GameData.ItemLabel(cropId) .. " растёт только во время сезонного события"
	end
	local data = session.Data
	if data.Level < crop.Level then
		return false, string.format("%s открывается на уровне %d", GameData.ItemLabel(cropId), crop.Level)
	end
	if fertilize and data.Fertilizer <= 0 then
		fertilize = false
	end
	-- Семена: своя единица урожая или монеты
	if FarmService.Count(session, cropId) > 0 then
		FarmService.RemoveItems(session, { [cropId] = 1 })
	elseif not FarmService.Spend(session, crop.SeedCost) then
		return false, string.format("Нет %s и монет на семена (%d)", GameData.Item(cropId).Name, crop.SeedCost)
	end
	if fertilize then
		data.Fertilizer -= 1
	end
	local field = f :: any
	field.Crop = cropId
	field.PlantedAt = os.time()
	field.Duration = FarmService.Duration(session, crop.GrowTime, "Crops")
	field.Fertilized = fertilize == true
	S.Rewards.Track(session, "Plant", 1)
	FarmService.RenderField(session, index)
	S.Players.MarkDirty(session)
	return true
end

function FarmService.Harvest(session: any, index: number): (boolean, string?)
	local state, f = FarmService.FieldState(session, index)
	if state ~= "Ripe" then
		return false, if state == "Growing" then "Ещё растёт" else "Нечего собирать"
	end
	local field = f :: any
	local crop = GameData.Crop(field.Crop)
	local amount = crop.Yield * (if field.Fertilized then 2 else 1)
	local ok, msg = FarmService.AddItems(session, { [field.Crop] = amount })
	if not ok then
		S.Players.Fx(session.Player, "BarnFull")
		return false, msg
	end
	local cropId = field.Crop
	field.Crop = nil
	field.PlantedAt = nil
	field.Duration = nil
	field.Fertilized = nil
	session.Data.Stats.Harvests += 1
	FarmService.AddXp(session, GameData.Item(cropId).Xp * amount)
	S.Rewards.Track(session, "Harvest", amount)
	local fieldPart = session.Plot and session.Plot.Fields[index]
	S.Players.Fx(session.Player, "Harvest", { Item = cropId, Count = amount, Index = index, Pos = fieldPart and fieldPart.Position })
	FarmService.RenderField(session, index)
	return true, string.format("+%s", GameData.ItemLabel(cropId, amount))
end

-- Собрать всё созревшее и (по желанию) засеять пустые грядки.
function FarmService.HarvestAll(session: any): (boolean, string?)
	local before = table.clone(session.Data.Items)
	local any = false
	local lastErr: string? = nil
	for i = 1, #session.Plot.Fields do
		if FarmService.FieldState(session, i) == "Ripe" then
			local ok, msg = FarmService.Harvest(session, i)
			if ok then
				any = true
			else
				lastErr = msg
				break
			end
		end
	end
	if not any then
		return false, lastErr or "Нет созревших грядок"
	end
	local got: { [string]: number } = {}
	for id, n in session.Data.Items do
		local diff = n - (before[id] or 0)
		if diff > 0 then
			got[id] = diff
		end
	end
	return true, "Собрано: " .. GameData.FormatItems(got)
end

function FarmService.PlantAll(session: any, cropId: string, fertilize: boolean?): (boolean, string?)
	local planted = 0
	local lastErr: string? = nil
	for i = 1, #session.Plot.Fields do
		if FarmService.FieldState(session, i) == "Empty" then
			local ok, msg = FarmService.Plant(session, i, cropId, fertilize)
			if ok then
				planted += 1
			else
				lastErr = msg
				break
			end
		end
	end
	if planted == 0 then
		return false, lastErr or "Нет пустых грядок"
	end
	return true, string.format("Посажено грядок: %d", planted)
end

-- ---------------------------------------------------------------------
-- Визуал грядок
-- ---------------------------------------------------------------------
local function fieldLabel(field: BasePart): TextLabel?
	local gui = field:FindFirstChild("Label")
	return gui and gui:FindFirstChild("Text", true) :: TextLabel?
end

function FarmService.RenderField(session: any, index: number)
	if not session.Plot then
		return
	end
	local field = session.Plot.Fields[index]
	if not field then
		return
	end
	local dyn = session.Plot.Dynamic
	local name = "Crop_" .. index
	local state, f = FarmService.FieldState(session, index)
	local stage = 0
	if state == "Growing" then
		local frac = (os.time() - f.PlantedAt) / math.max(1, f.Duration)
		stage = if frac < 0.5 then 1 else 2
	elseif state == "Ripe" then
		stage = 3
	end
	local key = if f and f.Crop then f.Crop .. stage else tostring(stage)
	local existing = dyn:FindFirstChild(name)
	if not existing or existing:GetAttribute("Key") ~= key then
		if existing then
			existing:Destroy()
		end
		local folder = Instance.new("Folder")
		folder.Name = name
		folder:SetAttribute("Key", key)
		if f and f.Crop and stage > 0 then
			CropModels.Build(folder, field.CFrame * CFrame.new(0, 0.5, 0), f.Crop, stage)
		end
		folder.Parent = dyn
	end
	field.Color = if state == "Locked" then Color3.fromRGB(120, 150, 90) elseif f and f.Fertilized then Color3.fromRGB(80, 54, 34) else Color3.fromRGB(110, 74, 46)
	field.Material = if state == "Locked" then Enum.Material.Grass else Enum.Material.Ground
	local label = fieldLabel(field)
	local prompt = field:FindFirstChild("FieldPrompt") :: ProximityPrompt?
	if label then
		if state == "Locked" then
			local def, nextIndex = FarmService.NextFieldCost(session)
			if def and nextIndex == index then
				label.Text = string.format("🔒 %d 💰 · ур. %d", def.Cost, def.Level)
			else
				label.Text = if index > Config.Fields.Max then "👑 VIP-грядка" else "🔒"
			end
		elseif state == "Empty" then
			label.Text = "Посадить"
		elseif state == "Growing" then
			label.Text = string.format("%s %s", GameData.Item(f.Crop).Icon, GameData.FormatTime(f.PlantedAt + f.Duration - os.time()))
		else
			label.Text = "✅ " .. GameData.ItemLabel(f.Crop)
		end
	end
	if prompt then
		prompt.ActionText = if state == "Locked" then "Купить грядку" elseif state == "Empty" then "Посадить" elseif state == "Ripe" then "Собрать" else "Растёт"
		prompt.ObjectText = "Грядка"
	end
end

function FarmService.RenderFields(session: any)
	for i = 1, #session.Plot.Fields do
		FarmService.RenderField(session, i)
	end
end

-- ---------------------------------------------------------------------
-- Загоны и постройки: покупка
-- ---------------------------------------------------------------------
function FarmService.Build(session: any, kind: any, id: any): (boolean, string?)
	local data = session.Data
	if kind == "Pen" then
		local def = (Config.Pens :: any)[id]
		if not def then
			return false, "Неизвестный загон"
		end
		if data.Pens[id] then
			return false, "Уже построено"
		end
		local zone = GameData.ZoneOfPen(id)
		if not S.Expansion.IsOpen(session, zone) then
			return false, string.format("Сначала откройте новую землю «%s»", Config.Expansions[zone :: number].Name)
		end
		if data.Level < def.Level then
			return false, string.format("%s откроется на уровне %d", def.Name, def.Level)
		end
		if not FarmService.Spend(session, def.Cost) then
			return false, string.format("Нужно %d монет", def.Cost)
		end
		data.Pens[id] = { Animals = {} }
		-- первое животное в подарок
		table.insert(data.Pens[id].Animals, S.Data.NewAnimal(def.Animal, true))
		S.Animals.PlacePending(session)
		S.Animals.RenderPen(session, id)
		S.Players.Fx(session.Player, "Upgrade", { Name = def.Name })
		S.Players.SaveSoon(session)
		return true, string.format("%s построен! Первое животное — в подарок.", def.Name)
	elseif kind == "Building" then
		local def = (Config.Buildings :: any)[id]
		if not def then
			return false, "Неизвестная постройка"
		end
		if data.Buildings[id] then
			return false, "Уже построено"
		end
		local zone = GameData.ZoneOfBuilding(id)
		if not S.Expansion.IsOpen(session, zone) then
			return false, string.format("Сначала откройте новую землю «%s»", Config.Expansions[zone :: number].Name)
		end
		if data.Level < def.Level then
			return false, string.format("%s откроется на уровне %d", def.Name, def.Level)
		end
		if not FarmService.Spend(session, def.Cost) then
			return false, string.format("Нужно %d монет", def.Cost)
		end
		data.Buildings[id] = { Queue = {}, Ready = {}, StartedAt = 0 }
		S.Production.RenderBuilding(session, id)
		S.Players.Fx(session.Player, "Upgrade", { Name = def.Name })
		S.Players.SaveSoon(session)
		return true, def.Name .. " построена!"
	end
	return false, "Некорректный запрос"
end

-- ---------------------------------------------------------------------
-- Украшения
-- ---------------------------------------------------------------------
function FarmService.RenderDecor(session: any)
	local dyn = session.Plot.Dynamic
	local old = dyn:FindFirstChild("FarmDecor")
	if old then
		old:Destroy()
	end
	local folder = Instance.new("Folder")
	folder.Name = "FarmDecor"
	for _, def in Config.Decor do
		if session.Data.Decor[def.Id] then
			Decor.BuildItem(def.Id, folder, session.Plot.CFrame)
		end
	end
	folder.Parent = dyn
end

function FarmService.BuyDecor(session: any, id: any): (boolean, string?)
	local def = type(id) == "string" and GameData.Decor(id)
	if not def then
		return false, "Неизвестное украшение"
	end
	if def.Robux then
		return false, "Это украшение есть только в Магазине"
	end
	local data = session.Data
	if data.Decor[id] then
		return false, "Уже куплено"
	end
	if data.Level < def.Level then
		return false, string.format("Откроется на уровне %d", def.Level)
	end
	if not FarmService.Spend(session, def.Cost) then
		return false, string.format("Нужно %d монет", def.Cost)
	end
	data.Decor[id] = true
	FarmService.RenderDecor(session)
	S.Players.Fx(session.Player, "Upgrade", { Name = def.Title })
	S.Players.SaveSoon(session)
	return true, def.Title .. " украшает вашу ферму!"
end

function FarmService.GrantDecor(session: any, id: string)
	session.Data.Decor[id] = true
	FarmService.RenderDecor(session)
end

-- ---------------------------------------------------------------------
-- Табличка, амбар, всё сразу
-- ---------------------------------------------------------------------
function FarmService.RenderSign(session: any)
	local plot = session.Plot
	if not plot then
		return
	end
	local data = session.Data
	for _, d in plot.Sign:GetDescendants() do
		if d:IsA("TextLabel") then
			if d.Name == "OwnerName" then
				d.Text = (if session.Owns.VIP_Farmer then "👑 " else "") .. session.Player.DisplayName
			elseif d.Name == "Info" then
				d.Text = string.format("⭐ Уровень %d   ❤ %d", data.Level, data.Likes)
			end
		end
	end
end

function FarmService.ClearSign(plot: any)
	for _, d in plot.Sign:GetDescendants() do
		if d:IsA("TextLabel") then
			if d.Name == "OwnerName" then
				d.Text = "свободна"
			elseif d.Name == "Info" then
				d.Text = ""
			end
		end
	end
end

function FarmService.RenderBarn(session: any)
	local station = session.Plot.Barn.Parent:FindFirstChild("BarnStation")
	local label = station and station:FindFirstChild("Text", true) :: TextLabel?
	if label then
		label.Text = string.format("🏚 Амбар %d/%d", FarmService.BarnUsed(session), FarmService.BarnCapacity(session))
	end
end

-- Дом фермера: ступень зависит от уровня, перестраивается только при смене ступени.
function FarmService.RenderFarmhouse(session: any)
	local plot = session.Plot
	if not plot then
		return
	end
	local tier = GameData.FarmhouseTier(session.Data.Level)
	local dyn = plot.Dynamic
	local old = dyn:FindFirstChild("Farmhouse")
	if old and old:GetAttribute("Tier") == tier then
		return
	end
	if old then
		old:Destroy()
	end
	local folder = Instance.new("Folder")
	folder.Name = "Farmhouse"
	folder:SetAttribute("Tier", tier)
	local layout = require(script.Parent.MapBuilder).Layout.Farmhouse :: Vector3
	local station = Showcase.BuildFarmhouse(folder, plot.CFrame * CFrame.new(layout), tier, session.Player.DisplayName)
	local prompt = Instance.new("ProximityPrompt")
	prompt.Name = "FarmhousePrompt"
	prompt.ActionText = "Путь фермера"
	prompt.ObjectText = "Дом фермера"
	prompt.HoldDuration = 0.25
	prompt.MaxActivationDistance = 12
	prompt.RequiresLineOfSight = false
	prompt:SetAttribute("Kind", "Farmhouse")
	prompt.Parent = station
	folder.Parent = dyn
end

function FarmService.RenderAll(session: any)
	syncVipFields(session)
	FarmService.RenderFields(session)
	FarmService.RenderDecor(session)
	FarmService.RenderFarmhouse(session)
	FarmService.RenderSign(session)
	FarmService.RenderBarn(session)
	S.Animals.RenderAll(session)
	S.Production.RenderAll(session)
end

-- Ускоритель за Robux.
function FarmService.ApplyBoost(session: any)
	local data = session.Data
	local now = os.time()
	local duration = GameData.Scaled(Config.Boost.Duration)
	data.BoostUntil = math.max(data.BoostUntil or 0, now) + duration
	-- уже идущие посадки тоже ускоряются: оставшееся время делится пополам
	for _, f in data.Fields do
		if f.Crop then
			local left = f.PlantedAt + f.Duration - now
			if left > 0 then
				f.Duration -= math.floor(left / 2)
			end
		end
	end
	S.Production.ApplyBoost(session)
	FarmService.RenderFields(session)
	S.Players.MarkDirty(session)
end

-- «Готово сейчас»: всё созревает и доделывается.
function FarmService.FinishAll(session: any)
	local now = os.time()
	for _, f in session.Data.Fields do
		if f.Crop then
			f.PlantedAt = now - f.Duration
		end
	end
	S.Production.FinishAll(session)
	S.Animals.FinishAll(session)
	FarmService.RenderFields(session)
	S.Players.MarkDirty(session)
end

function FarmService.Setup(session: any)
	syncEggBatches(session.Data)
	FarmService.RotEggs(session)
	FarmService.RenderAll(session)
end

function FarmService.Cleanup(session: any)
	local plot = session.Plot
	if not plot then
		return
	end
	plot.Dynamic:ClearAllChildren()
	for i, field in plot.Fields do
		local label = fieldLabel(field)
		if label then
			label.Text = ""
		end
		field.Color = Color3.fromRGB(110, 74, 46)
		local _ = i
	end
	FarmService.ClearSign(plot)
end

function FarmService.Init(services: any)
	S = services
	local P = S.Players
	P.RegisterAction("Plant", function(session, payload): ...any
		if type(payload) ~= "table" or type(payload.Crop) ~= "string" then
			return false, "Некорректный запрос"
		end
		if payload.All then
			return FarmService.PlantAll(session, payload.Crop, payload.Fertilize == true)
		end
		if type(payload.Index) ~= "number" then
			return false, "Некорректная грядка"
		end
		return FarmService.Plant(session, math.floor(payload.Index), payload.Crop, payload.Fertilize == true)
	end)
	P.RegisterAction("Harvest", function(session, payload): ...any
		if payload == "all" then
			return FarmService.HarvestAll(session)
		end
		if type(payload) ~= "number" then
			return false, "Некорректная грядка"
		end
		return FarmService.Harvest(session, math.floor(payload))
	end)
	P.RegisterAction("BuyField", function(session): ...any
		return FarmService.BuyField(session)
	end)
	P.RegisterAction("Build", function(session, payload): ...any
		if type(payload) ~= "table" then
			return false, "Некорректный запрос"
		end
		return FarmService.Build(session, payload.Kind, payload.Id)
	end)
	P.RegisterAction("BuyDecor", function(session, payload): ...any
		return FarmService.BuyDecor(session, payload)
	end)
	P.RegisterAction("UpgradeBarn", function(session): ...any
		return FarmService.UpgradeBarn(session)
	end)

	P.RegisterPrompt("Field", true, function(session, prompt)
		local index = prompt:GetAttribute("Index")
		if type(index) ~= "number" then
			return
		end
		local state = FarmService.FieldState(session, index)
		if state == "Ripe" then
			local ok, msg = FarmService.Harvest(session, index)
			if not ok and msg then
				P.Notify(session.Player, msg, "warn")
			end
		elseif state == "Empty" then
			P.Fx(session.Player, "Open", { Name = "Plant", Arg = index })
		elseif state == "Locked" then
			P.Fx(session.Player, "Open", { Name = "Farm", Arg = "Fields" })
		else
			local _, f = FarmService.FieldState(session, index)
			P.Notify(session.Player, string.format("%s созреет через %s", GameData.ItemLabel(f.Crop), GameData.FormatTime(f.PlantedAt + f.Duration - os.time())), "info")
		end
	end)
	P.RegisterPrompt("Barn", true, function(session)
		P.Fx(session.Player, "Open", { Name = "Barn" })
	end)
	P.RegisterPrompt("Farmhouse", false, function(session, _prompt, owner)
		if owner and owner ~= session then
			local _, house = GameData.FarmhouseTier(owner.Data.Level)
			P.Notify(session.Player, string.format("🏡 %s фермера %s · уровень %d", house.Name, owner.Player.DisplayName, owner.Data.Level), "info")
			return
		end
		P.Fx(session.Player, "Open", { Name = "Levels" })
	end)
end

-- Сбор урожая пробежкой: если хозяин фермы пробегает по созревшей грядке, урожай собирается сам.
local function runHarvest(session: any)
	local plot = session.Plot
	local character = session.Player.Character
	local hrp = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not plot or not hrp then
		return
	end
	if (session.RunHarvestBlockedUntil or 0) > os.clock() then
		return
	end
	local reach: number = session.HarvestReach or 4.6 -- трактор собирает шире
	for i, field in plot.Fields do
		local rel = field.CFrame:PointToObjectSpace(hrp.Position)
		if math.abs(rel.X) < reach and math.abs(rel.Z) < reach and rel.Y > -1 and rel.Y < 7 then
			if FarmService.FieldState(session, i) == "Ripe" then
				local ok = FarmService.Harvest(session, i)
				if not ok then
					-- амбар полон: не спамим сообщением, пробуем снова через несколько секунд
					session.RunHarvestBlockedUntil = os.clock() + 4
					return
				end
			end
		end
	end
end

function FarmService.Start()
	task.spawn(function()
		while true do
			task.wait(0.2)
			for _, session in S.Players.All() do
				local ok, err = pcall(runHarvest, session)
				if not ok then
					warn("[HenHaven] runHarvest:", err)
				end
			end
		end
	end)
	task.spawn(function()
		local t = 0
		while true do
			task.wait(1)
			t += 1
			for _, session in S.Players.All() do
				if session.Plot then
					for i = 1, #session.Plot.Fields do
						local state = FarmService.FieldState(session, i)
						if state == "Growing" or state == "Ripe" then
							FarmService.RenderField(session, i)
						end
					end
					if t % 5 == 0 then
						FarmService.RenderBarn(session)
					end
					if t % 10 == 0 then
						FarmService.RotEggs(session)
					end
				end
			end
		end
	end)
end

return FarmService
