--!strict
-- Покупки: сделки между игроками (Gamepass / T-Shirt продавца за фиксированные 100 R$),
-- засчитываются ТОЛЬКО по серверным событиям PromptGamePassPurchaseFinished /
-- PromptPurchaseFinished и только для покупки, инициированной сервером. Тестовые покупки
-- в Studio и отмены яйцо не передают.
-- Магазин разработчика: пропуска и Developer Products (ProcessReceipt, идемпотентно).

local MarketplaceService = game:GetService("MarketplaceService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Config = require(ReplicatedStorage.Shared.Config)
local GameData = require(ReplicatedStorage.Shared.GameData)

local MarketService = {}
local S: any = nil

local ownPassById: { [number]: string } = {}
local productById: { [number]: string } = {}

for name, id in Config.GamePasses :: { [string]: number } do
	if id > 0 then
		ownPassById[id] = name
	end
end
for name, id in Config.DevProducts :: { [string]: number } do
	if id > 0 then
		productById[id] = name
	end
end

-- ---------------------------------------------------------------------
-- Собственные пропуска
-- ---------------------------------------------------------------------
local function applyOwnership(session: any)
	S.Booths.Sanitize(session)
	S.Booths.AssignVip(session)
	S.Booths.Render(session)
	S.Players.MarkDirty(session)
end

function MarketService.RefreshOwnership(session: any)
	for name, id in Config.GamePasses :: { [string]: number } do
		local owns = false
		if id > 0 then
			local ok, result = pcall(function()
				return MarketplaceService:UserOwnsGamePassAsync(session.UserId, id)
			end)
			owns = ok and result == true
		end
		session.Owns[name] = owns
	end
end

-- ---------------------------------------------------------------------
-- Сделки между игроками
-- ---------------------------------------------------------------------
local function ownsItem(session: any, itemType: string, itemId: number): boolean
	local ok, result = pcall(function()
		if itemType == "GamePass" then
			return MarketplaceService:UserOwnsGamePassAsync(session.UserId, itemId)
		end
		return MarketplaceService:PlayerOwnsAssetAsync(session.Player, itemId)
	end)
	return ok and result == true
end

function MarketService.CompleteSale(buyer: any, pending: any, simulated: boolean)
	local egg = pending.EggSnapshot
	local price = pending.Price
	local seller = S.Players.GetByUserId(pending.SellerUserId)

	if seller and seller.Loaded then
		S.Chickens.RemoveInventoryEgg(seller, egg.EggId)
		S.Booths.Render(seller)
	end

	-- Покупатель получает яйцо (всегда, даже если продавец вышел — оплата уже прошла).
	local newEgg = S.Data.DeepCopy(egg)
	newEgg.EggId = S.Data.NewEggId(buyer.Data, buyer.UserId)
	newEgg.Source = "Bought"
	newEgg.PurchasedFrom = pending.SellerName
	newEgg.PurchasedPrice = price
	S.Chickens.AddToInventory(buyer, newEgg, true)
	buyer.Data.Stats.EggsBought += 1

	S.Players.Credit(pending.SellerUserId, { Robux = price, Sold = 1 })

	if seller and seller.Loaded then
		S.Players.Notify(seller.Player, string.format("%s купил(а) ваше яйцо за R$ %d!", buyer.Player.DisplayName, price), "gold")
		S.Players.Fx(seller.Player, "Sale", { Price = price })
		S.Players.SaveSoon(seller)
	end
	S.Players.Notify(buyer.Player, "Покупка подтверждена! Яйцо в вашем рюкзаке.", "success")
	S.Players.Fx(buyer.Player, "HatchChoice", { EggId = newEgg.EggId, Name = GameData.GetEggDisplayName(newEgg), From = pending.SellerName })
	S.Players.Global("Sale", {
		Seller = pending.SellerName,
		Buyer = buyer.Player.DisplayName,
		Price = price,
		Simulated = simulated,
	})
	S.Players.MarkDirty(buyer)
	S.Players.SaveSoon(buyer)
end

function MarketService.RequestBuy(buyer: any, ownerUserId: number, key: string)
	local player = buyer.Player
	local seller = S.Players.GetByUserId(ownerUserId)
	if not seller or not seller.Loaded then
		S.Players.Notify(player, "Продавец покинул сервер", "warn")
		return
	end
	local listing = seller.Data.Listings[key]
	local egg = listing and S.Chickens.FindInventoryEgg(seller, listing.EggId)
	if not listing or not egg then
		S.Players.Notify(player, "Это яйцо уже продано", "warn")
		return
	end

	local pending = {
		SellerUserId = seller.UserId,
		SellerName = seller.Player.DisplayName,
		Slot = key,
		EggSnapshot = S.Data.DeepCopy(egg),
		ItemId = listing.ItemId,
		ItemType = listing.ItemType,
		Price = listing.Price,
		Time = os.clock(),
	}

	if listing.Test then
		if RunService:IsStudio() then
			-- Тестовое объявление в Studio: симуляция сделки без Robux.
			MarketService.CompleteSale(buyer, pending, true)
		else
			S.Players.Notify(player, "Тестовое объявление недоступно для покупки", "warn")
		end
		return
	end
	if seller == buyer then
		S.Players.Notify(player, "Это ваш прилавок — яйца покупают другие игроки.", "info")
		return
	end
	if buyer.PendingPurchase and os.clock() - buyer.PendingPurchase.Time < Config.Booth.PurchasePromptTimeout then
		S.Players.Notify(player, "Сначала завершите текущую покупку", "warn")
		return
	end

	if ownsItem(buyer, listing.ItemType, listing.ItemId) then
		S.Players.Notify(player, "У вас уже есть этот товар: каждый пропуск/футболку можно купить один раз. Выберите другое яйцо.", "warn")
		return
	end

	-- Повторная проверка товара (цена могла измениться).
	local ok, priceOrErr = S.Booths.ValidateItem(listing.ItemType, listing.ItemId, seller.UserId, Config.Egg.Price)
	if not ok then
		S.Players.Notify(player, "Товар продавца недоступен: " .. tostring(priceOrErr), "warn")
		return
	end
	if priceOrErr ~= listing.Price then
		listing.Price = priceOrErr
		pending.Price = priceOrErr
		S.Booths.Render(seller)
	end

	buyer.PendingPurchase = pending
	if listing.ItemType == "GamePass" then
		MarketplaceService:PromptGamePassPurchase(player, listing.ItemId)
	else
		MarketplaceService:PromptPurchase(player, listing.ItemId)
	end
end

local function onPendingResult(player: Player, itemType: string, itemId: number, purchased: boolean)
	local session = S.Players.Get(player)
	if not session then
		return
	end
	local pending = session.PendingPurchase
	if not pending or pending.ItemType ~= itemType or pending.ItemId ~= itemId then
		return -- покупка не была инициирована сервером для сделки — не засчитываем
	end
	session.PendingPurchase = nil
	if not purchased then
		S.Players.Notify(player, "Покупка отменена", "info")
		return
	end
	if RunService:IsStudio() and not Config.Studio.CountTestPurchasesAsProgress then
		S.Players.Notify(player, "Тестовая покупка в Studio не засчитывается. Используйте панель отладки.", "warn")
		return
	end
	MarketService.CompleteSale(session, pending, false)
end

-- ---------------------------------------------------------------------
-- Developer Products
-- ---------------------------------------------------------------------
local function giveShopEgg(session: any)
	local egg = S.Chickens.NewEgg(session, { Source = "Shop", CreatorName = "Ферма" })
	S.Chickens.AddToInventory(session, egg, true)
	session.Data.Stats.EggsBought += 1
	S.Players.Notify(session.Player, "Яйцо от фермы в рюкзаке! Откройте «Яйца» и вылупите курицу.", "gold")
	S.Players.Fx(session.Player, "HatchChoice", { EggId = egg.EggId, Name = GameData.GetEggDisplayName(egg), From = "магазина" })
end

local function feedHandler(amount: number): (session: any) -> ()
	return function(session)
		S.Chickens.AddFeed(session, amount)
		S.Players.Notify(session.Player, string.format("+%d порц. корма. Подойдите к кормушке, чтобы покормить курицу.", amount), "gold")
	end
end

local productHandlers: { [string]: (session: any) -> () } = {
	Buy_Egg = giveShopEgg,
	Feed_1 = feedHandler(Config.FeedPacks.Feed_1),
	Feed_5 = feedHandler(Config.FeedPacks.Feed_5),
	Extra_Egg = function(session)
		S.Chickens.ApplyExtraEgg(session)
	end,
	Server_Shout = function(session)
		S.Players.Global("Shout", { UserId = session.UserId, Name = session.Player.DisplayName })
	end,
}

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
		-- Не удалось сохранить: Roblox повторит чек позже, повтор отфильтруется по PurchaseId.
		return Enum.ProductPurchaseDecision.NotProcessedYet
	end
	return Enum.ProductPurchaseDecision.PurchaseGranted
end

-- ---------------------------------------------------------------------
-- Отладка в Studio
-- ---------------------------------------------------------------------
local function debugSimulateSale(session: any): (boolean, string?)
	local egg: any = nil
	local listing: any = nil
	for _, l in session.Data.Listings do
		local e = S.Chickens.FindInventoryEgg(session, l.EggId)
		if e then
			egg, listing = e, l
			break
		end
	end
	if not egg then
		egg = session.Data.Inventory[1]
	end
	if not egg then
		egg = S.Chickens.NewEgg(session, { Source = "Test" })
		S.Chickens.AddToInventory(session, egg, true)
	end
	local pending = {
		SellerUserId = session.UserId,
		SellerName = session.Player.DisplayName,
		Slot = "debug",
		EggSnapshot = S.Data.DeepCopy(egg),
		ItemId = listing and listing.ItemId or 0,
		ItemType = listing and listing.ItemType or "GamePass",
		Price = Config.Egg.Price,
		Time = os.clock(),
	}
	MarketService.CompleteSale(session, pending, true)
	return true, "Симуляция продажи выполнена"
end

function MarketService.Init(services: any)
	S = services
	local P = S.Players

	MarketplaceService.ProcessReceipt = processReceipt

	MarketplaceService.PromptGamePassPurchaseFinished:Connect(function(player: Player, passId: number, purchased: boolean)
		local ownName = ownPassById[passId]
		if ownName then
			if purchased then
				local session = S.Players.Get(player)
				if session and session.Loaded then
					session.Owns[ownName] = true
					applyOwnership(session)
					S.Players.Notify(player, "Спасибо! Пропуск «" .. Config.ShopText[ownName].Title .. "» активирован.", "gold")
				end
			end
			return
		end
		onPendingResult(player, "GamePass", passId, purchased)
	end)

	MarketplaceService.PromptPurchaseFinished:Connect(function(player: Player, assetId: number, purchased: boolean)
		onPendingResult(player, "TShirt", assetId, purchased)
	end)

	local function studioOnly(fn: (session: any, payload: any) -> ...any): (session: any, payload: any) -> ...any
		return function(session, payload)
			if not RunService:IsStudio() or not Config.Studio.DebugPanel then
				return false, "Только в Studio"
			end
			return fn(session, payload)
		end
	end

	P.RegisterAction("DebugSimulateSale", studioOnly(debugSimulateSale))
	P.RegisterAction("DebugLay", studioOnly(function(session): ...any
		return S.Chickens.DebugLay(session)
	end))
	P.RegisterAction("DebugGiveEgg", studioOnly(function(session): ...any
		local egg = S.Chickens.NewEgg(session, { Source = "Test" })
		S.Chickens.AddToInventory(session, egg, true)
		P.MarkDirty(session)
		return true, "Яйцо добавлено в рюкзак"
	end))
	P.RegisterAction("DebugProduct", studioOnly(function(session, payload): ...any
		if type(payload) ~= "string" or not productHandlers[payload] then
			return false, "Неизвестный продукт"
		end
		productHandlers[payload](session)
		return true, "Продукт выдан (симуляция)"
	end))
	P.RegisterAction("DebugTogglePass", studioOnly(function(session, payload): ...any
		if type(payload) ~= "string" or Config.GamePasses[payload] == nil then
			return false, "Неизвестный пропуск"
		end
		session.Owns[payload] = not session.Owns[payload]
		if not session.Owns[payload] and payload == "VIP_Booth" then
			S.Booths.Cleanup(session)
			S.Booths.Render(session)
		end
		applyOwnership(session)
		return true, payload .. ": " .. (session.Owns[payload] and "вкл" or "выкл")
	end))
	P.RegisterAction("DebugReset", studioOnly(function(session): ...any
		S.MiniGame.Cleanup(session)
		S.Chickens.Cleanup(session)
		S.Farm.Cleanup(session)
		session.Data = S.Data.Default()
		session.Data.TutorialDone = true
		session.MiniGameReadyAt = nil
		S.Chickens.Setup(session)
		S.Farm.Setup(session)
		S.Booths.Render(session)
		P.MarkDirty(session)
		return true, "Прогресс сброшен"
	end))
	P.RegisterAction("DebugAgeEggs", studioOnly(function(session): ...any
		return S.Chickens.DebugAgeEggs(session)
	end))
	P.RegisterAction("DebugStarve", studioOnly(function(session): ...any
		return S.Chickens.DebugStarve(session)
	end))
	P.RegisterAction("DebugCoins", studioOnly(function(session): ...any
		S.Farm.AddCoins(session, 1000, "Тест")
		session.Data.Fertilizer += 3
		S.Farm.Refresh(session)
		return true, "+1000 монет и +3 удобрения"
	end))
	P.RegisterAction("DebugNewDay", studioOnly(function(session): ...any
		session.Data.Daily.LastDay -= 1
		session.Data.Quests.Day = -1
		P.MarkDirty(session)
		return true, "Наступил новый день"
	end))
end

return MarketService
