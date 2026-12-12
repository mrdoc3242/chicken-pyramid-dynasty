--!strict
-- Окна: Рюкзак, Прилавок, мастер продажи, Курица, Магазин разработчика,
-- выбор после покупки яйца, панель отладки (только Studio).

local CollectionService = game:GetService("CollectionService")
local MarketplaceService = game:GetService("MarketplaceService")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local GameData = require(ReplicatedStorage.Shared.GameData)
local Theme = require(script.Parent.Theme)

local C = Theme.Colors
local Windows = {}

local App: any = nil
local container: Frame
local popups: Frame
local windows: { [string]: Theme.Window } = {}
local renderers: { [string]: (arg: any?) -> () } = {}

local function clear(parent: Instance)
	for _, child in parent:GetChildren() do
		if not child:IsA("UIGridLayout") and not child:IsA("UIListLayout") and not child:IsA("UIPadding") then
			child:Destroy()
		end
	end
end

local function act(name: string, payload: any?, silentSuccess: boolean?): (boolean, any)
	local ok, msg, data = App.Action(name, payload)
	if msg and (not ok or not silentSuccess) then
		App.Toast(msg, ok and "success" or "warn")
	end
	return ok, data
end

local function tag(inst: Instance, name: string)
	CollectionService:AddTag(inst, name)
end

local function section(parent: Instance, icon: string, text: string, order: number)
	local holder = Theme.New("Frame", {
		Name = "Section",
		BackgroundTransparency = 1,
		Size = UDim2.new(1, -8, 0, 32),
		LayoutOrder = order,
		ZIndex = 21,
		Parent = parent,
	})
	Theme.Label({ Text = icon, Size = UDim2.fromOffset(26, 26), Position = UDim2.fromOffset(0, 3), ZIndex = 22, Parent = holder })
	Theme.Label({
		Text = text,
		Font = Theme.FontBlack,
		TextColor3 = C.Gold,
		Size = UDim2.new(1, -34, 0, 26),
		Position = UDim2.fromOffset(32, 3),
		TextXAlignment = Enum.TextXAlignment.Left,
		MaxTextSize = 20,
		ZIndex = 22,
		Parent = holder,
	})
	Theme.New("Frame", {
		BorderSizePixel = 0,
		BackgroundColor3 = C.Gold,
		BackgroundTransparency = 0.75,
		Size = UDim2.new(1, 0, 0, 1),
		Position = UDim2.new(0, 0, 1, -1),
		ZIndex = 22,
		Parent = holder,
	})
end

local function card(parent: Instance, height: number, order: number, accent: Color3?): Frame
	local f = Theme.New("Frame", {
		Size = UDim2.new(1, -8, 0, height),
		BackgroundColor3 = C.Panel,
		LayoutOrder = order,
		ZIndex = 21,
		Parent = parent,
	})
	Theme.Corner(f, 12)
	Theme.Stroke(f, accent or C.Stroke, 1.5, accent and 0.2 or 0.5)
	Theme.Gradient(f, Color3.new(1, 1, 1), Color3.fromRGB(200, 195, 215))
	return f
end

local function hint(parent: Instance, text: string, order: number?, height: number?)
	local f = Theme.New("Frame", {
		Name = "Hint",
		Size = UDim2.new(1, -8, 0, height or 44),
		BackgroundColor3 = Color3.fromRGB(46, 58, 92),
		BackgroundTransparency = 0.25,
		LayoutOrder = order or 0,
		ZIndex = 21,
		Parent = parent,
	})
	Theme.Corner(f, 10)
	Theme.Label({ Text = "💡", Size = UDim2.fromOffset(24, 24), Position = UDim2.new(0, 10, 0.5, -12), ZIndex = 22, Parent = f })
	Theme.Label({
		Text = text,
		TextColor3 = Color3.fromRGB(220, 228, 255),
		Size = UDim2.new(1, -50, 1, -10),
		Position = UDim2.fromOffset(42, 5),
		TextXAlignment = Enum.TextXAlignment.Left,
		MaxTextSize = 14,
		ZIndex = 22,
		Parent = f,
	})
	return f
end

-- =====================================================================
-- РЮКЗАК
-- =====================================================================
local function listedEggIds(state: any): { [string]: string }
	local out = {}
	for key, listing in state.Listings do
		out[listing.EggId] = key
	end
	return out
end

local function sourceText(egg: any): string
	if egg.Source == "Bought" then
		return "Куплено у " .. tostring(egg.PurchasedFrom)
	elseif egg.Source == "Shop" then
		return "Из магазина"
	elseif egg.Source == "Test" then
		return "Тестовое (Studio)"
	end
	return "Снесла ваша курица"
end

