--!strict
-- Клиентские эффекты: «дыхание» животных, вспышки, конфетти, звуки,
-- уведомления о сделках на рынке и системные сообщения в чат.

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local StarterGui = game:GetService("StarterGui")
local TextChatService = game:GetService("TextChatService")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local GameData = require(ReplicatedStorage.Shared.GameData)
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
		warn("[HenHaven] Не удалось отправить системное сообщение в чат")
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

-- Урожай выпрыгивает из грядки кубиками и по дуге летит к игроку.
local function harvestFly(cropId: string, pos: Vector3)
	local character = Players.LocalPlayer.Character
	local hrp = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not hrp then
		return
	end
	local crop = GameData.Crop(cropId)
	local color: Color3 = (crop and crop.Color) or Color3.fromRGB(240, 200, 90)
	local folder = Instance.new("Folder")
	folder.Name = "HarvestFx"
	folder.Parent = Workspace
	local pieces = {}
	for gx = -1, 1 do
		for gz = -1, 1 do
			local p = Instance.new("Part")
			p.Anchored = true
			p.CanCollide = false
			p.CanQuery = false
			p.CanTouch = false
			p.Size = Vector3.new(0.6, 0.6, 0.6)
			p.Color = color
			p.Material = Enum.Material.SmoothPlastic
			p.CFrame = CFrame.new(pos + Vector3.new(gx * 2.5, 1.2, gz * 2.4))
			p.Parent = folder
			-- маленький «шип», как у кубика конструктора
			local stud = Instance.new("Part")
			stud.Anchored = true
			stud.CanCollide = false
			stud.CanQuery = false
			stud.CanTouch = false
			stud.Shape = Enum.PartType.Cylinder
			stud.Size = Vector3.new(0.12, 0.36, 0.36)
			stud.Color = color
			stud.Parent = folder
			table.insert(pieces, { Part = p, Stud = stud, From = p.Position, Delay = math.random() * 0.15, Spin = math.random() * 6 })
		end
	end
	local sparkAtt = Instance.new("Attachment")
	local anchor = Instance.new("Part")
	anchor.Anchored = true
	anchor.CanCollide = false
	anchor.CanQuery = false
	anchor.Transparency = 1
	anchor.Size = Vector3.one
	anchor.CFrame = CFrame.new(pos + Vector3.new(0, 1, 0))
	anchor.Parent = folder
	sparkAtt.Parent = anchor
	local pe = Instance.new("ParticleEmitter")
	pe.Texture = "rbxasset://textures/particles/sparkles_main.dds"
	pe.Color = ColorSequence.new(color, Color3.new(1, 1, 1))
	pe.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.6), NumberSequenceKeypoint.new(1, 0) })
	pe.Lifetime = NumberRange.new(0.4, 0.8)
	pe.Speed = NumberRange.new(6, 10)
	pe.SpreadAngle = Vector2.new(70, 70)
	pe.EmissionDirection = Enum.NormalId.Top
	pe.Acceleration = Vector3.new(0, -20, 0)
	pe.LightEmission = 0.5
	pe.Rate = 0
	pe.Parent = sparkAtt
	pe:Emit(30)
	local start = os.clock()
	local DURATION = 0.75
	local conn: RBXScriptConnection? = nil
	conn = RunService.RenderStepped:Connect(function()
		local now = os.clock() - start
		local target = if hrp.Parent then hrp.Position else pos
		local alive = false
		for _, piece in pieces do
			local k = math.clamp((now - piece.Delay) / DURATION, 0, 1)
			if k < 1 then
				alive = true
			end
			local e = k * k * (3 - 2 * k)
			local flat = piece.From:Lerp(target, e)
			local arc = math.sin(k * math.pi) * 4
			local size = 0.6 * (1 - k * 0.7)
			local cf = CFrame.new(flat + Vector3.new(0, arc, 0)) * CFrame.Angles(now * piece.Spin, now * 4, 0)
			piece.Part.Size = Vector3.new(size, size, size)
			piece.Part.CFrame = cf
			piece.Part.Transparency = if k >= 1 then 1 else 0
			piece.Stud.Size = Vector3.new(size * 0.2, size * 0.6, size * 0.6)
			piece.Stud.CFrame = cf * CFrame.new(0, size * 0.6, 0) * CFrame.Angles(0, 0, math.rad(90))
			piece.Stud.Transparency = piece.Part.Transparency
		end
		if not alive and conn then
			conn:Disconnect()
			folder:Destroy()
		end
	end)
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

