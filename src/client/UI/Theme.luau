--!strict
-- Визуальная тема и базовые компоненты интерфейса.
-- Единый стиль: тёмные полупрозрачные панели, золотые акценты, крупные
-- «пухлые» кнопки, иконки-эмодзи в кружках и всплывающие подсказки.

local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Sounds = require(ReplicatedStorage.Shared.Sounds)

local Theme = {}

Theme.Colors = {
	Bg = Color3.fromRGB(26, 22, 36),
	Panel = Color3.fromRGB(38, 33, 52),
	PanelLight = Color3.fromRGB(58, 50, 78),
	PanelHover = Color3.fromRGB(72, 63, 96),
	Stroke = Color3.fromRGB(120, 105, 150),
	Gold = Color3.fromRGB(255, 200, 70),
	GoldDark = Color3.fromRGB(205, 140, 35),
	Text = Color3.fromRGB(255, 250, 240),
	Muted = Color3.fromRGB(184, 176, 202),
	Hot = Color3.fromRGB(255, 128, 64),
	Cold = Color3.fromRGB(120, 180, 255),
	Green = Color3.fromRGB(70, 196, 116),
	Red = Color3.fromRGB(232, 84, 84),
	Purple = Color3.fromRGB(150, 96, 255),
	Teal = Color3.fromRGB(46, 196, 190),
	Parchment = Color3.fromRGB(246, 233, 200),
	Ink = Color3.fromRGB(70, 45, 25),
}

Theme.Font = Enum.Font.GothamMedium
Theme.FontBold = Enum.Font.GothamBold
Theme.FontBlack = Enum.Font.GothamBlack

Theme.IsTouch = UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled

function Theme.New(className: string, props: { [string]: any }?, children: { Instance }?): any
	local inst = Instance.new(className)
	if props then
		local parent = props.Parent
		for k, v in props do
			if k ~= "Parent" then
				(inst :: any)[k] = v
			end
		end
		if children then
			for _, c in children do
				c.Parent = inst
			end
		end
		if parent then
			inst.Parent = parent
		end
	end
	return inst
end

function Theme.Corner(parent: Instance, radius: number?): UICorner
	return Theme.New("UICorner", { CornerRadius = UDim.new(0, radius or 10), Parent = parent })
end

function Theme.Stroke(parent: Instance, color: Color3?, thickness: number?, transparency: number?): UIStroke
	return Theme.New("UIStroke", {
		Color = color or Theme.Colors.Gold,
		Thickness = thickness or 1.5,
		Transparency = transparency or 0,
		ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
		Parent = parent,
	})
end

function Theme.Padding(parent: Instance, px: number)
	Theme.New("UIPadding", {
		PaddingTop = UDim.new(0, px),
		PaddingBottom = UDim.new(0, px),
		PaddingLeft = UDim.new(0, px),
		PaddingRight = UDim.new(0, px),
		Parent = parent,
	})
end

function Theme.List(parent: Instance, padding: number?, horizontal: boolean?, align: Enum.HorizontalAlignment?): UIListLayout
	return Theme.New("UIListLayout", {
		Padding = UDim.new(0, padding or 6),
		FillDirection = horizontal and Enum.FillDirection.Horizontal or Enum.FillDirection.Vertical,
		HorizontalAlignment = align or Enum.HorizontalAlignment.Center,
		-- Сверху вниз: при Center длинный список в прокрутке уезжал вверх и обрезался.
		VerticalAlignment = if horizontal then Enum.VerticalAlignment.Center else Enum.VerticalAlignment.Top,
		SortOrder = Enum.SortOrder.LayoutOrder,
		Parent = parent,
	})
end

-- Вертикальный градиент «свет сверху» для панелей и кнопок.
function Theme.Gradient(parent: Instance, top: Color3?, bottom: Color3?, rotation: number?): UIGradient
	return Theme.New("UIGradient", {
		Color = ColorSequence.new(top or Color3.new(1, 1, 1), bottom or Color3.fromRGB(205, 205, 215)),
		Rotation = rotation or 90,
		Parent = parent,
	})
end