local function renderInventory()
	local w = windows.Inventory
	local state = App.State
	if not state then
		return
	end
	clear(w.Content)
	local top = Theme.New("Frame", { Size = UDim2.new(1, 0, 0, 42), BackgroundTransparency = 1, ZIndex = 21, Parent = w.Content })
	Theme.Label({
		Text = string.format("Яиц в рюкзаке: <b>%d / %d</b>", #state.Inventory, state.InventoryMax),
		Font = Theme.FontBold,
		Size = UDim2.new(1, -190, 0, 22),
		Position = UDim2.fromOffset(4, 0),
		TextXAlignment = Enum.TextXAlignment.Left,
		MaxTextSize = 18,
		ZIndex = 22,
		Parent = top,
	})
	Theme.Label({
		Text = string.format("Вылупите курицу или продайте яйцо на прилавке за %d R$.", state.EggPrice),
		TextColor3 = C.Muted,
		Size = UDim2.new(1, -190, 0, 18),
		Position = UDim2.fromOffset(4, 22),
		TextXAlignment = Enum.TextXAlignment.Left,
		MaxTextSize = 13,
		ZIndex = 22,
		Parent = top,
	})
	Theme.Button({
		Text = "🧺 Собрать из гнезда",
		Size = UDim2.fromOffset(180, 38),
		Position = UDim2.new(1, -180, 0, 2),
		ZIndex = 22,
		MaxTextSize = 16,
		Tooltip = "Забирает яйца из гнезда на вашем участке.",
		Parent = top,
		OnClick = function()
			act("CollectAll")
		end,
	})

	local scroll = Theme.Scroll(w.Content, { Size = UDim2.new(1, 0, 1, -50), Position = UDim2.fromOffset(0, 50) })
	Theme.New("UIGridLayout", {
		CellSize = UDim2.fromOffset(158, 238),
		CellPadding = UDim2.fromOffset(10, 10),
		SortOrder = Enum.SortOrder.LayoutOrder,
		Parent = scroll,
	})
	local listed = listedEggIds(state)
	if #state.Inventory == 0 then
		local empty = Theme.New("Frame", { BackgroundTransparency = 1, Size = UDim2.fromOffset(158, 238), ZIndex = 21, Parent = scroll })
		Theme.Label({ Text = "🌾", Size = UDim2.fromOffset(60, 60), Position = UDim2.new(0.5, -30, 0, 30), ZIndex = 22, Parent = empty })
		Theme.Label({
			Text = "Пока пусто.\nКупите яйцо на рынке у игроков или в Магазине.",
			TextColor3 = C.Muted,
			Size = UDim2.new(1, 0, 0, 70),
			Position = UDim2.fromOffset(0, 96),
			MaxTextSize = 15,
			ZIndex = 22,
			Parent = empty,
		})
		Theme.Button({ Text = "✨ Магазин", Size = UDim2.new(1, -14, 0, 34), Position = UDim2.fromOffset(7, 176), MaxTextSize = 15, ZIndex = 22, Parent = empty, OnClick = function()
			App.Open("Shop")
		end })
	end
	local hasChicken = state.Chicken ~= nil
	local taggedHatch, taggedBooth = false, false
	for i, egg in state.Inventory do
		local isListed = listed[egg.EggId] ~= nil
		local accent = isListed and C.Green or nil
		local f = Theme.New("Frame", { BackgroundColor3 = C.Panel, LayoutOrder = i, ZIndex = 21, Parent = scroll })
		Theme.Corner(f, 14)
		Theme.Stroke(f, accent or C.Stroke, accent and 2.5 or 1.5, accent and 0 or 0.5)
		Theme.Gradient(f, Color3.new(1, 1, 1), Color3.fromRGB(200, 195, 215))
		local glow = Theme.New("Frame", {
			AnchorPoint = Vector2.new(0.5, 0),
			Position = UDim2.new(0.5, 0, 0, 8),
			Size = UDim2.fromOffset(74, 74),
			BackgroundColor3 = C.Gold,
			BackgroundTransparency = 0.85,
			ZIndex = 21,
			Parent = f,
		})
		Theme.New("UICorner", { CornerRadius = UDim.new(0.5, 0), Parent = glow })
		local icon = Theme.EggIcon(f, "Common", UDim2.fromOffset(46, 60))
		icon.AnchorPoint = Vector2.new(0.5, 0)
		icon.Position = UDim2.new(0.5, 0, 0, 15)
		Theme.Label({ Text = "Яйцо", Font = Theme.FontBold, Size = UDim2.new(1, -12, 0, 20), Position = UDim2.fromOffset(6, 86), MaxTextSize = 16, ZIndex = 22, Parent = f })
		Theme.Label({ Text = sourceText(egg), TextColor3 = C.Muted, Size = UDim2.new(1, -12, 0, 16), Position = UDim2.fromOffset(6, 106), MaxTextSize = 12, ZIndex = 22, Parent = f })
		Theme.Label({
			Text = isListed and "✔ На витрине" or string.format("Цена на рынке: %d R$", state.EggPrice),
			Font = Theme.FontBold,
			TextColor3 = isListed and C.Green or C.Gold,
			Size = UDim2.new(1, -12, 0, 16),
			Position = UDim2.fromOffset(6, 124),
			MaxTextSize = 12,
			ZIndex = 22,
			Parent = f,
		})
		local hatch = Theme.Button({
			Text = "🐣 Вылупить",
			Color = C.Green,
			Size = UDim2.new(1, -14, 0, 30),
			Position = UDim2.fromOffset(7, 144),
			MaxTextSize = 14,
			ZIndex = 22,
			Parent = f,
			Tooltip = hasChicken and "Новую курицу можно вылупить, когда текущая снесёт все яйца." or "Из яйца вылупится курица, которая снесёт 5 яиц.",
			OnClick = function()
				act("Hatch", egg.EggId)
			end,
		})
		if hasChicken then
			hatch.BackgroundColor3 = C.PanelLight
		end
		if not taggedHatch then
			taggedHatch = true
			tag(hatch, "Tut_Hatch")
		end
		if isListed then
			Theme.Button({ Text = "Снять с витрины", Color = C.PanelLight, Size = UDim2.new(1, -14, 0, 30), Position = UDim2.fromOffset(7, 179), MaxTextSize = 14, ZIndex = 22, Parent = f, OnClick = function()
				act("RemoveListing", listed[egg.EggId])
			end })
		else
			local toBooth = Theme.Button({ Text = "🏪 На прилавок", Size = UDim2.new(1, -14, 0, 30), Position = UDim2.fromOffset(7, 179), MaxTextSize = 14, ZIndex = 22, Parent = f, OnClick = function()
				App.Open("Sell", { EggId = egg.EggId })
			end })
			if not taggedBooth then
				taggedBooth = true
				tag(toBooth, "Tut_ToBooth")
			end
		end
		local confirm = false
		local discard: TextButton
		discard = Theme.Button({ Text = "Выбросить", Color = C.PanelLight, Size = UDim2.new(1, -14, 0, 24), Position = UDim2.fromOffset(7, 211), MaxTextSize = 12, ZIndex = 22, Parent = f, OnClick = function()
			if not confirm then
				confirm = true
				discard.Text = "Точно выбросить?"
				discard.BackgroundColor3 = C.Red
				task.delay(3, function()
					confirm = false
					if discard.Parent then
						discard.Text = "Выбросить"
						discard.BackgroundColor3 = C.PanelLight
					end
				end)
				return
			end
			act("DiscardEgg", egg.EggId)
		end })
	end
end

-- =====================================================================
-- ПРИЛАВОК
-- =====================================================================
local function slotKeys(): { string }
	return { "1", "2", "3", "4", "5" }
end

local function sellableEggs(state: any): { any }
	local listed = listedEggIds(state)
	local out = {}
	for _, egg in state.Inventory do
		if not listed[egg.EggId] then
			table.insert(out, egg)
		end
	end
	return out
end

local function findEgg(state: any, eggId: string?): any
	if not eggId then
		return nil
	end
	for _, egg in state.Inventory do
		if egg.EggId == eggId then
			return egg
		end
	end
	return nil
end

-- Состояние мастера продажи
local sell = {
	Slot = nil :: string?,
	EggId = nil :: string?,
	Items = nil :: { any }?,
	Fetching = false,
	FetchMessage = nil :: string?,
	LinkText = "",
	GuideOpen = false,
}

-- =====================================================================
-- ПРИЛАВОК: обзор слотов
-- =====================================================================
local function renderBooth()
	local w = windows.Booth
	local state = App.State
	if not state then
		return
	end
	clear(w.Content)
	local scroll = Theme.Scroll(w.Content)
	Theme.List(scroll, 8)
	local order = 0
	local function nextOrder(): number
		order += 1
		return order
	end

	local info = card(scroll, 70, nextOrder(), C.Gold)
	Theme.Label({ Text = "🏪", Size = UDim2.fromOffset(34, 34), Position = UDim2.new(0, 12, 0.5, -17), ZIndex = 22, Parent = info })
	Theme.Label({
		Text = string.format("Здесь ваша витрина. Яйцо стоит ровно <b>%d R$</b>. Нажмите <b>«Выставить яйцо»</b> у свободного слота — игра проведёт по шагам. Roblox удерживает 30%% комиссии, продажи не гарантированы.", state.EggPrice),
		Size = UDim2.new(1, -70, 1, -12),
		Position = UDim2.fromOffset(56, 6),
		TextXAlignment = Enum.TextXAlignment.Left,
		MaxTextSize = 15,
		ZIndex = 22,
		Parent = info,
	})

	local taggedRow = false
	for _, key in slotKeys() do
		local numeric = tonumber(key)
		local locked = numeric ~= nil and numeric > state.BoothSlots
		local listing = state.Listings[key]
		local row = card(scroll, 64, nextOrder(), listing and C.Green or nil)
		if locked then
			row.BackgroundTransparency = 0.4
		end
		Theme.IconBadge(row, key, 40, listing and C.Green or C.PanelLight, { Position = UDim2.fromOffset(12, 12), ZIndex = 22 })
		local title: string
		local sub: string
		if locked then
			title = "Слот " .. key .. " закрыт"
			sub = "🔒 Откроется с пропуском «VIP-место на рынке» в Магазине"
		elseif listing then
			title = string.format("Яйцо · R$ %d", listing.Price)
			sub = listing.Test and "✔ На витрине (тестовая продажа Studio)" or "✔ На витрине — ждёт покупателя"
		else
			title = "Слот " .. key .. " свободен"
			sub = "Поставьте сюда яйцо из рюкзака"
		end
		Theme.Label({ Text = title, Font = Theme.FontBold, TextColor3 = listing and C.Green or C.Text, Size = UDim2.new(1, -250, 0, 22), Position = UDim2.fromOffset(64, 10), TextXAlignment = Enum.TextXAlignment.Left, MaxTextSize = 17, ZIndex = 22, Parent = row })
		Theme.Label({ Text = sub, TextColor3 = C.Muted, Size = UDim2.new(1, -250, 0, 18), Position = UDim2.fromOffset(64, 34), TextXAlignment = Enum.TextXAlignment.Left, MaxTextSize = 13, ZIndex = 22, Parent = row })
		if not locked then
			if listing then
				Theme.Button({
					Text = "Снять с витрины",
					Color = C.Red,
					Size = UDim2.fromOffset(170, 40),
					Position = UDim2.new(1, -182, 0.5, -20),
					MaxTextSize = 15,
					ZIndex = 22,
					Parent = row,
					OnClick = function()
						act("RemoveListing", key)
					end,
				})
			else
				local b = Theme.Button({
					Text = "＋ Выставить яйцо",
					Color = C.Green,
					Size = UDim2.fromOffset(170, 40),
					Position = UDim2.new(1, -182, 0.5, -20),
					MaxTextSize = 15,
					ZIndex = 22,
					Parent = row,
					OnClick = function()
						(Windows :: any).Open("Sell", { Slot = key })
					end,
				})
				if not taggedRow then
					taggedRow = true
					tag(b, "Tut_BoothAdd")
				end
			end
		end
	end
end

-- =====================================================================
-- МАСТЕР ПРОДАЖИ: яйцо → товар → готово
-- =====================================================================
local renderSell: () -> ()

local function fetchItems()
	if sell.Fetching then
		return
	end
	sell.Fetching = true
	sell.FetchMessage = nil
	renderSell()
	task.spawn(function()
		local ok, msg, data = App.Action("AutoFetchItems")
		sell.Fetching = false
		if ok and type(data) == "table" then
			sell.Items = data
			sell.FetchMessage = nil
		else
			sell.Items = {}
			sell.FetchMessage = msg
		end
		if windows.Sell.IsOpen() then
			renderSell()
		end
	end)
end

local function finishListing(ok: boolean, msg: string?)
	if ok then
		Theme.PlaySound("Sale", 0.6)
		App.Toast(msg or "Яйцо на витрине!", "success")
		sell.EggId = nil
		sell.Slot = nil
		sell.LinkText = ""
		(Windows :: any).Open("Booth")
	elseif msg then
		Theme.PlaySound("Error", 0.5)
		App.Toast(msg, "warn")
	end
end

local function quickList(payload: any)
	payload.EggId = sell.EggId
	payload.Slot = sell.Slot
	local ok, msg = App.Action("QuickList", payload)
	finishListing(ok, msg)
end

local function stepHeader(parent: Instance, number: string, text: string, order: number)
	local holder = Theme.New("Frame", { BackgroundTransparency = 1, Size = UDim2.new(1, -8, 0, 34), LayoutOrder = order, ZIndex = 21, Parent = parent })
	Theme.IconBadge(holder, number, 30, C.Gold, { Position = UDim2.fromOffset(0, 2), ZIndex = 22 })
	Theme.Label({ Text = text, Font = Theme.FontBlack, TextColor3 = C.Gold, Size = UDim2.new(1, -40, 0, 26), Position = UDim2.fromOffset(40, 4), TextXAlignment = Enum.TextXAlignment.Left, MaxTextSize = 19, ZIndex = 22, Parent = holder })
end

renderSell = function()
	local w = windows.Sell
	local state = App.State
	if not state then
		return
	end
	if UserInputService:GetFocusedTextBox() then
		return
	end
	clear(w.Content)
	local scroll = Theme.Scroll(w.Content)
	Theme.List(scroll, 8)
	local order = 0
	local function nextOrder(): number
		order += 1
		return order
	end

	local egg = findEgg(state, sell.EggId)
	if egg and listedEggIds(state)[egg.EggId] then
		egg = nil
		sell.EggId = nil
	end

	-- ШАГ 1: яйцо
	stepHeader(scroll, "1", "Какое яйцо продать?", nextOrder())
	if egg then
		local c = card(scroll, 70, nextOrder(), C.Gold)
		local icon = Theme.EggIcon(c, "Common", UDim2.fromOffset(38, 50))
		icon.Position = UDim2.fromOffset(16, 10)
		Theme.Label({ Text = egg.DisplayName, Font = Theme.FontBold, Size = UDim2.new(1, -220, 0, 24), Position = UDim2.fromOffset(68, 10), TextXAlignment = Enum.TextXAlignment.Left, MaxTextSize = 17, ZIndex = 22, Parent = c })
		Theme.Label({ Text = string.format("Цена яйца: ровно <b>%d R$</b>", state.EggPrice), TextColor3 = C.Muted, Size = UDim2.new(1, -220, 0, 20), Position = UDim2.fromOffset(68, 36), TextXAlignment = Enum.TextXAlignment.Left, MaxTextSize = 14, ZIndex = 22, Parent = c })
		Theme.Button({ Text = "Сменить", Color = C.PanelLight, Size = UDim2.fromOffset(120, 36), Position = UDim2.new(1, -132, 0.5, -18), MaxTextSize = 15, ZIndex = 22, Parent = c, OnClick = function()
			sell.EggId = nil
			renderSell()
		end })
	else
		local eggs = sellableEggs(state)
		if #eggs == 0 then
			hint(scroll, "Нет яиц для продажи. Соберите яйца в гнезде на своём участке (подойдите и нажмите E).", nextOrder(), 46)
		else
			local grid = Theme.New("Frame", { BackgroundTransparency = 1, Size = UDim2.new(1, -8, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, LayoutOrder = nextOrder(), ZIndex = 21, Parent = scroll })
			Theme.New("UIGridLayout", { CellSize = UDim2.fromOffset(150, 120), CellPadding = UDim2.fromOffset(8, 8), SortOrder = Enum.SortOrder.LayoutOrder, Parent = grid })
			for i, e in eggs do
				if i > 12 then
					break
				end
				local b = Theme.New("TextButton", { Text = "", AutoButtonColor = true, BackgroundColor3 = C.Panel, LayoutOrder = i, ZIndex = 22, Parent = grid }) :: TextButton
				Theme.Corner(b, 12)
				Theme.Stroke(b, C.Stroke, 1.5, 0.3)
				local icon = Theme.EggIcon(b, "Common", UDim2.fromOffset(34, 44))
				icon.AnchorPoint = Vector2.new(0.5, 0)
				icon.Position = UDim2.new(0.5, 0, 0, 8)
				Theme.Label({ Text = e.DisplayName, Font = Theme.FontBold, Size = UDim2.new(1, -10, 0, 34), Position = UDim2.fromOffset(5, 56), MaxTextSize = 13, ZIndex = 23, Parent = b })
				Theme.Label({ Text = string.format("%d R$", state.EggPrice), TextColor3 = C.Gold, Size = UDim2.new(1, -10, 0, 18), Position = UDim2.fromOffset(5, 94), MaxTextSize = 13, ZIndex = 23, Parent = b })
				b.Activated:Connect(function()
					Theme.Click()
					sell.EggId = e.EggId
					renderSell()
				end)
			end
		end
		return
	end

	-- ШАГ 2: чем продавать
	stepHeader(scroll, "2", "Выберите товар, через который купят яйцо", nextOrder())
	local options = Theme.New("Frame", { BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, LayoutOrder = nextOrder(), ZIndex = 21, Parent = scroll })
	Theme.List(options, 8)
	tag(options, "Tut_SellOptions")
	local oOrder = 0
	local function oNext(): number
		oOrder += 1
		return oOrder
	end

	if state.IsStudio then
		local c = card(options, 74, oNext(), C.Purple)
		Theme.IconBadge(c, "🧪", 46, C.Purple, { Position = UDim2.fromOffset(12, 14), ZIndex = 22 })
		Theme.Label({ Text = "<b>Тест в Studio</b>", TextColor3 = C.Text, Size = UDim2.new(1, -260, 0, 22), Position = UDim2.fromOffset(70, 10), TextXAlignment = Enum.TextXAlignment.Left, MaxTextSize = 17, ZIndex = 22, Parent = c })
		Theme.Label({ Text = "Выставить без настоящего пропуска, чтобы проверить игру. Робуксы не тратятся.", TextColor3 = C.Muted, Size = UDim2.new(1, -260, 0, 34), Position = UDim2.fromOffset(70, 34), TextXAlignment = Enum.TextXAlignment.Left, TextYAlignment = Enum.TextYAlignment.Top, MaxTextSize = 13, ZIndex = 22, Parent = c })
		Theme.Button({ Text = "🧪 Выставить тестово", Color = C.Purple, Size = UDim2.fromOffset(180, 44), Position = UDim2.new(1, -192, 0.5, -22), MaxTextSize = 15, ZIndex = 22, Parent = c, OnClick = function()
			quickList({ Test = true })
		end })
	end

	-- Свои товары, найденные автоматически
	local itemsCard = card(options, 0, oNext())
	itemsCard.AutomaticSize = Enum.AutomaticSize.Y
	Theme.New("UIPadding", { PaddingTop = UDim.new(0, 10), PaddingBottom = UDim.new(0, 10), PaddingLeft = UDim.new(0, 12), PaddingRight = UDim.new(0, 12), Parent = itemsCard })
	Theme.List(itemsCard, 6).HorizontalAlignment = Enum.HorizontalAlignment.Left
	local headRow = Theme.New("Frame", { BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 34), LayoutOrder = 0, ZIndex = 22, Parent = itemsCard })
	Theme.Label({ Text = "🎫 <b>Ваши пропуска и футболки</b>", Size = UDim2.new(1, -140, 1, 0), TextXAlignment = Enum.TextXAlignment.Left, MaxTextSize = 17, ZIndex = 22, Parent = headRow })
	Theme.Button({ Text = "🔄 Найти", Color = C.PanelLight, Size = UDim2.fromOffset(120, 32), Position = UDim2.new(1, -120, 0, 1), MaxTextSize = 14, ZIndex = 23, Parent = headRow, OnClick = fetchItems })
	local hasItems = false
	if sell.Fetching then
		Theme.Label({ Text = "⏳ Ищем ваши товары…", TextColor3 = C.Muted, Size = UDim2.new(1, 0, 0, 22), LayoutOrder = 1, TextXAlignment = Enum.TextXAlignment.Left, MaxTextSize = 15, ZIndex = 22, Parent = itemsCard })
	elseif sell.Items and #sell.Items > 0 then
		local used: { [string]: boolean } = {}
		for _, l in state.Listings do
			used[tostring(l.ItemType) .. tostring(l.ItemId)] = true
		end
		for i, item in sell.Items do
			local row = Theme.New("Frame", { BackgroundColor3 = C.PanelLight, BackgroundTransparency = 0.3, Size = UDim2.new(1, 0, 0, 44), LayoutOrder = i, ZIndex = 22, Parent = itemsCard })
			Theme.Corner(row, 10)
			local enough = item.Price == state.EggPrice
			local isUsed = used[item.Type .. tostring(item.Id)]
			Theme.Label({
				Text = string.format("%s <b>%s</b> · R$ %d", item.Type == "GamePass" and "🎫" or "👕", tostring(item.Name), item.Price),
				Size = UDim2.new(1, -170, 1, -8),
				Position = UDim2.fromOffset(10, 4),
				TextXAlignment = Enum.TextXAlignment.Left,
				MaxTextSize = 15,
				ZIndex = 23,
				Parent = row,
			})
			local b = Theme.Button({
				Text = isUsed and "Уже на витрине" or (enough and "Выставить" or string.format("Нужна цена %d R$", state.EggPrice)),
				Color = enough and not isUsed and C.Green or C.PanelLight,
				Size = UDim2.fromOffset(150, 34),
				Position = UDim2.new(1, -156, 0.5, -17),
				MaxTextSize = 14,
				ZIndex = 23,
				Parent = row,
				OnClick = function()
					quickList({ ItemId = tostring(item.Id), ItemType = item.Type })
				end,
			})
			if not enough or isUsed then
				Theme.SetEnabled(b, false)
			else
				hasItems = true
			end
		end
	else
		Theme.Label({
			Text = sell.FetchMessage or "Нажмите «Найти», чтобы игра поискала ваши товары.",
			TextColor3 = C.Muted,
			Size = UDim2.new(1, 0, 0, 36),
			LayoutOrder = 1,
			TextXAlignment = Enum.TextXAlignment.Left,
			MaxTextSize = 14,
			ZIndex = 22,
			Parent = itemsCard,
		})
	end

	-- Ссылка вручную
	local linkCard = card(options, 92, oNext())
	Theme.Label({ Text = "🔗 <b>Или вставьте ссылку на свой пропуск / футболку</b>", Size = UDim2.new(1, -24, 0, 24), Position = UDim2.fromOffset(12, 8), TextXAlignment = Enum.TextXAlignment.Left, MaxTextSize = 16, ZIndex = 22, Parent = linkCard })
	local box = Theme.New("TextBox", {
		Text = sell.LinkText,
		PlaceholderText = "например: roblox.com/game-pass/123456789",
		ClearTextOnFocus = false,
		Font = Theme.Font,
		TextScaled = true,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextColor3 = C.Text,
		PlaceholderColor3 = Color3.fromRGB(130, 122, 150),
		BackgroundColor3 = Color3.fromRGB(18, 15, 26),
		Size = UDim2.new(1, -190, 0, 42),
		Position = UDim2.fromOffset(12, 40),
		ZIndex = 22,
		Parent = linkCard,
	}) :: TextBox
	Theme.Corner(box, 8)
	local boxStroke = Theme.Stroke(box, C.Stroke, 1.5, 0.3)
	Theme.New("UITextSizeConstraint", { MaxTextSize = 16, Parent = box })
	Theme.Padding(box, 9)
	box.Focused:Connect(function()
		boxStroke.Color = C.Gold
		boxStroke.Transparency = 0
	end)
	box.FocusLost:Connect(function()
		boxStroke.Color = C.Stroke
		boxStroke.Transparency = 0.3
	end)
	box:GetPropertyChangedSignal("Text"):Connect(function()
		sell.LinkText = box.Text
	end)
	Theme.Button({ Text = "Выставить", Color = C.Green, Size = UDim2.fromOffset(160, 42), Position = UDim2.new(1, -172, 0, 40), ZIndex = 22, Parent = linkCard, OnClick = function()
		local text = sell.LinkText:gsub("^%s+", ""):gsub("%s+$", "")
		if text == "" then
			App.Toast("Вставьте ссылку на пропуск или футболку", "warn")
			return
		end
		quickList({ ItemId = text, ItemType = "Auto" })
	end })

	-- Инструкция
	local guideOpen = sell.GuideOpen or not hasItems
	local guideHead = card(options, 50, oNext(), C.Purple)
	Theme.Label({ Text = "❓ <b>Нет пропуска? Создайте за 2 минуты</b>", Size = UDim2.new(1, -170, 1, -10), Position = UDim2.fromOffset(12, 5), TextXAlignment = Enum.TextXAlignment.Left, MaxTextSize = 16, ZIndex = 22, Parent = guideHead })
	Theme.Button({ Text = guideOpen and "Скрыть" or "Показать", Color = C.Purple, Size = UDim2.fromOffset(130, 34), Position = UDim2.new(1, -142, 0.5, -17), MaxTextSize = 14, ZIndex = 22, Parent = guideHead, OnClick = function()
		sell.GuideOpen = not guideOpen
		renderSell()
	end })
	if guideOpen then
		local steps = {
			{ "🌐", "Откройте в браузере сайт <b>create.roblox.com</b> и войдите в свой аккаунт." },
			{ "🎮", "Нажмите <b>Creations</b> и выберите любую свою игру (можно пустую, созданную кнопкой «Create Experience»)." },
			{ "🎫", "Слева откройте <b>Monetization → Passes</b> и нажмите <b>Create a Pass</b>. Загрузите любую картинку, придумайте название и нажмите <b>Create Pass</b>." },
			{ "💰", string.format("Откройте созданный пропуск → <b>Sales</b>. Включите <b>Item for Sale</b>, поставьте цену <b>ровно %d R$</b> и нажмите <b>Save</b>.", state.EggPrice) },
			{ "🔗", "Вернитесь в игру и нажмите <b>«Найти»</b> — пропуск появится в списке выше. Или скопируйте адрес страницы пропуска из браузера и вставьте в поле ссылки." },
		}
		for i, st in steps do
			local c = card(options, 58, oNext())
			Theme.IconBadge(c, tostring(i), 28, C.Gold, { Position = UDim2.fromOffset(10, 15), ZIndex = 22 })
			Theme.Label({ Text = st[1], Size = UDim2.fromOffset(28, 28), Position = UDim2.fromOffset(44, 15), ZIndex = 22, Parent = c })
			Theme.Label({ Text = st[2], Size = UDim2.new(1, -96, 1, -10), Position = UDim2.fromOffset(80, 5), TextXAlignment = Enum.TextXAlignment.Left, MaxTextSize = 14, ZIndex = 22, Parent = c })
		end
		-- Адрес сайта, который можно выделить и скопировать
		local urlCard = card(options, 50, oNext())
		Theme.Label({ Text = "Адрес:", TextColor3 = C.Muted, Size = UDim2.fromOffset(70, 30), Position = UDim2.fromOffset(12, 10), TextXAlignment = Enum.TextXAlignment.Left, MaxTextSize = 14, ZIndex = 22, Parent = urlCard })
		local urlBox = Theme.New("TextBox", {
			Text = "https://create.roblox.com/dashboard/creations",
			ClearTextOnFocus = false,
			TextEditable = false,
			Font = Theme.FontBold,
			TextScaled = true,
			TextXAlignment = Enum.TextXAlignment.Left,
			TextColor3 = C.Gold,
			BackgroundColor3 = Color3.fromRGB(18, 15, 26),
			Size = UDim2.new(1, -96, 0, 32),
			Position = UDim2.fromOffset(84, 9),
			ZIndex = 22,
			Parent = urlCard,
		}) :: TextBox
		Theme.Corner(urlBox, 8)
		Theme.Padding(urlBox, 7)
		Theme.New("UITextSizeConstraint", { MaxTextSize = 15, Parent = urlBox })
		urlBox.Focused:Connect(function()
			urlBox.SelectionStart = 1
			urlBox.CursorPosition = #urlBox.Text + 1
		end)
		hint(options, "Каждый пропуск покупается одним игроком только один раз, поэтому для каждого яйца нужен свой пропуск. Roblox удерживает 30% комиссии, деньги приходят в Pending.", oNext(), 46)
	end
end

-- =====================================================================
-- КУРИЦА
-- =====================================================================
local function statTile(parent: Instance, icon: string, color: Color3, caption: string, value: string, order: number)
	local f = Theme.New("Frame", { BackgroundColor3 = C.Panel, LayoutOrder = order, ZIndex = 21, Parent = parent })
	Theme.Corner(f, 12)
	Theme.Stroke(f, C.Stroke, 1.5, 0.5)
	Theme.Gradient(f, Color3.new(1, 1, 1), Color3.fromRGB(200, 195, 215))
	Theme.IconBadge(f, icon, 36, color, { Position = UDim2.fromOffset(10, 12), ZIndex = 22 })
	Theme.Label({ Text = caption, Font = Theme.FontBold, TextColor3 = C.Muted, Size = UDim2.new(1, -60, 0, 14), Position = UDim2.fromOffset(54, 10), TextXAlignment = Enum.TextXAlignment.Left, MaxTextSize = 12, ZIndex = 22, Parent = f })
	Theme.Label({ Text = value, Font = Theme.FontBlack, Size = UDim2.new(1, -60, 0, 24), Position = UDim2.fromOffset(54, 26), TextXAlignment = Enum.TextXAlignment.Left, MaxTextSize = 17, ZIndex = 22, Parent = f })
end

local function buyProduct(name: string)
	local state = App.State
	local id = state and state.DevProducts[name] or 0
	if id > 0 then
		MarketplaceService:PromptProductPurchase(Players.LocalPlayer, id)
	elseif state and state.IsStudio then
		act("DebugProduct", name)
	else
		App.Toast("Этот товар ещё не настроен", "warn")
	end
end

local chickenTimerLabel: TextLabel? = nil
local chickenTimerFill: Frame? = nil

local function renderChicken()
	local w = windows.Chicken
	local state = App.State
	if not state then
		return
	end
	clear(w.Content)
	chickenTimerLabel = nil
	chickenTimerFill = nil
	local scroll = Theme.Scroll(w.Content)
	Theme.List(scroll, 8)
	local order = 0
	local function nextOrder(): number
		order += 1
		return order
	end
	local chicken = state.Chicken

	if not chicken then
		local head = card(scroll, 92, nextOrder(), C.Gold)
		Theme.IconBadge(head, "🥚", 56, C.PanelLight, { Position = UDim2.fromOffset(12, 18), ZIndex = 22 })
		Theme.Label({ Text = "У вас пока нет курицы", Font = Theme.FontBlack, TextColor3 = C.Gold, Size = UDim2.new(1, -90, 0, 28), Position = UDim2.fromOffset(80, 12), TextXAlignment = Enum.TextXAlignment.Left, MaxTextSize = 22, ZIndex = 22, Parent = head })
		Theme.Label({
			Text = string.format("Курица вылупляется из яйца и сносит %d яиц. Яйцо можно купить у игроков на рынке или в Магазине.", state.BaseEggs),
			TextColor3 = C.Muted,
			Size = UDim2.new(1, -90, 0, 40),
			Position = UDim2.fromOffset(80, 42),
			TextXAlignment = Enum.TextXAlignment.Left,
			TextYAlignment = Enum.TextYAlignment.Top,
			MaxTextSize = 14,
			ZIndex = 22,
			Parent = head,
		})
		local row = Theme.New("Frame", { BackgroundTransparency = 1, Size = UDim2.new(1, -8, 0, 46), LayoutOrder = nextOrder(), ZIndex = 21, Parent = scroll })
		Theme.List(row, 10, true)
		if #state.Inventory > 0 then
			Theme.Button({ Text = "🐣 Вылупить из рюкзака", Color = C.Green, Size = UDim2.fromOffset(240, 44), ZIndex = 22, Parent = row, OnClick = function()
				App.Open("Inventory")
			end })
		end
		Theme.Button({ Text = "✨ Купить яйцо", Size = UDim2.fromOffset(200, 44), ZIndex = 22, Parent = row, OnClick = function()
			App.Open("Shop")
		end })
	else
		local head = card(scroll, 92, nextOrder(), C.Gold)
		Theme.IconBadge(head, chicken.Upgraded and "👑" or "🐔", 56, C.GoldDark, { Position = UDim2.fromOffset(12, 18), ZIndex = 22 })
		Theme.Label({ Text = chicken.Name, Font = Theme.FontBlack, TextColor3 = C.Gold, Size = UDim2.new(1, -90, 0, 28), Position = UDim2.fromOffset(80, 10), TextXAlignment = Enum.TextXAlignment.Left, MaxTextSize = 22, ZIndex = 22, Parent = head })
		Theme.Label({
			Text = string.format("Снесла %d из %d яиц%s. После последнего яйца она уйдёт на покой.", chicken.EggsLaid, chicken.MaxEggs, chicken.Upgraded and " (крепкая курица)" or ""),
			TextColor3 = C.Muted,
			Size = UDim2.new(1, -90, 0, 20),
			Position = UDim2.fromOffset(80, 40),
			TextXAlignment = Enum.TextXAlignment.Left,
			MaxTextSize = 14,
			ZIndex = 22,
			Parent = head,
		})
		-- Яйца жизни: закрашенные — снесённые
		local eggsRow = Theme.New("Frame", { BackgroundTransparency = 1, Size = UDim2.new(1, -90, 0, 22), Position = UDim2.fromOffset(80, 64), ZIndex = 22, Parent = head })
		Theme.List(eggsRow, 6, true, Enum.HorizontalAlignment.Left)
		for i = 1, chicken.MaxEggs do
			local e = Theme.EggIcon(eggsRow, "Common", UDim2.fromOffset(16, 21))
			e.LayoutOrder = i
			if i > chicken.EggsLaid then
				e.BackgroundTransparency = 0.75
			end
		end

		-- Таймер яйца
		local timerCard = card(scroll, 70, nextOrder(), (chicken.Fed and chicken.Clean) and C.Teal or C.Hot)
		local label = Theme.Label({ Text = "", Font = Theme.FontBold, Size = UDim2.new(1, -24, 0, 26), Position = UDim2.fromOffset(12, 8), TextXAlignment = Enum.TextXAlignment.Left, MaxTextSize = 17, ZIndex = 22, Parent = timerCard })
		local barBg = Theme.New("Frame", { Size = UDim2.new(1, -24, 0, 14), Position = UDim2.fromOffset(12, 44), BackgroundColor3 = Color3.fromRGB(16, 13, 24), ZIndex = 22, Parent = timerCard })
		Theme.Corner(barBg, 7)
		local fill = Theme.New("Frame", { Size = UDim2.fromScale(math.clamp(chicken.Progress / math.max(1, state.LayInterval), 0.02, 1), 1), BackgroundColor3 = C.Teal, ZIndex = 23, Parent = barBg })
		Theme.Corner(fill, 7)
		chickenTimerLabel = label
		chickenTimerFill = fill

		-- Уход
		section(scroll, "🧺", "Уход за курицей", nextOrder())
		local feedCard = card(scroll, 70, nextOrder(), chicken.Fed and C.Green or C.Hot)
		Theme.IconBadge(feedCard, "🌾", 46, C.GoldDark, { Position = UDim2.fromOffset(12, 12), ZIndex = 22 })
		Theme.Label({ Text = chicken.Fed and "<b>Сыта</b> до следующего яйца" or "<b>Голодная</b> — без корма яйцо не зреет", Size = UDim2.new(1, -280, 0, 22), Position = UDim2.fromOffset(70, 10), TextXAlignment = Enum.TextXAlignment.Left, MaxTextSize = 16, ZIndex = 22, Parent = feedCard })
		Theme.Label({ Text = string.format("Корма на складе: %d порц. (1 порция = 1 яйцо)", state.Feed), TextColor3 = C.Muted, Size = UDim2.new(1, -280, 0, 18), Position = UDim2.fromOffset(70, 36), TextXAlignment = Enum.TextXAlignment.Left, MaxTextSize = 13, ZIndex = 22, Parent = feedCard })
		local feedButton: TextButton
		if chicken.Fed then
			feedButton = Theme.Button({ Text = "Сыта ✓", Color = C.Green, Size = UDim2.fromOffset(190, 42), Position = UDim2.new(1, -202, 0.5, -21), ZIndex = 22, Parent = feedCard })
			Theme.SetEnabled(feedButton, false)
		elseif state.Feed > 0 then
			feedButton = Theme.Button({ Text = "🌾 Покормить", Color = C.Green, Size = UDim2.fromOffset(190, 42), Position = UDim2.new(1, -202, 0.5, -21), ZIndex = 22, Parent = feedCard, OnClick = function()
				act("Feed")
			end })
		else
			feedButton = Theme.Button({ Text = "Купить корм", Size = UDim2.fromOffset(190, 42), Position = UDim2.new(1, -202, 0.5, -21), ZIndex = 22, Parent = feedCard, OnClick = function()
				App.Open("Shop")
			end })
		end
		tag(feedButton, "Tut_Feed")

		local washCard = card(scroll, 70, nextOrder(), chicken.Clean and C.Green or C.Cold)
		Theme.IconBadge(washCard, "🧼", 46, C.Cold, { Position = UDim2.fromOffset(12, 12), ZIndex = 22 })
		Theme.Label({ Text = chicken.Clean and "<b>Чистая</b> до следующего яйца" or "<b>Грязная</b> — помойте, это бесплатно", Size = UDim2.new(1, -280, 0, 22), Position = UDim2.fromOffset(70, 10), TextXAlignment = Enum.TextXAlignment.Left, MaxTextSize = 16, ZIndex = 22, Parent = washCard })
		Theme.Label({ Text = "Мойка стоит рядом с гнездом.", TextColor3 = C.Muted, Size = UDim2.new(1, -280, 0, 18), Position = UDim2.fromOffset(70, 36), TextXAlignment = Enum.TextXAlignment.Left, MaxTextSize = 13, ZIndex = 22, Parent = washCard })
		local washButton = Theme.Button({ Text = chicken.Clean and "Чистая ✓" or "🧼 Помыть", Color = chicken.Clean and C.Green or C.Cold, TextColor3 = C.Bg, Size = UDim2.fromOffset(190, 42), Position = UDim2.new(1, -202, 0.5, -21), ZIndex = 22, Parent = washCard, OnClick = function()
			if not chicken.Clean then
				act("Wash")
			end
		end })
		if chicken.Clean then
			Theme.SetEnabled(washButton, false)
		end

		if not chicken.Upgraded then
			local up = card(scroll, 70, nextOrder(), C.Purple)
			Theme.IconBadge(up, "💪", 46, C.Purple, { Position = UDim2.fromOffset(12, 12), ZIndex = 22 })
			Theme.Label({ Text = "<b>" .. Config.ShopText.Extra_Egg.Title .. "</b>", TextColor3 = C.Gold, Size = UDim2.new(1, -280, 0, 22), Position = UDim2.fromOffset(70, 10), TextXAlignment = Enum.TextXAlignment.Left, MaxTextSize = 16, ZIndex = 22, Parent = up })
			Theme.Label({ Text = Config.ShopText.Extra_Egg.Desc, TextColor3 = C.Muted, Size = UDim2.new(1, -280, 0, 30), Position = UDim2.fromOffset(70, 34), TextXAlignment = Enum.TextXAlignment.Left, TextYAlignment = Enum.TextYAlignment.Top, MaxTextSize = 13, ZIndex = 22, Parent = up })
			Theme.Button({ Text = "Улучшить", Color = C.Purple, Size = UDim2.fromOffset(190, 42), Position = UDim2.new(1, -202, 0.5, -21), ZIndex = 22, Parent = up, OnClick = function()
				buyProduct("Extra_Egg")
			end })
		end
	end

	section(scroll, "📊", "Ферма", nextOrder())
	local grid = Theme.New("Frame", { BackgroundTransparency = 1, Size = UDim2.new(1, -8, 0, 136), LayoutOrder = nextOrder(), ZIndex = 21, Parent = scroll })
	Theme.New("UIGridLayout", { CellSize = UDim2.new(1 / 3, -6, 0, 62), CellPadding = UDim2.fromOffset(8, 8), SortOrder = Enum.SortOrder.LayoutOrder, Parent = grid })
	statTile(grid, "🐣", C.Green, "КУРИЦ ВЫРАЩЕНО", tostring(state.Stats.ChickensHatched or 0), 1)
	statTile(grid, "🥚", C.PanelLight, "СНЕСЕНО ЯИЦ", tostring(state.EggsLaid), 2)
	statTile(grid, "🌾", C.GoldDark, "КОРМ", string.format("%d порц.", state.Feed), 3)
	statTile(grid, "🛒", Color3.fromRGB(240, 110, 80), "ПРОДАНО ЯИЦ", tostring(state.EggsSold), 4)
	statTile(grid, "💰", C.Green, "ПРОДАЖИ (≈ ПОСЛЕ КОМИССИИ)", "R$ " .. GameData.FormatNumber(state.TotalRobuxEarned * (1 - state.PlatformFee)), 5)
	statTile(grid, "💪", C.Purple, "УЛУЧШЕНИЙ В ЗАПАСЕ", tostring(state.ExtraEggCredits or 0), 6)
end

local function tickChickenTimer()
	local state = App.State
	local label = chickenTimerLabel
	if not state or not label or not label.Parent or not windows.Chicken.IsOpen() then
		return
	end
	local chicken = state.Chicken
	if not chicken then
		return
	end
	if chicken.Fed and chicken.Clean then
		local left = math.max(0, (chicken.ReadyAt or 0) - Workspace:GetServerTimeNow())
		label.Text = string.format("⏳ Яйцо №%d будет через <b>%s</b>", chicken.EggsLaid + 1, GameData.FormatTime(left))
		local fill = chickenTimerFill
		if fill then
			fill.Size = UDim2.fromScale(math.clamp(1 - left / math.max(1, state.LayInterval), 0.02, 1), 1)
		end
	else
		label.Text = "⏸ Таймер стоит: курицу нужно " .. ((not chicken.Fed and not chicken.Clean) and "покормить и помыть" or (not chicken.Fed and "покормить" or "помыть"))
	end
end

-- =====================================================================
-- МАГАЗИН
-- =====================================================================
local SHOP_ICONS: { [string]: { string | Color3 } } = {
	VIP_Booth = { "🌟", Color3.fromRGB(255, 80, 210) },
	Auto_Collect = { "🧺", Color3.fromRGB(110, 190, 110) },
	Buy_Egg = { "🥚", Color3.fromRGB(255, 200, 70) },
	Feed_1 = { "🌾", Color3.fromRGB(205, 140, 35) },
	Feed_5 = { "🛍", Color3.fromRGB(205, 140, 35) },
	Extra_Egg = { "💪", Color3.fromRGB(150, 96, 255) },
	Server_Shout = { "📣", Color3.fromRGB(200, 90, 200) },
}

local function renderShop()
	local w = windows.Shop
	local state = App.State
	if not state then
		return
	end
	clear(w.Content)
	local scroll = Theme.Scroll(w.Content)
	Theme.List(scroll, 8)
	local isStudio = state.IsStudio
	local order = 0
	local function nextOrder(): number
		order += 1
		return order
	end

	local function shopCard(name: string, kind: string)
		local id = (kind == "pass" and state.GamePasses[name] or state.DevProducts[name]) or 0
		local text = Config.ShopText[name]
		local owned = kind == "pass" and state.Owns[name]
		local c = card(scroll, 76, nextOrder(), owned and C.Green or nil)
		local iconDef = SHOP_ICONS[name]
		Theme.IconBadge(c, (iconDef and iconDef[1] or "✨") :: string, 50, (iconDef and iconDef[2] or C.Purple) :: Color3, { Position = UDim2.fromOffset(12, 13), ZIndex = 22 })
		Theme.Label({ Text = "<b>" .. text.Title .. "</b>", TextColor3 = C.Gold, Size = UDim2.new(1, -270, 0, 24), Position = UDim2.fromOffset(74, 10), TextXAlignment = Enum.TextXAlignment.Left, MaxTextSize = 18, ZIndex = 22, Parent = c })
		Theme.Label({ Text = text.Desc, TextColor3 = C.Muted, Size = UDim2.new(1, -270, 0, 32), Position = UDim2.fromOffset(74, 36), TextXAlignment = Enum.TextXAlignment.Left, TextYAlignment = Enum.TextYAlignment.Top, MaxTextSize = 14, ZIndex = 22, Parent = c })
		local label: string
		if owned then
			label = "Есть ✓"
		elseif id > 0 then
			label = kind == "pass" and "Купить пропуск" or "Купить"
		elseif isStudio then
			label = kind == "pass" and "Вкл (Studio)" or "Тест (Studio)"
		else
			label = "Скоро"
		end
		local button = Theme.Button({
			Text = label,
			Color = owned and C.Green or C.Gold,
			TextColor3 = owned and C.Text or C.Bg,
			Size = UDim2.fromOffset(170, 42),
			Position = UDim2.new(1, -182, 0.5, -21),
			ZIndex = 22,
			Parent = c,
			OnClick = function()
				if id > 0 and not owned then
					if kind == "pass" then
						MarketplaceService:PromptGamePassPurchase(Players.LocalPlayer, id)
					else
						MarketplaceService:PromptProductPurchase(Players.LocalPlayer, id)
					end
				elseif isStudio and id == 0 then
					if kind == "pass" then
						act("DebugTogglePass", name)
					else
						act("DebugProduct", name)
					end
				end
			end,
		})
		if name == "Buy_Egg" then
			tag(c, "Tut_ShopEgg")
		end
		if (owned and kind == "pass" and not (isStudio and id == 0)) or (id == 0 and not isStudio) then
			Theme.SetEnabled(button, false)
		end
	end

	section(scroll, "🥚", "Яйцо", nextOrder())
	shopCard("Buy_Egg", "product")
	section(scroll, "🌾", "Корм", nextOrder())
	shopCard("Feed_1", "product")
	shopCard("Feed_5", "product")
	section(scroll, "💪", "Улучшения", nextOrder())
	shopCard("Extra_Egg", "product")
	shopCard("VIP_Booth", "pass")
	shopCard("Auto_Collect", "pass")
	section(scroll, "📣", "Реклама прилавка", nextOrder())
	shopCard("Server_Shout", "product")
	hint(scroll, "Покупки в магазине помогают ухаживать за курицей и поддерживают игру. Они не гарантируют, что другие игроки купят ваши яйца.", nextOrder(), 44)
end

-- =====================================================================
-- ПОПАПЫ
-- =====================================================================
local function popup(name: string, icon: string, title: string, size: Vector2): (Frame, Frame)
	for _, c in popups:GetChildren() do
		if c.Name == name then
			c:Destroy()
		end
	end
	local frame = Theme.New("Frame", {
		Name = name,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.45),
		Size = UDim2.fromOffset(size.X, size.Y),
		BackgroundColor3 = C.Bg,
		ZIndex = 40,
		Parent = popups,
	})
	Theme.Corner(frame, 18)
	Theme.Stroke(frame, C.Gold, 3)
	Theme.Gradient(frame, Color3.new(1, 1, 1), Color3.fromRGB(175, 170, 195))
	local badge = Theme.IconBadge(frame, icon, 64, C.Gold, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0.5, 0, 0, 0), ZIndex = 42 })
	Theme.Label({ Text = title, Font = Theme.FontBlack, TextColor3 = C.Gold, Size = UDim2.new(1, -20, 0, 32), Position = UDim2.fromOffset(10, 36), MaxTextSize = 24, ZIndex = 41, Parent = frame })
	local content = Theme.New("Frame", { BackgroundTransparency = 1, Size = UDim2.new(1, -28, 1, -84), Position = UDim2.fromOffset(14, 74), ZIndex = 41, Parent = frame })
	local scale = Theme.New("UIScale", { Scale = 0.7, Parent = frame })
	TweenService:Create(scale, TweenInfo.new(0.3, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1 }):Play()
	local _ = badge
	return frame, content
