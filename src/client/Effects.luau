--!strict
-- Клиентские эффекты: «дыхание» куриц, радужные яйца, вспышки, конфетти, звуки,
-- серверные анонсы (глашатай, продажи) и системные сообщения в чат.

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local StarterGui = game:GetService("StarterGui")
local TextChatService = game:GetService("TextChatService")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local Theme = require(script.Parent.UI.Theme)

local Effects = {}

local App: any = nil
local Hud: any = nil
local gui: ScreenGui
local flashFrame: Frame

function Effects.ChatMessage(text: string, color: Color3?)
	local ok = pcall(function()
		if TextChatService.ChatVersion == Enum.ChatVersion.TextChatService then
			local channels = TextChatService:FindFirstChild("TextChannels")
			local general = channels and channels:FindFirstChild("RBXGeneral")
			if general and general:IsA("TextChannel") then
				local hex = (color or Color3.fromRGB(255, 200, 60)):ToHex()
				general:DisplaySystemMessage(string.format('<font color="#%s"><b>%s</b></font>', hex, text))
			end
		else
			StarterGui:SetCore("ChatMakeSystemMessage", {
				Text = text,
				Color = color or Color3.fromRGB(255, 200, 60),
				Font = Enum.Font.GothamBold,
			})
		end
	end)
	if not ok then
		warn("[ChickenPyramid] Не удалось отправить системное сообщение в чат")
	end
end

local function flash(color: Color3, strength: number)
	flashFrame.BackgroundColor3 = color
	flashFrame.BackgroundTransparency = 1 - strength
	TweenService:Create(flashFrame, TweenInfo.new(0.8), { BackgroundTransparency = 1 }):Play()
end

