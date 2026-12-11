--!strict
-- Прилавки: привязка яиц к Gamepass / T-Shirt игрока с серверной проверкой владения,
-- витрина на участке и VIP-стенд на площади, Яйца Роялти с золотой рамкой,
-- табло «Зал Династии», обработка всех ProximityPrompt.

local HttpService = game:GetService("HttpService")
local MarketplaceService = game:GetService("MarketplaceService")
local ProximityPromptService = game:GetService("ProximityPromptService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Config = require(ReplicatedStorage.Shared.Config)
local GameData = require(ReplicatedStorage.Shared.GameData)

local BoothService = {}
local S: any = nil

local vipOwners: { [any]: any } = {} -- [BoothRecord] = session
local infoCache: { [string]: { Time: number, Info: any } } = {}

local ITEM_TYPES = { GamePass = true, TShirt = true }
local CLOTHING_ASSET_TYPES = { [2] = true, [11] = true, [12] = true } -- T-Shirt, Shirt, Pants

function BoothService.SlotCount(session: any): number
	return Config.Booth.BaseSlots + (session.Owns.VIP_Booth and Config.Booth.VipExtraSlots or 0)
end

local function slotAllowed(session: any, key: string): boolean
	if key == "P" then
		return true
	end
	local n = tonumber(key)
	return n ~= nil and n >= 1 and n <= BoothService.SlotCount(session) and math.floor(n) == n
end

-- Удаляет «битые» объявления (яйцо исчезло, слот стал недоступен).
function BoothService.Sanitize(session: any)
	local data = session.Data
	for key, listing in data.Listings do
		local egg = S.Chickens.FindInventoryEgg(session, listing.EggId)
		if not egg or not slotAllowed(session, key) or egg.Purchased or (listing.Test and not RunService:IsStudio()) then
			data.Listings[key] = nil
		end
	end
end

function BoothService.FindListingByEgg(session: any, eggId: string): string?
	for key, listing in session.Data.Listings do
		if listing.EggId == eggId then
			return key
		end
	end
	return nil
end

function BoothService.OnEggRemoved(session: any, eggId: string)
	local key = BoothService.FindListingByEgg(session, eggId)
	if key then
		session.Data.Listings[key] = nil
		BoothService.Render(session)
	end
end

-- ---------------------------------------------------------------------
-- Проверка товара через MarketplaceService
-- ---------------------------------------------------------------------
local function getInfo(itemType: string, itemId: number): (boolean, any)
	local cacheKey = itemType .. ":" .. itemId
	local cached = infoCache[cacheKey]
	if cached and os.clock() - cached.Time < 30 then
		return true, cached.Info
	end
	local infoType = itemType == "GamePass" and Enum.InfoType.GamePass or Enum.InfoType.Asset
	local ok, info = pcall(function()
		return MarketplaceService:GetProductInfoAsync(itemId, infoType)
	end)
	if ok and type(info) == "table" then
		infoCache[cacheKey] = { Time = os.clock(), Info = info }
		return true, info
	end
	return false, info
end

local function isUserCreator(creator: any, userId: number): boolean
	if type(creator) ~= "table" then
		return false
	end
	local ct = creator.CreatorType
	local isUser = ct == "User" or ct == Enum.CreatorType.User
	local id = tonumber(creator.CreatorTargetId) or tonumber(creator.Id)
	return isUser and id == userId
end

-- Возвращает ok, цена|ошибка, название.
function BoothService.ValidateItem(itemType: string, itemId: number, creatorUserId: number, minPrice: number): (boolean, any, string?)
	if not ITEM_TYPES[itemType] then
		return false, "Неизвестный тип товара"
	end
	local ok, info = getInfo(itemType, itemId)
	if not ok then
		return false, "Товар не найден. Проверьте ID и тип (Gamepass / T-Shirt)."
	end
	if itemType == "TShirt" and not CLOTHING_ASSET_TYPES[tonumber(info.AssetTypeId) or 0] then
		return false, "Этот ID не является футболкой/одеждой"
	end
	if not isUserCreator(info.Creator, creatorUserId) then
		return false, "Этот товар создан не вами (нужен личный, не групповой)"
	end
	if info.IsForSale == false then
		return false, "Товар не выставлен на продажу. Включите продажу в Creator Hub."
	end
	local price = tonumber(info.PriceInRobux) or 0
	if price <= 0 then
		return false, "У товара не задана цена"
	end
	if price < minPrice then
		return false, string.format("Цена %d R$ ниже минимума для этого яйца (%d R$)", price, minPrice)
	end
	return true, price, tostring(info.Name)
end

-- ---------------------------------------------------------------------
-- Визуал прилавка
-- ---------------------------------------------------------------------
local function clearDisplay(booth: any)
	local display = booth.Model:FindFirstChild("Display")
	if display then
		display:Destroy()
	end
end

local function makeBillboard(parent: BasePart, lines: { string }, royalty: boolean, studsOffset: number): BillboardGui
	local gui = Instance.new("BillboardGui")
	gui.Name = "Info"
	gui.Size = UDim2.fromOffset(royalty and 230 or 190, royalty and 96 or 74)
	gui.StudsOffset = Vector3.new(0, studsOffset, 0)
	gui.MaxDistance = 60
	gui.LightInfluence = 0
	gui.AlwaysOnTop = false
	local frame = Instance.new("Frame")
	frame.Size = UDim2.fromScale(1, 1)
	frame.BackgroundColor3 = Color3.fromRGB(28, 20, 14)
	frame.BackgroundTransparency = 0.15
	frame.Parent = gui
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 10)
	corner.Parent = frame
	local stroke = Instance.new("UIStroke")
	stroke.Thickness = royalty and 4 or 1.5
	stroke.Color = royalty and Color3.fromRGB(255, 200, 40) or Color3.fromRGB(255, 255, 255)
	stroke.Transparency = royalty and 0 or 0.6
	stroke.Parent = frame
	local layout = Instance.new("UIListLayout")
	layout.HorizontalAlignment = Enum.HorizontalAlignment.Center
	layout.VerticalAlignment = Enum.VerticalAlignment.Center
	layout.Parent = frame
	for i, text in lines do
		local label = Instance.new("TextLabel")
		label.BackgroundTransparency = 1
		label.Size = UDim2.new(1, -8, 1 / #lines, 0)
		label.Font = i == 1 and Enum.Font.GothamBold or Enum.Font.GothamMedium
		label.TextScaled = true
		label.TextColor3 = (royalty and i == #lines) and Color3.fromRGB(255, 210, 70) or Color3.new(1, 1, 1)
		label.Text = text
		label.LayoutOrder = i
		label.Parent = frame
	end
	gui.Parent = parent
	return gui
end

local function renderBooth(booth: any, session: any?)
	clearDisplay(booth)
	if not session then
		booth.Sign.Text = booth.IsVip and "VIP-прилавок" or "Свободный прилавок"
		booth.Glow.Brightness = 0
		return
	end
	local display = Instance.new("Folder")
	display.Name = "Display"
	display.Parent = booth.Model
	booth.Sign.Text = (booth.IsVip and "★ " or "") .. session.Player.DisplayName

	local rotation = (booth.Model:FindFirstChild("Counter") :: BasePart).CFrame.Rotation
	for key, slotPart in booth.Slots do
		local topY: number
		if key == "P" then
			topY = slotPart.Position.Y + slotPart.Size.X / 2 + 0.3
		else
			topY = slotPart.Position.Y + slotPart.Size.Y / 2
		end
		local baseCF = CFrame.new(slotPart.Position.X, topY, slotPart.Position.Z) * rotation
		local listing = session.Data.Listings[key]
		local egg = listing and S.Chickens.FindInventoryEgg(session, listing.EggId)
		if listing and egg then
			local model = S.Models.BuildEgg(baseCF, egg.Rarity, egg.IsRoyalty, 1.1)
			model.Name = "Listing_" .. key
			model.Parent = display
			local shell = model.PrimaryPart :: BasePart
			local lines = {
				GameData.GetEggDisplayName(egg),
				string.format("R$ %d%s", listing.Price, listing.Test and " (тест)" or ""),
				string.format("Род: %s · пок. %d", egg.CreatorName, egg.Generation or 1),
			}
			if egg.IsRoyalty then
				table.insert(lines, "Royalty Egg: 100% Robux goes to " .. egg.AncestorName)
			end
			makeBillboard(shell, lines, egg.IsRoyalty, 3.4)
			local prompt = Instance.new("ProximityPrompt")
			prompt.Name = "BuyPrompt"
			prompt.ActionText = string.format("Купить за R$ %d", listing.Price)
			prompt.ObjectText = GameData.GetEggDisplayName(egg)
			prompt.HoldDuration = 0.3
			prompt.MaxActivationDistance = 10
			prompt.RequiresLineOfSight = false
			prompt:SetAttribute("Kind", "BuySlot")
			prompt:SetAttribute("OwnerUserId", session.UserId)
			prompt:SetAttribute("SlotKey", key)
			prompt.Parent = shell
		elseif key == "P" then
			-- Предсмертное яйцо / яйцо Вершины ждёт привязки товара на пьедестале.
			local waiting: any = nil
			for _, e in session.Data.Inventory do
				if (e.Rarity == "Deathbed" or e.Rarity == "Apex") and not e.Purchased and not BoothService.FindListingByEgg(session, e.EggId) then
					waiting = e
					break
				end
			end
			if waiting then
				local model = S.Models.BuildEgg(baseCF, waiting.Rarity, false, 1.1)
				model.Name = "Waiting_P"
				model.Parent = display
				makeBillboard(model.PrimaryPart :: BasePart, {
					GameData.GetEggDisplayName(waiting),
					string.format("Ожидает товара от %d R$", GameData.GetEggMinPrice(waiting)),
				}, true, 3.4)
			end
		elseif not slotAllowed(session, key) then
			local holder = Instance.new("Part")
			holder.Name = "Locked_" .. key
			holder.Anchored = true
			holder.CanCollide = false
			holder.Transparency = 1
			holder.Size = Vector3.one
			holder.CFrame = baseCF * CFrame.new(0, 1, 0)
			holder.Parent = display
			makeBillboard(holder, { "VIP-слот", "пропуск «VIP-прилавок»" }, false, 1)
		end
	end
	booth.Glow.Brightness = S.Chain.IsHot(session) and 2.5 or 0
end

function BoothService.Render(session: any)
	if not session.Plot then
		return
	end
	renderBooth(session.Plot.Booth, session)
	if session.VipBooth then
		renderBooth(session.VipBooth, session)
	end
end

function BoothService.UpdateGlow(session: any)
	local hot = S.Chain.IsHot(session)
	if session.Plot then
		session.Plot.Booth.Glow.Brightness = hot and 2.5 or 0
	end
	if session.VipBooth then
		session.VipBooth.Glow.Brightness = hot and 3 or 0.8
	end
end

function BoothService.AssignVip(session: any)
	if not session.Owns.VIP_Booth or session.VipBooth then
		return
	end
	for _, booth in S.VipBooths do
		if not vipOwners[booth] then
			vipOwners[booth] = session
			session.VipBooth = booth
			renderBooth(booth, session)
			S.Players.Notify(session.Player, "Ваш VIP-прилавок горит неоном в центре площади!", "gold")
			return
		end
	end
end

function BoothService.Cleanup(session: any)
	if session.Plot then
		renderBooth(session.Plot.Booth, nil)
	end
	if session.VipBooth then
		vipOwners[session.VipBooth] = nil
		renderBooth(session.VipBooth, nil)
		session.VipBooth = nil
	end
end

-- ---------------------------------------------------------------------
-- Табло «Зал Династии»
-- ---------------------------------------------------------------------
function BoothService.CountDescendantsOnServer(userId: number): number
	local count = 0
	for _, s in S.Players.All() do
		for _, heir in s.Data.HeirChickens do
			if heir.AncestorUserId == userId then
				count += 1
			end
		end
	end
	return count
end

function BoothService.UpdateBoard(session: any)
	if not session.Plot then
		return
	end
	local data = session.Data
	local style = GameData.GetCircleStyle(data.Circle)
	session.Plot.BoardTitle.Text = "Зал Династии · " .. session.Player.DisplayName
	session.Plot.BoardBody.Text = table.concat({
		string.format("<b>Круг:</b> %s (%s)", GameData.Roman(data.Circle), style.Name),
		string.format("<b>Пирамида:</b> ярус %d / %d", data.PyramidTier, Config.Pyramid.Tiers),
		string.format("<b>Продано яиц:</b> %d", data.EggsSold),
		string.format("<b>Потомков на сервере:</b> %d", BoothService.CountDescendantsOnServer(session.UserId)),
		string.format("<b>Вылуплено из ваших яиц:</b> %d", data.AncestorData.DescendantsHatched),
		string.format("<b>Robux династии:</b> %s R$ (роялти: %s)", GameData.FormatNumber(data.TotalRobuxEarned), GameData.FormatNumber(data.RoyaltyRobuxEarned)),
		string.format("<b>Памятников:</b> %d", #data.MemorialList),
	}, "\n")
end

-- ---------------------------------------------------------------------
-- Автоподтягивание товаров (опционально, через прокси)
-- ---------------------------------------------------------------------
local function collectIds(node: any, out: { number }, depth: number)
	if depth > 4 or type(node) ~= "table" then
		return
	end
	local id = tonumber(node.gamePassId) or tonumber(node.id) or tonumber(node.assetId)
	if id and id > 0 and not table.find(out, id) then
		table.insert(out, id)
	end
	for _, v in node do
		if type(v) == "table" then
			collectIds(v, out, depth + 1)
		end
	end
end

function BoothService.AutoFetch(session: any): (boolean, any)
	if not Config.AutoFetch.Enabled then
		return false, "Автоподтягивание отключено — введите ID вручную."
	end
	local results = {}
	for _, pair in { { "GamePass", Config.AutoFetch.GamePassUrl }, { "TShirt", Config.AutoFetch.TShirtUrl } } do
		local itemType, urlTemplate = pair[1], pair[2]
		local ok, body = pcall(function()
			return HttpService:GetAsync(string.format(urlTemplate, session.UserId))
		end)
		if ok then
			local decodedOk, decoded = pcall(function()
				return HttpService:JSONDecode(body)
			end)
			if decodedOk then
				local ids = {}
				collectIds(decoded, ids, 0)
				for i, id in ids do
					if i > Config.AutoFetch.MaxResults then
						break
					end
					local valid, price, name = BoothService.ValidateItem(itemType, id, session.UserId, 0)
					if valid then
						table.insert(results, { Id = id, Type = itemType, Price = price, Name = name })
					end
				end
			end
		else
			warn("[ChickenPyramid] AutoFetch failed: " .. tostring(body))
		end
	end
	if #results == 0 then
		return false, "Ничего не найдено. Введите ID вручную."
	end
	table.sort(results, function(a, b)
		return a.Price < b.Price
	end)
	return true, results
end

-- ---------------------------------------------------------------------
-- Действия
-- ---------------------------------------------------------------------
local function setListing(session: any, payload: any): (boolean, string?)
	if type(payload) ~= "table" then
		return false, "Некорректные данные"
	end
	local key = payload.Slot
	local eggId = payload.EggId
	local itemType = payload.ItemType
	local rawId = payload.ItemId
	if type(key) ~= "string" or type(eggId) ~= "string" then
		return false, "Некорректные данные"
	end
	if not slotAllowed(session, key) then
		return false, "Слот недоступен"
	end
	local egg = S.Chickens.FindInventoryEgg(session, eggId)
	if not egg then
		return false, "Яйцо не найдено в рюкзаке"
	end
	if egg.Purchased then
		return false, "Купленные яйца ставятся в Музей или вылупляются"
	end
	if key == "P" and egg.Rarity ~= "Deathbed" and egg.Rarity ~= "Apex" then
		return false, "Пьедестал — только для Предсмертного яйца и Яиц Вершины"
	end

	local listing: any
	if egg.IsRoyalty then
		-- Яйцо Роялти всегда привязано к товару предка.
		local hasAsset = (egg.AncestorAssetId or 0) > 0
		local ok, priceOrErr = false, "У предка нет привязанного товара"
		if hasAsset then
			ok, priceOrErr = BoothService.ValidateItem(egg.AncestorAssetType, egg.AncestorAssetId, egg.AncestorUserId, 0)
		end
		if not ok then
			if RunService:IsStudio() and Config.Studio.AllowTestListings then
				listing = { EggId = eggId, ItemId = egg.AncestorAssetId, ItemType = egg.AncestorAssetType, Price = GameData.GetEggMinPrice(egg), Test = true }
			else
				return false, "Товар предка недоступен: " .. tostring(priceOrErr)
			end
		else
			listing = { EggId = eggId, ItemId = egg.AncestorAssetId, ItemType = egg.AncestorAssetType, Price = priceOrErr }
		end
	else
		if type(itemType) ~= "string" or not ITEM_TYPES[itemType] then
			return false, "Выберите тип: Gamepass или T-Shirt"
		end
		if RunService:IsStudio() and Config.Studio.AllowTestListings and (rawId == "test" or rawId == "TEST") then
			listing = { EggId = eggId, ItemId = 0, ItemType = itemType, Price = GameData.GetEggMinPrice(egg), Test = true }
		else
			local itemId = tonumber(rawId)
			if not itemId or itemId <= 0 or itemId ~= math.floor(itemId) or itemId > 1e15 then
				return false, "Введите корректный числовой ID"
			end
			local ok, priceOrErr = BoothService.ValidateItem(itemType, itemId, session.UserId, GameData.GetEggMinPrice(egg))
			if not ok then
				return false, priceOrErr
			end
			listing = { EggId = eggId, ItemId = itemId, ItemType = itemType, Price = priceOrErr }
		end
	end

	local otherKey = BoothService.FindListingByEgg(session, eggId)
	if otherKey then
		session.Data.Listings[otherKey] = nil
	end
	session.Data.Listings[key] = listing
	BoothService.Render(session)
	S.Players.MarkDirty(session)
	S.Players.SaveSoon(session)
	return true, string.format("Выставлено за R$ %d. Roblox удерживает 30%% комиссии.", listing.Price)
end

function BoothService.Init(services: any)
	S = services
	local P = S.Players
	P.RegisterAction("SetListing", setListing)
	P.RegisterAction("RemoveListing", function(session, payload): ...any
		if type(payload) ~= "string" or not session.Data.Listings[payload] then
			return false, "Слот пуст"
		end
		session.Data.Listings[payload] = nil
		BoothService.Render(session)
		P.MarkDirty(session)
		return true, "Яйцо снято с витрины"
	end)
	P.RegisterAction("AutoFetchItems", function(session): ...any
		if session.LastFetch and os.clock() - session.LastFetch < 20 then
			return false, "Подождите немного перед повторным запросом"
		end
		session.LastFetch = os.clock()
		local ok, result = BoothService.AutoFetch(session)
		if ok then
			return true, "Найдено товаров: " .. #result, result
		end
		return false, result
	end)
end

function BoothService.Start()
	ProximityPromptService.PromptTriggered:Connect(function(prompt: ProximityPrompt, player: Player)
		local kind = prompt:GetAttribute("Kind")
		local session = S.Players.Get(player)
		if not session or not session.Loaded then
			return
		end
		if kind == "BuySlot" then
			local ownerId = prompt:GetAttribute("OwnerUserId")
			local key = prompt:GetAttribute("SlotKey")
			if type(ownerId) == "number" and type(key) == "string" then
				S.Market.RequestBuy(session, ownerId, key)
			end
		elseif kind == "ManageBooth" then
			local boothModel = prompt.Parent and prompt.Parent.Parent
			local isMine = (session.Plot and boothModel == session.Plot.Booth.Model) or (session.VipBooth and boothModel == session.VipBooth.Model)
			if isMine then
				S.Players.Fx(player, "OpenBooth")
			else
				S.Players.Notify(player, "Это чужой прилавок. Подойдите к яйцу на витрине, чтобы купить.", "info")
			end
		elseif kind == "CollectNest" then
			local nest = prompt.Parent :: BasePart
			local plotModel = nest and nest.Parent
			if session.Plot and plotModel == session.Plot.Model then
				local key = nest:GetAttribute("NestKey")
				if type(key) == "string" then
					local ok, msg = S.Chickens.Collect(session, key)
					S.Players.Notify(player, msg or "", ok and "success" or "warn")
				end
			else
				S.Players.Notify(player, "Это гнездо другого игрока", "warn")
			end
		end
	end)

	-- Свечение прилавков горячей цепи.
	task.spawn(function()
		while true do
			task.wait(2)
			for _, session in S.Players.All() do
				BoothService.UpdateGlow(session)
			end
		end
	end)
end

return BoothService
