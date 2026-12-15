--!strict
-- Магазин за Robux: пропуска (VIP-фермер, помощник, большой амбар) и Developer Products
-- (ускоритель, «готово сейчас», корм, удобрение, редкие животные, эксклюзивный декор).
-- Монеты за Robux не продаются. Выдача продуктов идемпотентна (PurchaseId в профиле).
-- В Studio без настроенных ID покупки симулируются кнопками магазина и панели отладки.

local MarketplaceService = game:GetService("MarketplaceService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Config = require(ReplicatedStorage.Shared.Config)
local GameData = require(ReplicatedStorage.Shared.GameData)

local ShopService = {}
local S: any = nil

local passById: { [number]: string } = {}
local productById: { [number]: string } = {}
for name, id in Config.GamePasses :: { [string]: number } do
	if id > 0 then
		passById[id] = name
	end
end
for name, id in Config.DevProducts :: { [string]: number } do
	if id > 0 then
		productById[id] = name
	end
end

local function shopTitle(key: string): string
	for _, item in Config.ShopItems do
		if item.Key == key then
			return item.Title
		end
	end
	return key
end

-- Пропуск изменился: обновляем всё, что от него зависит.
local function applyOwnership(session: any)
	if not session.Plot then
		return
	end
	S.Farm.RenderAll(session)
	S.Stall.Setup(session)
	if S.Vehicles then
		S.Vehicles.Validate(session)
	end
	S.Players.MarkDirty(session)
end

function ShopService.RefreshOwnership(session: any)
	for name, id in Config.GamePasses :: { [string]: number } do
		local owns = session.Owns[name] == true
		if id > 0 then
			local ok, result = pcall(function()
				return MarketplaceService:UserOwnsGamePassAsync(session.UserId, id)
			end)
			owns = ok and result == true
		end
		session.Owns[name] = owns
	end
end

local function decorProduct(decorId: string): (session: any) -> ()
	return function(session)
		S.Farm.GrantDecor(session, decorId)
		S.Players.Fx(session.Player, "Upgrade", { Name = GameData.Decor(decorId).Title })
	end
end

local productHandlers: { [string]: (session: any) -> () } = {
	Boost_30 = function(session)
		S.Farm.ApplyBoost(session)
		S.Players.Fx(session.Player, "Boost", { Until = session.Data.BoostUntil })
	end,
	Finish_All = function(session)
		S.Farm.FinishAll(session)
		S.Players.Notify(session.Player, "⏩ Всё готово! Собирайте урожай и товары.", "gold")
	end,
	Feed_Pack = function(session)
		local items: { [string]: number } = { ChickenFeed = 10 }
		if session.Data.Pens.PigPen then
			items.PigFeed = 10
		end
		if session.Data.Pens.CowBarn then
			items.CowFeed = 10
		end
		if session.Data.Pens.SheepPen then
			items.SheepFeed = 10
		end
		S.Farm.AddItems(session, items, true)
		S.Players.Notify(session.Player, "🎒 Мешок корма в амбаре: " .. GameData.FormatItems(items), "gold")
	end,
	Fertilizer_5 = function(session)
		session.Data.Fertilizer += 5
		S.Players.Notify(session.Player, "🌱 +5 удобрений. Удобренная грядка даёт в 2 раза больше урожая.", "gold")
	end,
	Golden_Hen = function(session)
		S.Animals.AddRare(session, "GoldenHen")
	end,
	Rainbow_Sheep = function(session)
		S.Animals.AddRare(session, "RainbowSheep")
	end,
	Farm_Expansion = function(session)
		local ok, msg = S.Expansion.Unlock(session, true)
		if msg then
			S.Players.Notify(session.Player, msg, if ok then "gold" else "warn")
		end
	end,
	Pet_Egg = function(session)
		S.Pets.HatchProduct(session)
	end,
	Decor_Gazebo = decorProduct("Gazebo"),
	Decor_Fountain = decorProduct("Fountain"),
	Decor_Balloon = decorProduct("Balloon"),
}

-- Можно ли сейчас купить продукт (чтобы не продавать то, что выдать нельзя).
function ShopService.CanBuy(session: any, key: string): (boolean, string?)
	if key == "Rainbow_Sheep" and not session.Data.Pens.SheepPen then
		return false, "Сначала откройте «Овечий холм» — там живут овечки"
	end
	if key == "Pet_Egg" and not S.Pets.HasRoom(session) then
		return false, "Нет места для питомцев: отпустите кого-нибудь в окне «Питомцы»"
	end
	if key == "Farm_Expansion" and not S.Expansion.Next(session) then
		return false, "Вся земля уже открыта!"
	end
	for _, d in Config.Decor do
		if d.Robux == key and session.Data.Decor[d.Id] then
			return false, "Это украшение у вас уже есть"
		end
	end
	return true
end

local function processReceipt(receipt: any): Enum.ProductPurchaseDecision
	local player = Players:GetPlayerByUserId(receipt.PlayerId)
	if not player then
		return Enum.ProductPurchaseDecision.NotProcessedYet
	end
	local session = S.Players.WaitForSession(player, 15)
	if not session then
		return Enum.ProductPurchaseDecision.NotProcessedYet
	end
	local data = session.Data
	if table.find(data.ProcessedReceipts, receipt.PurchaseId) then
		return Enum.ProductPurchaseDecision.PurchaseGranted
	end
	local name = productById[receipt.ProductId]
	local handler = name and productHandlers[name]
	if not handler then
		warn("[HenHaven] Неизвестный продукт " .. tostring(receipt.ProductId))
		return Enum.ProductPurchaseDecision.NotProcessedYet
	end
	local ok, err = pcall(function()
		(handler :: (any) -> ())(session)
	end)
	if not ok then
		warn("[HenHaven] Ошибка выдачи продукта: " .. tostring(err))
		return Enum.ProductPurchaseDecision.NotProcessedYet
	end
	table.insert(data.ProcessedReceipts, receipt.PurchaseId)
	while #data.ProcessedReceipts > Config.Data.MaxProcessedReceipts do
		table.remove(data.ProcessedReceipts, 1)
	end
	S.Players.MarkDirty(session)
	if not S.Players.SaveSession(session, false) then
		return Enum.ProductPurchaseDecision.NotProcessedYet
	end
	return Enum.ProductPurchaseDecision.PurchaseGranted
end

-- Может ли игрок пользоваться панелью отладки (Studio или тестировщик на живом сервере).
local testerCache: { [Player]: boolean } = {}
function ShopService.IsTester(player: Player): boolean
	if RunService:IsStudio() then
		return Config.Studio.DebugPanel == true
	end
	local t = Config.Testers
	if not t.Enabled then
		return false
	end
	local cached = testerCache[player]
	if cached ~= nil then
		return cached
	end
	local ok = table.find(t.UserIds, player.UserId) ~= nil
	if not ok and t.OwnerAndFriends and game.CreatorType == Enum.CreatorType.User and game.CreatorId > 0 then
		if player.UserId == game.CreatorId then
			ok = true
		else
			local success, friends = pcall(function()
				return (player :: any):IsFriendsWithAsync(game.CreatorId)
			end)
			if not success then
				success, friends = pcall(function()
					return (player :: any):IsFriendsWith(game.CreatorId)
				end)
			end
			ok = success and friends == true
		end
	end
	testerCache[player] = ok
	return ok
end

function ShopService.Init(services: any)
	S = services
	local P = S.Players

	MarketplaceService.ProcessReceipt = processReceipt

	MarketplaceService.PromptGamePassPurchaseFinished:Connect(function(player: Player, passId: number, purchased: boolean)
		local name = passById[passId]
		if name and purchased then
			local session = S.Players.Get(player)
			if session and session.Loaded then
				session.Owns[name] = true
				applyOwnership(session)
				S.Players.Notify(player, "Спасибо! «" .. shopTitle(name) .. "» активирован.", "gold")
			end
		end
	end)

	-- Проверка перед открытием окна покупки (клиент вызывает до PromptProductPurchase).
	P.RegisterAction("CanBuy", function(session, payload): ...any
		if type(payload) ~= "string" then
			return false, "Некорректный запрос"
		end
		return ShopService.CanBuy(session, payload)
	end)

	local function studioOnly(fn: (session: any, payload: any) -> ...any): (session: any, payload: any) -> ...any
		return function(session, payload)
			if not ShopService.IsTester(session.Player) then
				return false, "Только для тестировщиков"
			end
			return fn(session, payload)
		end
	end

	local function markTester(player: Player)
		task.spawn(function()
			if ShopService.IsTester(player) then
				player:SetAttribute("Tester", true)
			end
		end)
	end
	Players.PlayerAdded:Connect(markTester)
	for _, p in Players:GetPlayers() do
		markTester(p)
	end
	Players.PlayerRemoving:Connect(function(p)
		testerCache[p] = nil
	end)

	P.RegisterAction("DebugProduct", studioOnly(function(session, payload): ...any
		if type(payload) ~= "string" or not productHandlers[payload] then
			return false, "Неизвестный продукт"
		end
		local can, why = ShopService.CanBuy(session, payload)
		if not can then
			return false, why
		end
		productHandlers[payload](session)
		P.MarkDirty(session)
		return true, "«" .. shopTitle(payload) .. "» выдан (тест)"
	end))
	P.RegisterAction("DebugTogglePass", studioOnly(function(session, payload): ...any
		if type(payload) ~= "string" or Config.GamePasses[payload] == nil then
			return false, "Неизвестный пропуск"
		end
		session.Owns[payload] = not session.Owns[payload]
		applyOwnership(session)
		return true, shopTitle(payload) .. ": " .. (if session.Owns[payload] then "вкл" else "выкл")
	end))
	P.RegisterAction("DebugReset", studioOnly(function(session): ...any
		S.Players.ResetFarm(session)
		return true, "Прогресс сброшен"
	end))
	P.RegisterAction("DebugCoins", studioOnly(function(session): ...any
		S.Farm.AddCoins(session, 5000, "Тест")
		session.Data.Fertilizer += 3
		S.Farm.AddItems(session, { Wheat = 10, Corn = 10, ChickenFeed = 5, Egg = 3 }, true)
		return true, "+5000 монет, +3 удобрения и немного товаров"
	end))
	P.RegisterAction("DebugXp", studioOnly(function(session, payload): ...any
		local count = if type(payload) == "number" then math.clamp(math.floor(payload), 1, 10) else 1
		for _ = 1, count do
			if session.Data.Level >= Config.Levels.Max then
				break
			end
			S.Farm.AddXp(session, GameData.XpToNext(session.Data.Level) - session.Data.Xp)
		end
		return true, string.format("Уровень %d!", session.Data.Level)
	end))
	P.RegisterAction("DebugFast", studioOnly(function(session): ...any
		session.FastTimers = not session.FastTimers
		session.Player:SetAttribute("FastTimers", session.FastTimers)
		return true, if session.FastTimers then "Быстрое время включено: новые таймеры в 10 раз короче" else "Быстрое время выключено"
	end))
	P.RegisterAction("DebugFinish", studioOnly(function(session): ...any
		S.Farm.FinishAll(session)
		return true, "Все таймеры завершены"
	end))
	P.RegisterAction("DebugAgeEggs", studioOnly(function(session): ...any
		for _, b in session.Data.EggBatches do
			b.LaidAt -= GameData.Seconds("RotTime")
		end
		S.Farm.RotEggs(session)
		return true, "Яйца состарены"
	end))
	P.RegisterAction("DebugStarve", studioOnly(function(session): ...any
		local n = 0
		for _, pen in session.Data.Pens do
			for _, a in pen.Animals do
				if not a.Fed then
					a.HungrySince = os.time() - GameData.Seconds("StarveTime") + 10
					n += 1
				end
			end
		end
		return true, string.format("Голодным животным (%d) осталось 10 секунд", n)
	end))
	P.RegisterAction("DebugNewDay", studioOnly(function(session): ...any
		session.Data.Daily.LastDay -= 1
		session.Data.Quests.Day = -1
		session.Data.LikesGiven = { Day = 0, Count = 0, Farms = {} }
		session.Data.HelpsGiven = { Day = 0, Count = 0 }
		session.Data.Weekly.Week = -1
		P.MarkDirty(session)
		return true, "Наступил новый день и новая неделя"
	end))
	P.RegisterAction("DebugEventPoints", studioOnly(function(session): ...any
		S.Events.AddPoints(session, 50)
		S.Farm.AddItems(session, { Cranberry = 10 }, true)
		return true, "+50 снежинок и 10 клюквы"
	end))
	P.RegisterAction("DebugWeekly", studioOnly(function(session): ...any
		for _, g in session.Data.Weekly.List do
			for _, def in Config.Weekly.Pool do
				if def.Id == g.Id then
					g.Progress = def.Goal
				end
			end
		end
		P.MarkDirty(session)
		return true, "Все цели недели выполнены"
	end))
end

return ShopService