-- Тёмная стеклянная панель с мягкой обводкой.
function Theme.Panel(props: { [string]: any }): Frame
	local frame = Theme.New("Frame", {
		Name = props.Name or "Panel",
		Size = props.Size or UDim2.fromOffset(100, 100),
		Position = props.Position,
		AnchorPoint = props.AnchorPoint,
		BackgroundColor3 = props.Color or Theme.Colors.Bg,
		BackgroundTransparency = props.Transparency or 0.12,
		LayoutOrder = props.LayoutOrder or 0,
		ZIndex = props.ZIndex or 1,
		Visible = props.Visible ~= false,
		Parent = props.Parent,
	})
	Theme.Corner(frame, props.Radius or 14)
	Theme.Stroke(frame, props.StrokeColor or Theme.Colors.Stroke, props.StrokeThickness or 1.5, props.StrokeTransparency or 0.45)
	Theme.Gradient(frame, Color3.new(1, 1, 1), Color3.fromRGB(190, 185, 210))
	return frame
end

-- name — ключ из Config.Sounds (например "Sale").
function Theme.PlaySound(name: string, volume: number?)
	Sounds.Play(name, volume or 0.5)
end

function Theme.Click()
	Sounds.Play("Button", 0.4)
end

function Theme.Label(props: { [string]: any }): TextLabel
	local label = Theme.New("TextLabel", {
		BackgroundTransparency = 1,
		Font = props.Font or Theme.Font,
		TextColor3 = props.TextColor3 or Theme.Colors.Text,
		TextScaled = props.TextScaled ~= false,
		TextWrapped = true,
		RichText = true,
		Text = props.Text or "",
		Size = props.Size or UDim2.new(1, 0, 0, 24),
		Position = props.Position,
		AnchorPoint = props.AnchorPoint,
		TextXAlignment = props.TextXAlignment or Enum.TextXAlignment.Center,
		TextYAlignment = props.TextYAlignment or Enum.TextYAlignment.Center,
		LayoutOrder = props.LayoutOrder or 0,
		Name = props.Name or "Label",
		ZIndex = props.ZIndex or 1,
		Parent = props.Parent,
	})
	if props.TextSize then
		label.TextScaled = false
		label.TextSize = props.TextSize
	end
	if props.MaxTextSize then
		Theme.New("UITextSizeConstraint", { MaxTextSize = props.MaxTextSize, MinTextSize = props.MinTextSize or 1, Parent = label })
	end
	return label
end

local function darker(c: Color3, k: number): Color3
	return c:Lerp(Color3.new(0, 0, 0), k)
end
Theme.Darker = darker

-- «Пухлая» кнопка: заливка с градиентом, тёмная обводка, отклик на наведение/нажатие.
function Theme.Button(props: { [string]: any }): TextButton
	local color: Color3 = props.Color or Theme.Colors.Gold
	local textColor: Color3 = props.TextColor3 or (props.Color and Theme.Colors.Text or Theme.Colors.Bg)
	local button = Theme.New("TextButton", {
		Name = props.Name or "Button",
		AutoButtonColor = false,
		BackgroundColor3 = color,
		Font = props.Font or Theme.FontBold,
		TextColor3 = textColor,
		TextScaled = true,
		RichText = true,
		Text = props.Text or "",
		Size = props.Size or UDim2.new(1, 0, 0, 40),
		Position = props.Position,
		AnchorPoint = props.AnchorPoint,
		LayoutOrder = props.LayoutOrder or 0,
		ZIndex = props.ZIndex or 1,
		Parent = props.Parent,
	})
	button:SetAttribute("BaseColor", color)
	Theme.Corner(button, props.Radius or 10)
	Theme.New("UIPadding", {
		PaddingTop = UDim.new(0, 5),
		PaddingBottom = UDim.new(0, 5),
		PaddingLeft = UDim.new(0, 8),
		PaddingRight = UDim.new(0, 8),
		Parent = button,
	})
	Theme.New("UITextSizeConstraint", { MaxTextSize = props.MaxTextSize or 20, Parent = button })
	Theme.Gradient(button, Color3.new(1, 1, 1), Color3.fromRGB(196, 196, 206))
	Theme.New("UIStroke", {
		Color = darker(color, 0.45),
		Thickness = 2,
		Transparency = 0.15,
		ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
		Parent = button,
	})
	local scale = Theme.New("UIScale", { Parent = button })
	button.MouseEnter:Connect(function()
		TweenService:Create(scale, TweenInfo.new(0.12), { Scale = 1.04 }):Play()
	end)
	button.MouseLeave:Connect(function()
		TweenService:Create(scale, TweenInfo.new(0.12), { Scale = 1 }):Play()
	end)
	button.MouseButton1Down:Connect(function()
		TweenService:Create(scale, TweenInfo.new(0.07), { Scale = 0.94 }):Play()
	end)
	button.MouseButton1Up:Connect(function()
		TweenService:Create(scale, TweenInfo.new(0.1), { Scale = 1 }):Play()
	end)
	if props.OnClick then
		button.Activated:Connect(function()
			if button:GetAttribute("Disabled") then
				return
			end
			Theme.Click()
			props.OnClick()
		end)
	end
	if props.Tooltip then
		Theme.Tooltip(button, props.Tooltip)
	end
	return button