end

function Windows.ShowHatchChoice(payload: any)
	local frame, content = popup("HatchChoice", "🎉", "Яйцо у вас!", Vector2.new(500, 250))
	Theme.Label({
		Text = string.format("Вы получили яйцо от <b>%s</b>.\nВылупить из него курицу?", tostring(payload.From)),
		Size = UDim2.new(1, 0, 0, 54),
		MaxTextSize = 18,
		ZIndex = 42,
		Parent = content,
	})
	local holder = Theme.New("Frame", { BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 50), Position = UDim2.fromOffset(0, 66), ZIndex = 42, Parent = content })
	Theme.List(holder, 8, true)
	Theme.Button({ Text = "🐣 Вылупить", Color = C.Green, Size = UDim2.fromOffset(200, 48), ZIndex = 43, Parent = holder, OnClick = function()
		if act("Hatch", payload.EggId) then
			frame:Destroy()
		end
	end })
	Theme.Button({ Text = "Позже", Color = C.PanelLight, Size = UDim2.fromOffset(140, 48), ZIndex = 43, Parent = holder, OnClick = function()
		frame:Destroy()
	end })
	local state = App.State
	Theme.Label({
		Text = string.format("Курица снесёт %d яиц (1 в %s), если её кормить и мыть. Яйцо можно и оставить в рюкзаке.", state and state.BaseEggs or Config.Chicken.BaseEggs, GameData.FormatDuration(state and state.LayInterval or Config.Chicken.LayInterval)),
		TextColor3 = C.Muted,
		Size = UDim2.new(1, 0, 0, 36),
		Position = UDim2.fromOffset(0, 128),
		MaxTextSize = 14,
		ZIndex = 42,
		Parent = content,
	})
