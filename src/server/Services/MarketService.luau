--!strict
-- Покупки: сделки между игроками (Gamepass / T-Shirt продавца), засчитываются ТОЛЬКО по
-- серверным событиям PromptGamePassPurchaseFinished / PromptPurchaseFinished и только для
-- покупки, инициированной сервером. Тестовые покупки в Studio и отмены не двигают пирамиду.
-- Собственные пропуска разработчика и Developer Products (ProcessReceipt, идемпотентно).

local MarketplaceService = game:GetService("MarketplaceService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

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
	S.Chickens.OnOwnershipChanged(session)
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
	newEgg.Purchased = true
	newEgg.PurchasedFrom = pending.SellerName
	newEgg.PurchasedPrice = price
	newEgg.IsRoyalty = false
	if egg.IsRoyalty then
		newEgg.HatchAncestorUserId = egg.AncestorUserId
		newEgg.HatchAncestorName = egg.AncestorName
		newEgg.HatchAssetId = egg.AncestorAssetId
		newEgg.HatchAssetType = egg.AncestorAssetType
	else
		newEgg.HatchAncestorUserId = egg.CreatorUserId
		newEgg.HatchAncestorName = egg.CreatorName
		newEgg.HatchAssetId = pending.ItemId
		newEgg.HatchAssetType = pending.ItemType
	end
	S.Chickens.AddToInventory(buyer, newEgg, true)
	buyer.Data.Stats.EggsBought += 1

	local rarity = GameData.Rarities[egg.Rarity]
	local steps = 1 + (rarity and rarity.BonusSteps or 0)
	if egg.IsRoyalty then
		S.Players.Credit(egg.AncestorUserId, { Royalty = price, RoyaltySold = 1 })
		S.Players.Credit(pending.SellerUserId, { Steps = steps, Sold = 1, ChainSeconds = Config.Chain.SaleExtend })
	else
		S.Players.Credit(pending.SellerUserId, { Robux = price, Steps = steps, Sold = 1, ChainSeconds = Config.Chain.SaleExtend })
	end

	if seller and seller.Loaded then
		S.Players.Notify(seller.Player, string.format("%s купил(а) %s за R$ %d! +%d шаг(а) пирамиды, цепь разогрета.", buyer.Player.DisplayName, GameData.GetEggDisplayName(egg), price, steps), "gold")
		S.Players.Fx(seller.Player, "Sale", { Price = price })
		S.Players.SaveSoon(seller)
	end
	S.Players.Notify(buyer.Player, "Покупка подтверждена! Яйцо в вашем рюкзаке.", "success")
	S.Players.Fx(buyer.Player, "HatchChoice", { EggId = newEgg.EggId, Name = GameData.GetEggDisplayName(newEgg), From = pending.SellerName })
	S.Players.Global("Sale", {
		Seller = pending.SellerName,
		Buyer = buyer.Player.DisplayName,
		Price = price,
		Royalty = egg.IsRoyalty and egg.AncestorName or nil,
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
	if egg.IsRoyalty and egg.AncestorUserId == buyer.UserId then
		S.Players.Notify(player, "Это Яйцо Роялти вашего же рода — товар принадлежит вам.", "info")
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
	local expectedCreator = egg.IsRoyalty and egg.AncestorUserId or seller.UserId
	local minPrice = egg.IsRoyalty and 0 or GameData.GetEggMinPrice(egg)
	local ok, priceOrErr = S.Booths.ValidateItem(listing.ItemType, listing.ItemId, expectedCreator, minPrice)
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
local productHandlers: { [string]: (session: any) -> () } = {
	Extend_Life = function(session)
		if not S.Finale.ApplyExtend(session) then
			session.Data.ExtendCredits += 1
			S.Players.Notify(session.Player, "«Продлить жизнь» сохранено и сработает на следующей вершине.", "gold")
		end
	end,
	Server_Shout = function(session)
		S.Players.Global("Shout", { UserId = session.UserId, Name = session.Player.DisplayName })
	end,
	Server_Luck = function(session)
		local now = os.time()
		local current = (Workspace:GetAttribute("ServerLuckUntil") :: number?) or 0
		local untilTime = math.max(now, current) + Config.ServerLuck.Duration
		Workspace:SetAttribute("ServerLuckUntil", untilTime)
		S.Players.Global("Luck", { Name = session.Player.DisplayName, Until = untilTime })
		for _, s in S.Players.All() do
			S.Players.MarkDirty(s)
		end
	end,
	Skip_Royalty_Slot = function(session)
		for _, egg in session.Data.Inventory do
			if egg.IsRoyalty then
				egg.IsRoyalty = false
				egg.AncestorAssetId = 0
				egg.AncestorAssetType = ""
				S.Booths.OnEggRemoved(session, egg.EggId) -- снимаем с витрины, т.к. товар меняется
				S.Players.Notify(session.Player, "Яйцо Роялти выкуплено — теперь оно ваше.", "gold")
				S.Players.MarkDirty(session)
				return
			end
		end
		session.Data.RoyaltySkipCredits += 1
		S.Players.Notify(session.Player, "Следующее Яйцо Роялти будет полностью вашим.", "gold")
		S.Players.MarkDirty(session)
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
		warn("[ChickenPyramid] Неизвестный продукт " .. tostring(receipt.ProductId))
		return Enum.ProductPurchaseDecision.NotProcessedYet
	end
	local ok, err = pcall(function()
		(handler :: (any) -> ())(session)
	end)
	if not ok then
		warn("[ChickenPyramid] Ошибка выдачи продукта: " .. tostring(err))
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
		for _, e in session.Data.Inventory do
			if not e.Purchased then
				egg = e
				break
			end
		end
	end
	if not egg then
		egg = S.Chickens.NewEgg(session, {})
		S.Chickens.AddToInventory(session, egg, true)
	end
	local pending = {
		SellerUserId = session.UserId,
		SellerName = session.Player.DisplayName,
		Slot = "debug",
		EggSnapshot = S.Data.DeepCopy(egg),
		ItemId = listing and listing.ItemId or 0,
		ItemType = listing and listing.ItemType or "GamePass",
		Price = listing and listing.Price or GameData.GetEggMinPrice(egg),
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
		S.Chickens.DebugLay(session)
		return true, "Яйца снесены"
	end))
	P.RegisterAction("DebugTier", studioOnly(function(session): ...any
		local data = session.Data
		if data.ActiveChicken.State ~= "Alive" then
			return false, "Курица уже на вершине"
		end
		local needed = GameData.StepsForTier(Config.Pyramid.StepsPerTier, data.PyramidTier + 1)
		S.Pyramid.AddSteps(session, math.max(1, needed - data.PyramidSteps))
		return true, "Ярус достроен"
	end))
	P.RegisterAction("DebugChain", studioOnly(function(session): ...any
		S.Chain.Extend(session, Config.Chain.SaleExtend, "debug")
		return true, "Цепь разогрета"
	end))
	P.RegisterAction("DebugCoolChain", studioOnly(function(session): ...any
		session.Data.ChainExpiresAt = 0
		P.MarkDirty(session)
		return true, "Цепь остыла"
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
		S.Chickens.Cleanup(session)
		S.Finale.Cleanup(session)
		session.Data = S.Data.Default()
		session.NestEggs = { main = {}, heir1 = {}, heir2 = {} }
		session.LayProgress = { main = 0, heir1 = 0, heir2 = 0 }
		S.Pyramid.Restyle(session)
		S.Chickens.Setup(session)
		S.Chickens.RenderMuseum(session)
		S.Finale.RenderMemorials(session)
		S.Booths.Render(session)
		P.MarkDirty(session)
		return true, "Прогресс сброшен"
	end))
end

return MarketService
