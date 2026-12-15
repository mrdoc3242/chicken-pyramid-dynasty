--!strict
-- Лавка у дороги: игроки продают друг другу товары за игровые монеты.
-- Если товар долго никто не берёт, его может купить покупатель-сосед (если цена честная).
-- Здесь же галерея расписных яиц.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local GameData = require(ReplicatedStorage.Shared.GameData)

local StallService = {}
local S: any = nil
local rng = Random.new()

function StallService.SlotCount(session: any): number
	return Config.Stall.Slots + (if session.Owns.VIP_Farmer then Config.Stall.VipExtra else 0)
end

function StallService.MaxPrice(itemId: string, qty: number): number
	return math.max(1, GameData.Item(itemId).Value * qty * Config.Stall.MaxPriceMultiplier)
end

local function make(className: string, props: { [string]: any }, parent: Instance?): any
	local inst = Instance.new(className)
	for k, v in props do
		(inst :: any)[k] = v
	end
	if inst:IsA("BasePart") then
		inst.Anchored = true
	end
	inst.Parent = parent
	return inst
end

function StallService.Render(session: any)
	local plot = session.Plot
	if not plot then
		return
	end
	local dyn = plot.Dynamic
	local old = dyn:FindFirstChild("StallGoods")
	if old then
		old:Destroy()
	end
	local folder = Instance.new("Folder")
	folder.Name = "StallGoods"
	local slots = StallService.SlotCount(session)
	for i, slot in plot.StallSlots do
		slot.Transparency = if i <= slots then 0 else 0.8
		local listing = session.Data.Stall[tostring(i)]
		if listing and i <= slots then
			local crate = make("Part", { Name = "Crate", Size = Vector3.new(2, 1.2, 2), CFrame = slot.CFrame * CFrame.new(0, 0.75, 0), Color = Color3.fromRGB(170, 120, 70), Material = Enum.Material.WoodPlanks, CanCollide = false }, folder)
			local gui = make("BillboardGui", { Size = UDim2.fromOffset(120, 64), StudsOffsetWorldSpace = Vector3.new(0, 2.4, 0), LightInfluence = 0, MaxDistance = 60 }, crate)
			local frame = make("Frame", { Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.fromRGB(26, 22, 36), BackgroundTransparency = 0.2 }, gui)
			make("UICorner", { CornerRadius = UDim.new(0, 10) }, frame)
			make("TextLabel", { Size = UDim2.fromScale(1, 0.58), BackgroundTransparency = 1, Font = Enum.Font.GothamBlack, TextScaled = true, TextColor3 = Color3.new(1, 1, 1), Text = string.format("%s×%d", GameData.Item(listing.Item).Icon, listing.Qty) }, frame)
			make("TextLabel", { Size = UDim2.fromScale(1, 0.42), Position = UDim2.fromScale(0, 0.58), BackgroundTransparency = 1, Font = Enum.Font.GothamBold, TextScaled = true, TextColor3 = Color3.fromRGB(255, 210, 90), Text = string.format("%d 💰", listing.Price) }, frame)
		end
	end
	folder.Parent = dyn
	for _, d in plot.Stall:GetDescendants() do
		if d:IsA("TextLabel") and d.Name == "OwnerName" then
			d.Text = session.Player.DisplayName
		end
	end
end

function StallService.List(session: any, payload: any): (boolean, string?)
	if type(payload) ~= "table" or type(payload.Item) ~= "string" or type(payload.Qty) ~= "number" or type(payload.Price) ~= "number" then
		return false, "Некорректный запрос"
	end
	local item = GameData.Item(payload.Item)
	if not item then
		return false, "Неизвестный товар"
	end
	local qty = math.floor(payload.Qty)
	local price = math.floor(payload.Price)
	if qty < 1 or qty > Config.Stall.MaxQty then
		return false, string.format("Можно выставить от 1 до %d штук", Config.Stall.MaxQty)
	end
	if price < 1 or price > StallService.MaxPrice(payload.Item, qty) then
		return false, string.format("Цена от 1 до %d монет", StallService.MaxPrice(payload.Item, qty))
	end
	local data = session.Data
	local free: string? = nil
	for i = 1, StallService.SlotCount(session) do
		if not data.Stall[tostring(i)] then
			free = tostring(i)
			break
		end
	end
	if not free then
		return false, "Все места в лавке заняты"
	end
	if S.Farm.Count(session, payload.Item) < qty then
		return false, "Не хватает товара"
	end
	S.Farm.RemoveItems(session, { [payload.Item] = qty })
	data.Stall[free :: string] = { Id = S.Data.NewId(data), Item = payload.Item, Qty = qty, Price = price, ListedAt = os.time() }
	StallService.Render(session)
	S.Players.MarkDirty(session)
	S.Players.SaveSoon(session)
	return true, string.format("%s выставлено за %d 💰", GameData.ItemLabel(payload.Item, qty), price)