-- Табло мини-игры под верхней панелью.
local miniGame = { Frame = nil :: Frame?, Label = nil :: TextLabel?, EndsAt = 0, Caught = 0, Total = 0 }

local function miniGameShow(endsAt: number, total: number)
	if miniGame.Frame then
		(miniGame.Frame :: Frame):Destroy()
	end
	local frame = Theme.New("Frame", {
		Name = "MiniGame",
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0, 74),
		Size = UDim2.fromOffset(340, 50),
		BackgroundColor3 = Color3.fromRGB(70, 50, 10),
		BackgroundTransparency = 0.08,
		ZIndex = 30,
		Parent = gui,
	})
	Theme.Corner(frame, 14)
	Theme.Stroke(frame, Theme.Colors.Gold, 2.5)
	miniGame.Label = Theme.Label({ Text = "", Font = Theme.FontBlack, Size = UDim2.new(1, -20, 1, -10), Position = UDim2.fromOffset(10, 5), MaxTextSize = 22, ZIndex = 31, Parent = frame })
	miniGame.Frame = frame
	miniGame.EndsAt = endsAt
	miniGame.Caught = 0
	miniGame.Total = total
end

local function miniGameTick()
	local label = miniGame.Label
	if not miniGame.Frame or not label then
		return
	end
	local left = math.max(0, math.ceil(miniGame.EndsAt - Workspace:GetServerTimeNow()))
	label.Text = string.format("🐥 Поймано %d/%d  ·  ⏱ %d с", miniGame.Caught, miniGame.Total, left)
end

local function miniGameHide()
	if miniGame.Frame then
		(miniGame.Frame :: Frame):Destroy()
	end
	miniGame.Frame = nil
	miniGame.Label = nil
end

