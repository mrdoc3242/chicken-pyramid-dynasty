--!strict
-- Окна: Рюкзак, Прилавок, Династия, Магазин, «Письмо счастья», выбор после покупки,
-- предложение «Продлить жизнь», панель отладки (только Studio).

local MarketplaceService = game:GetService("MarketplaceService")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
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

local function section(parent: Instance, text: string, order: number)
	Theme.Label({
		Text = text,
		Font = Theme.FontBlack,
		TextColor3 = C.Gold,
		Size = UDim2.new(1, 0, 0, 28),
		TextXAlignment = Enum.TextXAlignment.Left,
		LayoutOrder = order,
		MaxTextSize = 22,
		Parent = parent,
	})
end

local function card(parent: Instance, height: number, order: number): Frame
	local f = Theme.New("Frame", {
		Size = UDim2.new(1, -8, 0, height),
		BackgroundColor3 = C.Panel,
		LayoutOrder = order,
		ZIndex = 21,
		Parent = parent,
	})
	Theme.Corner(f, 10)
	Theme.Stroke(f, C.Gold, 1, 0.6)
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

local function renderInventory()
	local w = windows.Inventory
	local state = App.State
	if not state then
		return
	end
	clear(w.Content)
	local top = Theme.New("Frame", { Size = UDim2.new(1, 0, 0, 40), BackgroundTransparency = 1, ZIndex = 21, Parent = w.Content })
	Theme.Label({
		Text = string.format("Рюкзак: <b>%d / %d</b> · Купленные яйца можно вылупить или поставить в Музей", #state.Inventory, state.InventoryMax),
		Size = UDim2.new(1, -170, 1, 0),
		TextXAlignment = Enum.TextXAlignment.Left,
		MaxTextSize = 17,
		ZIndex = 22,
		Parent = top,
	})
	Theme.Button({
		Text = "Собрать всё",
		Size = UDim2.fromOffset(160, 36),
		Position = UDim2.new(1, -160, 0, 2),
		ZIndex = 22,
		Parent = top,
		OnClick = function()
			act("CollectAll")
		end,
	})

	local scroll = Theme.Scroll(w.Content, { Size = UDim2.new(1, 0, 1, -48), Position = UDim2.fromOffset(0, 48) })
	Theme.New("UIGridLayout", {
		CellSize = UDim2.fromOffset(160, 236),
		CellPadding = UDim2.fromOffset(8, 8),
		SortOrder = Enum.SortOrder.LayoutOrder,
		Parent = scroll,
	})
	local listed = listedEggIds(state)
	if #state.Inventory == 0 then
		Theme.Label({ Text = "Пока пусто. Курица несёт яйца в гнездо — подойдите и соберите их.", TextColor3 = C.Muted, Size = UDim2.fromOffset(500, 40), Parent = scroll })
	end
	for i, egg in state.Inventory do
		local f = Theme.New("Frame", { BackgroundColor3 = C.Panel, LayoutOrder = i, ZIndex = 21, Parent = scroll })
		Theme.Corner(f, 12)
		Theme.Stroke(f, egg.IsRoyalty and C.Gold or C.Muted, egg.IsRoyalty and 3 or 1, egg.IsRoyalty and 0 or 0.6)
		local icon = Theme.EggIcon(f, egg.Rarity, UDim2.fromOffset(48, 62), egg.IsRoyalty)
		icon.AnchorPoint = Vector2.new(0.5, 0)
		icon.Position = UDim2.new(0.5, 0, 0, 8)
		Theme.Label({ Text = egg.DisplayName, Font = Theme.FontBold, Size = UDim2.new(1, -10, 0, 34), Position = UDim2.fromOffset(5, 72), MaxTextSize = 15, ZIndex = 22, Parent = f })
		local line2: string
		if egg.Purchased then
			line2 = "Куплено у " .. tostring(egg.PurchasedFrom)
		elseif egg.MaxPrice then
			line2 = string.format("Цена: %d–%d R$", egg.MinPrice, egg.MaxPrice)
		else
			line2 = string.format("Цена: от %d R$", egg.MinPrice)
		end
		Theme.Label({ Text = line2, TextColor3 = C.Muted, Size = UDim2.new(1, -10, 0, 18), Position = UDim2.fromOffset(5, 106), MaxTextSize = 13, ZIndex = 22, Parent = f })
		Theme.Label({ Text = string.format("Род: %s · пок. %d", egg.CreatorName, egg.Generation or 1), TextColor3 = C.Muted, Size = UDim2.new(1, -10, 0, 18), Position = UDim2.fromOffset(5, 124), MaxTextSize = 13, ZIndex = 22, Parent = f })
		if egg.IsRoyalty then
			Theme.Label({ Text = "Роялти → " .. egg.AncestorName, TextColor3 = C.Gold, Font = Theme.FontBold, Size = UDim2.new(1, -10, 0, 18), Position = UDim2.fromOffset(5, 142), MaxTextSize = 13, ZIndex = 22, Parent = f })
		elseif listed[egg.EggId] then
			Theme.Label({ Text = "На витрине", TextColor3 = C.Green, Font = Theme.FontBold, Size = UDim2.new(1, -10, 0, 18), Position = UDim2.fromOffset(5, 142), MaxTextSize = 13, ZIndex = 22, Parent = f })
		end
		local b1, b2
		if egg.Purchased then
			b1 = Theme.Button({ Text = "Вылупить", Color = C.Green, Size = UDim2.new(1, -12, 0, 30), Position = UDim2.fromOffset(6, 164), MaxTextSize = 15, ZIndex = 22, Parent = f, OnClick = function()
				act("Hatch", egg.EggId)
			end })
			b2 = Theme.Button({ Text = "В музей", Color = C.PanelLight, Size = UDim2.new(1, -12, 0, 30), Position = UDim2.fromOffset(6, 199), MaxTextSize = 15, ZIndex = 22, Parent = f, OnClick = function()
				act("Museum", egg.EggId)
			end })
		else
			b1 = Theme.Button({ Text = "На прилавок", Size = UDim2.new(1, -12, 0, 30), Position = UDim2.fromOffset(6, 164), MaxTextSize = 15, ZIndex = 22, Parent = f, OnClick = function()
				App.Open("Booth", egg.EggId)
			end })
			local confirm = false
			local discard: TextButton
			discard = Theme.Button({ Text = "Отпустить", Color = C.PanelLight, Size = UDim2.new(1, -12, 0, 30), Position = UDim2.fromOffset(6, 199), MaxTextSize = 15, ZIndex = 22, Parent = f, OnClick = function()
				if not confirm then
					confirm = true
					discard.Text = "Точно?"
					discard.BackgroundColor3 = C.Red
					task.delay(3, function()
						confirm = false
						if discard.Parent then
							discard.Text = "Отпустить"
							discard.BackgroundColor3 = C.PanelLight
						end
					end)
					return
				end
				act("DiscardEgg", egg.EggId)
			end })
			b2 = discard
		end
		local _ = b1
		local _ = b2
	end
end

-- =====================================================================
-- ПРИЛАВОК
-- =====================================================================
local rowState: { [string]: { EggId: string?, ItemType: string, IdText: string } } = {}
local fetchedItems: { any } = {}
local focusedSlot = "1"

local function slotKeys(): { string }
	return { "1", "2", "3", "4", "5", "P" }
end

local function eligibleEggs(state: any, key: string): { any }
	local listed = listedEggIds(state)
	local out = {}
	for _, egg in state.Inventory do
		if not egg.Purchased then
			local special = egg.Rarity == "Deathbed" or egg.Rarity == "Apex"
			if key ~= "P" or special then
				table.insert(out, egg)
			end
		end
	end
	table.sort(out, function(a, b)
		local la = listed[a.EggId] ~= nil and listed[a.EggId] ~= key
		local lb = listed[b.EggId] ~= nil and listed[b.EggId] ~= key
		if la ~= lb then
			return not la
		end
		return a.MinPrice > b.MinPrice
	end)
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

local function renderBooth(preselectEggId: string?)
	local w = windows.Booth
	local state = App.State
	if not state then
		return
	end
	if UserInputService:GetFocusedTextBox() then
		return
	end
	local keys = slotKeys()

	if preselectEggId then
		local target: string? = nil
		local egg = findEgg(state, preselectEggId)
		local special = egg and (egg.Rarity == "Deathbed" or egg.Rarity == "Apex")
		if special and not state.Listings.P then
			target = "P"
		else
			for i = 1, state.BoothSlots do
				if not state.Listings[tostring(i)] then
					target = tostring(i)
					break
				end
			end
		end
		target = target or "1"
		local t = target :: string
		rowState[t] = rowState[t] or { ItemType = "GamePass", IdText = "" }
		rowState[t].EggId = preselectEggId
		focusedSlot = t
	end

	clear(w.Content)
	Theme.Label({
		Text = "Создайте <b>Gamepass</b> или <b>футболку</b> в Creator Hub с ценой не ниже минимума яйца и вставьте её ID. Roblox удерживает <b>30% комиссии</b>, средства поступают в Pending Robux по правилам Roblox. Продажи зависят от покупателей и не гарантированы.",
		Size = UDim2.new(1, 0, 0, 52),
		TextXAlignment = Enum.TextXAlignment.Left,
		TextColor3 = C.Muted,
		MaxTextSize = 15,
		ZIndex = 22,
		Parent = w.Content,
	})

	local offsetY = 58
	if state.AutoFetch then
		local fetchRow = Theme.New("Frame", { Size = UDim2.new(1, 0, 0, 40), Position = UDim2.fromOffset(0, offsetY), BackgroundTransparency = 1, ZIndex = 21, Parent = w.Content })
		Theme.Button({ Text = "Подтянуть мои товары", Size = UDim2.fromOffset(210, 36), ZIndex = 22, Parent = fetchRow, OnClick = function()
			local ok, data = act("AutoFetchItems")
			if ok and type(data) == "table" then
				fetchedItems = data
				renderBooth(nil)
			end
		end })
		local chipsFrame = Theme.New("ScrollingFrame", {
			Size = UDim2.new(1, -220, 1, 0),
			Position = UDim2.fromOffset(220, 0),
			BackgroundTransparency = 1,
			ScrollBarThickness = 4,
			CanvasSize = UDim2.new(),
			AutomaticCanvasSize = Enum.AutomaticSize.X,
			ScrollingDirection = Enum.ScrollingDirection.X,
			ZIndex = 22,
			Parent = fetchRow,
		})
		Theme.List(chipsFrame, 6, true, Enum.HorizontalAlignment.Left)
		for _, item in fetchedItems do
			Theme.Button({
				Text = string.format("%s · R$ %d", item.Type == "GamePass" and "GP" or "TS", item.Price),
				Color = C.PanelLight,
				Size = UDim2.fromOffset(120, 32),
				MaxTextSize = 14,
				ZIndex = 23,
				Parent = chipsFrame,
				OnClick = function()
					local rs: any = rowState[focusedSlot] or { ItemType = "GamePass", IdText = "" }
					rs.ItemType = item.Type
					rs.IdText = tostring(item.Id)
					rowState[focusedSlot] = rs
					renderBooth(nil)
				end,
			})
		end
		offsetY += 46
	end

	local scroll = Theme.Scroll(w.Content, { Size = UDim2.new(1, 0, 1, -offsetY), Position = UDim2.fromOffset(0, offsetY) })
	Theme.List(scroll, 8)

	for order, key in keys do
		local numeric = tonumber(key)
		local locked = numeric ~= nil and numeric > state.BoothSlots
		local listing = state.Listings[key]
		local rs = rowState[key]
		if not rs then
			rs = { ItemType = "GamePass", IdText = "" }
			rowState[key] = rs
		end
		local current = rs :: { EggId: string?, ItemType: string, IdText: string }
		if listing and not current.EggId then
			current.EggId = listing.EggId
			current.ItemType = listing.ItemType
			current.IdText = listing.ItemId > 0 and tostring(listing.ItemId) or "test"
		end

		local row = card(scroll, 92, order)
		if focusedSlot == key then
			(row:FindFirstChildOfClass("UIStroke") :: UIStroke).Transparency = 0
		end
		Theme.Label({
			Text = key == "P" and "Пьедестал" or ("Слот " .. key),
			Font = Theme.FontBold,
			TextColor3 = key == "P" and C.Gold or C.Text,
			Size = UDim2.fromOffset(96, 30),
			Position = UDim2.fromOffset(8, 8),
			TextXAlignment = Enum.TextXAlignment.Left,
			MaxTextSize = 17,
			ZIndex = 22,
			Parent = row,
		})
		local statusText: string
		if locked then
			statusText = "🔒 Нужен пропуск «VIP-прилавок»"
		elseif listing then
			local egg = findEgg(state, listing.EggId)
			statusText = string.format("✅ Выставлено: %s · R$ %d%s", egg and egg.DisplayName or "яйцо", listing.Price, listing.Test and " (тест Studio)" or "")
		else
			statusText = key == "P" and "Только Предсмертное яйцо / Яйцо Вершины" or "Пусто"
		end
		Theme.Label({ Text = statusText, TextColor3 = listing and C.Green or C.Muted, Size = UDim2.new(1, -20, 0, 22), Position = UDim2.fromOffset(10, 62), TextXAlignment = Enum.TextXAlignment.Left, MaxTextSize = 14, ZIndex = 22, Parent = row })

		if not locked then
			local eggs = eligibleEggs(state, key)
			local selected = findEgg(state, current.EggId)
			if not selected and #eggs > 0 and not listing then
				selected = nil
			end
			local pickText = selected and selected.DisplayName or (#eggs > 0 and "Выбрать яйцо ▸" or "Нет подходящих яиц")
			Theme.Button({
				Text = pickText,
				Color = C.PanelLight,
				Size = UDim2.fromOffset(230, 36),
				Position = UDim2.fromOffset(104, 6),
				MaxTextSize = 14,
				ZIndex = 22,
				Parent = row,
				OnClick = function()
					focusedSlot = key
					if #eggs == 0 then
						return
					end
					local index = 0
					for i, e in eggs do
						if e.EggId == current.EggId then
							index = i
						end
					end
					current.EggId = eggs[(index % #eggs) + 1].EggId
					renderBooth(nil)
				end,
			})

			local isRoyalty = selected and selected.IsRoyalty
			local typeButton = Theme.Button({
				Text = current.ItemType == "GamePass" and "Gamepass" or "T-Shirt",
				Color = current.ItemType == "GamePass" and C.Purple or C.Cold,
				Size = UDim2.fromOffset(100, 36),
				Position = UDim2.fromOffset(340, 6),
				MaxTextSize = 15,
				ZIndex = 22,
				Parent = row,
				OnClick = function()
					focusedSlot = key
					current.ItemType = current.ItemType == "GamePass" and "TShirt" or "GamePass"
					renderBooth(nil)
				end,
			})
			local idBox = Theme.New("TextBox", {
				Text = isRoyalty and "товар предка" or current.IdText,
				PlaceholderText = "ID товара",
				ClearTextOnFocus = false,
				Font = Theme.Font,
				TextScaled = true,
				TextColor3 = C.Text,
				PlaceholderColor3 = C.Muted,
				BackgroundColor3 = C.Bg,
				Size = UDim2.fromOffset(150, 36),
				Position = UDim2.fromOffset(446, 6),
				ZIndex = 22,
				TextEditable = not isRoyalty,
				Parent = row,
			})
			Theme.Corner(idBox, 8)
			Theme.Stroke(idBox, C.Muted, 1, 0.4)
			Theme.New("UITextSizeConstraint", { MaxTextSize = 16, Parent = idBox })
			Theme.Padding(idBox, 6)
			idBox.Focused:Connect(function()
				focusedSlot = key
			end)
			idBox:GetPropertyChangedSignal("Text"):Connect(function()
				if not isRoyalty then
					current.IdText = (idBox.Text:gsub("%s", ""))
				end
			end)
			if isRoyalty then
				Theme.SetEnabled(typeButton, false)
			end

			Theme.Button({
				Text = "Выставить",
				Color = C.Green,
				Size = UDim2.fromOffset(110, 36),
				Position = UDim2.fromOffset(602, 6),
				MaxTextSize = 15,
				ZIndex = 22,
				Parent = row,
				OnClick = function()
					if not current.EggId then
						App.Toast("Сначала выберите яйцо", "warn")
						return
					end
					local ok = act("SetListing", {
						Slot = key,
						EggId = current.EggId,
						ItemType = current.ItemType,
						ItemId = current.IdText,
					})
					if ok then
						renderBooth(nil)
					end
				end,
			})
			if listing then
				Theme.Button({
					Text = "Снять",
					Color = C.Red,
					Size = UDim2.fromOffset(80, 26),
					Position = UDim2.new(1, -88, 0, 58),
					MaxTextSize = 14,
					ZIndex = 22,
					Parent = row,
					OnClick = function()
						current.EggId = nil
						act("RemoveListing", key)
						renderBooth(nil)
					end,
				})
			end
		end
	end
end

-- =====================================================================
-- ДИНАСТИЯ
-- =====================================================================
local function renderDynasty()
	local w = windows.Dynasty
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

	section(scroll, "Ваша династия", nextOrder())
	local stats = card(scroll, 150, nextOrder())
	local chickenState = ({ Alive = "несётся", Finale = "на вершине!", Dead = "золотой памятник" } :: any)[state.Chicken.State] or state.Chicken.State
	Theme.Label({
		Text = table.concat({
			string.format("<b>Титул:</b> %s · <b>Круг</b> %s (%s)", state.Title, state.CircleRoman, state.MaterialName),
			string.format("<b>Курица:</b> %s — %s · снесла %d яиц", state.Chicken.Name, chickenState, state.Chicken.EggsLaid),
			string.format("<b>Кладка:</b> 1 яйцо в %.1f с · <b>Продано яиц:</b> %d", state.LayInterval, state.EggsSold),
			string.format("<b>Robux династии:</b> %s R$ (роялти: %s R$) · ≈ %s R$ после комиссии", GameData.FormatNumber(state.TotalRobuxEarned), GameData.FormatNumber(state.RoyaltyRobuxEarned), GameData.FormatNumber(state.TotalRobuxEarned * (1 - state.PlatformFee))),
			string.format("<b>Вылуплено потомков из ваших яиц:</b> %d · <b>Яиц Роялти продано:</b> %d", state.AncestorData.DescendantsHatched, state.AncestorData.RoyaltyEggsSold),
		}, "\n"),
		Size = UDim2.new(1, -20, 1, -16),
		Position = UDim2.fromOffset(10, 8),
		TextXAlignment = Enum.TextXAlignment.Left,
		TextYAlignment = Enum.TextYAlignment.Top,
		MaxTextSize = 16,
		ZIndex = 22,
		Parent = stats,
	})

	section(scroll, "Гнёзда наследников", nextOrder())
	for i = 1, 2 do
		local c = card(scroll, 70, nextOrder())
		local heir = state.Heirs[tostring(i)]
		local text: string
		if i > state.HeirSlots then
			text = "🔒 Второе гнездо — пропуск «Второе гнездо» в Магазине"
		elseif heir then
			text = string.format("<b>%s</b> · род <b>%s</b> · поколение %d · снесла %d · до Яйца Роялти: %d", heir.Name, heir.AncestorName, heir.Generation, heir.EggsLaid, heir.NextRoyaltyIn)
		else
			text = "Свободно. Купите яйцо на чужом прилавке и выберите «Вылупить курицу»."
		end
		Theme.Label({ Text = text, Size = UDim2.new(1, -140, 1, -12), Position = UDim2.fromOffset(10, 6), TextXAlignment = Enum.TextXAlignment.Left, MaxTextSize = 15, ZIndex = 22, Parent = c })
		if heir then
			Theme.Button({ Text = "Отпустить", Color = C.Red, Size = UDim2.fromOffset(110, 34), Position = UDim2.new(1, -120, 0.5, -17), MaxTextSize = 14, ZIndex = 22, Parent = c, OnClick = function()
				act("ReleaseHeir", i)
			end })
		end
	end

	section(scroll, string.format("Музей яиц (%d / %d)", #state.Museum, state.MuseumMax), nextOrder())
	if #state.Museum == 0 then
		Theme.Label({ Text = "Купленные яйца можно выставить в Музее на участке.", TextColor3 = C.Muted, Size = UDim2.new(1, 0, 0, 22), LayoutOrder = nextOrder(), MaxTextSize = 15, Parent = scroll })
	end
	for i, egg in state.Museum do
		local c = card(scroll, 50, nextOrder())
		Theme.Label({ Text = string.format("%s · от %s", egg.DisplayName, egg.CreatorName), Size = UDim2.new(1, -150, 1, -10), Position = UDim2.fromOffset(10, 5), TextXAlignment = Enum.TextXAlignment.Left, MaxTextSize = 15, ZIndex = 22, Parent = c })
		Theme.Button({ Text = "В рюкзак", Color = C.PanelLight, Size = UDim2.fromOffset(120, 32), Position = UDim2.new(1, -128, 0.5, -16), MaxTextSize = 14, ZIndex = 22, Parent = c, OnClick = function()
			act("MuseumRemove", i)
		end })
	end

	section(scroll, "Аллея памяти", nextOrder())
	if #state.Memorials == 0 then
		Theme.Label({ Text = "Здесь появятся золотые памятники куриц, достигших вершины.", TextColor3 = C.Muted, Size = UDim2.new(1, 0, 0, 22), LayoutOrder = nextOrder(), MaxTextSize = 15, Parent = scroll })
	end
	for i = #state.Memorials, 1, -1 do
		local m = state.Memorials[i]
		local c = card(scroll, 40, nextOrder())
		Theme.Label({
			Text = string.format("🏆 <b>%s</b> — Круг %s (%s) · %s", m.Name, GameData.Roman(m.Circle), m.Material or "", os.date("%d.%m.%Y", m.Date)),
			Size = UDim2.new(1, -20, 1, -8),
			Position = UDim2.fromOffset(10, 4),
			TextXAlignment = Enum.TextXAlignment.Left,
			MaxTextSize = 15,
			ZIndex = 22,
			Parent = c,
		})
	end
end

-- =====================================================================
-- МАГАЗИН
-- =====================================================================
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

	local function shopCard(name: string, kind: string, id: number, order: number)
		local text = Config.ShopText[name]
		local c = card(scroll, 70, order)
		Theme.Label({ Text = "<b>" .. text.Title .. "</b>", TextColor3 = C.Gold, Size = UDim2.new(1, -200, 0, 26), Position = UDim2.fromOffset(12, 6), TextXAlignment = Enum.TextXAlignment.Left, MaxTextSize = 18, ZIndex = 22, Parent = c })
		Theme.Label({ Text = text.Desc, TextColor3 = C.Muted, Size = UDim2.new(1, -200, 0, 30), Position = UDim2.fromOffset(12, 34), TextXAlignment = Enum.TextXAlignment.Left, MaxTextSize = 14, ZIndex = 22, Parent = c })
		local owned = kind == "pass" and state.Owns[name]
		local label: string
		if owned then
			label = "Есть ✓"
		elseif id > 0 then
			label = "Купить"
		elseif isStudio then
			label = kind == "pass" and "Вкл (Studio)" or "Тест (Studio)"
		else
			label = "Скоро"
		end
		local button = Theme.Button({
			Text = label,
			Color = owned and C.Green or C.Gold,
			TextColor3 = owned and C.Text or C.Bg,
			Size = UDim2.fromOffset(170, 40),
			Position = UDim2.new(1, -182, 0.5, -20),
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
		if (owned and kind == "pass" and not (isStudio and id == 0)) or (id == 0 and not isStudio) then
			Theme.SetEnabled(button, false)
		end
	end

	section(scroll, "Пропуска", 1)
	local order = 2
	for _, name in { "VIP_Booth", "Auto_Collect", "Golden_Genes", "Second_Chicken" } do
		shopCard(name, "pass", state.GamePasses[name] or 0, order)
		order += 1
	end
	section(scroll, "Бусты", order)
	order += 1
	for _, name in { "Extend_Life", "Server_Shout", "Server_Luck", "Skip_Royalty_Slot" } do
		shopCard(name, "product", state.DevProducts[name] or 0, order)
		order += 1
	end
	Theme.Label({
		Text = "Покупки в магазине поддерживают развитие игры и улучшают игровой процесс. Они не влияют на решения других игроков о покупке яиц.",
		TextColor3 = C.Muted,
		Size = UDim2.new(1, -10, 0, 40),
		LayoutOrder = order,
		MaxTextSize = 14,
		Parent = scroll,
	})
end

-- =====================================================================
-- ПИСЬМО СЧАСТЬЯ
-- =====================================================================
local function renderLetter()
	local w = windows.Letter
	local state = App.State
	if not state then
		return
	end
	clear(w.Content)
	local nextCircle = state.Circle + 1
	local nextStyle = GameData.GetCircleStyle(nextCircle)
	local last = state.Memorials[#state.Memorials]
	local body: string
	if state.PendingLetter then
		body = table.concat({
			string.format("<i>Дорогой хранитель рода, %s!</i>", Players.LocalPlayer.DisplayName),
			"",
			string.format("Курица <b>%s</b> поднялась на вершину пирамиды круга %s и навсегда осталась золотым памятником вашей Династии.", last and last.Name or state.Chicken.Name, state.CircleRoman),
			"",
			"Передайте эстафету дальше — и Цепь Счастья продолжится:",
			string.format("• <b>Круг %s</b> — пирамида из материала «%s»", GameData.Roman(nextCircle), nextStyle.Name),
			string.format("• Скорость кладки <b>x%.2f</b>", Config.Laying.CircleMultiplier ^ (nextCircle - 1)),
			string.format("• Титул над головой: <b>«%s»</b>", nextStyle.Title),
			string.format("• <b>Горячая цепь</b> на %d минут: +30%% к кладке", Config.Chain.RebirthDuration // 60),
			"",
			"Предсмертное яйцо и яйца Вершины остаются у вас — выставьте их на пьедестал.",
		}, "\n")
	else
		body = "Письмо счастья откроется, когда ваша курица достроит пирамиду до 10-го яруса и станет золотым памятником на вершине."
	end
	Theme.Label({
		Text = body,
		TextColor3 = C.Ink,
		Size = UDim2.new(1, -10, 1, -70),
		TextXAlignment = Enum.TextXAlignment.Left,
		TextYAlignment = Enum.TextYAlignment.Top,
		MaxTextSize = 18,
		ZIndex = 22,
		Parent = w.Content,
	})
	if state.PendingLetter then
		Theme.Button({
			Text = string.format("Передать эстафету — Круг %s", GameData.Roman(nextCircle)),
			Color = C.GoldDark,
			TextColor3 = C.Parchment,
			AnchorPoint = Vector2.new(0.5, 1),
			Position = UDim2.new(0.5, 0, 1, -4),
			Size = UDim2.fromOffset(360, 50),
			ZIndex = 22,
			Parent = w.Content,
			OnClick = function()
				local ok = act("ActivateLetter")
				if ok then
					w.Close()
				end
			end,
		})
	end
end

-- =====================================================================
-- ПОПАПЫ
-- =====================================================================
local function popup(name: string, title: string, size: Vector2): (Frame, Frame)
	for _, c in popups:GetChildren() do
		if c.Name == name then
			c:Destroy()
		end
	end
	local frame = Theme.New("Frame", {
		Name = name,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.42),
		Size = UDim2.fromOffset(size.X, size.Y),
		BackgroundColor3 = C.Bg,
		ZIndex = 40,
		Parent = popups,
	})
	Theme.Corner(frame, 16)
	Theme.Stroke(frame, C.Gold, 3)
	Theme.Label({ Text = title, Font = Theme.FontBlack, TextColor3 = C.Gold, Size = UDim2.new(1, -20, 0, 36), Position = UDim2.fromOffset(10, 10), MaxTextSize = 24, ZIndex = 41, Parent = frame })
	local content = Theme.New("Frame", { BackgroundTransparency = 1, Size = UDim2.new(1, -24, 1, -60), Position = UDim2.fromOffset(12, 50), ZIndex = 41, Parent = frame })
	return frame, content
end

function Windows.ShowHatchChoice(payload: any)
	local frame, content = popup("HatchChoice", "Покупка подтверждена!", Vector2.new(480, 250))
	Theme.Label({
		Text = string.format("Вы приобрели <b>%s</b> у <b>%s</b>. Что сделать с яйцом?", tostring(payload.Name), tostring(payload.From)),
		Size = UDim2.new(1, 0, 0, 60),
		MaxTextSize = 18,
		ZIndex = 42,
		Parent = content,
	})
	local holder = Theme.New("Frame", { BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 50), Position = UDim2.fromOffset(0, 80), ZIndex = 42, Parent = content })
	Theme.List(holder, 8, true)
	Theme.Button({ Text = "🐣 Вылупить курицу", Color = C.Green, Size = UDim2.fromOffset(170, 46), ZIndex = 43, Parent = holder, OnClick = function()
		if act("Hatch", payload.EggId) then
			frame:Destroy()
		end
	end })
	Theme.Button({ Text = "🏛 В музей", Size = UDim2.fromOffset(130, 46), ZIndex = 43, Parent = holder, OnClick = function()
		if act("Museum", payload.EggId) then
			frame:Destroy()
		end
	end })
	Theme.Button({ Text = "Позже", Color = C.PanelLight, Size = UDim2.fromOffset(110, 46), ZIndex = 43, Parent = holder, OnClick = function()
		frame:Destroy()
	end })
	Theme.Label({ Text = "Вылупленная курица несёт яйца для вас, а каждое 5-е — Яйцо Роялти создателя рода.", TextColor3 = C.Muted, Size = UDim2.new(1, 0, 0, 36), Position = UDim2.fromOffset(0, 140), MaxTextSize = 14, ZIndex = 42, Parent = content })
end

function Windows.ShowFinaleOffer(payload: any)
	local state = App.State
	local frame, content = popup("FinaleOffer", "Курица на вершине!", Vector2.new(480, 240))
	local timerLabel = Theme.Label({ Text = "", Size = UDim2.new(1, 0, 0, 60), MaxTextSize = 18, ZIndex = 42, Parent = content })
	local productId = state and state.DevProducts.Extend_Life or 0
	local isStudio = state and state.IsStudio
	Theme.Button({
		Text = "⏳ Продлить жизнь (+3 яйца Вершины)",
		Size = UDim2.new(1, -20, 0, 46),
		Position = UDim2.fromOffset(10, 70),
		ZIndex = 43,
		Parent = content,
		OnClick = function()
			if productId > 0 then
				MarketplaceService:PromptProductPurchase(Players.LocalPlayer, productId)
			elseif isStudio then
				act("DebugProduct", "Extend_Life")
			else
				App.Toast("Продукт ещё не настроен", "warn")
			end
		end,
	})
	Theme.Button({ Text = "Пусть уходит с честью", Color = C.PanelLight, Size = UDim2.new(1, -20, 0, 36), Position = UDim2.fromOffset(10, 124), ZIndex = 43, Parent = content, OnClick = function()
		frame:Destroy()
	end })
	task.spawn(function()
		while frame.Parent do
			local deadline = (App.State and App.State.FinaleDeadline) or payload.Deadline or 0
			local left = deadline - Workspace:GetServerTimeNow()
			if left <= 0 then
				frame:Destroy()
				break
			end
			timerLabel.Text = string.format("Предсмертное яйцо снесено. До превращения в памятник: <b>%s</b>", GameData.FormatTime(left))
			task.wait(0.25)
		end
	end)
end

-- =====================================================================
-- ОТЛАДКА (Studio)
-- =====================================================================
local function buildDebugPanel(gui: ScreenGui)
	local panel = Theme.New("Frame", {
		Name = "DebugPanel",
		AnchorPoint = Vector2.new(0, 1),
		Position = UDim2.new(0, 10, 1, -10),
		Size = UDim2.fromOffset(200, 36),
		BackgroundColor3 = C.Bg,
		BackgroundTransparency = 0.1,
		ClipsDescendants = true,
		Parent = gui,
	})
	Theme.Corner(panel, 10)
	Theme.Stroke(panel, C.Purple, 2)
	local expanded = false
	Theme.Button({ Text = "🛠 Отладка Studio", Color = C.Purple, Size = UDim2.new(1, -8, 0, 30), Position = UDim2.fromOffset(4, 3), MaxTextSize = 15, Parent = panel, OnClick = function()
		expanded = not expanded
		panel.Size = UDim2.fromOffset(200, expanded and 410 or 36)
	end })
	local list = Theme.New("Frame", { BackgroundTransparency = 1, Position = UDim2.fromOffset(4, 38), Size = UDim2.new(1, -8, 1, -42), Parent = panel })
	Theme.List(list, 4)
	local defs = {
		{ "Снести яйца сейчас", "DebugLay" },
		{ "Симулировать продажу", "DebugSimulateSale" },
		{ "Достроить ярус", "DebugTier" },
		{ "Разогреть цепь", "DebugChain" },
		{ "Остудить цепь", "DebugCoolChain" },
		{ "Пропуск: VIP", "DebugTogglePass", "VIP_Booth" },
		{ "Пропуск: Автосбор", "DebugTogglePass", "Auto_Collect" },
		{ "Пропуск: Гены", "DebugTogglePass", "Golden_Genes" },
		{ "Пропуск: 2-е гнездо", "DebugTogglePass", "Second_Chicken" },
		{ "Удача сервера", "DebugProduct", "Server_Luck" },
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

function Windows.Init(app: any, gui: ScreenGui)
	App = app
	container = Theme.New("Frame", { Name = "Windows", BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), ZIndex = 20, Parent = gui })
	popups = Theme.New("Frame", { Name = "Popups", BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), ZIndex = 40, Parent = gui })

	windows.Inventory = Theme.Window(container, "Inventory", "Рюкзак яиц", Vector2.new(720, 520))
	windows.Booth = Theme.Window(container, "Booth", "Мой прилавок", Vector2.new(760, 560))
	windows.Dynasty = Theme.Window(container, "Dynasty", "Зал Династии", Vector2.new(720, 540))
	windows.Shop = Theme.Window(container, "Shop", "Магазин", Vector2.new(640, 560))
	windows.Letter = Theme.Window(container, "Letter", "📜 Письмо счастья", Vector2.new(580, 500), "parchment")

	renderers.Inventory = function()
		renderInventory()
	end
	renderers.Booth = function(arg)
		renderBooth(arg)
	end
	renderers.Dynasty = function()
		renderDynasty()
	end
	renderers.Shop = function()
		renderShop()
	end
	renderers.Letter = function()
		renderLetter()
	end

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