end

local function findListing(session: any, id: any): (any?, string?)
	for i, l in session.Data.Stall do
		if l.Id == id then
			return l, i
		end
	end
	return nil, nil
end

function StallService.Cancel(session: any, id: any): (boolean, string?)
	local listing, index = findListing(session, id)
	if not listing then
		return false, "Товар не найден"
	end
	local ok, msg = S.Farm.AddItems(session, { [listing.Item] = listing.Qty })
	if not ok then
		return false, msg
	end
	session.Data.Stall[index :: string] = nil
	StallService.Render(session)
	S.Players.MarkDirty(session)
	return true, "Товар вернулся в амбар"
end

local function completeSale(seller: any, index: string, listing: any, buyerName: string)
	seller.Data.Stall[index] = nil
	seller.Data.Coins += listing.Price
	seller.Data.Stats.Sold += 1
	S.Rewards.Track(seller, "Sell", 1)
	S.Players.Fx(seller.Player, "Sale", { Item = listing.Item, Qty = listing.Qty, Price = listing.Price, Buyer = buyerName })
	S.Players.Notify(seller.Player, string.format("%s купил(а) %s за %d 💰", buyerName, GameData.ItemLabel(listing.Item, listing.Qty), listing.Price), "gold")
	StallService.Render(seller)
	S.Leaderboard.UpdateStats(seller)
	S.Players.MarkDirty(seller)
	S.Players.SaveSoon(seller)
end

function StallService.Buy(buyer: any, payload: any): (boolean, string?)
	if type(payload) ~= "table" or type(payload.Seller) ~= "number" then
		return false, "Некорректный запрос"
	end
	if payload.Seller == buyer.UserId then
		return false, "Это ваш товар"
	end
	local seller = S.Players.GetByUserId(payload.Seller)
	if not seller or not seller.Loaded then
		return false, "Продавец уже ушёл"
	end
	local listing, index = findListing(seller, payload.Id)
	if not listing then
		return false, "Этот товар уже купили"
	end
	if buyer.Data.Coins < listing.Price then
		return false, string.format("Нужно %d монет", listing.Price)
	end
	if S.Farm.FreeSpace(buyer) < listing.Qty then
		return false, "В амбаре нет места"
	end
	S.Farm.Spend(buyer, listing.Price)
	S.Farm.AddItems(buyer, { [listing.Item] = listing.Qty })
	completeSale(seller, index :: string, listing, buyer.Player.DisplayName)
	S.Players.Global("Trade", { Buyer = buyer.Player.DisplayName, Seller = seller.Player.DisplayName, Item = listing.Item, Qty = listing.Qty })
	S.Players.MarkDirty(buyer)
	S.Players.SaveSoon(buyer)
	return true, string.format("Куплено: %s", GameData.ItemLabel(listing.Item, listing.Qty))
end

-- Все товары на сервере (для окна «Рынок»).
function StallService.Market(viewer: any): { any }
	local out = {}
	for _, s in S.Players.All() do
		for i = 1, StallService.SlotCount(s) do
			local l = s.Data.Stall[tostring(i)]
			if l then
				table.insert(out, { Seller = s.UserId, SellerName = s.Player.DisplayName, Id = l.Id, Item = l.Item, Qty = l.Qty, Price = l.Price, Mine = s == viewer })
			end
		end
	end
	return out
end

