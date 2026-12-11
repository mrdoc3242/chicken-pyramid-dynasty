--!strict
-- Визуальная тема и базовые компоненты интерфейса.

local SoundService = game:GetService("SoundService")
local TweenService = game:GetService("TweenService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)

local Theme = {}

Theme.Colors = {
	Bg = Color3.fromRGB(24, 18, 14),
	Panel = Color3.fromRGB(38, 28, 20),
	PanelLight = Color3.fromRGB(56, 42, 30),
	Gold = Color3.fromRGB(255, 196, 60),
	GoldDark = Color3.fromRGB(190, 135, 30),
	Text = Color3.fromRGB(250, 242, 228),
	Muted = Color3.fromRGB(190, 175, 155),
	Hot = Color3.fromRGB(255, 120, 40),
	Cold = Color3.fromRGB(110, 170, 255),
	Green = Color3.fromRGB(80, 200, 110),
	Red = Color3.fromRGB(230, 80, 70),
	Purple = Color3.fromRGB(170, 90, 255),
	Parchment = Color3.fromRGB(244, 230, 196),
	Ink = Color3.fromRGB(70, 45, 25),
}

Theme.Font = Enum.Font.GothamMedium
Theme.FontBold = Enum.Font.GothamBold
Theme.FontBlack = Enum.Font.GothamBlack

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
		VerticalAlignment = Enum.VerticalAlignment.Center,
		SortOrder = Enum.SortOrder.LayoutOrder,
		Parent = parent,
	})
end

local clickSound: Sound? = nil
function Theme.PlaySound(id: string, volume: number?)
	local s = Instance.new("Sound")
	s.SoundId = id
	s.Volume = volume or 0.5
	s.Parent = SoundService
	SoundService:PlayLocalSound(s)
	task.delay(4, function()
		s:Destroy()
	end)
end

function Theme.Click()
	if not clickSound then
		local s = Instance.new("Sound")
		s.SoundId = Config.Sounds.Button
		s.Volume = 0.35
		s.Parent = SoundService
		clickSound = s
	end
	SoundService:PlayLocalSound(clickSound :: Sound)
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
		Theme.New("UITextSizeConstraint", { MaxTextSize = props.MaxTextSize, Parent = label })
	end
	return label
end