end

-- =====================================================================
-- ОТЛАДКА (Studio)
-- =====================================================================
local function buildDebugPanel(gui: ScreenGui)
	local panel = Theme.New("Frame", {
		Name = "DebugPanel",
		AnchorPoint = Vector2.new(1, 1),
		Position = UDim2.new(1, -10, 1, -10),
		Size = UDim2.fromOffset(200, 38),
		BackgroundColor3 = C.Bg,
		BackgroundTransparency = 0.1,
		ClipsDescendants = true,
		ZIndex = 45,
		Parent = gui,
	})
	Theme.Corner(panel, 10)
	Theme.Stroke(panel, C.Purple, 2)
	local expanded = false
	Theme.Button({ Text = "🛠 Отладка Studio", Color = C.Purple, Size = UDim2.new(1, -8, 0, 30), Position = UDim2.fromOffset(4, 4), MaxTextSize = 15, Parent = panel, OnClick = function()
		expanded = not expanded
		panel.Size = UDim2.fromOffset(200, expanded and 316 or 38)
	end })
	local list = Theme.New("Frame", { BackgroundTransparency = 1, Position = UDim2.fromOffset(4, 40), Size = UDim2.new(1, -8, 1, -44), Parent = panel })
	Theme.List(list, 4)
	local defs = {
		{ "Выдать яйцо", "DebugGiveEgg" },
		{ "+5 корма", "DebugProduct", "Feed_5" },
		{ "Снести яйцо сейчас", "DebugLay" },
		{ "Крепкая курица (+1)", "DebugProduct", "Extra_Egg" },
		{ "Симулировать продажу", "DebugSimulateSale" },
		{ "Пропуск: VIP-место", "DebugTogglePass", "VIP_Booth" },
		{ "Пропуск: Автосбор", "DebugTogglePass", "Auto_Collect" },
		{ "Сбросить прогресс", "DebugReset" },
	}
	for i, def in defs do
		Theme.Button({ Text = def[1], Color = i == #defs and C.Red or C.PanelLight, Size = UDim2.new(1, 0, 0, 30), LayoutOrder = i, MaxTextSize = 14, Parent = list, OnClick = function()
			act(def[2], def[3])
		end })
	end