-- Покупатели-соседи забирают товары с честной ценой, которые долго не покупали.
local function npcTick()
	local now = os.time()
	local delay = GameData.Seconds("NpcBuyDelay")
	for _, s in S.Players.All() do
		for i, l in s.Data.Stall do
			if now - l.ListedAt >= delay and l.Price <= GameData.Item(l.Item).Value * l.Qty * Config.Stall.NpcMaxMultiplier and rng:NextNumber() < 0.35 then
				local names = Config.Stall.NpcNames
				completeSale(s, i, l, names[rng:NextInteger(1, #names)])
				break
			end
		end
	end
end

-- ---------------------------------------------------------------------
-- Галерея расписных яиц
-- ---------------------------------------------------------------------
function StallService.RenderGallery(session: any)
	local plot = session.Plot
	if not plot then
		return
	end
	local gallery = plot.Gallery
	local old = gallery:FindFirstChild("Art")
	if old then
		old:Destroy()
	end
	-- Рисунки игроков видит только их автор: картина рисуется в PlayerGui хозяина
	-- (SurfaceGui с Adornee), а все остальные видят на стенде только табличку.
	-- Так свободное рисование не показывается другим игрокам (возрастной рейтинг Roblox).
	local pg = session.Player:FindFirstChildOfClass("PlayerGui")
	local oldPrivate = pg and pg:FindFirstChild("GalleryArt")
	if oldPrivate then
		oldPrivate:Destroy()
	end
	local public = make("SurfaceGui", { Name = "Art", Face = Enum.NormalId.Front, SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud, PixelsPerStud = 20, LightInfluence = 0 }, nil)
	local pbg = make("Frame", { Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.fromRGB(250, 240, 220) }, public)
	make("TextLabel", { Size = UDim2.fromScale(0.9, 0.5), Position = UDim2.fromScale(0.05, 0.25), BackgroundTransparency = 1, Font = Enum.Font.GothamBlack, TextScaled = true, TextWrapped = true, TextColor3 = Color3.fromRGB(110, 60, 30), Text = "🎨 Галерея яиц\nРасписные яйца видит только хозяин фермы" }, pbg)
	public.Parent = gallery
	if not pg then
		return
	end
	local gui = make("SurfaceGui", { Name = "GalleryArt", Face = Enum.NormalId.Front, SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud, PixelsPerStud = 20, LightInfluence = 0, ResetOnSpawn = false, ZOffset = 1 }, nil)
	gui.Adornee = gallery
	local bg = make("Frame", { Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.fromRGB(250, 240, 220) }, gui)
	make("TextLabel", { Size = UDim2.fromScale(1, 0.14), BackgroundTransparency = 1, Font = Enum.Font.GothamBlack, TextScaled = true, TextColor3 = Color3.fromRGB(110, 60, 30), Text = "🎨 Галерея яиц " .. session.Player.DisplayName }, bg)
	local grid = make("Frame", { Size = UDim2.fromScale(0.96, 0.82), Position = UDim2.fromScale(0.02, 0.16), BackgroundTransparency = 1 }, bg)
	make("UIGridLayout", { CellSize = UDim2.fromScale(0.23, 0.46), CellPadding = UDim2.fromScale(0.02, 0.04), HorizontalAlignment = Enum.HorizontalAlignment.Center, SortOrder = Enum.SortOrder.LayoutOrder }, grid)
	local W, H = Config.Egg.DrawWidth, Config.Egg.DrawHeight
	for i = 1, Config.Egg.MaxPainted do
		local cell = make("Frame", { BackgroundTransparency = 1, LayoutOrder = i }, grid)
		local egg = make("CanvasGroup", { Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.fromRGB(250, 244, 228), BackgroundTransparency = 0 }, cell)
		make("UIAspectRatioConstraint", { AspectRatio = W / H }, egg)
		make("UICorner", { CornerRadius = UDim.new(0.5, 0) }, egg)
		make("UIStroke", { Color = Color3.fromRGB(180, 150, 110), Thickness = 2 }, egg)
		local p = session.Data.Painted[i]
		if p and GameData.IsValidDrawing(p.Drawing) then
			for y = 0, H - 1 do
				for x = 0, W - 1 do
					local d = string.byte(p.Drawing, y * W + x + 1) - 48
					if d > 0 then
						make("Frame", { BorderSizePixel = 0, BackgroundColor3 = Config.Egg.Palette[d], Size = UDim2.fromScale(1 / W + 0.003, 1 / H + 0.003), Position = UDim2.fromScale(x / W, y / H) }, egg)
					end
				end
			end
		else
			egg.BackgroundTransparency = 0.6
		end
	end
	gui.Parent = pg
end

function StallService.Paint(session: any, drawing: any): (boolean, string?)
	if not GameData.IsValidDrawing(drawing) then
		return false, "Некорректный рисунок"
	end
	if GameData.IsEmptyDrawing(drawing) then
		return false, "Нарисуйте что-нибудь"
	end
	local data = session.Data
	if #data.Painted >= Config.Egg.MaxPainted then
		return false, "Галерея заполнена: уберите одно яйцо"
	end
	if S.Farm.Count(session, "Egg") < 1 then
		return false, "Нужно яйцо из курятника"
	end
	S.Farm.RemoveItems(session, { Egg = 1 })
	table.insert(data.Painted, { Id = S.Data.NewId(data), Drawing = drawing, At = os.time() })
	S.Rewards.Track(session, "Draw", 1)
	StallService.RenderGallery(session)
	S.Players.Fx(session.Player, "Painted")
	S.Players.SaveSoon(session)
	return true, "Расписное яйцо теперь в галерее на вашей ферме!"
end

function StallService.RemovePainted(session: any, id: any): (boolean, string?)
	for i, p in session.Data.Painted do
		if p.Id == id then
			table.remove(session.Data.Painted, i)
			StallService.RenderGallery(session)
			S.Players.MarkDirty(session)
			return true, "Яйцо убрано из галереи"
		end
	end
	return false, "Яйцо не найдено"
end

function StallService.Setup(session: any)
	-- лишние товары (например, после окончания VIP) возвращаются в амбар
	local slots = StallService.SlotCount(session)
	for key, l in session.Data.Stall do
		if (tonumber(key) or 99) > slots then
			S.Farm.AddItems(session, { [l.Item] = l.Qty }, true)
			session.Data.Stall[key] = nil
		end
	end
	StallService.Render(session)
	StallService.RenderGallery(session)
end

function StallService.Cleanup(session: any)
	local plot = session.Plot
	if not plot then
		return
	end
	local art = plot.Gallery:FindFirstChild("Art")
	if art then
		art:Destroy()
	end
	local pg = session.Player and session.Player:FindFirstChildOfClass("PlayerGui")
	local priv = pg and pg:FindFirstChild("GalleryArt")
	if priv then
		priv:Destroy()
	end
	for _, d in plot.Stall:GetDescendants() do
		if d:IsA("TextLabel") and d.Name == "OwnerName" then
			d.Text = "свободна"
		end
	end
end

function StallService.Init(services: any)
	S = services
	local P = S.Players
	P.RegisterAction("ListItem", function(session, payload): ...any
		return StallService.List(session, payload)
	end)
	P.RegisterAction("CancelListing", function(session, payload): ...any
		return StallService.Cancel(session, payload)
	end)
	P.RegisterAction("BuyListing", function(session, payload): ...any
		return StallService.Buy(session, payload)
	end)
	P.RegisterAction("GetMarket", function(session): ...any
		return true, nil, StallService.Market(session)
	end)
	P.RegisterAction("PaintEgg", function(session, payload): ...any
		return StallService.Paint(session, payload)
	end)
	P.RegisterAction("RemovePainted", function(session, payload): ...any
		return StallService.RemovePainted(session, payload)
	end)
	P.RegisterPrompt("Stall", false, function(session, _prompt, owner)
		if owner == session then
			P.Fx(session.Player, "Open", { Name = "Stall" })
		elseif owner then
			P.Fx(session.Player, "Open", { Name = "Market", Arg = owner.UserId })
		end
	end)
	P.RegisterPrompt("Gallery", false, function(session, _prompt, owner)
		if owner == session then
			P.Fx(session.Player, "Open", { Name = "Draw" })
		elseif owner then
			P.Notify(session.Player, string.format("Галерея фермера %s. Поставьте ферме ❤ у входа!", owner.Player.DisplayName), "info")
		end
	end)
end

function StallService.Start()
	task.spawn(function()
		while true do
			task.wait(10)
			npcTick()
		end
	end)
end

return StallService
