--!strict
-- Окна фермы: Амбар, Посадка, Загон, Постройка, Стройка, Ферма (улучшения и декор), Заказы,
-- Лавка, Рынок, Магазин, Награды, Соседи и рейтинг, Роспись яйца, панель отладки (Studio).

local CollectionService = game:GetService("CollectionService")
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
local windows: { [string]: Theme.Window } = {}
local renderers: { [string]: (arg: any?) -> () } = {}
local lastArg: { [string]: any } = {}

-- Живые таймеры в открытых окнах.
type Timer = { Label: TextLabel, At: number, Format: (left: number) -> string }
local timers: { Timer } = {}

local function timer(label: TextLabel, at: number, format: (left: number) -> string)
	table.insert(timers, { Label = label, At = at, Format = format })
	label.Text = format(math.max(0, at - Workspace:GetServerTimeNow()))
end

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
-- РИСУНОК НА ЯЙЦЕ
-- =====================================================================
local function drawingPreview(parent: Instance, drawing: string?, size: UDim2): GuiObject
	local W, H = Config.Egg.DrawWidth, Config.Egg.DrawHeight
	local egg = Theme.New("CanvasGroup", {
		Name = "EggDrawing",
		Size = size,
		BackgroundColor3 = Color3.fromRGB(250, 244, 228),
		ZIndex = 22,
		Parent = parent,
	})
	Theme.New("UICorner", { CornerRadius = UDim.new(0.5, 0), Parent = egg })
	Theme.New("UIAspectRatioConstraint", { AspectRatio = W / H, Parent = egg })
	if drawing then
		for y = 0, H - 1 do
			for x = 0, W - 1 do
				local d = string.byte(drawing, y * W + x + 1) - 48
				if d > 0 then
					Theme.New("Frame", {
						BorderSizePixel = 0,
						BackgroundColor3 = Config.Egg.Palette[d],
						Size = UDim2.fromScale(1 / W + 0.002, 1 / H + 0.002),
						Position = UDim2.fromScale(x / W, y / H),
						ZIndex = 23,
						Parent = egg,
					})
				end
			end
		end
	end
	return egg
end

local draw = {
	EggId = nil :: string?,
	Pixels = {} :: { number },
	Color = 1,
	Painting = false,
}

local function renderDraw()
	local w = windows.Draw
	clear(w.Content)
	local W, H = Config.Egg.DrawWidth, Config.Egg.DrawHeight
	local cell = 30
	Theme.Label({
		Text = "Распишите яйцо: зажмите кнопку мыши (или палец) и ведите по клеткам. Готовое яйцо встанет на стенд у входа на ферму. Рисунки на яйцах видите только вы.",
		TextColor3 = C.Muted,
		Size = UDim2.new(1, -8, 0, 40),
		Position = UDim2.fromOffset(4, 0),
		TextXAlignment = Enum.TextXAlignment.Left,
		TextYAlignment = Enum.TextYAlignment.Top,
		MaxTextSize = 14,
		ZIndex = 22,
		Parent = w.Content,
	})
	local board = Theme.New("Frame", {
		Size = UDim2.fromOffset(W * cell + 12, H * cell + 12),
		Position = UDim2.fromOffset(4, 48),
		BackgroundColor3 = Color3.fromRGB(60, 50, 40),
		ZIndex = 22,
		Parent = w.Content,
	})
	Theme.Corner(board, 12)
	local cells: { TextButton } = {}
	local function paintCell(i: number)
		draw.Pixels[i] = draw.Color
		local f = cells[i]
		if draw.Color == 0 then
			f.BackgroundColor3 = Color3.fromRGB(250, 244, 228)
		else
			f.BackgroundColor3 = Config.Egg.Palette[draw.Color]
		end
	end
	for y = 0, H - 1 do
		for x = 0, W - 1 do
			local i = y * W + x + 1
			local v = draw.Pixels[i] or 0
			local f = Theme.New("TextButton", {
				Text = "",
				AutoButtonColor = false,
				BorderSizePixel = 0,
				Size = UDim2.fromOffset(cell - 2, cell - 2),
				Position = UDim2.fromOffset(6 + x * cell + 1, 6 + y * cell + 1),
				BackgroundColor3 = if v == 0 then Color3.fromRGB(250, 244, 228) else Config.Egg.Palette[v],
				ZIndex = 23,
				Parent = board,
			}) :: TextButton
			cells[i] = f
			f.MouseButton1Down:Connect(function()
				draw.Painting = true
				paintCell(i)
			end)
			f.MouseEnter:Connect(function()
				if draw.Painting then
					paintCell(i)
				end
			end)
			f.InputBegan:Connect(function(input)
				if input.UserInputType == Enum.UserInputType.Touch then
					draw.Painting = true
					paintCell(i)
				end
			end)
		end
	end

	-- Палитра и кнопки справа.
	local side = Theme.New("Frame", {
		BackgroundTransparency = 1,
		Size = UDim2.new(1, -(W * cell + 32), 0, H * cell + 12),
		Position = UDim2.fromOffset(W * cell + 26, 48),
		ZIndex = 22,
		Parent = w.Content,
	})
	Theme.Label({ Text = "Цвет", Font = Theme.FontBlack, TextColor3 = C.Gold, Size = UDim2.new(1, 0, 0, 22), TextXAlignment = Enum.TextXAlignment.Left, MaxTextSize = 18, ZIndex = 22, Parent = side })
	local pal = Theme.New("Frame", { BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 150), Position = UDim2.fromOffset(0, 28), ZIndex = 22, Parent = side })
	Theme.New("UIGridLayout", { CellSize = UDim2.fromOffset(44, 44), CellPadding = UDim2.fromOffset(8, 8), SortOrder = Enum.SortOrder.LayoutOrder, Parent = pal })
	local swatches: { [number]: TextButton } = {}
	local function refreshSwatches()
		for idx, b in swatches do
			local stroke = b:FindFirstChildOfClass("UIStroke")
			if stroke then
				stroke.Thickness = idx == draw.Color and 4 or 1.5
				stroke.Color = idx == draw.Color and C.Gold or C.Stroke
			end
		end
	end
	for n = 1, #Config.Egg.Palette + 1 do
		local idx = n - 1
		local b = Theme.New("TextButton", {
			Text = idx == 0 and "🧽" or "",
			TextScaled = true,
			AutoButtonColor = false,
			BackgroundColor3 = if idx == 0 then Color3.fromRGB(250, 244, 228) else Config.Egg.Palette[idx],
			LayoutOrder = idx == 0 and 99 or idx,
			ZIndex = 23,
			Parent = pal,
		}) :: TextButton
		Theme.Corner(b, 10)
		Theme.New("UIStroke", { ApplyStrokeMode = Enum.ApplyStrokeMode.Border, Parent = b })
		b.Activated:Connect(function()
			Theme.Click()
			draw.Color = idx
			refreshSwatches()
		end)
		swatches[idx] = b
	end
	refreshSwatches()

	Theme.Button({ Text = "🗑 Очистить", Color = C.PanelLight, Size = UDim2.new(1, 0, 0, 40), Position = UDim2.fromOffset(0, 196), MaxTextSize = 16, ZIndex = 23, Parent = side, OnClick = function()
		for i = 1, W * H do
			draw.Pixels[i] = 0
		end
		renderDraw()
	end })
	Theme.Button({ Text = "✔ Расписать яйцо", Color = C.Green, Size = UDim2.new(1, 0, 0, 48), Position = UDim2.fromOffset(0, 246), MaxTextSize = 18, ZIndex = 23, Parent = side, OnClick = function()
		local parts = table.create(W * H, "0")
		for i = 1, W * H do
			parts[i] = tostring(draw.Pixels[i] or 0)
		end
		local ok = act("PaintEgg", table.concat(parts))
		if ok then
			for i = 1, W * H do
				draw.Pixels[i] = 0
			end
			windows.Draw.Close()
		end
	end })
	Theme.Label({
		Text = string.format("Расписывается 1 яйцо из амбара. В галерее до %d яиц.", Config.Egg.MaxPainted),
		TextColor3 = C.Muted,
		Size = UDim2.new(1, 0, 0, 44),
		Position = UDim2.fromOffset(0, 304),
		TextXAlignment = Enum.TextXAlignment.Left,
		TextYAlignment = Enum.TextYAlignment.Top,
		MaxTextSize = 13,
		ZIndex = 22,
		Parent = side,
	})
end

-- =====================================================================
-- ОБЩЕЕ
-- =====================================================================
local function newScroll(w: Theme.Window): (ScrollingFrame, () -> number)
	-- При перерисовке (обновление состояния) сохраняем позицию прокрутки.
	local old = w.Content:FindFirstChild("Scroll")
	local keep = if old and old:IsA("ScrollingFrame") then old.CanvasPosition else nil
	clear(w.Content)
	local scroll = Theme.Scroll(w.Content)
	if keep and keep.Y > 0 then
		task.defer(function()
			scroll.CanvasPosition = keep
		end)
	end
	Theme.List(scroll, 8)
	local order = 0
	return scroll, function(): number
		order += 1
		return order
	end
end

local function count(state: any, id: string): number
	return state.Items[id] or 0
end

local function expansions(state: any): number
	return state.Expansion and state.Expansion.Count or 0
end

local function zoneLocked(state: any, zone: number?): boolean
	return zone ~= nil and expansions(state) < zone
end

local function itemName(id: string): string
	local item = GameData.Item(id)
	return if item then item.Name else id
end

local function itemIcon(id: string): string
	local item = GameData.Item(id)
	return if item then item.Icon else "❔"
end

-- «🌾 3/2» — зелёным, если хватает.
local function needText(state: any, items: { [string]: number }): string
	local parts = {}
	for _, id in Config.ItemOrder do
		local n = items[id]
		if n then
			local have = count(state, id)
			local color = if have >= n then "#7CFF8A" else "#FF8A70"
			table.insert(parts, string.format("%s <font color=\"%s\">%d/%d</font>", itemIcon(id), color, have, n))
		end
	end
	return table.concat(parts, "   ")
end

local function hasAll(state: any, items: { [string]: number }): boolean
	for id, n in items do
		if count(state, id) < n then
			return false
		end
	end
	return true
end

-- Плитка предмета (иконка, количество, подпись).
local function itemTile(parent: Instance, id: string, n: number?, order: number, onClick: (() -> ())?, selected: boolean?): TextButton
	local b = Theme.New("TextButton", {
		Text = "",
		AutoButtonColor = false,
		BackgroundColor3 = if selected then Color3.fromRGB(90, 70, 30) else C.Panel,
		LayoutOrder = order,
		ZIndex = 21,
		Parent = parent,
	}) :: TextButton
	Theme.Corner(b, 12)
	Theme.Stroke(b, if selected then C.Gold else C.Stroke, if selected then 2.5 else 1.5, if selected then 0 else 0.5)
	Theme.Label({ Text = itemIcon(id), Size = UDim2.new(1, 0, 0.55, 0), Position = UDim2.fromScale(0, 0.05), ZIndex = 22, Parent = b })
	Theme.Label({ Text = itemName(id), TextColor3 = C.Muted, Size = UDim2.new(1, -6, 0.2, 0), Position = UDim2.new(0, 3, 0.6, 0), MaxTextSize = 12, ZIndex = 22, Parent = b })
	if n then
		Theme.Label({ Text = "×" .. n, Font = Theme.FontBlack, Size = UDim2.new(1, -6, 0.2, 0), Position = UDim2.new(0, 3, 0.79, 0), MaxTextSize = 15, ZIndex = 22, Parent = b })
	end
	if onClick then
		b.Activated:Connect(function()
			Theme.Click()
			onClick()
		end)
	end
	return b
end

local function grid(parent: Instance, order: number, cell: Vector2, rows: number): Frame
	local f = Theme.New("Frame", { BackgroundTransparency = 1, Size = UDim2.new(1, -8, 0, rows * (cell.Y + 8)), LayoutOrder = order, ZIndex = 21, Parent = parent })
	Theme.New("UIGridLayout", { CellSize = UDim2.fromOffset(cell.X, cell.Y), CellPadding = UDim2.fromOffset(8, 8), SortOrder = Enum.SortOrder.LayoutOrder, Parent = f })
	return f
end

local function buyProduct(key: string)
	local state = App.State
	if not state then
		return
	end
	local isPass = state.GamePasses[key] ~= nil
	local id = (if isPass then state.GamePasses[key] else state.DevProducts[key]) or 0
	if not isPass then
		local ok, msg = App.Action("CanBuy", key)
		if not ok then
			App.Toast(msg or "Сейчас купить нельзя", "warn")
			return
		end
	end
	if id > 0 then
		if isPass then
			MarketplaceService:PromptGamePassPurchase(Players.LocalPlayer, id)
		else
			MarketplaceService:PromptProductPurchase(Players.LocalPlayer, id)
		end
	elseif state.IsStudio then
		act(if isPass then "DebugTogglePass" else "DebugProduct", key)
	else
		App.Toast("Этот товар ещё не настроен", "warn")
	end
end
Windows.BuyProduct = buyProduct

-- =====================================================================
-- АМБАР
-- =====================================================================
local barnSelected: string? = nil