end

function Theme.SetEnabled(button: TextButton, enabled: boolean)
	button:SetAttribute("Disabled", not enabled)
	button.BackgroundTransparency = enabled and 0 or 0.55
	button.TextTransparency = enabled and 0 or 0.4
end

-- Круглый значок с эмодзи.
function Theme.IconBadge(parent: Instance, icon: string, size: number, color: Color3?, props: { [string]: any }?): Frame
	local p: any = props or {}
	local badge = Theme.New("Frame", {
		Name = p.Name or "Icon",
		Size = UDim2.fromOffset(size, size),
		Position = p.Position,
		AnchorPoint = p.AnchorPoint,
		BackgroundColor3 = color or Theme.Colors.PanelLight,
		LayoutOrder = p.LayoutOrder or 0,
		ZIndex = p.ZIndex or 1,
		Parent = parent,
	})
	Theme.New("UICorner", { CornerRadius = UDim.new(0.5, 0), Parent = badge })
	Theme.Gradient(badge, Color3.new(1, 1, 1), Color3.fromRGB(170, 170, 185), 120)
	Theme.New("UIStroke", { Color = darker(color or Theme.Colors.PanelLight, 0.4), Thickness = 1.5, Transparency = 0.2, Parent = badge })
	Theme.Label({
		Name = "Glyph",
		Text = icon,
		Size = UDim2.fromScale(0.72, 0.72),
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.52),
		ZIndex = (p.ZIndex or 1) + 1,
		Parent = badge,
	})
	return badge
end

-- Маленький счётчик-кружок в углу (например, количество яиц).
function Theme.CountBadge(parent: GuiObject, zIndex: number?): TextLabel
	local label = Theme.New("TextLabel", {
		Name = "CountBadge",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.new(1, -6, 0, 6),
		Size = UDim2.fromOffset(26, 26),
		BackgroundColor3 = Theme.Colors.Red,
		Font = Theme.FontBlack,
		TextColor3 = Color3.new(1, 1, 1),
		TextScaled = true,
		Text = "",
		Visible = false,
		ZIndex = (zIndex or 1) + 3,
		Parent = parent,
	})
	Theme.New("UICorner", { CornerRadius = UDim.new(0.5, 0), Parent = label })
	Theme.New("UIStroke", { Color = Color3.new(1, 1, 1), Thickness = 2, ApplyStrokeMode = Enum.ApplyStrokeMode.Border, Parent = label })
	Theme.New("UIPadding", { PaddingTop = UDim.new(0, 4), PaddingBottom = UDim.new(0, 4), PaddingLeft = UDim.new(0, 3), PaddingRight = UDim.new(0, 3), Parent = label })
	return label
end

-- =====================================================================
-- Всплывающие подсказки (tooltip). Рисуются в отдельном оверлее без
-- общего UIScale, поэтому позиция считается в экранных пикселях.
-- =====================================================================
local overlayRoot: ScreenGui? = nil
local overlayScale: UIScale? = nil
local tooltipFrame: Frame? = nil
local tooltipLabel: TextLabel? = nil
local tooltipOwner: GuiObject? = nil
local tooltipToken = 0

function Theme.SetOverlay(root: ScreenGui, scale: UIScale)
	overlayRoot = root
	overlayScale = scale
end

function Theme.GetOverlay(): (ScreenGui?, UIScale?)
	return overlayRoot, overlayScale
end