function Effects.OnFx(kind: string, payload: any)
	payload = payload or {}
	if kind == "Upgrade" then
		Theme.PlaySound("TierUp", 0.8)
		flash(Theme.Colors.Purple, 0.25)
		coinBurst(tostring(payload.Name or "Улучшение") .. "!")
		confetti(15)
	elseif kind == "LevelUp" then
		Theme.PlaySound("TierUp", 1)
		flash(Theme.Colors.Gold, 0.35)
		confetti(40)
		local unlocks = payload.Unlocks or {}
		local parts = { string.format("+%d 💰", payload.Coins or 0) }
		for _, r in payload.Rewards or {} do
			table.insert(parts, r)
		end
		local text = "Подарок: " .. table.concat(parts, " · ")
		if #unlocks > 0 then
			text ..= "\nОткрыто: " .. table.concat(unlocks, ", ")
		end
		if payload.House then
			text ..= "\n🏡 Ваш дом вырос: " .. tostring(payload.House) .. "!"
		end
		Hud.Banner(string.format("⭐ Уровень %d!", payload.Level or 0), text, {
			Duration = 9,
			ButtonText = "Путь фермера",
			OnButton = function()
				App.Open("Levels")
			end,
		})
	elseif kind == "Coins" then
		Theme.PlaySound("Collect", 0.4)
		coinBurst(string.format("+%d 💰", payload.Amount or 0))
	elseif kind == "Harvest" then
		Theme.PlaySound("Collect", 0.5)
		if typeof(payload.Pos) == "Vector3" and type(payload.Item) == "string" then
			harvestFly(payload.Item, payload.Pos)
		end
		coinBurst(string.format("+%s", GameData.ItemLabel(payload.Item or "", payload.Count)))
	elseif kind == "Collect" then
		Theme.PlaySound("Collect", 0.6)
		if payload.Items then
			coinBurst("+ " .. GameData.FormatItems(payload.Items))
		end
	elseif kind == "Feed" then
		Theme.PlaySound("Collect", 0.4)
		Hud.Toast(string.format("Накормлено: %d", payload.Count or 0), "success")
	elseif kind == "Wash" then
		Theme.PlaySound("Collect", 0.4)
		Hud.Toast(string.format("Чистые и довольные: %d", payload.Count or 0), "success")
	elseif kind == "BarnFull" then
		Hud.Banner("Амбар полон!", "Продайте лишнее в лавке, отдайте в заказы или расширьте амбар.", {
			Duration = 6,
			ButtonText = "Открыть амбар",
			OnButton = function()
				App.Open("Barn")
			end,
		})
	elseif kind == "NeedFeed" then
		Hud.Banner("Нет корма", string.format("Нужен %s. Сделайте его на кормовом заводе.", GameData.ItemLabel(payload.Item or "")), {
			Duration = 6,
			ButtonText = "Кормовой завод",
			OnButton = function()
				App.Open("Building", "FeedMill")
			end,
		})
	elseif kind == "NewAnimal" then
		Theme.PlaySound("Hatch", 0.9)
		confetti(if payload.Rare then 40 else 15)
		local def = (Config.Animals :: any)[payload.Type]
		Hud.Banner(if payload.Rare then "✨ Редкое животное!" else "Новое животное!", string.format("%s %s по имени %s теперь живёт на ферме.", def and def.Icon or "🐾", def and def.Name or "", tostring(payload.Name)), { Duration = 5 })
	elseif kind == "AnimalGone" then
		flash(Color3.fromRGB(120, 40, 40), 0.4)
		local def = (Config.Animals :: any)[payload.Type]
		Hud.Banner("Животное погибло от голода", string.format("%s (%s) слишком долго было без корма. Кормите животных вовремя!", tostring(payload.Name), def and def.Name or ""), { Duration = 7 })
	elseif kind == "AnimalReady" then
		Theme.PlaySound("Collect", 0.3)
	elseif kind == "OrderDone" then
		Theme.PlaySound("Sale", 0.8)
		confetti(20)
		coinBurst(string.format("+%d 💰  +%d ⭐", payload.Coins or 0, payload.Xp or 0))
		Hud.Toast(string.format("%s доволен заказом!", tostring(payload.Customer)), "success")
	elseif kind == "Sale" then
		Theme.PlaySound("Sale", 0.8)
		coinBurst(string.format("+%d 💰", payload.Price or 0))
		Hud.Toast(string.format("%s купил(а) %s ×%d", tostring(payload.Buyer), GameData.ItemLabel(payload.Item or ""), payload.Qty or 1), "success")
	elseif kind == "Painted" then
		Theme.PlaySound("TierUp", 0.6)
		confetti(15)
		Hud.Toast("Яйцо расписано и стоит на стенде у входа на ферму!", "success")
	elseif kind == "Liked" then
		Theme.PlaySound("Collect", 0.6)
		Hud.Toast(string.format("❤ %s оценил(а) вашу ферму!", tostring(payload.Name)), "gold")
	elseif kind == "Expansion" then
		Theme.PlaySound("Finale", 0.9)
		flash(Color3.fromRGB(120, 220, 160), 0.35)
		confetti(50)
		Hud.Banner(string.format("%s Новая земля: %s!", tostring(payload.Icon or "🗺"), tostring(payload.Name)), "Заросли расчищены, загон построен, первое животное и корм — в подарок. Земля — за задним забором фермы.", { Duration = 8 })
	elseif kind == "ExpansionReady" then
		Theme.PlaySound("TierUp", 0.8)
		Hud.Banner(string.format("%s Можно открыть новую землю!", tostring(payload.Icon or "🗺")), string.format("«%s» ждёт вас за задним забором фермы.", tostring(payload.Name)), {
			Duration = 8,
			ButtonText = "Открыть",
			OnButton = function()
				App.Open("Expand")
			end,
		})
	elseif kind == "EventReward" then
		Theme.PlaySound("TierUp", 0.9)
		confetti(if payload.Decor then 45 else 25)
		Hud.Banner(string.format("%s Награда ярмарки!", tostring(payload.Icon or "❄")), tostring(payload.Text) .. (if payload.Decor then "\nУкрашение уже стоит на вашей ферме." else ""), { Duration = 7 })
	elseif kind == "EventPoints" then
		coinBurst(string.format("+%d %s", payload.Amount or 0, tostring(payload.Icon or "❄")))
	elseif kind == "Helped" then
		Theme.PlaySound("Collect", 0.7)
		confetti(15)
	elseif kind == "PetHatched" then
		local t = GameData.PetType(payload.Type or "")
		local r, rIndex = GameData.PetRarity(payload.Rarity or "")
		Theme.PlaySound(if rIndex >= 3 then "Finale" else "Hatch", 1)
		confetti(15 + rIndex * 15)
		flash(r.Color, 0.25 + rIndex * 0.05)
		Hud.Banner(string.format("%s %s!", t and t.Icon or "🐾", r.Name .. " питомец"), string.format("Из яйца вылупился %s. %s +%d%%.", t and t.Name or "", Config.Pets.BoostNames[t and t.Boost or ""] or "", math.floor(r.Boost * 100 + 0.5)), {
			Duration = 7,
			ButtonText = "Мои питомцы",
			OnButton = function()
				App.Open("Pets")
			end,
		})
	elseif kind == "TradeInvite" then
		Theme.PlaySound("Collect", 0.6)
		local from = tostring(payload.From or "Сосед")
		Hud.Banner("🔄 Предложение обмена", from .. " хочет обменяться питомцами или монетами.", {
			Duration = 20,
			ButtonText = "Открыть обмен",
			OnButton = function()
				App.Action("TradeAnswer", { UserId = payload.UserId, Accept = true })
			end,
		})
	elseif kind == "TradeOpen" then
		App.Open("Trade")
	elseif kind == "TradeClosed" then
		App.Close("Trade")
	elseif kind == "TradeDone" then
		Theme.PlaySound("Sale", 0.9)
		confetti(30)
		App.Close("Trade")
		Hud.Banner("✅ Обмен завершён", string.format("Вы получили от %s: %s", tostring(payload.Partner), tostring(payload.Got)), { Duration = 7 })
	elseif kind == "Chest" then
		Theme.PlaySound("Finale", 0.9)
		confetti(50)
		flash(Theme.Colors.Gold, 0.3)
	elseif kind == "Boost" then
		Theme.PlaySound("TierUp", 0.8)
		flash(Theme.Colors.Purple, 0.3)
		coinBurst("⚡ Ускоритель ×2!")
	elseif kind == "MiniGameStart" then
		Theme.PlaySound("Hatch", 0.7)
		miniGameShow(payload.EndsAt, payload.Total)
		Hud.Toast("Цыплята сбежали! Догоняйте их и нажимайте E.", "gold")
	elseif kind == "ChickCaught" then
		miniGame.Caught = payload.Caught
		miniGameTick()
	elseif kind == "MiniGameEnd" then
		miniGameHide()
		if payload.Caught >= payload.Total then
			confetti(30)
		end
		Hud.Banner("Цыплята пойманы!", string.format("Поймано %d из %d · +%d монет", payload.Caught, payload.Total, payload.Coins), { Duration = 5 })
	end