end

-- =====================================================================
function Windows.Open(name: string, arg: any?)
	local w = windows[name]
	if not w then
		return
	end
	local render = renderers[name]
	if render then
		render(arg)
	end
	w.Open()
end

function Windows.IsOpen(name: string): boolean
	local w = windows[name]
	return w ~= nil and w.IsOpen()
end

function Windows.CloseAll()
	for _, w in windows do
		if w.IsOpen() then
			w.Close()
		end
	end
end

function Windows.Init(app: any, gui: ScreenGui)
	App = app
	container = Theme.New("Frame", { Name = "Windows", BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), ZIndex = 20, Parent = gui })
	popups = Theme.New("Frame", { Name = "Popups", BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), ZIndex = 40, Parent = gui })

	windows.Inventory = Theme.Window(container, "Inventory", "Рюкзак яиц", Vector2.new(730, 540), nil, "🥚")
	windows.Booth = Theme.Window(container, "Booth", "Мой прилавок", Vector2.new(760, 580), nil, "🏪")
	windows.Sell = Theme.Window(container, "Sell", "Выставить яйцо", Vector2.new(720, 600), nil, "🏷")
	windows.Chicken = Theme.Window(container, "Chicken", "Моя курица", Vector2.new(720, 580), nil, "🐔")
	windows.Shop = Theme.Window(container, "Shop", "Магазин", Vector2.new(660, 600), nil, "✨")

	renderers.Inventory = function()
		renderInventory()
	end
	renderers.Booth = function()
		renderBooth()
	end
	renderers.Sell = function(arg)
		if type(arg) == "table" then
			sell.Slot = arg.Slot
			if arg.EggId then
				sell.EggId = arg.EggId
			end
			if not sell.Items then
				task.defer(fetchItems)
			end
		end
		renderSell()
	end
	renderers.Chicken = function()
		renderChicken()
	end
	renderers.Shop = function()
		renderShop()
	end
	task.spawn(function()
		while true do
			task.wait(0.5)
			tickChickenTimer()
		end
	end)

	-- Перерисовка открытых окон при изменении состояния.
	App.OnState(function()
		for name, w in windows do
			if w.IsOpen() then
				local render = renderers[name]
				if render then
					render(nil)
				end
			end
		end
	end)

	if RunService:IsStudio() and Config.Studio.DebugPanel then
		buildDebugPanel(gui)
	end
end

return Windows