local function ensureTooltip(): (Frame?, TextLabel?)
	if tooltipFrame then
		return tooltipFrame, tooltipLabel
	end
	if not overlayRoot then
		return nil, nil
	end
	local frame = Theme.New("Frame", {
		Name = "Tooltip",
		AutomaticSize = Enum.AutomaticSize.XY,
		Size = UDim2.fromOffset(0, 0),
		BackgroundColor3 = Color3.fromRGB(18, 15, 26),
		BackgroundTransparency = 0.04,
		Visible = false,
		ZIndex = 200,
		Parent = overlayRoot,
	})
	Theme.Corner(frame, 8)
	Theme.Stroke(frame, Theme.Colors.Gold, 1.5, 0.2)
	Theme.New("UIPadding", {
		PaddingTop = UDim.new(0, 7),
		PaddingBottom = UDim.new(0, 7),
		PaddingLeft = UDim.new(0, 10),
		PaddingRight = UDim.new(0, 10),
		Parent = frame,
	})
	local label = Theme.New("TextLabel", {
		BackgroundTransparency = 1,
		AutomaticSize = Enum.AutomaticSize.XY,
		Size = UDim2.fromOffset(0, 0),
		Font = Theme.Font,
		TextSize = 15,
		TextColor3 = Theme.Colors.Text,
		TextWrapped = true,
		RichText = true,
		TextXAlignment = Enum.TextXAlignment.Left,
		ZIndex = 201,
		Parent = frame,
	})
	Theme.New("UISizeConstraint", { MaxSize = Vector2.new(280, 400), Parent = label })
	tooltipFrame = frame
	tooltipLabel = label
	return frame, label
end

function Theme.HideTooltip()
	tooltipToken += 1
	tooltipOwner = nil
	if tooltipFrame then
		tooltipFrame.Visible = false
	end
end

function Theme.ShowTooltip(owner: GuiObject, text: string, autoHide: number?)
	local frame, label = ensureTooltip()
	if not frame or not label or text == "" then
		return
	end
	tooltipToken += 1
	local token = tooltipToken
	tooltipOwner = owner
	label.Text = text
	local s = overlayScale and overlayScale.Scale or 1
	local pos = owner.AbsolutePosition
	local size = owner.AbsoluteSize
	local root = overlayRoot :: ScreenGui
	local screen = root.AbsoluteSize
	frame.Visible = true
	-- По умолчанию под элементом; если не помещается — над ним.
	task.defer(function()
		if token ~= tooltipToken then
			return
		end
		local fs = frame.AbsoluteSize
		local x = pos.X + size.X / 2 - fs.X / 2
		local y = pos.Y + size.Y + 8
		if y + fs.Y > screen.Y - 4 then
			y = pos.Y - fs.Y - 8
		end
		-- Если элемент у левого/правого края — показываем сбоку.
		if pos.X < 4 + fs.X / 2 and size.Y > size.X then
			x = pos.X + size.X + 8
			y = pos.Y + size.Y / 2 - fs.Y / 2
		end
		x = math.clamp(x, 4, math.max(4, screen.X - fs.X - 4))
		y = math.clamp(y, 4, math.max(4, screen.Y - fs.Y - 4))
		frame.Position = UDim2.fromOffset(x / s, y / s)
	end)
	if autoHide then
		task.delay(autoHide, function()
			if token == tooltipToken then
				Theme.HideTooltip()
			end
		end)
	end
	-- Элемент исчез (окно закрыли или перерисовали) — подсказку убираем, чтобы не «висела».
	task.spawn(function()
		while token == tooltipToken do
			task.wait(0.25)
			if token ~= tooltipToken then
				return
			end
			local shown = owner.Parent ~= nil and owner:IsDescendantOf(game)
			local node: Instance? = owner
			while shown and node and not node:IsA("LayerCollector") do
				if node:IsA("GuiObject") and not (node :: GuiObject).Visible then
					shown = false
				end
				node = node.Parent
			end
			if not shown then
				Theme.HideTooltip()
				return
			end
		end
	end)
end