function Theme.Button(props: { [string]: any }): TextButton
	local color: Color3 = props.Color or Theme.Colors.Gold
	local textColor: Color3 = props.TextColor3 or (props.Color and Theme.Colors.Text or Theme.Colors.Bg)
	local button = Theme.New("TextButton", {
		Name = props.Name or "Button",
		AutoButtonColor = false,
		BackgroundColor3 = color,
		Font = Theme.FontBold,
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
	Theme.Corner(button, props.Radius or 10)
	Theme.New("UIPadding", {
		PaddingTop = UDim.new(0, 6),
		PaddingBottom = UDim.new(0, 6),
		PaddingLeft = UDim.new(0, 8),
		PaddingRight = UDim.new(0, 8),
		Parent = button,
	})
	Theme.New("UITextSizeConstraint", { MaxTextSize = props.MaxTextSize or 20, Parent = button })
	Theme.New("UIGradient", {
		Color = ColorSequence.new(Color3.new(1, 1, 1), Color3.fromRGB(200, 200, 200)),
		Rotation = 90,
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
		TweenService:Create(scale, TweenInfo.new(0.08), { Scale = 0.95 }):Play()
	end)
	button.MouseButton1Up:Connect(function()
		TweenService:Create(scale, TweenInfo.new(0.08), { Scale = 1 }):Play()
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
	return button
end

function Theme.SetEnabled(button: TextButton, enabled: boolean)
	button:SetAttribute("Disabled", not enabled)
	button.BackgroundTransparency = enabled and 0 or 0.55
	button.TextTransparency = enabled and 0 or 0.4
end

export type Window = {
	Frame: Frame,
	Content: Frame,
	Title: TextLabel,
	Open: () -> (),
	Close: () -> (),
	IsOpen: () -> boolean,
	OnOpen: ((() -> ()) -> ()),
}

-- Модальное окно с заголовком и крестиком.
function Theme.Window(parent: Instance, name: string, title: string, size: Vector2, style: string?): Window
	local parchment = style == "parchment"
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
	Theme.New("UISizeConstraint", { MaxSize = Vector2.new(size.X, size.Y), MinSize = Vector2.new(280, 220), Parent = frame })
	Theme.Corner(frame, 16)
	Theme.Stroke(frame, parchment and Theme.Colors.GoldDark or Theme.Colors.Gold, 3)
	local scale = Theme.New("UIScale", { Parent = frame })

	local header = Theme.New("Frame", {
		Name = "Header",
		Size = UDim2.new(1, 0, 0, 50),
		BackgroundColor3 = parchment and Theme.Colors.GoldDark or Theme.Colors.PanelLight,
		ZIndex = 21,
		Parent = frame,
	})
	Theme.Corner(header, 16)
	local titleLabel = Theme.Label({
		Text = title,
		Font = Theme.FontBlack,
		TextColor3 = parchment and Theme.Colors.Parchment or Theme.Colors.Gold,
		Size = UDim2.new(1, -110, 1, -12),
		Position = UDim2.fromOffset(16, 6),
		TextXAlignment = Enum.TextXAlignment.Left,
		ZIndex = 22,
		MaxTextSize = 26,
		Parent = header,
	})

	local content = Theme.New("Frame", {
		Name = "Content",
		BackgroundTransparency = 1,
		Position = UDim2.fromOffset(14, 60),
		Size = UDim2.new(1, -28, 1, -72),
		ZIndex = 21,
		Parent = frame,
	})

	local openCallbacks: { () -> () } = {}
	local window: Window
	local function close()
		if not frame.Visible then
			return
		end
		local t = TweenService:Create(scale, TweenInfo.new(0.12, Enum.EasingStyle.Quad, Enum.EasingDirection.In), { Scale = 0.85 })
		t:Play()
		t.Completed:Wait()
		frame.Visible = false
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
			if sibling ~= frame and sibling:IsA("Frame") and sibling:GetAttribute("IsWindow") then
				sibling.Visible = false
			end
		end
		scale.Scale = 0.8
		frame.Visible = true
		TweenService:Create(scale, TweenInfo.new(0.22, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1 }):Play()
	end
	frame:SetAttribute("IsWindow", true)

	Theme.Button({
		Name = "Close",
		Text = "✕",
		Color = Theme.Colors.Red,
		Size = UDim2.fromOffset(38, 38),
		Position = UDim2.new(1, -44, 0, 6),
		ZIndex = 23,
		Parent = frame,
		OnClick = function()
			task.spawn(close)
		end,
	})

	window = {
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
	}
	return window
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
		ScrollBarThickness = 6,
		ScrollBarImageColor3 = Theme.Colors.Gold,
		ZIndex = 21,
		Parent = parent,
	})
	return scroll
end

function Theme.RarityColor(rarityId: string): Color3
	local map = {
		Common = Color3.fromRGB(245, 238, 220),
		Golden = Color3.fromRGB(255, 196, 40),
		Diamond = Color3.fromRGB(110, 220, 255),
		Rainbow = Color3.fromRGB(255, 90, 200),
		Deathbed = Color3.fromRGB(60, 45, 30),
		Apex = Color3.fromRGB(255, 240, 160),
	}
	return map[rarityId] or Color3.new(1, 1, 1)
end

-- Иконка яйца (овал с градиентом).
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
			Color = ColorSequence.new(Color3.new(1, 1, 1), Color3.fromRGB(170, 170, 170)),
			Rotation = 120,
			Parent = egg,
		})
	end
	if royalty then
		Theme.Stroke(egg, Theme.Colors.Gold, 3)
	end
	return egg
end

return Theme