local function confetti(count: number)
	local colors = { Theme.Colors.Gold, Theme.Colors.Hot, Theme.Colors.Purple, Theme.Colors.Green, Theme.Colors.Cold }
	for _ = 1, count do
		local piece = Theme.New("Frame", {
			Size = UDim2.fromOffset(math.random(6, 12), math.random(10, 18)),
			Position = UDim2.new(math.random(), 0, 0, -20),
			BackgroundColor3 = colors[math.random(1, #colors)],
			Rotation = math.random(0, 360),
			BorderSizePixel = 0,
			ZIndex = 60,
			Parent = gui,
		})
		local duration = 1.8 + math.random() * 1.6
		TweenService:Create(piece, TweenInfo.new(duration, Enum.EasingStyle.Quad, Enum.EasingDirection.In), {
			Position = UDim2.new(piece.Position.X.Scale + (math.random() - 0.5) * 0.2, 0, 1, 20),
			Rotation = piece.Rotation + math.random(-360, 360),
		}):Play()
		task.delay(duration, function()
			piece:Destroy()
		end)
	end
end

local function coinBurst(text: string)
	local label = Theme.Label({
		Text = text,
		Font = Theme.FontBlack,
		TextColor3 = Theme.Colors.Gold,
		Size = UDim2.fromOffset(400, 60),
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.55),
		MaxTextSize = 44,
		ZIndex = 61,
		Parent = gui,
	})
	local stroke = Theme.New("UIStroke", { Color = Color3.fromRGB(80, 40, 0), Thickness = 2, Parent = label })
	TweenService:Create(label, TweenInfo.new(1.6, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Position = UDim2.fromScale(0.5, 0.4), TextTransparency = 1 }):Play()
	TweenService:Create(stroke, TweenInfo.new(1.6), { Transparency = 1 }):Play()
	task.delay(1.7, function()
		label:Destroy()
	end)
end

function Effects.OnFx(kind: string, payload: any)
	if kind == "Upgrade" then
		Theme.PlaySound("TierUp", 0.8)
		flash(Theme.Colors.Purple, 0.3)
		coinBurst("Крепкая курица!")
	elseif kind == "Sale" then
		Theme.PlaySound("Sale", 0.8)
		coinBurst(string.format("+R$ %d", payload and payload.Price or 0))
		confetti(25)
	elseif kind == "EggCollected" then
		Theme.PlaySound("Collect", 0.5)
	elseif kind == "Hatch" then
		Theme.PlaySound("Hatch", 0.9)
		confetti(20)
	elseif kind == "ChickenRetired" then
		flash(Color3.fromRGB(255, 240, 200), 0.4)
		Hud.Banner("Курица ушла на покой", string.format("%s снесла %d яиц. Вылупите новую курицу из яйца!", tostring(payload and payload.Name), payload and payload.Eggs or 0), {
			Duration = 7,
			ButtonText = "Открыть рюкзак",
			OnButton = function()
				App.Open("Inventory")
			end,
		})
	end
end

function Effects.OnGlobal(kind: string, payload: any)
	local me = Players.LocalPlayer
	if kind == "Shout" then
		Theme.PlaySound("Sale", 1)
		local isMe = payload.UserId == me.UserId
		Hud.Banner("📣 Глашатай", string.format("%s приглашает всех к своему прилавку!", payload.Name), {
			Duration = 12,
			Color = Color3.fromRGB(90, 30, 80),
			ButtonText = (not isMe) and "Телепорт к прилавку" or nil,
			OnButton = (not isMe) and function()
				App.Action("TeleportToBooth", payload.UserId)
			end or nil,
		})
		Effects.ChatMessage(string.format("[Глашатай] %s приглашает к своему прилавку!", payload.Name), Color3.fromRGB(255, 120, 220))
	elseif kind == "Sale" then
		if payload.Buyer ~= me.DisplayName and payload.Seller ~= me.DisplayName then
			Hud.Toast(string.format("%s купил(а) яйцо у %s", payload.Buyer, payload.Seller), "info")
		end
	end
end

local function animateWorld()
	local startTime = os.clock()
	local phases: { [Instance]: number } = {}
	RunService.RenderStepped:Connect(function()
		local t = os.clock() - startTime
		local camera = Workspace.CurrentCamera
		local camPos = camera and camera.CFrame.Position or Vector3.zero
		for _, model in CollectionService:GetTagged("CP_Chicken") do
			if model:IsA("Model") and model:GetAttribute("Animating") then
				local home = model:GetAttribute("HomeCFrame")
				if typeof(home) == "CFrame" and (home.Position - camPos).Magnitude < 160 then
					local phase = phases[model]
					if not phase then
						phase = math.random() * math.pi * 2
						phases[model] = phase
					end
					local p = phase :: number
					local bob = math.abs(math.sin(t * 2.2 + p)) * 0.18
					local peck = math.max(0, math.sin(t * 0.9 + p * 3)) ^ 8 * 0.25
					model:PivotTo(home * CFrame.new(0, bob, 0) * CFrame.Angles(peck, math.sin(t * 0.6 + p) * 0.15, 0))
				end
			end
		end
		local hue = (t * 0.15) % 1
		for _, partInst in CollectionService:GetTagged("CP_Rainbow") do
			if partInst:IsA("BasePart") then
				partInst.Color = Color3.fromHSV(hue, 0.75, 1)
			end
		end
	end)
	CollectionService:GetInstanceRemovedSignal("CP_Chicken"):Connect(function(inst)
		phases[inst] = nil
	end)
end

-- Медленно парящие золотистые пылинки вокруг камеры (атмосфера пустыни).
local function ambientMotes()
	local holder = Instance.new("Part")
	holder.Name = "CP_AmbientMotes"
	holder.Anchored = true
	holder.CanCollide = false
	holder.CanQuery = false
	holder.CanTouch = false
	holder.Transparency = 1
	holder.Size = Vector3.new(90, 30, 90)
	holder.Parent = Workspace
	local emitter = Instance.new("ParticleEmitter")
	emitter.Texture = "rbxasset://textures/particles/sparkles_main.dds"
	emitter.Shape = Enum.ParticleEmitterShape.Box
	emitter.ShapeInOut = Enum.ParticleEmitterShapeInOut.Outward
	emitter.ShapeStyle = Enum.ParticleEmitterShapeStyle.Volume
	emitter.Rate = 14
	emitter.Lifetime = NumberRange.new(5, 8)
	emitter.Speed = NumberRange.new(0.2, 0.8)
	emitter.SpreadAngle = Vector2.new(180, 180)
	emitter.Acceleration = Vector3.new(0.4, 0.15, 0.2)
	emitter.Color = ColorSequence.new(Color3.fromRGB(255, 236, 180))
	emitter.LightEmission = 0.8
	emitter.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1),
		NumberSequenceKeypoint.new(0.3, 0.45),
		NumberSequenceKeypoint.new(0.7, 0.45),
		NumberSequenceKeypoint.new(1, 1),
	})
	emitter.Size = NumberSequence.new(0.18)
	emitter.Parent = holder
	RunService.Heartbeat:Connect(function()
		local camera = Workspace.CurrentCamera
		if camera then
			holder.CFrame = CFrame.new(camera.CFrame.Position)
		end
	end)
end

function Effects.Init(app: any, hud: any, screenGui: ScreenGui)
	App = app
	Hud = hud
	gui = screenGui
	flashFrame = Theme.New("Frame", {
		Name = "Flash",
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		ZIndex = 59,
		Active = false,
		Parent = gui,
	})
	animateWorld()
	ambientMotes()
end

return Effects