-- Подключает подсказку к элементу. text может быть функцией (текст по состоянию).
function Theme.Tooltip(obj: GuiObject, text: string | () -> string)
	local function resolve(): string
		if type(text) == "function" then
			return text()
		end
		return text :: string
	end
	local hoverToken = 0
	obj.MouseEnter:Connect(function()
		if Theme.IsTouch then
			return
		end
		hoverToken += 1
		local my = hoverToken
		task.delay(0.35, function()
			if my == hoverToken then
				Theme.ShowTooltip(obj, resolve())
			end
		end)
	end)
	obj.MouseLeave:Connect(function()
		hoverToken += 1
		if tooltipOwner == obj then
			Theme.HideTooltip()
		end
	end)
	-- На телефоне: долгое нажатие на кнопку или касание информационной плашки.
	obj.InputBegan:Connect(function(input: InputObject)
		if input.UserInputType ~= Enum.UserInputType.Touch then
			return
		end
		if obj:IsA("GuiButton") and obj:GetAttribute("TooltipOnTap") ~= true then
			local startToken = hoverToken + 1
			hoverToken = startToken
			task.delay(0.55, function()
				if hoverToken == startToken then
					Theme.ShowTooltip(obj, resolve(), 3)
				end
			end)
		else
			Theme.ShowTooltip(obj, resolve(), 3.5)
		end
	end)
	obj.InputEnded:Connect(function(input: InputObject)
		if input.UserInputType == Enum.UserInputType.Touch and obj:IsA("GuiButton") and obj:GetAttribute("TooltipOnTap") ~= true then
			hoverToken += 1
		end
	end)
end

export type Window = {
	Frame: Frame,
	Content: Frame,
	Title: TextLabel,
	Open: () -> (),
	Close: () -> (),
	IsOpen: () -> boolean,
	OnOpen: ((() -> ()) -> ()),
	OnClose: ((() -> ()) -> ()),
}

local backdrop: Frame? = nil
local openWindows: { [Frame]: boolean } = {}

local function updateBackdrop()
	if not backdrop then
		return
	end
	local any = false
	for frame in openWindows do
		if frame.Visible then
			any = true
		end
	end
	local b = backdrop :: Frame
	if any then
		b.Visible = true
		TweenService:Create(b, TweenInfo.new(0.2), { BackgroundTransparency = 0.55 }):Play()
	else
		local t = TweenService:Create(b, TweenInfo.new(0.15), { BackgroundTransparency = 1 })
		t:Play()
		t.Completed:Once(function()
			local still = false
			for frame in openWindows do
				if frame.Visible then
					still = true
				end
			end
			if not still then
				b.Visible = false
			end
		end)
	end
end