local function renderBarn()
	local w = windows.Barn
	local state = App.State
	if not state then
		return
	end
	local scroll, nextOrder = newScroll(w)
	w.Title.Text = string.format("Амбар · %d/%d", state.BarnUsed, state.BarnCap)

	local top = card(scroll, 64, nextOrder(), C.Gold)
	local frac = state.BarnUsed / math.max(1, state.BarnCap)
	local barBg = Theme.New("Frame", { Size = UDim2.new(1, -260, 0, 16), Position = UDim2.fromOffset(14, 14), BackgroundColor3 = Color3.fromRGB(16, 13, 24), ZIndex = 22, Parent = top })
	Theme.Corner(barBg, 8)
	local fill = Theme.New("Frame", { Size = UDim2.fromScale(math.clamp(frac, 0.02, 1), 1), BackgroundColor3 = if frac > 0.9 then C.Red elseif frac > 0.7 then C.Hot else C.Green, ZIndex = 23, Parent = barBg })
	Theme.Corner(fill, 8)
	Theme.Label({ Text = string.format("Занято %d из %d · 🌱 удобрение: %d", state.BarnUsed, state.BarnCap, state.Fertilizer), TextColor3 = C.Muted, Size = UDim2.new(1, -260, 0, 20), Position = UDim2.fromOffset(14, 36), TextXAlignment = Enum.TextXAlignment.Left, MaxTextSize = 14, ZIndex = 22, Parent = top })
	local up = Theme.Button({
		Text = if state.NextBarnCost > 0 then string.format("⬆ +%d мест · %d 💰", Config.Barn.Step, state.NextBarnCost) else "Максимум",
		Color = C.Gold,
		Size = UDim2.fromOffset(220, 42),
		Position = UDim2.new(1, -232, 0.5, -21),
		MaxTextSize = 15,
		ZIndex = 22,
		Parent = top,
		OnClick = function()
			act("UpgradeBarn")
		end,
	})
	Theme.SetEnabled(up, state.NextBarnCost > 0 and state.Coins >= state.NextBarnCost)

	local ids = {}
	for _, id in Config.ItemOrder do
		if count(state, id) > 0 then
			table.insert(ids, id)
		end
	end
	if #ids == 0 then
		hint(scroll, "Амбар пуст. Соберите урожай с грядок и продукцию животных.", nextOrder())
	else
		section(scroll, "📦", "Запасы", nextOrder())
		local g = grid(scroll, nextOrder(), Vector2.new(96, 100), math.ceil(#ids / 6))
		for i, id in ids do
			itemTile(g, id, count(state, id), i, function()
				barnSelected = id
				renderBarn()
			end, barnSelected == id)
		end
	end

	local sel = barnSelected
	if sel and count(state, sel) > 0 then
		local item = GameData.Item(sel)
		local c = card(scroll, 70, nextOrder(), C.Gold)
		Theme.Label({ Text = string.format("<b>%s %s</b> ×%d", item.Icon, item.Name, count(state, sel)), Size = UDim2.new(1, -250, 0, 24), Position = UDim2.fromOffset(14, 10), TextXAlignment = Enum.TextXAlignment.Left, MaxTextSize = 18, ZIndex = 22, Parent = c })
		Theme.Label({ Text = string.format("Ценность: %d 💰 за штуку. Продайте в лавке или отдайте в заказ.", item.Value), TextColor3 = C.Muted, Size = UDim2.new(1, -250, 0, 20), Position = UDim2.fromOffset(14, 38), TextXAlignment = Enum.TextXAlignment.Left, MaxTextSize = 13, ZIndex = 22, Parent = c })
		Theme.Button({ Text = "🏪 В лавку", Color = C.Hot, Size = UDim2.fromOffset(200, 42), Position = UDim2.new(1, -212, 0.5, -21), MaxTextSize = 16, ZIndex = 22, Parent = c, OnClick = function()
			App.Open("Stall", { Item = sel })
		end })
	end

	section(scroll, "🥚", "Яйца и галерея", nextOrder())
	local eggs = count(state, "Egg")
	local e = card(scroll, 70, nextOrder())
	local rotText = if state.NextRotAt > 0 then "" else "Яйца в амбаре портятся через 3 дня и становятся удобрением."
	local rotLabel = Theme.Label({ Text = rotText, TextColor3 = C.Muted, Size = UDim2.new(1, -250, 0, 44), Position = UDim2.fromOffset(14, 12), TextXAlignment = Enum.TextXAlignment.Left, TextYAlignment = Enum.TextYAlignment.Top, MaxTextSize = 14, ZIndex = 22, Parent = e })
	if state.NextRotAt > 0 then
		timer(rotLabel, state.NextRotAt, function(left)
			return string.format("Яиц: %d. Самые старые протухнут через <b>%s</b> и станут удобрением 🌱.", eggs, GameData.FormatTime(left))
		end)
	end
	local drawB = Theme.Button({ Text = "🎨 Расписать яйцо", Color = C.Purple, Size = UDim2.fromOffset(200, 42), Position = UDim2.new(1, -212, 0.5, -21), MaxTextSize = 16, ZIndex = 22, Parent = e, OnClick = function()
		App.Open("Draw")
	end })
	Theme.SetEnabled(drawB, eggs > 0)
	if #state.Painted > 0 then
		local g = grid(scroll, nextOrder(), Vector2.new(96, 140), math.ceil(#state.Painted / 6))
		for i, p in state.Painted do
			local holder = Theme.New("Frame", { BackgroundColor3 = C.Panel, LayoutOrder = i, ZIndex = 21, Parent = g })
			Theme.Corner(holder, 12)
			local prev = drawingPreview(holder, p.Drawing, UDim2.fromOffset(70, 84))
			prev.Position = UDim2.fromOffset(13, 8)
			Theme.Button({ Text = "Убрать", Color = C.PanelLight, Size = UDim2.new(1, -12, 0, 30), Position = UDim2.new(0, 6, 1, -36), MaxTextSize = 13, ZIndex = 23, Parent = holder, OnClick = function()
				act("RemovePainted", p.Id)
			end })
		end
	end
end

-- =====================================================================
-- ПОСАДКА
-- =====================================================================
local plantFertilize = false

local function renderPlant(arg: any?)
	local w = windows.Plant
	local state = App.State
	if not state then
		return
	end
	local index = if type(arg) == "number" then arg else nil
	local scroll, nextOrder = newScroll(w)
	w.Title.Text = if index then string.format("Посадка · грядка %d", index) else "Посадка"
	local empty = 0
	for _, f in state.Fields do
		if f.State == "Empty" then
			empty += 1
		end
	end
	local top = card(scroll, 56, nextOrder())
	local fert = Theme.Button({
		Text = string.format("🌱 Удобрить (%d): %s — урожай ×2", state.Fertilizer, if plantFertilize then "ВКЛ" else "ВЫКЛ"),
		Color = if plantFertilize then C.Green else C.PanelLight,
		Size = UDim2.new(1, -24, 0, 40),
		Position = UDim2.fromOffset(12, 8),
		MaxTextSize = 16,
		ZIndex = 22,
		Parent = top,
		OnClick = function()
			plantFertilize = not plantFertilize
			renderPlant(arg)
		end,
	})
	Theme.SetEnabled(fert, state.Fertilizer > 0)
	for _, crop in Config.Crops do
		if crop.Event and not GameData.EventActive(crop.Event) then
			continue -- сезонная культура вне события не показывается
		end
		local item = GameData.Item(crop.Id)
		local locked = state.Level < crop.Level
		local have = count(state, crop.Id)
		local c = card(scroll, 74, nextOrder(), if locked then nil else C.Green)
		Theme.IconBadge(c, item.Icon, 50, if locked then C.PanelLight else Color3.fromRGB(120, 190, 90), { Position = UDim2.fromOffset(12, 12), ZIndex = 22 })
		Theme.Label({ Text = "<b>" .. item.Name .. "</b>" .. (if crop.Event then "  <font color=\"#9FD8FF\">❄ сезонная</font>" else ""), Size = UDim2.new(1, -330, 0, 24), Position = UDim2.fromOffset(74, 10), TextXAlignment = Enum.TextXAlignment.Left, MaxTextSize = 18, ZIndex = 22, Parent = c })
		local info = if locked
			then string.format("🔒 Откроется на уровне %d", crop.Level)
			else string.format("⏱ %s · урожай ×%d · семена: %s", GameData.FormatDuration(GameData.Scaled(crop.GrowTime)), crop.Yield, if have > 0 then string.format("из амбара (%d)", have) else string.format("%d 💰", crop.SeedCost))
		Theme.Label({ Text = info, TextColor3 = C.Muted, Size = UDim2.new(1, -330, 0, 30), Position = UDim2.fromOffset(74, 36), TextXAlignment = Enum.TextXAlignment.Left, TextYAlignment = Enum.TextYAlignment.Top, MaxTextSize = 14, ZIndex = 22, Parent = c })
		if index then
			local b = Theme.Button({ Text = "Посадить", Color = C.Green, Size = UDim2.fromOffset(110, 40), Position = UDim2.new(1, -244, 0.5, -20), MaxTextSize = 16, ZIndex = 22, Parent = c, OnClick = function()
				if act("Plant", { Index = index, Crop = crop.Id, Fertilize = plantFertilize }, true) then
					w.Close()
				end
			end })
			Theme.SetEnabled(b, not locked)
			if crop == Config.Crops[1] then
				tag(b, "Tut_PlantButton") -- сюда указывает Клуша в обучении
			end
		end
		local all = Theme.Button({ Text = string.format("На все (%d)", empty), Color = C.Teal, Size = UDim2.fromOffset(120, 40), Position = UDim2.new(1, -130, 0.5, -20), MaxTextSize = 15, ZIndex = 22, Parent = c, OnClick = function()
			if act("Plant", { All = true, Crop = crop.Id, Fertilize = plantFertilize }) then
				w.Close()
			end
		end })
		Theme.SetEnabled(all, not locked and empty > 0)
	end
	hint(scroll, "Посадка тратит одну единицу урожая из амбара. Если её нет, семена покупаются за монеты.", nextOrder())
end

-- =====================================================================
-- ЗАГОН
-- =====================================================================
local function renderPen(arg: any?)
	local w = windows.Pen
	local state = App.State
	if not state or type(arg) ~= "string" then
		return
	end
	local penId = arg
	local def = (Config.Pens :: any)[penId]
	local animals = state.Pens[penId]
	if not animals then
		w.Close()
		App.Open("Build", { Kind = "Pen", Id = penId })
		return
	end
	local scroll, nextOrder = newScroll(w)
	w.Title.Text = string.format("%s %s · %d/%d", def.Icon, def.Name, #animals, def.Capacity)
	local mainAnimal = (Config.Animals :: any)[def.Animal]
	local feedId = mainAnimal.Feed

	local top = card(scroll, 60, nextOrder(), C.Gold)
	local row = Theme.New("Frame", { BackgroundTransparency = 1, Size = UDim2.new(1, -20, 1, -16), Position = UDim2.fromOffset(10, 8), ZIndex = 22, Parent = top })
	Theme.List(row, 8, true)
	Theme.Button({ Text = "✅ Собрать", Color = C.Green, Size = UDim2.fromOffset(150, 42), MaxTextSize = 16, ZIndex = 22, Parent = row, OnClick = function()
		act("Collect", penId)
	end })
	Theme.Button({ Text = string.format("🍽 Покормить (%s %d)", itemIcon(feedId), count(state, feedId)), Color = C.GoldDark, Size = UDim2.fromOffset(220, 42), MaxTextSize = 16, ZIndex = 22, Parent = row, OnClick = function()
		act("Feed", penId)
	end })
	Theme.Button({ Text = "🧼 Помыть", Color = Color3.fromRGB(80, 160, 230), Size = UDim2.fromOffset(150, 42), MaxTextSize = 16, ZIndex = 22, Parent = row, OnClick = function()
		act("Wash", penId)
	end })

	for _, a in animals do
		local adef = (Config.Animals :: any)[a.Type]
		local product = GameData.Item(adef.Product)
		local accent = if a.Ready then C.Green elseif not a.Fed then C.Hot else nil
		local c = card(scroll, 64, nextOrder(), accent)
		Theme.IconBadge(c, adef.Icon, 44, if adef.Rare then C.Gold else C.PanelLight, { Position = UDim2.fromOffset(10, 10), ZIndex = 22 })
		Theme.Label({ Text = string.format("<b>%s</b> · %s → %s", a.Name, adef.Name, product.Icon), Size = UDim2.new(1, -200, 0, 22), Position = UDim2.fromOffset(64, 8), TextXAlignment = Enum.TextXAlignment.Left, MaxTextSize = 16, ZIndex = 22, Parent = c })
		local status = Theme.Label({ Text = "", TextColor3 = C.Muted, Size = UDim2.new(1, -200, 0, 22), Position = UDim2.fromOffset(64, 34), TextXAlignment = Enum.TextXAlignment.Left, MaxTextSize = 14, ZIndex = 22, Parent = c })
		if a.Ready then
			status.Text = string.format("<font color=\"#7CFF8A\">✅ %s готово — соберите!</font>", product.Name)
		end
		if not a.Fed and a.StarveAt > 0 then
			local readyPart = if a.Ready then "✅ готово · " else ""
			timer(status, a.StarveAt, function(left)
				return string.format("%s<font color=\"#FF8A70\">🍽 голодна · погибнет через %s</font>%s", readyPart, GameData.FormatTime(left), if a.Clean then "" else " · 🧼 грязная")
			end)
		elseif not a.Clean and not a.Ready then
			status.Text = "🧼 грязная — помойте, чтобы она работала"
		elseif a.ReadyAt > 0 then
			timer(status, a.ReadyAt, function(left)
				return string.format("⏳ %s будет через %s", product.Name, GameData.FormatTime(left))
			end)
		end
		Theme.Button({ Text = "Отпустить", Color = C.PanelLight, Size = UDim2.fromOffset(110, 34), Position = UDim2.new(1, -120, 0.5, -17), MaxTextSize = 13, ZIndex = 22, Parent = c, OnClick = function()
			act("ReleaseAnimal", { Pen = penId, Index = a.Index })
		end })
	end

	section(scroll, "🛒", "Новые животные", nextOrder())
	local buy = card(scroll, 64, nextOrder())
	Theme.Label({ Text = string.format("<b>%s %s</b> · %d 💰", mainAnimal.Icon, mainAnimal.Name, mainAnimal.Cost), Size = UDim2.new(1, -200, 0, 24), Position = UDim2.fromOffset(14, 8), TextXAlignment = Enum.TextXAlignment.Left, MaxTextSize = 17, ZIndex = 22, Parent = buy })
	Theme.Label({ Text = string.format("Даёт %s раз в %s, ест %s.", GameData.ItemLabel(mainAnimal.Product), GameData.FormatDuration(GameData.Scaled(mainAnimal.Time)), GameData.ItemLabel(mainAnimal.Feed)), TextColor3 = C.Muted, Size = UDim2.new(1, -200, 0, 20), Position = UDim2.fromOffset(14, 34), TextXAlignment = Enum.TextXAlignment.Left, MaxTextSize = 13, ZIndex = 22, Parent = buy })
	local bb = Theme.Button({ Text = "Купить", Color = C.Gold, Size = UDim2.fromOffset(150, 40), Position = UDim2.new(1, -162, 0.5, -20), MaxTextSize = 16, ZIndex = 22, Parent = buy, OnClick = function()
		act("BuyAnimal", def.Animal)
	end })
	Theme.SetEnabled(bb, #animals < def.Capacity and state.Coins >= mainAnimal.Cost)
	for _, item in Config.ShopItems do
		local rareKind = if item.Key == "Golden_Hen" then "GoldenHen" elseif item.Key == "Rainbow_Sheep" then "RainbowSheep" else nil
		if rareKind and (Config.Animals :: any)[rareKind].Pen == penId then
			local r = card(scroll, 56, nextOrder(), C.Gold)
			Theme.Label({ Text = string.format("<b>%s %s</b> — редкое животное из Магазина", item.Icon, item.Title), Size = UDim2.new(1, -200, 1, -12), Position = UDim2.fromOffset(14, 6), TextXAlignment = Enum.TextXAlignment.Left, MaxTextSize = 15, ZIndex = 22, Parent = r })
			Theme.Button({ Text = "✨ Магазин", Color = C.Purple, Size = UDim2.fromOffset(150, 38), Position = UDim2.new(1, -162, 0.5, -19), MaxTextSize = 15, ZIndex = 22, Parent = r, OnClick = function()
				App.Open("Shop")
			end })
		end
	end
	hint(scroll, string.format("Животное работает, только пока оно сыто и чисто. Без корма %s животное погибает. Корм делают на кормовом заводе.", GameData.FormatDuration(state.StarveTime)), nextOrder(), 48)
end

-- =====================================================================
-- ПОСТРОЙКА
-- =====================================================================
local function renderBuilding(arg: any?)
	local w = windows.Building
	local state = App.State
	if not state or type(arg) ~= "string" then
		return
	end
	local id = arg
	local def = (Config.Buildings :: any)[id]
	local b = state.Buildings[id]
	if not b then
		w.Close()
		App.Open("Build", { Kind = "Building", Id = id })
		return
	end
	local scroll, nextOrder = newScroll(w)
	w.Title.Text = def.Icon .. " " .. def.Name

	local q = card(scroll, 96, nextOrder(), C.Gold)
	Theme.Label({ Text = string.format("<b>Очередь %d/%d</b>", #b.Queue, b.QueueSize), Size = UDim2.new(0.5, 0, 0, 22), Position = UDim2.fromOffset(14, 8), TextXAlignment = Enum.TextXAlignment.Left, MaxTextSize = 16, ZIndex = 22, Parent = q })
	local qRow = Theme.New("Frame", { BackgroundTransparency = 1, Size = UDim2.new(1, -200, 0, 56), Position = UDim2.fromOffset(14, 34), ZIndex = 22, Parent = q })
	Theme.List(qRow, 8, true)
	for i, job in b.Queue do
		local slot = Theme.New("Frame", { Size = UDim2.fromOffset(74, 56), BackgroundColor3 = if i == 1 then Color3.fromRGB(60, 80, 60) else C.PanelLight, LayoutOrder = i, ZIndex = 22, Parent = qRow })
		Theme.Corner(slot, 10)
		Theme.Label({ Text = itemIcon(job.Recipe), Size = UDim2.new(1, 0, 0, 30), Position = UDim2.fromOffset(0, 2), ZIndex = 23, Parent = slot })
		local t = Theme.Label({ Text = "", TextColor3 = C.Muted, Size = UDim2.new(1, -4, 0, 18), Position = UDim2.fromOffset(2, 34), MaxTextSize = 13, ZIndex = 23, Parent = slot })
		timer(t, job.FinishAt, function(left)
			return GameData.FormatTime(left)
		end)
	end
	for i = #b.Queue + 1, b.QueueSize do
		local slot = Theme.New("Frame", { Size = UDim2.fromOffset(74, 56), BackgroundColor3 = C.Panel, BackgroundTransparency = 0.4, LayoutOrder = i, ZIndex = 22, Parent = qRow })
		Theme.Corner(slot, 10)
		Theme.Label({ Text = "＋", TextColor3 = C.Muted, Size = UDim2.fromScale(1, 1), ZIndex = 23, Parent = slot })
	end
	local readyCount = #b.Ready
	local collect = Theme.Button({ Text = if readyCount > 0 then string.format("✅ Забрать (%d)", readyCount) else "Ничего не готово", Color = C.Green, Size = UDim2.fromOffset(170, 44), Position = UDim2.new(1, -182, 0.5, -22), MaxTextSize = 16, ZIndex = 22, Parent = q, OnClick = function()
		act("CollectBuilding", id)
	end })
	Theme.SetEnabled(collect, readyCount > 0)

	section(scroll, "📜", "Что можно сделать", nextOrder())
	for _, recipe in GameData.RecipesFor(id) do
		local lockText = GameData.RecipeLock(state.Level, expansions(state), recipe)
		if recipe.Event and not GameData.EventActive(recipe.Event) then
			continue -- сезонный рецепт вне события не показывается
		end
		local item = GameData.Item(recipe.Id)
		local locked = lockText ~= nil
		local can = not locked and hasAll(state, recipe.In) and #b.Queue < b.QueueSize
		local c = card(scroll, 74, nextOrder(), if can then C.Green else nil)
		Theme.IconBadge(c, item.Icon, 50, if locked then C.PanelLight else def.Color, { Position = UDim2.fromOffset(12, 12), ZIndex = 22 })
		Theme.Label({ Text = string.format("<b>%s</b>%s · ⏱ %s", item.Name, if recipe.Count > 1 then " ×" .. recipe.Count else "", GameData.FormatDuration(GameData.Scaled(recipe.Time))), Size = UDim2.new(1, -250, 0, 24), Position = UDim2.fromOffset(74, 10), TextXAlignment = Enum.TextXAlignment.Left, MaxTextSize = 17, ZIndex = 22, Parent = c })
		Theme.Label({ Text = if locked then lockText else needText(state, recipe.In), TextColor3 = C.Muted, Size = UDim2.new(1, -250, 0, 24), Position = UDim2.fromOffset(74, 38), TextXAlignment = Enum.TextXAlignment.Left, MaxTextSize = 15, ZIndex = 22, Parent = c })
		local mk = Theme.Button({ Text = "Сделать", Color = C.Gold, Size = UDim2.fromOffset(150, 42), Position = UDim2.new(1, -162, 0.5, -21), MaxTextSize = 16, ZIndex = 22, Parent = c, OnClick = function()
			act("Produce", { Building = id, Recipe = recipe.Id }, true)
		end })
		Theme.SetEnabled(mk, can)
	end
	hint(scroll, "Работы выполняются по очереди. Готовые товары ждут на полке — заберите их в амбар.", nextOrder())
end

-- =====================================================================
-- СТРОЙКА (покупка загона или постройки)
-- =====================================================================
local function renderBuild(arg: any?)
	local w = windows.Build
	local state = App.State
	if not state or type(arg) ~= "table" then
		return
	end
	local def = if arg.Kind == "Pen" then (Config.Pens :: any)[arg.Id] else (Config.Buildings :: any)[arg.Id]
	if not def then
		return
	end
	local owned = if arg.Kind == "Pen" then state.Pens[arg.Id] ~= nil else state.Buildings[arg.Id] ~= nil
	if owned then
		w.Close()
		App.Open(if arg.Kind == "Pen" then "Pen" else "Building", arg.Id)
		return
	end
	local scroll, nextOrder = newScroll(w)
	w.Title.Text = "Построить: " .. def.Name
	local c = card(scroll, 150, nextOrder(), C.Gold)
	Theme.IconBadge(c, def.Icon, 70, C.Gold, { Position = UDim2.fromOffset(14, 14), ZIndex = 22 })
	local desc: string
	if arg.Kind == "Pen" then
		local a = (Config.Animals :: any)[def.Animal]
		desc = string.format("Загон на %d животных. %s даёт %s и ест %s. Первое животное — в подарок!", def.Capacity, a.Name, GameData.ItemLabel(a.Product), GameData.ItemLabel(a.Feed))
	else
		local list = {}
		for _, r in GameData.RecipesFor(arg.Id) do
			table.insert(list, GameData.Item(r.Id).Icon)
		end
		desc = "Здесь делают: " .. table.concat(list, " ")
	end
	Theme.Label({ Text = "<b>" .. def.Name .. "</b>", Size = UDim2.new(1, -110, 0, 28), Position = UDim2.fromOffset(98, 14), TextXAlignment = Enum.TextXAlignment.Left, MaxTextSize = 22, ZIndex = 22, Parent = c })
	Theme.Label({ Text = desc, TextColor3 = C.Muted, Size = UDim2.new(1, -110, 0, 60), Position = UDim2.fromOffset(98, 46), TextXAlignment = Enum.TextXAlignment.Left, TextYAlignment = Enum.TextYAlignment.Top, MaxTextSize = 15, ZIndex = 22, Parent = c })
	local zone = if arg.Kind == "Pen" then GameData.ZoneOfPen(arg.Id) else GameData.ZoneOfBuilding(arg.Id)
	if zoneLocked(state, zone) then
		w.Close()
		App.Open("Expand", zone)
		return
	end
	local locked = state.Level < def.Level
	local b = Theme.Button({
		Text = if locked then string.format("🔒 Уровень %d", def.Level) else (if def.Cost > 0 then string.format("🔨 Построить · %d 💰", def.Cost) else "🔨 Построить бесплатно"),
		Color = C.Green,
		Size = UDim2.fromOffset(260, 44),
		Position = UDim2.new(1, -272, 1, -54),
		MaxTextSize = 17,
		ZIndex = 22,
		Parent = c,
		OnClick = function()
			if act("Build", arg) then
				w.Close()
			end
		end,
	})
	Theme.SetEnabled(b, not locked and state.Coins >= def.Cost)
end

-- =====================================================================
-- ФЕРМА: грядки, загоны, постройки, амбар, украшения, мини-игра
-- =====================================================================
local function renderFarm()
	local w = windows.Farm
	local state = App.State
	if not state then
		return
	end
	local scroll, nextOrder = newScroll(w)

	section(scroll, "🌱", string.format("Грядки · %d", #(function()
		local t = {}
		for _, f in state.Fields do
			if f.State ~= "Locked" then
				table.insert(t, f)
			end
		end
		return t
	end)()), nextOrder())
	local fc = card(scroll, 60, nextOrder())
	local nf = state.NextField
	Theme.Label({ Text = if nf then string.format("Новая грядка: %d 💰, нужен уровень %d", nf.Cost, nf.Level) else "Все грядки куплены", Size = UDim2.new(1, -230, 1, -12), Position = UDim2.fromOffset(14, 6), TextXAlignment = Enum.TextXAlignment.Left, MaxTextSize = 16, ZIndex = 22, Parent = fc })
	local fb = Theme.Button({ Text = "Купить грядку", Color = C.Gold, Size = UDim2.fromOffset(190, 40), Position = UDim2.new(1, -202, 0.5, -20), MaxTextSize = 16, ZIndex = 22, Parent = fc, OnClick = function()
		act("BuyField")
	end })
	Theme.SetEnabled(fb, nf ~= nil and state.Level >= nf.Level and state.Coins >= nf.Cost)

	local function buildRow(kind: string, id: string, def: any, owned: boolean)
		local zone = if kind == "Pen" then GameData.ZoneOfPen(id) else GameData.ZoneOfBuilding(id)
		local zLocked = zoneLocked(state, zone)
		local c = card(scroll, 58, nextOrder(), if owned then C.Green else nil)
		Theme.IconBadge(c, def.Icon, 40, if owned then C.Green else C.PanelLight, { Position = UDim2.fromOffset(10, 9), ZIndex = 22 })
		Theme.Label({ Text = "<b>" .. def.Name .. "</b>", Size = UDim2.new(1, -260, 0, 22), Position = UDim2.fromOffset(60, 6), TextXAlignment = Enum.TextXAlignment.Left, MaxTextSize = 16, ZIndex = 22, Parent = c })
		local status: string
		if owned then
			status = "Построено"
		elseif zLocked then
			status = string.format("🗺 нужна новая земля «%s»", Config.Expansions[zone :: number].Name)
		elseif state.Level < def.Level then
			status = string.format("🔒 уровень %d", def.Level)
		else
			status = if def.Cost > 0 then string.format("%d 💰", def.Cost) else "бесплатно"
		end
		Theme.Label({ Text = status, TextColor3 = C.Muted, Size = UDim2.new(1, -260, 0, 20), Position = UDim2.fromOffset(60, 30), TextXAlignment = Enum.TextXAlignment.Left, MaxTextSize = 14, ZIndex = 22, Parent = c })
		local b = Theme.Button({ Text = if owned then "Открыть" elseif zLocked then "🗺 Земля" else "Построить", Color = if owned then C.PanelLight elseif zLocked then C.Teal else C.Gold, Size = UDim2.fromOffset(150, 38), Position = UDim2.new(1, -162, 0.5, -19), MaxTextSize = 15, ZIndex = 22, Parent = c, OnClick = function()
			if owned then
				App.Open(if kind == "Pen" then "Pen" else "Building", id)
			elseif zLocked then
				App.Open("Expand", zone)
			else
				App.Open("Build", { Kind = kind, Id = id })
			end
		end })
		Theme.SetEnabled(b, owned or zLocked or state.Level >= def.Level)
	end
	section(scroll, "🗺", string.format("Новая земля · открыто %d из %d", expansions(state), #Config.Expansions), nextOrder())
	local ex = card(scroll, 60, nextOrder(), C.Teal)
	local nextZone = Config.Expansions[expansions(state) + 1]
	Theme.Label({ Text = if nextZone then string.format("Следующая: %s <b>%s</b> · уровень %d", nextZone.Icon, nextZone.Name, nextZone.Level) else "Вся земля открыта — отличная ферма!", Size = UDim2.new(1, -230, 1, -12), Position = UDim2.fromOffset(14, 6), TextXAlignment = Enum.TextXAlignment.Left, MaxTextSize = 16, ZIndex = 22, Parent = ex })
	Theme.Button({ Text = "🗺 Расширения", Color = C.Teal, Size = UDim2.fromOffset(190, 40), Position = UDim2.new(1, -202, 0.5, -20), MaxTextSize = 16, ZIndex = 22, Parent = ex, OnClick = function()
		App.Open("Expand")
	end })
	section(scroll, "🐾", "Загоны", nextOrder())
	for _, id in Config.PenOrder do
		buildRow("Pen", id, (Config.Pens :: any)[id], state.Pens[id] ~= nil)
	end
	section(scroll, "🏭", "Постройки", nextOrder())
	for _, id in Config.BuildingOrder do
		buildRow("Building", id, (Config.Buildings :: any)[id], state.Buildings[id] ~= nil)
	end

	section(scroll, "🌷", "Украшения", nextOrder())
	for _, d in Config.Decor do
		local owned = state.Decor[d.Id] == true
		local c = card(scroll, 54, nextOrder(), if owned then C.Green else nil)
		Theme.Label({ Text = string.format("%s <b>%s</b>", d.Icon, d.Title), Size = UDim2.new(1, -230, 1, -10), Position = UDim2.fromOffset(14, 5), TextXAlignment = Enum.TextXAlignment.Left, MaxTextSize = 16, ZIndex = 22, Parent = c })
		local text: string
		if owned then
			text = "Есть ✓"
		elseif d.Reward then
			text = "🎁 " .. d.Reward
		elseif d.Robux then
			text = "✨ В магазине"
		elseif state.Level < d.Level then
			text = string.format("🔒 ур. %d", d.Level)
		else
			text = string.format("%d 💰", d.Cost)
		end
		local b = Theme.Button({ Text = text, Color = if owned then C.Green elseif d.Reward then C.Teal elseif d.Robux then C.Purple else C.Gold, Size = UDim2.fromOffset(170, 38), Position = UDim2.new(1, -182, 0.5, -19), MaxTextSize = 15, ZIndex = 22, Parent = c, OnClick = function()
			if d.Reward then
				return
			elseif d.Robux then
				App.Open("Shop")
			elseif not owned then
				act("BuyDecor", d.Id)
			end
		end })
		Theme.SetEnabled(b, not owned and d.Reward == nil and (d.Robux ~= nil or (state.Level >= (d.Level or 1) and state.Coins >= (d.Cost or 0))))
	end

	section(scroll, "🐥", "Мини-игра «Сбежавшие цыплята»", nextOrder())
	local mg = card(scroll, 60, nextOrder())
	Theme.Label({ Text = string.format("Поймайте %d цыплят за %d с: по %d 💰 за каждого.", Config.MiniGame.Chicks, Config.MiniGame.Duration, Config.MiniGame.CoinsPerChick), TextColor3 = C.Muted, Size = UDim2.new(1, -230, 1, -12), Position = UDim2.fromOffset(14, 6), TextXAlignment = Enum.TextXAlignment.Left, MaxTextSize = 15, ZIndex = 22, Parent = mg })
	local playB = Theme.Button({ Text = "▶ Играть", Color = C.Green, Size = UDim2.fromOffset(170, 40), Position = UDim2.new(1, -182, 0.5, -20), MaxTextSize = 16, ZIndex = 22, Parent = mg, OnClick = function()
		if act("StartMiniGame") then
			w.Close()
		end
	end })
	local readyAt = state.MiniGame and state.MiniGame.ReadyAt or 0
	if readyAt > Workspace:GetServerTimeNow() then
		timer(playB :: any, readyAt, function(left)
			return if left > 0 then "Отдых " .. GameData.FormatTime(left) else "▶ Играть"
		end)
	end
end

-- =====================================================================
-- ЗАКАЗЫ
-- =====================================================================
local function renderOrders()
	local w = windows.Orders
	local state = App.State
	if not state then
		return
	end
	local scroll, nextOrder = newScroll(w)
	for slot, o in state.Orders do
		if o.NextAt > 0 then
			local c = card(scroll, 50, nextOrder())
			local l = Theme.Label({ Text = "", TextColor3 = C.Muted, Size = UDim2.new(1, -20, 1, -10), Position = UDim2.fromOffset(14, 5), TextXAlignment = Enum.TextXAlignment.Left, MaxTextSize = 15, ZIndex = 22, Parent = c })
			timer(l, o.NextAt, function(left)
				return string.format("🚚 Новый заказ приедет через %s", GameData.FormatTime(left))
			end)
		else
			local ready = hasAll(state, o.Items)
			local c = card(scroll, 92, nextOrder(), if ready then C.Green else nil)
			if slot == 1 then
				tag(c, "Tut_Order")
			end
			Theme.Label({ Text = string.format("<b>%s</b> просит:", o.Customer), Size = UDim2.new(1, -260, 0, 22), Position = UDim2.fromOffset(14, 8), TextXAlignment = Enum.TextXAlignment.Left, MaxTextSize = 16, ZIndex = 22, Parent = c })
			Theme.Label({ Text = needText(state, o.Items), Size = UDim2.new(1, -260, 0, 26), Position = UDim2.fromOffset(14, 34), TextXAlignment = Enum.TextXAlignment.Left, MaxTextSize = 18, ZIndex = 22, Parent = c })
			Theme.Label({ Text = string.format("Награда: <b>%d 💰</b>  <b>%d ⭐</b>", o.Coins, o.Xp), TextColor3 = C.Gold, Size = UDim2.new(1, -260, 0, 20), Position = UDim2.fromOffset(14, 64), TextXAlignment = Enum.TextXAlignment.Left, MaxTextSize = 14, ZIndex = 22, Parent = c })
			local d = Theme.Button({ Text = "🚚 Отправить", Color = C.Green, Size = UDim2.fromOffset(150, 40), Position = UDim2.new(1, -240, 0.5, -20), MaxTextSize = 16, ZIndex = 22, Parent = c, OnClick = function()
				act("DeliverOrder", slot)
			end })
			Theme.SetEnabled(d, ready)
			Theme.Button({ Text = "🗑", Color = C.Red, Size = UDim2.fromOffset(70, 40), Position = UDim2.new(1, -80, 0.5, -20), MaxTextSize = 18, ZIndex = 22, Parent = c, Tooltip = "Отказаться от заказа: новый появится позже", OnClick = function()
				act("DiscardOrder", slot)
			end })
		end
	end
	hint(scroll, "Чем выше уровень, тем больше мест на доске и дороже заказы. Не подходит заказ — отклоните его.", nextOrder())
end

-- =====================================================================
-- ЛАВКА (своя)
-- =====================================================================
local stallForm = { Item = nil :: string?, Qty = 1, Price = 0 }

local function renderStall(arg: any?)
	local w = windows.Stall
	local state = App.State
	if not state then
		return
	end
	if type(arg) == "table" and arg.Item then
		stallForm.Item = arg.Item
		stallForm.Qty = 1
		stallForm.Price = 0
	end
	local scroll, nextOrder = newScroll(w)
	w.Title.Text = string.format("Моя лавка · %d/%d", #state.Stall, state.StallSlots)
	for _, l in state.Stall do
		local c = card(scroll, 56, nextOrder(), C.Gold)
		Theme.Label({ Text = string.format("%s <b>×%d</b> за <b>%d 💰</b>", GameData.ItemLabel(l.Item), l.Qty, l.Price), Size = UDim2.new(1, -200, 1, -10), Position = UDim2.fromOffset(14, 5), TextXAlignment = Enum.TextXAlignment.Left, MaxTextSize = 17, ZIndex = 22, Parent = c })
		Theme.Button({ Text = "Снять", Color = C.PanelLight, Size = UDim2.fromOffset(120, 38), Position = UDim2.new(1, -132, 0.5, -19), MaxTextSize = 15, ZIndex = 22, Parent = c, OnClick = function()
			act("CancelListing", l.Id)
		end })
	end
	if #state.Stall >= state.StallSlots then
		hint(scroll, "Все места заняты. Дождитесь покупателей или снимите товар.", nextOrder())
	else
		section(scroll, "🏷", "Выставить товар", nextOrder())
		local ids = {}
		for _, id in Config.ItemOrder do
			if count(state, id) > 0 then
				table.insert(ids, id)
			end
		end
		if #ids == 0 then
			hint(scroll, "В амбаре нет товаров.", nextOrder())
		else
			local g = grid(scroll, nextOrder(), Vector2.new(84, 92), math.ceil(#ids / 7))
			for i, id in ids do
				itemTile(g, id, count(state, id), i, function()
					stallForm.Item = id
					stallForm.Qty = 1
					stallForm.Price = 0
					renderStall()
				end, stallForm.Item == id)
			end
			local sel = stallForm.Item
			if sel and count(state, sel) > 0 then
				local item = GameData.Item(sel)
				stallForm.Qty = math.clamp(stallForm.Qty, 1, math.min(Config.Stall.MaxQty, count(state, sel)))
				local maxPrice = math.max(1, item.Value * stallForm.Qty * Config.Stall.MaxPriceMultiplier)
				if stallForm.Price <= 0 then
					stallForm.Price = item.Value * stallForm.Qty
				end
				stallForm.Price = math.clamp(stallForm.Price, 1, maxPrice)
				local f = card(scroll, 130, nextOrder(), C.Gold)
				local function stepper(y: number, caption: string, value: string, minus: () -> (), plus: () -> ())
					Theme.Label({ Text = caption, Size = UDim2.fromOffset(120, 36), Position = UDim2.fromOffset(14, y), TextXAlignment = Enum.TextXAlignment.Left, MaxTextSize = 16, ZIndex = 22, Parent = f })
					Theme.Button({ Text = "−", Color = C.PanelLight, Size = UDim2.fromOffset(44, 36), Position = UDim2.fromOffset(130, y), MaxTextSize = 20, ZIndex = 22, Parent = f, OnClick = minus })
					Theme.Label({ Text = "<b>" .. value .. "</b>", Size = UDim2.fromOffset(110, 36), Position = UDim2.fromOffset(178, y), MaxTextSize = 18, ZIndex = 22, Parent = f })
					Theme.Button({ Text = "+", Color = C.PanelLight, Size = UDim2.fromOffset(44, 36), Position = UDim2.fromOffset(292, y), MaxTextSize = 20, ZIndex = 22, Parent = f, OnClick = plus })
				end
				stepper(12, item.Icon .. " Количество", tostring(stallForm.Qty), function()
					stallForm.Qty -= 1
					stallForm.Price = 0
					renderStall()
				end, function()
					stallForm.Qty += 1
					stallForm.Price = 0
					renderStall()
				end)
				local stepSize = math.max(1, math.floor(item.Value * stallForm.Qty / 5))
				stepper(56, "💰 Цена", tostring(stallForm.Price), function()
					stallForm.Price -= stepSize
					renderStall()
				end, function()
					stallForm.Price += stepSize
					renderStall()
				end)
				Theme.Label({ Text = string.format("Ценность: %d 💰. Соседи-покупатели берут товар по цене до %d 💰.", item.Value * stallForm.Qty, math.floor(item.Value * stallForm.Qty * Config.Stall.NpcMaxMultiplier)), TextColor3 = C.Muted, Size = UDim2.new(1, -24, 0, 20), Position = UDim2.fromOffset(14, 100), TextXAlignment = Enum.TextXAlignment.Left, MaxTextSize = 13, ZIndex = 22, Parent = f })
				Theme.Button({ Text = "🏷 Выставить", Color = C.Green, Size = UDim2.fromOffset(170, 50), Position = UDim2.new(1, -182, 0, 14), MaxTextSize = 17, ZIndex = 22, Parent = f, OnClick = function()
					if act("ListItem", { Item = sel, Qty = stallForm.Qty, Price = stallForm.Price }) then
						stallForm.Item = nil
					end
				end })
			end
		end
	end
	local row = Theme.New("Frame", { BackgroundTransparency = 1, Size = UDim2.new(1, -8, 0, 46), LayoutOrder = nextOrder(), ZIndex = 21, Parent = scroll })
	Theme.Button({ Text = "🛒 Рынок: товары соседей", Color = C.Teal, Size = UDim2.fromOffset(300, 44), ZIndex = 22, Parent = row, OnClick = function()
		App.Open("Market")
	end })
	hint(scroll, "Торговля идёт только за игровые монеты. Если товар долго не покупают, его может забрать сосед-покупатель — при честной цене.", nextOrder(), 48)
end

-- =====================================================================
-- РЫНОК (товары всех игроков на сервере)
-- =====================================================================
local function renderMarket(arg: any?)
	local w = windows.Market
	local state = App.State
	if not state then
		return
	end
	local seller = if type(arg) == "number" then arg else nil
	local scroll, nextOrder = newScroll(w)
	Theme.Label({ Text = "Загрузка…", TextColor3 = C.Muted, Size = UDim2.new(1, -8, 0, 30), LayoutOrder = nextOrder(), ZIndex = 22, Parent = scroll })
	task.spawn(function()
		local ok, _, list = App.Action("GetMarket")
		if not ok or not w.IsOpen() then
			return
		end
		scroll, nextOrder = newScroll(w)
		local shown = 0
		for _, l in list or {} do
			if not l.Mine and (seller == nil or l.Seller == seller) then
				shown += 1
				local c = card(scroll, 58, nextOrder())
				Theme.Label({ Text = string.format("%s <b>×%d</b> · %d 💰", GameData.ItemLabel(l.Item), l.Qty, l.Price), Size = UDim2.new(1, -300, 0, 24), Position = UDim2.fromOffset(14, 6), TextXAlignment = Enum.TextXAlignment.Left, MaxTextSize = 17, ZIndex = 22, Parent = c })
				Theme.Label({ Text = "Продавец: " .. l.SellerName, TextColor3 = C.Muted, Size = UDim2.new(1, -300, 0, 18), Position = UDim2.fromOffset(14, 32), TextXAlignment = Enum.TextXAlignment.Left, MaxTextSize = 13, ZIndex = 22, Parent = c })
				local b = Theme.Button({ Text = "Купить", Color = C.Gold, Size = UDim2.fromOffset(130, 38), Position = UDim2.new(1, -280, 0.5, -19), MaxTextSize = 15, ZIndex = 22, Parent = c, OnClick = function()
					if act("BuyListing", { Seller = l.Seller, Id = l.Id }) then
						renderMarket(arg)
					end
				end })
				Theme.SetEnabled(b, state.Coins >= l.Price)
				Theme.Button({ Text = "🚶 В гости", Color = C.PanelLight, Size = UDim2.fromOffset(130, 38), Position = UDim2.new(1, -142, 0.5, -19), MaxTextSize = 15, ZIndex = 22, Parent = c, OnClick = function()
					if act("Visit", l.Seller) then
						w.Close()
					end
				end })
			end
		end
		if shown == 0 then
			hint(scroll, "Сейчас соседи ничего не продают. Загляните позже или пригласите друзей!", nextOrder())
		end
	end)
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
	local scroll, nextOrder = newScroll(w)
	local boostLeft = (state.BoostUntil or 0) - Workspace:GetServerTimeNow()
	if boostLeft > 0 then
		local b = card(scroll, 44, nextOrder(), C.Gold)
		local l = Theme.Label({ Text = "", Size = UDim2.new(1, -20, 1, -8), Position = UDim2.fromOffset(10, 4), MaxTextSize = 16, ZIndex = 22, Parent = b })
		timer(l, state.BoostUntil, function(left)
			return string.format("⚡ Ускоритель работает ещё %s", GameData.FormatTime(left))
		end)
	end
	local lastKind = ""
	for _, item in Config.ShopItems do
		if item.Kind ~= lastKind then
			lastKind = item.Kind
			section(scroll, if item.Kind == "Pass" then "👑" else "✨", if item.Kind == "Pass" then "Пропуска (навсегда)" else "Товары", nextOrder())
		end
		local isPass = item.Kind == "Pass"
		local id = (if isPass then state.GamePasses[item.Key] else state.DevProducts[item.Key]) or 0
		local owned = isPass and state.Owns[item.Key] == true
		local c = card(scroll, 76, nextOrder(), if owned then C.Green else nil)
		Theme.IconBadge(c, item.Icon, 50, if isPass then C.Gold else C.Purple, { Position = UDim2.fromOffset(12, 13), ZIndex = 22 })
		Theme.Label({ Text = "<b>" .. item.Title .. "</b>", TextColor3 = C.Gold, Size = UDim2.new(1, -270, 0, 24), Position = UDim2.fromOffset(74, 10), TextXAlignment = Enum.TextXAlignment.Left, MaxTextSize = 18, ZIndex = 22, Parent = c })
		Theme.Label({ Text = item.Desc, TextColor3 = C.Muted, Size = UDim2.new(1, -270, 0, 32), Position = UDim2.fromOffset(74, 36), TextXAlignment = Enum.TextXAlignment.Left, TextYAlignment = Enum.TextYAlignment.Top, MaxTextSize = 14, ZIndex = 22, Parent = c })
		local label: string
		if owned and not (state.IsStudio and id == 0) then
			label = "Есть ✓"
		elseif id > 0 then
			label = "Купить"
		elseif state.IsStudio then
			label = if isPass then (if owned then "Выкл (Studio)" else "Вкл (Studio)") else "Тест (Studio)"
		else
			label = "Скоро"
		end
		local b = Theme.Button({ Text = label, Color = if owned then C.Green else C.Gold, TextColor3 = if owned then C.Text else C.Bg, Size = UDim2.fromOffset(170, 42), Position = UDim2.new(1, -182, 0.5, -21), MaxTextSize = 16, ZIndex = 22, Parent = c, OnClick = function()
			if owned and not (state.IsStudio and id == 0) then
				return
			end
			buyProduct(item.Key)
		end })
		if (owned and not (state.IsStudio and id == 0)) or (id == 0 and not state.IsStudio) then
			Theme.SetEnabled(b, false)
		end
	end
	hint(scroll, "Покупки ускоряют и украшают ферму. Игровые монеты за Robux не продаются — их зарабатывают заказами, урожаем и лавкой.", nextOrder(), 48)
end

-- =====================================================================
-- ТРАНСПОРТ
-- =====================================================================
local function renderTransport()
	local w = windows.Transport
	local state = App.State
	if not state then
		return
	end
	local scroll, nextOrder = newScroll(w)
	section(scroll, "🚜", "Ваш транспорт", nextOrder())
	for _, v in Config.Vehicles do
		local id = state.GamePasses[v.Pass] or 0
		local owned = state.Owns[v.Pass] == true
		local riding = state.Vehicle == v.Id
		local c = card(scroll, 76, nextOrder(), if riding then C.Green else nil)
		Theme.IconBadge(c, v.Icon, 50, if owned then C.Green else C.Gold, { Position = UDim2.fromOffset(12, 13), ZIndex = 22 })
		Theme.Label({ Text = "<b>" .. v.Title .. "</b>", TextColor3 = C.Gold, Size = UDim2.new(1, -270, 0, 24), Position = UDim2.fromOffset(74, 10), TextXAlignment = Enum.TextXAlignment.Left, MaxTextSize = 18, ZIndex = 22, Parent = c })
		Theme.Label({ Text = v.Desc, TextColor3 = C.Muted, Size = UDim2.new(1, -270, 0, 32), Position = UDim2.fromOffset(74, 36), TextXAlignment = Enum.TextXAlignment.Left, TextYAlignment = Enum.TextYAlignment.Top, MaxTextSize = 14, ZIndex = 22, Parent = c })
		local label: string
		local color = C.Gold
		if riding then
			label, color = "Слезть", C.Red
		elseif owned then
			label, color = "Сесть", C.Green
		elseif id > 0 then
			label = "Купить"
		elseif state.IsStudio then
			label = "Вкл (Studio)"
		else
			label = "Скоро"
		end
		local b = Theme.Button({ Text = label, Color = color, TextColor3 = if color == C.Gold then C.Bg else C.Text, Size = UDim2.fromOffset(170, 42), Position = UDim2.new(1, -182, 0.5, -21), MaxTextSize = 16, ZIndex = 22, Parent = c, OnClick = function()
			if riding then
				act("Ride", "")
			elseif owned then
				act("Ride", v.Id)
			else
				buyProduct(v.Pass)
			end
		end })
		if not owned and id == 0 and not state.IsStudio then
			Theme.SetEnabled(b, false)
		end
	end
	hint(scroll, "Транспорт покупается один раз и остаётся навсегда. Трактор собирает созревший урожай, когда вы проезжаете рядом с грядками.", nextOrder(), 48)
end

-- =====================================================================
-- НАГРАДЫ
-- =====================================================================
local function rewardText(r: any): string
	local parts = { string.format("💰 %d", r.Coins or 0) }
	if r.Fertilizer then
		table.insert(parts, string.format("🌱 %d", r.Fertilizer))
	end
	if r.Items then
		table.insert(parts, GameData.FormatItems(r.Items))
	end
	return table.concat(parts, "\n")
end

local function renderRewards()
	local w = windows.Rewards
	local state = App.State
	if not state or not state.Rewards then
		return
	end
	local rw = state.Rewards
	local scroll, nextOrder = newScroll(w)

	section(scroll, "🎁", string.format("Подарок за вход · серия %d дн.", rw.Streak or 0), nextOrder())
	local row = Theme.New("Frame", { BackgroundTransparency = 1, Size = UDim2.new(1, -8, 0, 96), LayoutOrder = nextOrder(), ZIndex = 21, Parent = scroll })
	Theme.New("UIGridLayout", { CellSize = UDim2.new(1 / 7, -6, 1, 0), CellPadding = UDim2.fromOffset(7, 0), SortOrder = Enum.SortOrder.LayoutOrder, Parent = row })
	for i, r in Config.Daily.Rewards do
		local current = i == rw.DailyIndex
		local done = i < rw.DailyIndex or (current and not rw.DailyCanClaim)
		local f = Theme.New("Frame", { BackgroundColor3 = current and Color3.fromRGB(90, 70, 30) or C.Panel, LayoutOrder = i, ZIndex = 21, Parent = row })
		Theme.Corner(f, 10)
		Theme.Stroke(f, current and C.Gold or C.Stroke, current and 2.5 or 1.5, current and 0 or 0.5)
		Theme.Label({ Text = "День " .. i, Font = Theme.FontBold, TextColor3 = current and C.Gold or C.Muted, Size = UDim2.new(1, -6, 0, 18), Position = UDim2.fromOffset(3, 6), MaxTextSize = 13, ZIndex = 22, Parent = f })
		Theme.Label({ Text = done and "✔" or rewardText(r), Font = Theme.FontBold, TextColor3 = done and C.Green or C.Text, Size = UDim2.new(1, -6, 1, -30), Position = UDim2.fromOffset(3, 26), MaxTextSize = 14, ZIndex = 22, Parent = f })
	end
	local claimRow = Theme.New("Frame", { BackgroundTransparency = 1, Size = UDim2.new(1, -8, 0, 46), LayoutOrder = nextOrder(), ZIndex = 21, Parent = scroll })
	local claim = Theme.Button({ Text = rw.DailyCanClaim and "🎁 Забрать подарок" or "Получено сегодня ✓", Color = rw.DailyCanClaim and C.Gold or C.Green, TextColor3 = rw.DailyCanClaim and C.Bg or C.Text, Size = UDim2.fromOffset(260, 44), ZIndex = 22, Parent = claimRow, OnClick = function()
		if rw.DailyCanClaim then
			act("ClaimDaily")
		end
	end })
	Theme.SetEnabled(claim, rw.DailyCanClaim)
	local dayLabel = Theme.Label({ Text = "", TextColor3 = C.Muted, Size = UDim2.new(1, -280, 1, 0), Position = UDim2.fromOffset(276, 0), TextXAlignment = Enum.TextXAlignment.Left, MaxTextSize = 14, ZIndex = 22, Parent = claimRow })
	timer(dayLabel, rw.NextDayAt, function(left)
		return "Новый день через " .. GameData.FormatTime(left)
	end)

	section(scroll, "📜", "Задания дня", nextOrder())
	for _, q in rw.Quests do
		local doneQ = q.Progress >= q.Goal
		local c = card(scroll, 66, nextOrder(), q.Claimed and C.Green or (doneQ and C.Gold or nil))
		Theme.Label({ Text = "<b>" .. q.Title .. "</b>", Size = UDim2.new(1, -240, 0, 22), Position = UDim2.fromOffset(14, 8), TextXAlignment = Enum.TextXAlignment.Left, MaxTextSize = 16, ZIndex = 22, Parent = c })
		local barBg = Theme.New("Frame", { Size = UDim2.new(1, -250, 0, 12), Position = UDim2.fromOffset(14, 40), BackgroundColor3 = Color3.fromRGB(16, 13, 24), ZIndex = 22, Parent = c })
		Theme.Corner(barBg, 6)
		local fill = Theme.New("Frame", { Size = UDim2.fromScale(math.clamp(q.Progress / math.max(1, q.Goal), 0.03, 1), 1), BackgroundColor3 = doneQ and C.Green or C.Teal, ZIndex = 23, Parent = barBg })
		Theme.Corner(fill, 6)
		Theme.Label({ Text = string.format("%d/%d", math.min(q.Progress, q.Goal), q.Goal), TextColor3 = C.Muted, Size = UDim2.fromOffset(50, 18), Position = UDim2.new(1, -232, 0, 37), MaxTextSize = 13, ZIndex = 22, Parent = c })
		local text = if q.Claimed then "Получено ✓" elseif doneQ then string.format("Забрать 💰 %d", q.Coins) else string.format("💰 %d", q.Coins)
		local b = Theme.Button({ Text = text, Color = (q.Claimed or doneQ) and C.Green or C.PanelLight, Size = UDim2.fromOffset(170, 40), Position = UDim2.new(1, -182, 0.5, -20), ZIndex = 22, Parent = c, OnClick = function()
			if doneQ and not q.Claimed then
				act("ClaimQuest", q.Id)
			end
		end })
		Theme.SetEnabled(b, doneQ and not q.Claimed)
	end
	hint(scroll, "Новые задания и подарок — каждый день. Пропустите день — серия начнётся сначала.", nextOrder(), 40)
end

-- =====================================================================
-- СОСЕДИ И РЕЙТИНГ
-- =====================================================================
local socialTab = "Neighbors"

local function renderSocial()
	local w = windows.Social
	if not App.State then
		return
	end
	local scroll, nextOrder = newScroll(w)
	local tabs = Theme.New("Frame", { BackgroundTransparency = 1, Size = UDim2.new(1, -8, 0, 44), LayoutOrder = nextOrder(), ZIndex = 21, Parent = scroll })
	Theme.List(tabs, 8, true)
	for _, t in { { "Neighbors", "🏡 Соседи" }, { "Friends", "👫 Друзья" }, { "Guests", "👋 Гости" }, { "TopXp", "🏆 Фермеры" }, { "TopLikes", "❤ Уютные" } } do
		Theme.Button({ Text = t[2], Color = if socialTab == t[1] then C.Gold else C.PanelLight, TextColor3 = if socialTab == t[1] then C.Bg else C.Text, Size = UDim2.fromOffset(124, 40), MaxTextSize = 15, ZIndex = 22, Parent = tabs, OnClick = function()
			socialTab = t[1]
			renderSocial()
		end })
	end
	task.spawn(function()
		local ok, _, data = App.Action("GetSocial")
		if not ok or not data or not w.IsOpen() then
			return
		end
		if socialTab == "Neighbors" then
			section(scroll, "🏡", string.format("Фермы на сервере · ❤ осталось: %d · 🤝 помощь: %d", data.LikesLeft, data.HelpsLeft or 0), nextOrder())
			if #data.Neighbors == 0 then
				hint(scroll, "Вы пока одни на сервере. Пригласите друзей кнопкой 💌 — можно ходить в гости, помогать с заказами и ставить лайки!", nextOrder(), 48)
			end
			for _, n in data.Neighbors do
				local c = card(scroll, 74, nextOrder(), if n.Friend then C.Teal else nil)
				Theme.Label({ Text = string.format("%s<b>%s</b>", if n.Friend then "👫 " else "", n.Name), Size = UDim2.new(1, -520, 0, 24), Position = UDim2.fromOffset(14, 8), TextXAlignment = Enum.TextXAlignment.Left, MaxTextSize = 17, ZIndex = 22, Parent = c })
				Theme.Label({ Text = string.format("⭐ ур. %d · ❤ %d · 📋 %d%s", n.Level, n.Likes, n.Orders or 0, if n.Listings > 0 then string.format(" · 🏪 %d", n.Listings) else ""), TextColor3 = C.Muted, Size = UDim2.new(1, -520, 0, 22), Position = UDim2.fromOffset(14, 38), TextXAlignment = Enum.TextXAlignment.Left, MaxTextSize = 14, ZIndex = 22, Parent = c })
				Theme.Button({ Text = "🔄 Обмен", Color = C.Purple, Size = UDim2.fromOffset(120, 40), Position = UDim2.new(1, -500, 0.5, -20), MaxTextSize = 15, ZIndex = 22, Parent = c, Tooltip = "Предложить обмен питомцами или монетами", OnClick = function()
					act("TradeRequest", n.UserId)
				end })
				Theme.Button({ Text = "🚶 В гости", Color = C.Teal, Size = UDim2.fromOffset(120, 40), Position = UDim2.new(1, -372, 0.5, -20), MaxTextSize = 15, ZIndex = 22, Parent = c, OnClick = function()
					if act("Visit", n.UserId) then
						w.Close()
					end
				end })
				local help = Theme.Button({ Text = "🤝 Помочь", Color = C.Green, Size = UDim2.fromOffset(120, 40), Position = UDim2.new(1, -244, 0.5, -20), MaxTextSize = 15, ZIndex = 22, Parent = c, Tooltip = "Выполнить заказ соседа своими товарами: награда заказа — вам, опыт — соседу", OnClick = function()
					App.Open("Help", n.UserId)
				end })
				Theme.SetEnabled(help, (n.Orders or 0) > 0 and (data.HelpsLeft or 0) > 0)
				local like = Theme.Button({ Text = if n.Liked then "❤ Есть" else "❤ Лайк", Color = C.Red, Size = UDim2.fromOffset(120, 40), Position = UDim2.new(1, -116, 0.5, -20), MaxTextSize = 15, ZIndex = 22, Parent = c, OnClick = function()
					if act("Like", n.UserId) then
						renderSocial()
					end
				end })
				Theme.SetEnabled(like, not n.Liked and data.LikesLeft > 0)
			end
			hint(scroll, "Помогайте соседям: подойдите к их доске заказов или нажмите «Помочь». Награда заказа достаётся вам, а сосед получает опыт.", nextOrder(), 48)
		elseif socialTab == "Friends" then
			section(scroll, "👫", "Друзья в игре", nextOrder())
			local ok2, list = pcall(function()
				return Players.LocalPlayer:GetFriendsOnlineAsync(50)
			end)
			if not ok2 then
				ok2, list = pcall(function()
					return (Players.LocalPlayer :: any):GetFriendsOnline(50)
				end)
			end
			if not w.IsOpen() or socialTab ~= "Friends" then
				return
			end
			local shown = 0
			if ok2 and type(list) == "table" then
				for _, f in list do
					if f.LocationType == 4 and f.PlaceId == game.PlaceId then
						shown += 1
						local here = f.GameId == game.JobId
						local c = card(scroll, 58, nextOrder(), C.Teal)
						Theme.Label({ Text = string.format("👫 <b>%s</b> · %s", tostring(f.DisplayName or f.UserName), if here then "на этом сервере" else "на другой ферме-сервере"), Size = UDim2.new(1, -200, 1, -10), Position = UDim2.fromOffset(14, 5), TextXAlignment = Enum.TextXAlignment.Left, MaxTextSize = 16, ZIndex = 22, Parent = c })
						Theme.Button({ Text = if here then "🚶 В гости" else "➡ К другу", Color = C.Teal, Size = UDim2.fromOffset(170, 40), Position = UDim2.new(1, -182, 0.5, -20), MaxTextSize = 15, ZIndex = 22, Parent = c, OnClick = function()
							if here then
								if act("Visit", f.VisitorId) then
									w.Close()
								end
							else
								act("JoinFriend", { UserId = f.VisitorId, JobId = f.GameId })
							end
						end })
					end
				end
			end
			if shown == 0 then
				hint(scroll, "Сейчас никто из друзей не играет в Build your Farm. Позовите их кнопкой 💌 «Друзья» в меню!", nextOrder(), 48)
			end
			hint(scroll, "«К другу» переносит вас на сервер, где играет друг: там можно прийти к нему на ферму, помочь с заказами и поставить ❤.", nextOrder(), 48)
		elseif socialTab == "Guests" then
			section(scroll, "👋", "Кто заходил на вашу ферму", nextOrder())
			local visitors = data.Visitors or {}
			if #visitors == 0 then
				hint(scroll, "Пока гостей не было. Когда соседи будут заходить, помогать и ставить ❤, здесь появится запись.", nextOrder(), 48)
			end
			local now = Workspace:GetServerTimeNow()
			for _, v in visitors do
				local c = card(scroll, 44, nextOrder())
				local ago = math.max(0, now - v.At)
				local agoText = if ago < 60 then "только что" elseif ago < 3600 then string.format("%d мин назад", ago // 60) elseif ago < 86400 then string.format("%d ч назад", ago // 3600) else string.format("%d д назад", ago // 86400)
				Theme.Label({ Text = string.format("<b>%s</b> %s", v.Name, v.Text), Size = UDim2.new(1, -160, 1, -8), Position = UDim2.fromOffset(14, 4), TextXAlignment = Enum.TextXAlignment.Left, MaxTextSize = 15, ZIndex = 22, Parent = c })
				Theme.Label({ Text = agoText, TextColor3 = C.Muted, Size = UDim2.new(0, 140, 1, -8), Position = UDim2.new(1, -150, 0, 4), TextXAlignment = Enum.TextXAlignment.Right, MaxTextSize = 13, ZIndex = 22, Parent = c })
			end
		else
			local list = if socialTab == "TopXp" then data.TopXp else data.TopLikes
			local suffix = if socialTab == "TopXp" then " ⭐ опыта" else " ❤"
			if #list == 0 then
				hint(scroll, "Рейтинг обновляется раз в пару минут.", nextOrder())
			end
			local medals = { "🥇", "🥈", "🥉" }
			for i, e in list do
				local c = card(scroll, 44, nextOrder(), if i <= 3 then C.Gold else nil)
				Theme.Label({ Text = string.format("%s  <b>%s</b>", medals[i] or (i .. "."), e.Name), Size = UDim2.new(0.6, 0, 1, -8), Position = UDim2.fromOffset(14, 4), TextXAlignment = Enum.TextXAlignment.Left, MaxTextSize = 16, ZIndex = 22, Parent = c })
				Theme.Label({ Text = GameData.FormatNumber(e.Value) .. suffix, TextColor3 = C.Gold, Size = UDim2.new(0.4, -20, 1, -8), Position = UDim2.new(0.6, 0, 0, 4), TextXAlignment = Enum.TextXAlignment.Right, MaxTextSize = 16, ZIndex = 22, Parent = c })
			end
		end
	end)
end

-- =====================================================================
-- НОВАЯ ЗЕМЛЯ (расширения фермы)
-- =====================================================================
local function renderExpand(_arg: any?)
	local w = windows.Expand
	local state = App.State
	if not state then
		return
	end
	local scroll, nextOrder = newScroll(w)
	local opened = expansions(state)
	w.Title.Text = string.format("Новая земля · %d/%d", opened, #Config.Expansions)
	for i, e in Config.Expansions do
		local isOpen = i <= opened
		local isNext = i == opened + 1
		local pen = (Config.Pens :: any)[e.Pen]
		local animal = (Config.Animals :: any)[pen.Animal]
		local building = (Config.Buildings :: any)[e.Building]
		local c = card(scroll, 150, nextOrder(), if isOpen then C.Green elseif isNext then C.Gold else nil)
		Theme.IconBadge(c, e.Icon, 64, if isOpen then C.Green elseif isNext then C.Gold else C.PanelLight, { Position = UDim2.fromOffset(14, 14), ZIndex = 22 })
		Theme.Label({ Text = string.format("<b>%d. %s</b>", i, e.Name), Size = UDim2.new(1, -110, 0, 26), Position = UDim2.fromOffset(92, 10), TextXAlignment = Enum.TextXAlignment.Left, MaxTextSize = 20, ZIndex = 22, Parent = c })
		Theme.Label({ Text = e.Desc, TextColor3 = C.Muted, Size = UDim2.new(1, -110, 0, 40), Position = UDim2.fromOffset(92, 38), TextXAlignment = Enum.TextXAlignment.Left, TextYAlignment = Enum.TextYAlignment.Top, MaxTextSize = 14, ZIndex = 22, Parent = c })
		local recipes = {}
		for _, r in GameData.RecipesFor(e.Building) do
			table.insert(recipes, GameData.Item(r.Id).Icon)
		end
		Theme.Label({ Text = string.format("%s %s → %s   %s %s → %s", animal.Icon, animal.Name, GameData.ItemLabel(animal.Product), building.Icon, building.Name, table.concat(recipes, " ")), Size = UDim2.new(1, -110, 0, 20), Position = UDim2.fromOffset(92, 80), TextXAlignment = Enum.TextXAlignment.Left, MaxTextSize = 14, ZIndex = 22, Parent = c })
		local row = Theme.New("Frame", { BackgroundTransparency = 1, Size = UDim2.new(1, -106, 0, 40), Position = UDim2.fromOffset(92, 104), ZIndex = 22, Parent = c })
		Theme.List(row, 8, true)
		if isOpen then
			Theme.Button({ Text = "Открыто ✓  " .. pen.Icon .. " " .. pen.Name, Color = C.Green, Size = UDim2.fromOffset(260, 38), MaxTextSize = 15, ZIndex = 22, Parent = row, OnClick = function()
				w.Close()
				App.Open("Pen", e.Pen)
			end })
		elseif isNext then
			local free = Theme.Button({ Text = if state.Level >= e.Level then "🗺 Открыть бесплатно" else string.format("🔒 Уровень %d", e.Level), Color = C.Green, Size = UDim2.fromOffset(220, 38), MaxTextSize = 15, ZIndex = 22, Parent = row, OnClick = function()
				if act("Expand") then
					renderExpand()
				end
			end })
			Theme.SetEnabled(free, state.Level >= e.Level)
			if state.Level < e.Level then
				Theme.Button({ Text = "✨ Открыть сейчас", Color = C.Purple, Size = UDim2.fromOffset(200, 38), MaxTextSize = 15, ZIndex = 22, Parent = row, Tooltip = "Открыть зону за Robux, не дожидаясь уровня", OnClick = function()
					buyProduct("Farm_Expansion")
				end })
			end
		else
			local locked = Theme.Button({ Text = string.format("🔒 После «%s» · ур. %d", Config.Expansions[i - 1].Name, e.Level), Color = C.PanelLight, Size = UDim2.fromOffset(360, 38), MaxTextSize = 14, ZIndex = 22, Parent = row })
			Theme.SetEnabled(locked, false)
		end
	end
	hint(scroll, "Земля за задним забором фермы открывается по порядку. При открытии загон строится сам, а первое животное и корм — в подарок.", nextOrder(), 48)
end

-- =====================================================================
-- ПОМОЩЬ СОСЕДУ (его доска заказов)
-- =====================================================================
local function renderHelp(arg: any?)
	local w = windows.Help
	local state = App.State
	if not state or type(arg) ~= "number" then
		return
	end
	local scroll, nextOrder = newScroll(w)
	task.spawn(function()
		local ok, msg, data = App.Action("GetFarmOrders", arg)
		if not w.IsOpen() then
			return
		end
		if not ok or not data then
			hint(scroll, msg or "Не удалось загрузить заказы", nextOrder())
			return
		end
		w.Title.Text = "Помочь: " .. data.Name
		section(scroll, "🤝", string.format("Заказы фермы %s · помощь сегодня: %d", data.Name, data.HelpsLeft), nextOrder())
		if #data.Orders == 0 then
			hint(scroll, "Сейчас все заказы соседа выполнены. Загляните позже!", nextOrder())
		end
		for _, o in data.Orders do
			local ready = hasAll(state, o.Items)
			local c = card(scroll, 92, nextOrder(), if ready then C.Green else nil)
			Theme.Label({ Text = string.format("<b>%s</b> просит:", o.Customer), Size = UDim2.new(1, -200, 0, 22), Position = UDim2.fromOffset(14, 8), TextXAlignment = Enum.TextXAlignment.Left, MaxTextSize = 16, ZIndex = 22, Parent = c })
			Theme.Label({ Text = needText(state, o.Items), Size = UDim2.new(1, -200, 0, 26), Position = UDim2.fromOffset(14, 34), TextXAlignment = Enum.TextXAlignment.Left, MaxTextSize = 18, ZIndex = 22, Parent = c })
			Theme.Label({ Text = string.format("Вам: <b>%d 💰</b>  <b>%d ⭐</b> · соседу: опыт", o.Coins, o.Xp), TextColor3 = C.Gold, Size = UDim2.new(1, -200, 0, 20), Position = UDim2.fromOffset(14, 64), TextXAlignment = Enum.TextXAlignment.Left, MaxTextSize = 14, ZIndex = 22, Parent = c })
			local b = Theme.Button({ Text = "🤝 Помочь", Color = C.Green, Size = UDim2.fromOffset(170, 42), Position = UDim2.new(1, -182, 0.5, -21), MaxTextSize = 16, ZIndex = 22, Parent = c, OnClick = function()
				if act("HelpOrder", { UserId = arg, Slot = o.Slot }) then
					renderHelp(arg)
				end
			end })
			Theme.SetEnabled(b, ready and data.HelpsLeft > 0)
		end
		hint(scroll, "Товары берутся из вашего амбара. Награда заказа — вам, а сосед получает опыт и спасибо в журнале гостей.", nextOrder(), 48)
	end)
end

-- =====================================================================
-- СОБЫТИЯ: недельные цели и сезонная ярмарка
-- =====================================================================
local eventsTab = "Season"

local function progressBar(parent: Instance, value: number, goal: number, pos: UDim2, size: UDim2, color: Color3)
	local barBg = Theme.New("Frame", { Size = size, Position = pos, BackgroundColor3 = Color3.fromRGB(16, 13, 24), ZIndex = 22, Parent = parent })
	Theme.Corner(barBg, 6)
	local fill = Theme.New("Frame", { Size = UDim2.fromScale(math.clamp(value / math.max(1, goal), 0.03, 1), 1), BackgroundColor3 = color, ZIndex = 23, Parent = barBg })
	Theme.Corner(fill, 6)
end

local function renderEvents()
	local w = windows.Events
	local state = App.State
	if not state or not state.Rewards then
		return
	end
	local ev = state.Event
	local def = ev and GameData.EventDef(ev.Id)
	if not def then
		eventsTab = "Weekly"
	end
	local scroll, nextOrder = newScroll(w)
	w.Title.Text = if eventsTab == "Season" and def then def.Icon .. " " .. def.Name else "📅 Цели недели"
	local tabs = Theme.New("Frame", { BackgroundTransparency = 1, Size = UDim2.new(1, -8, 0, 44), LayoutOrder = nextOrder(), ZIndex = 21, Parent = scroll })
	Theme.List(tabs, 8, true)
	local tabList = { { "Weekly", "📅 Цели недели" } }
	if def then
		table.insert(tabList, 1, { "Season", def.Icon .. " " .. def.Name })
	end
	for _, t in tabList do
		Theme.Button({ Text = t[2], Color = if eventsTab == t[1] then C.Gold else C.PanelLight, TextColor3 = if eventsTab == t[1] then C.Bg else C.Text, Size = UDim2.fromOffset(230, 40), MaxTextSize = 16, ZIndex = 22, Parent = tabs, OnClick = function()
			eventsTab = t[1]
			renderEvents()
		end })
	end

	if eventsTab == "Season" and def and ev then
		local head = card(scroll, 92, nextOrder(), Color3.fromRGB(140, 200, 255))
		Theme.IconBadge(head, def.Icon, 60, Color3.fromRGB(120, 180, 240), { Position = UDim2.fromOffset(14, 16), ZIndex = 22 })
		Theme.Label({ Text = string.format("<b>%s: %d %s</b>", def.Currency, ev.Points, def.CurrencyIcon), Size = UDim2.new(1, -100, 0, 26), Position = UDim2.fromOffset(88, 10), TextXAlignment = Enum.TextXAlignment.Left, MaxTextSize = 20, ZIndex = 22, Parent = head })
		Theme.Label({ Text = def.Desc, TextColor3 = C.Muted, Size = UDim2.new(1, -100, 0, 34), Position = UDim2.fromOffset(88, 36), TextXAlignment = Enum.TextXAlignment.Left, TextYAlignment = Enum.TextYAlignment.Top, MaxTextSize = 13, ZIndex = 22, Parent = head })
		local ends = Theme.Label({ Text = "", TextColor3 = Color3.fromRGB(160, 210, 255), Size = UDim2.new(1, -100, 0, 18), Position = UDim2.fromOffset(88, 70), TextXAlignment = Enum.TextXAlignment.Left, MaxTextSize = 13, ZIndex = 22, Parent = head })
		timer(ends, ev.EndsAt, function(left)
			return "Ярмарка закончится через " .. GameData.FormatTime(left)
		end)

		section(scroll, "🎁", "Награды ярмарки", nextOrder())
		local trackGrid = grid(scroll, nextOrder(), Vector2.new(88, 110), 1)
		for i, step in def.Track do
			local got = i <= ev.Claimed
			local f = Theme.New("Frame", { BackgroundColor3 = if got then Color3.fromRGB(40, 80, 60) else C.Panel, LayoutOrder = i, ZIndex = 21, Parent = trackGrid })
			Theme.Corner(f, 10)
			Theme.Stroke(f, if got then C.Green else C.Stroke, 1.5, if got then 0 else 0.5)
			local icon = if step.Decor then (GameData.Decor(step.Decor) or {}).Icon or "🎁" elseif step.Fertilizer then "🌱" elseif step.Items then "📦" else "💰"
			Theme.Label({ Text = icon, Size = UDim2.new(1, 0, 0, 34), Position = UDim2.fromOffset(0, 6), ZIndex = 22, Parent = f })
			local label = if step.Decor then (GameData.Decor(step.Decor) or {}).Title or step.Decor elseif step.Coins then string.format("%d 💰", step.Coins) else "Подарок"
			Theme.Label({ Text = label, TextColor3 = C.Text, Size = UDim2.new(1, -6, 0, 30), Position = UDim2.fromOffset(3, 42), MaxTextSize = 12, ZIndex = 22, Parent = f })
			Theme.Label({ Text = if got then "✔" else string.format("%d %s", step.Points, def.CurrencyIcon), Font = Theme.FontBold, TextColor3 = if got then C.Green else Color3.fromRGB(160, 210, 255), Size = UDim2.new(1, -6, 0, 22), Position = UDim2.fromOffset(3, 82), MaxTextSize = 14, ZIndex = 22, Parent = f })
		end
		local nextStep = def.Track[ev.Claimed + 1]
		if nextStep then
			local pc = card(scroll, 40, nextOrder())
			progressBar(pc, ev.Points, nextStep.Points, UDim2.fromOffset(14, 14), UDim2.new(1, -150, 0, 12), Color3.fromRGB(120, 190, 255))
			Theme.Label({ Text = string.format("%d/%d %s", ev.Points, nextStep.Points, def.CurrencyIcon), TextColor3 = C.Muted, Size = UDim2.fromOffset(120, 20), Position = UDim2.new(1, -130, 0, 10), MaxTextSize = 14, ZIndex = 22, Parent = pc })
		end

		section(scroll, "🛷", "Ярмарочные заказы", nextOrder())
		for slot, o in ev.Orders do
			if o.NextAt > 0 then
				local c = card(scroll, 50, nextOrder())
				local l = Theme.Label({ Text = "", TextColor3 = C.Muted, Size = UDim2.new(1, -20, 1, -10), Position = UDim2.fromOffset(14, 5), TextXAlignment = Enum.TextXAlignment.Left, MaxTextSize = 15, ZIndex = 22, Parent = c })
				timer(l, o.NextAt, function(left)
					return string.format("🛷 Новый ярмарочный заказ через %s", GameData.FormatTime(left))
				end)
			else
				local ready = hasAll(state, o.Items)
				local c = card(scroll, 92, nextOrder(), if ready then C.Green else nil)
				Theme.Label({ Text = string.format("<b>%s</b> просит:", o.Customer), Size = UDim2.new(1, -200, 0, 22), Position = UDim2.fromOffset(14, 8), TextXAlignment = Enum.TextXAlignment.Left, MaxTextSize = 16, ZIndex = 22, Parent = c })
				Theme.Label({ Text = needText(state, o.Items), Size = UDim2.new(1, -200, 0, 26), Position = UDim2.fromOffset(14, 34), TextXAlignment = Enum.TextXAlignment.Left, MaxTextSize = 18, ZIndex = 22, Parent = c })
				Theme.Label({ Text = string.format("Награда: <b>%d %s</b>  <b>%d 💰</b>", o.Points, def.CurrencyIcon, o.Coins), TextColor3 = Color3.fromRGB(160, 210, 255), Size = UDim2.new(1, -200, 0, 20), Position = UDim2.fromOffset(14, 64), TextXAlignment = Enum.TextXAlignment.Left, MaxTextSize = 14, ZIndex = 22, Parent = c })
				local b = Theme.Button({ Text = "🛷 Отправить", Color = C.Green, Size = UDim2.fromOffset(170, 42), Position = UDim2.new(1, -182, 0.5, -21), MaxTextSize = 16, ZIndex = 22, Parent = c, OnClick = function()
					act("DeliverFair", slot)
				end })
				Theme.SetEnabled(b, ready)
			end
		end
		hint(scroll, string.format("Клюкву сажают на грядках, кексы пекут в пекарне, морс варят на сахарном заводе. Ещё %s дают обычные заказы (+%d) и помощь соседям (+%d).", def.CurrencyIcon, def.PerOrder, def.PerHelp), nextOrder(), 52)
	else
		local rw = state.Rewards
		section(scroll, "📅", "Цели недели", nextOrder())
		local wk = Theme.Label({ Text = "", TextColor3 = C.Muted, Size = UDim2.new(1, -8, 0, 20), LayoutOrder = nextOrder(), TextXAlignment = Enum.TextXAlignment.Left, MaxTextSize = 14, ZIndex = 22, Parent = scroll })
		timer(wk, rw.NextWeekAt, function(left)
			return "Новые цели через " .. GameData.FormatTime(left)
		end)
		for _, g in rw.Weekly or {} do
			local doneG = g.Progress >= g.Goal
			local c = card(scroll, 66, nextOrder(), if g.Claimed then C.Green elseif doneG then C.Gold else nil)
			Theme.Label({ Text = "<b>" .. g.Title .. "</b>", Size = UDim2.new(1, -240, 0, 22), Position = UDim2.fromOffset(14, 8), TextXAlignment = Enum.TextXAlignment.Left, MaxTextSize = 16, ZIndex = 22, Parent = c })
			progressBar(c, g.Progress, g.Goal, UDim2.fromOffset(14, 40), UDim2.new(1, -310, 0, 12), if doneG then C.Green else C.Teal)
			Theme.Label({ Text = string.format("%d/%d", math.min(g.Progress, g.Goal), g.Goal), TextColor3 = C.Muted, Size = UDim2.fromOffset(80, 18), Position = UDim2.new(1, -290, 0, 37), MaxTextSize = 13, ZIndex = 22, Parent = c })
			local text = if g.Claimed then "Получено ✓" elseif doneG then string.format("Забрать 💰 %d", g.Coins) else string.format("💰 %d  ⭐ %d", g.Coins, g.Xp)
			local b = Theme.Button({ Text = text, Color = if g.Claimed or doneG then C.Green else C.PanelLight, Size = UDim2.fromOffset(180, 40), Position = UDim2.new(1, -192, 0.5, -20), MaxTextSize = 15, ZIndex = 22, Parent = c, OnClick = function()
				if doneG and not g.Claimed then
					act("ClaimWeekly", g.Id)
				end
			end })
			Theme.SetEnabled(b, doneG and not g.Claimed)
		end
		local chest = Config.Weekly.Chest
		local cc = card(scroll, 70, nextOrder(), if rw.WeeklyChestReady then C.Gold else nil)
		Theme.IconBadge(cc, "🎁", 48, if rw.WeeklyChestReady then C.Gold else C.PanelLight, { Position = UDim2.fromOffset(12, 11), ZIndex = 22 })
		Theme.Label({ Text = string.format("<b>Сундук недели</b>: %d 💰 · 🌱 ×%d · %d ⭐", chest.Coins, chest.Fertilizer, chest.Xp), Size = UDim2.new(1, -270, 0, 24), Position = UDim2.fromOffset(72, 10), TextXAlignment = Enum.TextXAlignment.Left, MaxTextSize = 16, ZIndex = 22, Parent = cc })
		Theme.Label({ Text = "Выполните все цели недели и заберите их награды.", TextColor3 = C.Muted, Size = UDim2.new(1, -270, 0, 20), Position = UDim2.fromOffset(72, 38), TextXAlignment = Enum.TextXAlignment.Left, MaxTextSize = 13, ZIndex = 22, Parent = cc })
		local cb = Theme.Button({ Text = if rw.WeeklyChest then "Открыт ✓" else "🎁 Открыть", Color = C.Gold, TextColor3 = C.Bg, Size = UDim2.fromOffset(180, 42), Position = UDim2.new(1, -192, 0.5, -21), MaxTextSize = 16, ZIndex = 22, Parent = cc, OnClick = function()
			act("ClaimChest")
		end })
		Theme.SetEnabled(cb, rw.WeeklyChestReady == true)
	end
end

-- =====================================================================
-- ПУТЬ ФЕРМЕРА: награды уровней и дом фермера
-- =====================================================================
local function levelLine(level: number): (string, string)
	local parts = { string.format("💰 %d", Config.Levels.CoinsPerLevel * level) }
	local r = (Config.LevelRewards :: any)[level]
	if r then
		if r.Coins then
			table.insert(parts, string.format("💰 +%d", r.Coins))
		end
		if r.Fertilizer then
			table.insert(parts, string.format("🌱 ×%d", r.Fertilizer))
		end
		if r.Items then
			table.insert(parts, GameData.FormatItems(r.Items))
		end
		if r.BarnUpgrade then
			table.insert(parts, string.format("🏚 +%d мест", Config.Barn.Step * r.BarnUpgrade))
		end
		if r.Decor then
			local d = GameData.Decor(r.Decor)
			table.insert(parts, (d and d.Icon or "🎁") .. " " .. (d and d.Title or r.Decor))
		end
	end
	local unlocks = {}
	for _, e in Config.Expansions do
		if e.Level == level then
			table.insert(unlocks, "новая земля " .. e.Icon .. " " .. e.Name)
		end
	end
	for i, h in Config.Farmhouse do
		if i > 1 and h.Level == level then
			table.insert(unlocks, "🏡 " .. h.Name)
		end
	end
	for _, c in Config.Crops do
		if c.Level == level and c.Level > 1 and not c.Event then
			table.insert(unlocks, GameData.ItemLabel(c.Id))
		end
	end
	for _, id in Config.BuildingOrder do
		local b = (Config.Buildings :: any)[id]
		if b.Level == level and b.Level > 1 then
			table.insert(unlocks, b.Icon .. " " .. b.Name)
		end
	end
	return table.concat(parts, "  "), table.concat(unlocks, ", ")
end

local function renderLevels()
	local w = windows.Levels
	local state = App.State
	if not state then
		return
	end
	local scroll, nextOrder = newScroll(w)
	local tier, house = GameData.FarmhouseTier(state.Level)
	local head = card(scroll, 84, nextOrder(), C.Gold)
	Theme.IconBadge(head, "🏡", 60, C.Gold, { Position = UDim2.fromOffset(14, 12), ZIndex = 22 })
	Theme.Label({ Text = string.format("<b>Уровень %d</b> · %s", state.Level, house.Name), Size = UDim2.new(1, -100, 0, 26), Position = UDim2.fromOffset(88, 10), TextXAlignment = Enum.TextXAlignment.Left, MaxTextSize = 20, ZIndex = 22, Parent = head })
	local nextHouse = Config.Farmhouse[tier + 1]
	Theme.Label({ Text = if nextHouse then string.format("Дом фермера растёт с уровнем. Следующий: «%s» на уровне %d.", nextHouse.Name, nextHouse.Level) else "У вас самый красивый дом в долине!", TextColor3 = C.Muted, Size = UDim2.new(1, -100, 0, 20), Position = UDim2.fromOffset(88, 38), TextXAlignment = Enum.TextXAlignment.Left, MaxTextSize = 14, ZIndex = 22, Parent = head })
	progressBar(head, state.Xp, state.XpNeed, UDim2.fromOffset(88, 62), UDim2.new(1, -110, 0, 10), C.Gold)
	section(scroll, "⭐", "Награды за уровни", nextOrder())
	for level = math.max(2, state.Level - 1), Config.Levels.Max do
		local got = level <= state.Level
		local rewards, unlocks = levelLine(level)
		local special = (Config.LevelRewards :: any)[level] ~= nil or unlocks ~= ""
		local c = card(scroll, if unlocks ~= "" then 64 else 44, nextOrder(), if got then C.Green elseif special then C.Gold else nil)
		Theme.Label({ Text = string.format("<b>%s Ур. %d</b>", if got then "✔" else "⭐", level), Size = UDim2.fromOffset(110, 24), Position = UDim2.fromOffset(14, 10), TextXAlignment = Enum.TextXAlignment.Left, MaxTextSize = 16, ZIndex = 22, Parent = c })
		Theme.Label({ Text = rewards, Size = UDim2.new(1, -140, 0, 24), Position = UDim2.fromOffset(128, 10), TextXAlignment = Enum.TextXAlignment.Left, MaxTextSize = 15, ZIndex = 22, Parent = c })
		if unlocks ~= "" then
			Theme.Label({ Text = "Открывается: " .. unlocks, TextColor3 = C.Teal, Size = UDim2.new(1, -140, 0, 20), Position = UDim2.fromOffset(128, 36), TextXAlignment = Enum.TextXAlignment.Left, MaxTextSize = 13, ZIndex = 22, Parent = c })
		end
	end
end

-- =====================================================================
-- ОТЛАДКА (Studio)
-- =====================================================================
local function buildDebugPanel(gui: ScreenGui)
	local panel = Theme.New("Frame", {
		Name = "DebugPanel",
		AnchorPoint = Vector2.new(1, 1),
		Position = UDim2.new(1, -10, 1, -10),
		Size = UDim2.fromOffset(220, 38),
		BackgroundColor3 = C.Bg,
		BackgroundTransparency = 0.1,
		ClipsDescendants = true,
		ZIndex = 45,
		Parent = gui,
	})
	Theme.Corner(panel, 10)
	Theme.Stroke(panel, C.Purple, 2)
	local defs: { any } = {
		{ "+5000 монет и товары", "DebugCoins" },
		{ "Новый уровень", "DebugXp" },
		{ "+5 уровней", "DebugXp", 5 },
		{ "Быстрое время ×10 (вкл/выкл)", "DebugFast" },
		{ "Завершить все таймеры", "DebugFinish" },
		{ "Ускоритель ×2", "DebugProduct", "Boost_30" },
		{ "Мешок корма", "DebugProduct", "Feed_Pack" },
		{ "Золотая курица", "DebugProduct", "Golden_Hen" },
		{ "Пропуск: VIP-фермер", "DebugTogglePass", "VIP_Farmer" },
		{ "Пропуск: Помощник", "DebugTogglePass", "Farm_Helper" },
		{ "Пропуск: Большой амбар", "DebugTogglePass", "Big_Barn" },
		{ "Транспорт: скейтборд", "DebugTogglePass", "Vehicle_Skateboard" },
		{ "Транспорт: самокат", "DebugTogglePass", "Vehicle_Scooter" },
		{ "Транспорт: трактор", "DebugTogglePass", "Vehicle_Tractor" },
		{ "Состарить яйца (протухнут)", "DebugAgeEggs" },
		{ "Голод почти 12 ч", "DebugStarve" },
		{ "Новый день (награды)", "DebugNewDay" },
		{ "Расширение фермы (тест)", "DebugProduct", "Farm_Expansion" },
		{ "Звёздное яйцо питомца (тест)", "DebugProduct", "Pet_Egg" },
		{ "Снежинки +50 и клюква", "DebugEventPoints" },
		{ "Цели недели выполнены", "DebugWeekly" },
		{ "Сбросить прогресс", "DebugReset" },
	}
	local expanded = false
	local list: ScrollingFrame
	local listHeight = math.min(#defs * 34, 440)
	-- Панель можно перетащить за заголовок (чтобы не мешала).
	local dragStart: Vector3? = nil
	local startPos = panel.Position
	local dragged = false
	local header = Theme.Button({ Text = "🛠 Тест-панель", Color = C.Purple, Size = UDim2.new(1, -8, 0, 30), Position = UDim2.fromOffset(4, 4), MaxTextSize = 15, Parent = panel, OnClick = function()
		if dragged then
			dragged = false
			return
		end
		expanded = not expanded
		panel.Size = UDim2.fromOffset(220, if expanded then 46 + listHeight else 38)
		list.Visible = expanded
	end })
	header.InputBegan:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
			dragStart = input.Position
			startPos = panel.Position
			dragged = false
		end
	end)
	UserInputService.InputChanged:Connect(function(input)
		if dragStart and (input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch) then
			local d = input.Position - dragStart
			if d.Magnitude > 6 then
				dragged = true
			end
			local s = (gui:FindFirstChildOfClass("UIScale") :: UIScale?)
			local k = if s then s.Scale else 1
			panel.Position = UDim2.new(startPos.X.Scale, startPos.X.Offset + d.X / k, startPos.Y.Scale, startPos.Y.Offset + d.Y / k)
		end
	end)
	UserInputService.InputEnded:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
			dragStart = nil
		end
	end)
	list = Theme.New("ScrollingFrame", {
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		Position = UDim2.fromOffset(4, 40),
		Size = UDim2.new(1, -8, 0, listHeight),
		CanvasSize = UDim2.fromOffset(0, #defs * 34),
		ScrollBarThickness = 4,
		ScrollingDirection = Enum.ScrollingDirection.Y,
		Visible = false,
		Parent = panel,
	})
	Theme.List(list, 4).VerticalAlignment = Enum.VerticalAlignment.Top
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
	lastArg[name] = arg
	if not w.IsOpen() then
		clear(w.Content) -- новое окно всегда открывается с начала списка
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

-- Прямоугольники открытых окон на экране (для обучения: не закрывать их карточкой).
function Windows.OpenFrames(): { Frame }
	local out = {}
	for _, w in windows do
		if w.IsOpen() then
			table.insert(out, w.Frame)
		end
	end
	return out
end

-- =====================================================================
-- ПИТОМЦЫ
-- =====================================================================
local releaseArmed: string? = nil

local function petCard(parent: Instance, order: number, pet: any, height: number): (Frame, any, any)
	local t = GameData.PetType(pet.Type)
	local r = GameData.PetRarity(pet.Rarity)
	local c = card(parent, height, order, r.Color)
	Theme.IconBadge(c, t and t.Icon or "🐾", 46, r.Color:Lerp(C.Panel, 0.55), { Position = UDim2.fromOffset(10, (height - 46) / 2), ZIndex = 22 })
	Theme.Label({ Text = string.format("<b>%s</b> · <font color=\"#%s\">%s</font>", t and t.Name or pet.Type, r.Color:ToHex(), r.Name), Size = UDim2.new(1, -300, 0, 22), Position = UDim2.fromOffset(66, 8), TextXAlignment = Enum.TextXAlignment.Left, MaxTextSize = 16, ZIndex = 22, Parent = c })
	Theme.Label({ Text = string.format("%s +%d%%", Config.Pets.BoostNames[t and t.Boost or ""] or "", math.floor(r.Boost * 100 + 0.5)), TextColor3 = C.Muted, Size = UDim2.new(1, -300, 0, 20), Position = UDim2.fromOffset(66, 32), TextXAlignment = Enum.TextXAlignment.Left, MaxTextSize = 13, ZIndex = 22, Parent = c })
	return c, t, r
end

local function renderPets()
	local w = windows.Pets
	local state = App.State
	if not state or not state.Pets then
		return
	end
	local pets = state.Pets
	local scroll, nextOrder = newScroll(w)
	local locked = state.Level < Config.Pets.Level
	-- Бусты
	section(scroll, "⚡", string.format("Бусты фермы · с собой %d из %d", #pets.Equipped, pets.Slots), nextOrder())
	local anyBoost = false
	for _, t in Config.Pets.Types do
		local b = pets.Boosts[t.Boost]
		if b and b > 0 then
			anyBoost = true
			hint(scroll, string.format("%s: <b>+%d%%</b>", Config.Pets.BoostNames[t.Boost], math.floor(b * 100 + 0.5)), nextOrder(), 34)
		end
	end
	if not anyBoost then
		hint(scroll, "Возьмите питомцев с собой — они ускоряют грядки, животных и постройки или дают больше монет и опыта за заказы. Чем выше редкость, тем сильнее буст.", nextOrder(), 48)
	end
	-- Яйца
	section(scroll, "🥚", "Яйца питомцев", nextOrder())
	for _, egg in Config.Pets.Eggs do
		local c = card(scroll, 84, nextOrder(), if egg.Product then C.Purple else C.Gold)
		Theme.IconBadge(c, egg.Icon, 50, if egg.Product then C.Purple else C.GoldDark, { Position = UDim2.fromOffset(12, 17), ZIndex = 22 })
		Theme.Label({ Text = "<b>" .. egg.Name .. "</b>", TextColor3 = C.Gold, Size = UDim2.new(1, -270, 0, 24), Position = UDim2.fromOffset(74, 8), TextXAlignment = Enum.TextXAlignment.Left, MaxTextSize = 17, ZIndex = 22, Parent = c })
		Theme.Label({ Text = "Шансы: " .. GameData.EggOdds(egg) .. ". Вид питомца — любой из пяти.", TextColor3 = C.Muted, Size = UDim2.new(1, -270, 0, 40), Position = UDim2.fromOffset(74, 34), TextXAlignment = Enum.TextXAlignment.Left, TextYAlignment = Enum.TextYAlignment.Top, MaxTextSize = 13, ZIndex = 22, Parent = c })
		local label = if egg.Product then "Купить за Robux" else string.format("%s 💰", GameData.FormatNumber(egg.Price))
		local b = Theme.Button({ Text = label, Color = if egg.Product then C.Purple else C.Gold, TextColor3 = if egg.Product then C.Text else C.Bg, Size = UDim2.fromOffset(170, 42), Position = UDim2.new(1, -182, 0.5, -21), MaxTextSize = 16, ZIndex = 22, Parent = c, OnClick = function()
			if egg.Product then
				buyProduct(egg.Product)
			else
				act("HatchEgg", egg.Id)
			end
		end })
		if locked then
			Theme.SetEnabled(b, false)
		elseif not egg.Product then
			Theme.SetEnabled(b, state.Coins >= egg.Price)
		end
	end
	if locked then
		hint(scroll, string.format("🔒 Питомцы открываются на уровне %d.", Config.Pets.Level), nextOrder(), 34)
	end
	-- Коллекция
	section(scroll, "🐾", string.format("Мои питомцы · %d из %d", #pets.List, Config.Pets.MaxOwned), nextOrder())
	if #pets.List == 0 then
		hint(scroll, "Пока никого нет. Откройте яйцо — питомец сразу побежит за вами.", nextOrder(), 34)
	end
	-- сначала взятые с собой, потом по редкости
	local list = table.clone(pets.List)
	table.sort(list, function(a, b)
		local ea, eb = table.find(pets.Equipped, a.Id) ~= nil, table.find(pets.Equipped, b.Id) ~= nil
		if ea ~= eb then
			return ea
		end
		local _, ra = GameData.PetRarity(a.Rarity)
		local _, rb = GameData.PetRarity(b.Rarity)
		if ra ~= rb then
			return ra > rb
		end
		return a.Type < b.Type
	end)
	local inTrade = state.Trade and state.Trade.Mine.Pets or {}
	for _, pet in list do
		local equipped = table.find(pets.Equipped, pet.Id) ~= nil
		local c, _, r = petCard(scroll, nextOrder(), pet, 66)
		Theme.Button({ Text = if equipped then "✔ С собой" else "Взять", Color = if equipped then C.Green else C.Teal, Size = UDim2.fromOffset(110, 40), Position = UDim2.new(1, -240, 0.5, -20), MaxTextSize = 15, ZIndex = 22, Parent = c, OnClick = function()
			act(if equipped then "UnequipPet" else "EquipPet", pet.Id, true)
		end })
		local armed = releaseArmed == pet.Id
		local rel = Theme.Button({ Text = if armed then string.format("Точно? +%d", r.Release) else "Отпустить", Color = if armed then C.Red else C.PanelLight, Size = UDim2.fromOffset(110, 40), Position = UDim2.new(1, -122, 0.5, -20), MaxTextSize = 14, ZIndex = 22, Parent = c, Tooltip = string.format("Питомец уйдёт в лес, а вы получите %d 💰", r.Release), OnClick = function()
			if releaseArmed == pet.Id then
				releaseArmed = nil
				act("ReleasePet", pet.Id)
			else
				releaseArmed = pet.Id
				renderPets()
			end
		end })
		if table.find(inTrade, pet.Id) then
			Theme.SetEnabled(rel, false)
		end
	end
	hint(scroll, "Меняться питомцами и монетами можно с другими игроками: «Соседи» → «🔄 Обмен». Обмен только внутри игры, оба игрока подтверждают.", nextOrder(), 48)
end

-- =====================================================================
-- ОБМЕН
-- =====================================================================
local function renderTrade()
	local w = windows.Trade
	local state = App.State
	local tr = state and state.Trade
	if not state or not tr then
		w.Close()
		return
	end
	w.Title.Text = "Обмен с " .. tr.Partner
	local scroll, nextOrder = newScroll(w)
	local counting = (tr.EndsAt or 0) > 0
	-- Статус
	local status = card(scroll, 56, nextOrder(), if counting then C.Green else C.Gold)
	local statusLabel = Theme.Label({ Text = "", Size = UDim2.new(1, -20, 1, -8), Position = UDim2.fromOffset(10, 4), MaxTextSize = 15, ZIndex = 22, Parent = status })
	if counting then
		timer(statusLabel, tr.EndsAt, function(left)
			return string.format("✅ Оба готовы! Обмен через %d с… Ещё можно отменить.", math.ceil(left))
		end)
	else
		statusLabel.Text = string.format("Вы: %s · %s: %s", if tr.Mine.Ready then "✔ готовы" else "выбираете", tr.Partner, if tr.Theirs.Ready then "✔ готов" else "выбирает")
	end
	-- Что я получаю
	section(scroll, "📥", string.format("Вы получите от %s", tr.Partner), nextOrder())
	if #tr.Theirs.Pets == 0 and tr.Theirs.Coins == 0 then
		hint(scroll, "Пока ничего не предложено.", nextOrder(), 34)
	end
	if tr.Theirs.Coins > 0 then
		hint(scroll, string.format("💰 <b>%s</b> монет", GameData.FormatNumber(tr.Theirs.Coins)), nextOrder(), 34)
	end
	for _, pet in tr.Theirs.Pets do
		petCard(scroll, nextOrder(), pet, 62)
	end
	-- Что я отдаю
	section(scroll, "📤", "Вы отдаёте", nextOrder())
	local coinsRow = card(scroll, 56, nextOrder())
	Theme.Label({ Text = string.format("💰 Монеты (у вас %s):", GameData.FormatNumber(state.Coins)), Size = UDim2.new(1, -220, 1, -8), Position = UDim2.fromOffset(12, 4), TextXAlignment = Enum.TextXAlignment.Left, MaxTextSize = 15, ZIndex = 22, Parent = coinsRow })
	local box = Theme.New("TextBox", {
		Text = tostring(tr.Mine.Coins),
		PlaceholderText = "0",
		ClearTextOnFocus = false,
		Font = Theme.FontBold,
		TextSize = 18,
		TextColor3 = C.Text,
		BackgroundColor3 = C.PanelLight,
		Size = UDim2.fromOffset(180, 38),
		Position = UDim2.new(1, -192, 0.5, -19),
		ZIndex = 22,
		Parent = coinsRow,
	}) :: TextBox
	Theme.Corner(box, 8)
	box.FocusLost:Connect(function()
		local n = tonumber((box.Text:gsub("%D", ""))) or 0
		if n ~= tr.Mine.Coins then
			act("TradeOffer", { Pets = tr.Mine.Pets, Coins = n }, true)
		end
	end)
	local pets = state.Pets and state.Pets.List or {}
	if #pets == 0 then
		hint(scroll, "У вас пока нет питомцев — можно предложить монеты.", nextOrder(), 34)
	end
	for _, pet in pets do
		local chosen = table.find(tr.Mine.Pets, pet.Id) ~= nil
		local c = petCard(scroll, nextOrder(), pet, 62)
		Theme.Button({ Text = if chosen then "✔ В обмене" else "+ Добавить", Color = if chosen then C.Green else C.PanelLight, Size = UDim2.fromOffset(140, 40), Position = UDim2.new(1, -152, 0.5, -20), MaxTextSize = 15, ZIndex = 22, Parent = c, OnClick = function()
			local list = table.clone(tr.Mine.Pets)
			local i = table.find(list, pet.Id)
			if i then
				table.remove(list, i)
			else
				table.insert(list, pet.Id)
			end
			act("TradeOffer", { Pets = list, Coins = tr.Mine.Coins }, true)
		end })
	end
	-- Кнопки
	local row = Theme.New("Frame", { BackgroundTransparency = 1, Size = UDim2.new(1, -8, 0, 50), LayoutOrder = nextOrder(), ZIndex = 21, Parent = scroll })
	Theme.Button({ Text = if tr.Mine.Ready then "Не готов" else "✔ Готов", Color = if tr.Mine.Ready then C.PanelLight else C.Green, Size = UDim2.new(0.5, -6, 1, -4), Position = UDim2.fromOffset(0, 2), MaxTextSize = 17, ZIndex = 22, Parent = row, OnClick = function()
		act("TradeReady", not tr.Mine.Ready, true)
	end })
	Theme.Button({ Text = "✖ Отменить обмен", Color = C.Red, Size = UDim2.new(0.5, -6, 1, -4), Position = UDim2.new(0.5, 6, 0, 2), MaxTextSize = 17, ZIndex = 22, Parent = row, OnClick = function()
		act("TradeCancel", nil, true)
	end })
	hint(scroll, "Проверьте, что получаете. Любое изменение снимает «Готов» у обоих. Меняются только питомцы и монеты внутри игры.", nextOrder(), 48)
end

function Windows.Close(name: string)
	local w = windows[name]
	if w and w.IsOpen() then
		w.Close()
	end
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

	windows.Barn = Theme.Window(container, "Barn", "Амбар", Vector2.new(720, 580), nil, "🏚")
	windows.Plant = Theme.Window(container, "Plant", "Посадка", Vector2.new(700, 600), nil, "🌱")
	windows.Pen = Theme.Window(container, "Pen", "Загон", Vector2.new(720, 600), nil, "🐾")
	windows.Building = Theme.Window(container, "Building", "Постройка", Vector2.new(720, 600), nil, "🏭")
	windows.Build = Theme.Window(container, "Build", "Стройка", Vector2.new(600, 280), nil, "🔨")
	windows.Farm = Theme.Window(container, "Farm", "Ферма", Vector2.new(700, 600), nil, "🌻")
	windows.Orders = Theme.Window(container, "Orders", "Доска заказов", Vector2.new(720, 600), nil, "📋")
	windows.Stall = Theme.Window(container, "Stall", "Моя лавка", Vector2.new(720, 600), nil, "🏪")
	windows.Market = Theme.Window(container, "Market", "Рынок соседей", Vector2.new(720, 560), nil, "🛒")
	windows.Shop = Theme.Window(container, "Shop", "Магазин", Vector2.new(680, 600), nil, "✨")
	windows.Rewards = Theme.Window(container, "Rewards", "Награды", Vector2.new(700, 560), nil, "🎁")
	windows.Social = Theme.Window(container, "Social", "Соседи и рейтинг", Vector2.new(700, 560), nil, "🏆")
	windows.Draw = Theme.Window(container, "Draw", "Роспись яйца", Vector2.new(620, 520), nil, "🎨")
	windows.Expand = Theme.Window(container, "Expand", "Новая земля", Vector2.new(720, 600), nil, "🗺")
	windows.Help = Theme.Window(container, "Help", "Помочь соседу", Vector2.new(700, 560), nil, "🤝")
	windows.Events = Theme.Window(container, "Events", "События", Vector2.new(720, 600), nil, "📅")
	windows.Levels = Theme.Window(container, "Levels", "Путь фермера", Vector2.new(700, 600), nil, "⭐")
	windows.Pets = Theme.Window(container, "Pets", "Питомцы", Vector2.new(720, 600), nil, "🐾")
	windows.Trade = Theme.Window(container, "Trade", "Обмен", Vector2.new(700, 600), nil, "🔄")
	windows.Transport = Theme.Window(container, "Transport", "Транспорт", Vector2.new(680, 470), nil, "🚜")
	windows.Trade.OnClose(function()
		if App.State and App.State.Trade then
			App.Action("TradeCancel")
		end
	end)

	renderers.Barn = function()
		renderBarn()
	end
	renderers.Plant = renderPlant
	renderers.Pen = renderPen
	renderers.Building = renderBuilding
	renderers.Build = renderBuild
	renderers.Farm = function()
		renderFarm()
	end
	renderers.Orders = function()
		renderOrders()
	end
	renderers.Stall = renderStall
	renderers.Market = renderMarket
	renderers.Shop = function()
		renderShop()
	end
	renderers.Rewards = function()
		renderRewards()
	end
	renderers.Social = function()
		renderSocial()
	end
	renderers.Draw = function()
		renderDraw()
	end
	renderers.Expand = renderExpand
	renderers.Help = renderHelp
	renderers.Events = function()
		renderEvents()
	end
	renderers.Levels = function()
		renderLevels()
	end
	renderers.Pets = function()
		renderPets()
	end
	renderers.Trade = function()
		renderTrade()
	end
	renderers.Transport = function()
		renderTransport()
	end

	task.spawn(function()
		while true do
			task.wait(0.5)
			local now = Workspace:GetServerTimeNow()
			for i = #timers, 1, -1 do
				local t = timers[i]
				if t.Label.Parent then
					t.Label.Text = t.Format(math.max(0, t.At - now))
				else
					table.remove(timers, i)
				end
			end
		end
	end)
	UserInputService.InputEnded:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
			draw.Painting = false
		end
	end)

	-- Перерисовка открытых окон при изменении состояния (кроме окон, которые сами грузят данные).
	App.OnState(function()
		timers = {}
		for name, w in windows do
			local typing = name == "Trade" and UserInputService:GetFocusedTextBox() ~= nil
			if w.IsOpen() and not typing and name ~= "Draw" and name ~= "Market" and name ~= "Social" and name ~= "Help" then
				local render = renderers[name]
				if render then
					render(lastArg[name])
				end
			end
		end
	end)

	-- Панель отладки: в Studio и у тестировщиков на живом сервере (сервер ставит атрибут Tester).
	local localPlayer = game:GetService("Players").LocalPlayer
	local debugBuilt = false
	local function tryDebug()
		if debugBuilt then
			return
		end
		if (RunService:IsStudio() and Config.Studio.DebugPanel) or localPlayer:GetAttribute("Tester") == true then
			debugBuilt = true
			buildDebugPanel(gui)
		end
	end
	tryDebug()
	localPlayer:GetAttributeChangedSignal("Tester"):Connect(tryDebug)
end

return Windows