end

function Effects.OnGlobal(kind: string, payload: any)
	local me = Players.LocalPlayer
	if kind == "Trade" then
		if payload.Buyer ~= me.DisplayName and payload.Seller ~= me.DisplayName then
			Hud.Toast(string.format("%s купил(а) %s у %s", payload.Buyer, GameData.ItemLabel(payload.Item, payload.Qty), payload.Seller), "info")
		end
	end
end

local function animateWorld()
	local startTime = os.clock()
	RunService.RenderStepped:Connect(function()
		local t = os.clock() - startTime
		local camera = Workspace.CurrentCamera
		local camPos = camera and camera.CFrame.Position or Vector3.zero
		-- животные фермы и питомцы оживляются в Creatures.luau
		for _, inst in CollectionService:GetTagged("CP_Spin") do
			if inst:IsA("Model") then
				local home = inst:GetAttribute("SpinHome")
				if typeof(home) == "CFrame" and (home.Position - camPos).Magnitude < 220 then
					local speed = inst:GetAttribute("SpinSpeed")
					inst:PivotTo(home * CFrame.Angles(0, 0, t * (if type(speed) == "number" then speed else 1)))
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
	task.spawn(function()
		while true do
			task.wait(0.25)
			miniGameTick()
			if miniGame.Frame and Workspace:GetServerTimeNow() > miniGame.EndsAt + 3 then
				miniGameHide()
			end
		end
	end)
end

return Effects