-- Модальное окно: заголовок со значком, крестик, затемнение фона.
function Theme.Window(parent: Instance, name: string, title: string, size: Vector2, style: string?, icon: string?): Window
	local parchment = style == "parchment"
	if not backdrop then
		local b = Theme.New("TextButton", {
			Name = "Backdrop",
			Text = "",
			AutoButtonColor = false,
			BackgroundColor3 = Color3.fromRGB(8, 6, 14),
			BackgroundTransparency = 1,
			Size = UDim2.fromScale(1, 1),
			Visible = false,
			ZIndex = 19,
			Parent = parent,
		})
		b.Activated:Connect(function()
			for frame in openWindows do
				if frame.Visible then
					local closeFn = frame:FindFirstChild("CloseFn") :: BindableEvent?
					if closeFn then
						closeFn:Fire()
					end
				end
			end
		end)
		backdrop = b
	end

	local frame = Theme.New("Frame", {
		Name = name,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromOffset(size.X, size.Y),
		BackgroundColor3 = parchment and Theme.Colors.Parchment or Theme.Colors.Bg,
		BackgroundTransparency = 0.02,
		Visible = false,
		ZIndex = 20,
		Parent = parent,
	})
	Theme.Corner(frame, 18)
	Theme.Stroke(frame, parchment and Theme.Colors.GoldDark or Theme.Colors.Gold, 2.5, parchment and 0 or 0.25)
	if parchment then
		Theme.Gradient(frame, Color3.new(1, 1, 1), Color3.fromRGB(225, 210, 180))
	else
		Theme.Gradient(frame, Color3.fromRGB(255, 255, 255), Color3.fromRGB(175, 170, 195))
	end
	local scale = Theme.New("UIScale", { Parent = frame })

	local header = Theme.New("Frame", {
		Name = "Header",
		Size = UDim2.new(1, 0, 0, 56),
		BackgroundColor3 = parchment and Theme.Colors.GoldDark or Theme.Colors.PanelLight,
		ZIndex = 21,
		Parent = frame,
	})
	Theme.Corner(header, 18)
	Theme.Gradient(header, Color3.new(1, 1, 1), Color3.fromRGB(185, 180, 205))
	-- нижняя половина шапки без скругления
	local fill = Theme.New("Frame", {
		Name = "HeaderFill",
		BorderSizePixel = 0,
		Size = UDim2.new(1, 0, 0, 18),
		Position = UDim2.new(0, 0, 1, -18),
		BackgroundColor3 = header.BackgroundColor3,
		ZIndex = 21,
		Parent = header,
	})
	Theme.Gradient(fill, Color3.fromRGB(215, 212, 228), Color3.fromRGB(185, 180, 205))
	Theme.New("Frame", {
		Name = "Divider",
		BorderSizePixel = 0,
		Size = UDim2.new(1, 0, 0, 2),
		Position = UDim2.new(0, 0, 1, 0),
		BackgroundColor3 = Theme.Colors.Gold,
		BackgroundTransparency = 0.3,
		ZIndex = 22,
		Parent = header,
	})
	local titleX = 18
	if icon then
		Theme.IconBadge(header, icon, 40, parchment and Theme.Colors.Parchment or Theme.Colors.Gold, {
			Position = UDim2.fromOffset(10, 8),
			ZIndex = 22,
		})
		titleX = 60
	end
	local titleLabel = Theme.Label({
		Text = title,
		Font = Theme.FontBlack,
		TextColor3 = parchment and Theme.Colors.Parchment or Theme.Colors.Gold,
		Size = UDim2.new(1, -titleX - 60, 1, -16),
		Position = UDim2.fromOffset(titleX, 8),
		TextXAlignment = Enum.TextXAlignment.Left,
		ZIndex = 22,
		MaxTextSize = 26,
		Parent = header,
	})

	local content = Theme.New("Frame", {
		Name = "Content",
		BackgroundTransparency = 1,
		Position = UDim2.fromOffset(16, 68),
		Size = UDim2.new(1, -32, 1, -82),
		ZIndex = 21,
		Parent = frame,
	})

	-- Окно не должно выходить за экран (телефоны, маленькие окна браузера).
	local function fit()
		local s = overlayScale and overlayScale.Scale or 1
		local holder = parent :: GuiObject
		local avail = holder.AbsoluteSize / math.max(s, 0.01)
		if avail.X < 50 or avail.Y < 50 then
			return
		end
		-- Окно не залезает на верхнюю панель (сверху ~80 px) и, если хватает ширины, на меню слева.
		local top = if avail.Y > 420 then 80 else 8
		local side = if avail.X >= size.X + 440 then 220 else 8
		local w = math.min(size.X, avail.X - side * 2)
		local bottom = 24
		local h = math.min(size.Y, avail.Y - top - bottom)
		frame.Size = UDim2.fromOffset(w, h)
		frame.Position = UDim2.new(0.5, 0, 0.5, (top - bottom) / 2)
	end
	if parent:IsA("GuiObject") then
		parent:GetPropertyChangedSignal("AbsoluteSize"):Connect(fit)
	end

	local openCallbacks: { () -> () } = {}
	local closeCallbacks: { () -> () } = {}
	local function close()
		if not frame.Visible then
			return
		end
		local t = TweenService:Create(scale, TweenInfo.new(0.12, Enum.EasingStyle.Quad, Enum.EasingDirection.In), { Scale = 0.88 })
		t:Play()
		t.Completed:Wait()
		frame.Visible = false
		updateBackdrop()
		for _, cb in closeCallbacks do
			task.spawn(cb)
		end
	end
	local function open()
		for _, cb in openCallbacks do
			task.spawn(cb)
		end
		if frame.Visible then
			return
		end
		-- закрываем остальные окна того же уровня
		for _, sibling in parent:GetChildren() do
			if sibling ~= frame and sibling:IsA("Frame") and sibling:GetAttribute("IsWindow") and sibling.Visible then
				local closeFn = sibling:FindFirstChild("CloseFn") :: BindableEvent?
				if closeFn then
					closeFn:Fire()
				else
					sibling.Visible = false
				end
			end
		end
		fit()
		scale.Scale = 0.85
		frame.Visible = true
		Sounds.Play("Open", 0.3)
		updateBackdrop()
		TweenService:Create(scale, TweenInfo.new(0.22, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1 }):Play()
	end
	frame:SetAttribute("IsWindow", true)
	openWindows[frame] = true
	local closeEvent = Theme.New("BindableEvent", { Name = "CloseFn", Parent = frame }) :: BindableEvent
	closeEvent.Event:Connect(function()
		task.spawn(close)
	end)

	local closeButton = Theme.Button({
		Name = "Close",
		Text = "X",
		Color = Theme.Colors.Red,
		Size = UDim2.fromOffset(40, 40),
		Position = UDim2.new(1, -50, 0, 8),
		Radius = 20,
		ZIndex = 23,
		Parent = frame,
		OnClick = function()
			task.spawn(close)
		end,
	})
	closeButton:SetAttribute("TooltipOnTap", false)

	return {
		Frame = frame,
		Content = content,
		Title = titleLabel,
		Open = open,
		Close = function()
			task.spawn(close)
		end,
		IsOpen = function()
			return frame.Visible
		end,
		OnOpen = function(cb)
			table.insert(openCallbacks, cb)
		end,
		OnClose = function(cb)
			table.insert(closeCallbacks, cb)
		end,
	}
end

function Theme.Scroll(parent: Instance, props: { [string]: any }?): ScrollingFrame
	local p: any = props or {}
	local scroll = Theme.New("ScrollingFrame", {
		Name = p.Name or "Scroll",
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		Size = p.Size or UDim2.fromScale(1, 1),
		Position = p.Position,
		CanvasSize = UDim2.new(),
		AutomaticCanvasSize = Enum.AutomaticSize.Y,
		ScrollBarThickness = Theme.IsTouch and 8 or 6,
		ScrollBarImageColor3 = Theme.Colors.Gold,
		ScrollBarImageTransparency = 0.2,
		VerticalScrollBarInset = Enum.ScrollBarInset.ScrollBar,
		ZIndex = 21,
		Parent = parent,
	})
	Theme.New("UIPadding", {
		PaddingTop = UDim.new(0, 4),
		PaddingBottom = UDim.new(0, 8),
		PaddingLeft = UDim.new(0, 2),
		PaddingRight = UDim.new(0, 4),
		Parent = scroll,
	})
	return scroll
end

function Theme.RarityColor(rarityId: string): Color3
	local map = {
		Common = Color3.fromRGB(245, 238, 220),
		Golden = Color3.fromRGB(255, 196, 40),
		Diamond = Color3.fromRGB(110, 220, 255),
		Rainbow = Color3.fromRGB(255, 90, 200),
		Deathbed = Color3.fromRGB(70, 52, 36),
		Apex = Color3.fromRGB(255, 240, 160),
	}
	return map[rarityId] or Color3.new(1, 1, 1)
end

-- Иконка яйца (овал с градиентом и бликом).
function Theme.EggIcon(parent: Instance, rarityId: string, size: UDim2, royalty: boolean?): Frame
	local egg = Theme.New("Frame", {
		Name = "EggIcon",
		Size = size,
		BackgroundColor3 = Theme.RarityColor(rarityId),
		ZIndex = 22,
		Parent = parent,
	})
	Theme.New("UICorner", { CornerRadius = UDim.new(0.5, 0), Parent = egg })
	Theme.New("UIAspectRatioConstraint", { AspectRatio = 0.78, Parent = egg })
	if rarityId == "Rainbow" then
		Theme.New("UIGradient", {
			Color = ColorSequence.new({
				ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 80, 80)),
				ColorSequenceKeypoint.new(0.25, Color3.fromRGB(255, 220, 60)),
				ColorSequenceKeypoint.new(0.5, Color3.fromRGB(80, 230, 120)),
				ColorSequenceKeypoint.new(0.75, Color3.fromRGB(80, 160, 255)),
				ColorSequenceKeypoint.new(1, Color3.fromRGB(200, 90, 255)),
			}),
			Rotation = 45,
			Parent = egg,
		})
	else
		Theme.New("UIGradient", {
			Color = ColorSequence.new(Color3.new(1, 1, 1), Color3.fromRGB(160, 160, 170)),
			Rotation = 120,
			Parent = egg,
		})
	end
	-- блик
	local shine = Theme.New("Frame", {
		Name = "Shine",
		BackgroundColor3 = Color3.new(1, 1, 1),
		BackgroundTransparency = 0.45,
		Size = UDim2.fromScale(0.22, 0.2),
		Position = UDim2.fromScale(0.24, 0.16),
		ZIndex = 23,
		Parent = egg,
	})
	Theme.New("UICorner", { CornerRadius = UDim.new(0.5, 0), Parent = shine })
	if royalty then
		Theme.Stroke(egg, Theme.Colors.Gold, 3)
	else
		Theme.Stroke(egg, Color3.new(0, 0, 0), 1, 0.7)
	end
	return egg
end

return Theme
