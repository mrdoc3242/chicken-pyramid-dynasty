--!strict
-- Курица игрока: вылупляется из яйца, сносит 5 яиц (6 с улучшением) и уходит на покой.
-- Яйцо зреет 2 часа, и таймер идёт только пока курица сыта (корм из магазина) и чистая
-- (мытьё бесплатно). После каждого яйца курицу снова нужно покормить и помыть.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Config = require(ReplicatedStorage.Shared.Config)
local Sounds = require(ReplicatedStorage.Shared.Sounds)
local GameData = require(ReplicatedStorage.Shared.GameData)

local ChickenService = {}
local S: any = nil

local MUD_COLOR = Color3.fromRGB(110, 78, 46)

-- ---------------------------------------------------------------------
-- Вспомогательное
-- ---------------------------------------------------------------------
function ChickenService.LayInterval(): number
	if RunService:IsStudio() and (Config.Studio.LayInterval or 0) > 0 then
		return Config.Studio.LayInterval
	end
	return Config.Chicken.LayInterval
end

local function nestPart(session: any): BasePart
	return session.Plot.MainNest
end

local function nestRoot(session: any): CFrame
	local nest = nestPart(session)
	return CFrame.new(nest.Position + Vector3.new(0, 1.0, 0)) * session.Plot.CFrame.Rotation
end

local function playSoundAt(part: BasePart, name: string, volume: number)
	Sounds.Play(name, volume, part, 0.9 + math.random() * 0.2)
end

-- Сыта и чистая — значит яйцо зреет.
function ChickenService.CanLay(chicken: any): boolean
	return chicken ~= nil and chicken.Fed == true and chicken.Clean == true
end

-- Что мешает курице нестись (для подписей).
function ChickenService.StatusText(chicken: any): string
	if not chicken then
		return "Нет курицы"
	end
	if not chicken.Fed and not chicken.Clean then
		return "Голодная и грязная"
	elseif not chicken.Fed then
		return "Голодная"
	elseif not chicken.Clean then
		return "Грязная"
	end
	return "Несётся"
end

function ChickenService.NewEgg(session: any, fields: { [string]: any }?): any
	local egg = {
		EggId = S.Data.NewEggId(session.Data, session.UserId),
		CreatorUserId = session.UserId,
		CreatorName = session.Player.DisplayName,
		Source = "Laid",
		LaidAt = os.time(),
	}
	if fields then
		for k, v in fields do
			(egg :: any)[k] = v
		end
	end
	return egg
end

local function addToInventory(session: any, egg: any, force: boolean?): boolean
	local inv = session.Data.Inventory
	if #inv >= Config.Inventory.MaxEggs and not force then
		return false
	end
	table.insert(inv, egg)
	return true
end
ChickenService.AddToInventory = addToInventory

-- ---------------------------------------------------------------------
-- Гнездо
-- ---------------------------------------------------------------------
local function refreshNestPrompt(session: any)
	local nest = nestPart(session)
	local count = #session.NestEggs
	local prompt = nest:FindFirstChild("CollectPrompt") :: ProximityPrompt?
	if prompt then
		prompt.Enabled = count > 0
		prompt.ActionText = string.format("Собрать яйца (%d)", count)
	end
	local ring = nest:FindFirstChild("ReadyRing") :: BasePart?
	if ring then
		ring.Transparency = count > 0 and 0.55 or 1
		local fx = ring:FindFirstChild("ReadySparkle") :: ParticleEmitter?
		if fx then
			fx.Enabled = count > 0
		end
	end
	local gui = nest:FindFirstChild("EggCount") :: BillboardGui?
	if gui then
		gui.Enabled = count > 0
		local label = gui:FindFirstChild("Count", true) :: TextLabel?
		if label then
			label.Text = string.format("🥚 x%d", count)
		end
	end
end

local function nestSpotCFrame(session: any, index: number): CFrame
	local angle = (index - 1) / Config.Chicken.MaxEggsInNest * math.pi * 2 + math.pi / 6
	return nestRoot(session) * CFrame.new(math.cos(angle) * 2.9, -0.2, math.sin(angle) * 2.9)
end

local function renderNest(session: any)
	for i, entry in session.NestEggs do
		if entry.Model then
			entry.Model:Destroy()
		end
		local model = S.Models.BuildEgg(nestSpotCFrame(session, i), "Common", false, 0.75)
		model.Parent = session.Plot.Model
		entry.Model = model
	end
	refreshNestPrompt(session)
end

function ChickenService.Collect(session: any): (boolean, string?)
	local list = session.NestEggs
	if #list == 0 then
		return false, "Гнездо пусто"
	end
	local collected = 0
	while #list > 0 do
		local entry = list[1]
		if not addToInventory(session, entry.Egg) then
			break
		end
		if entry.Model then
			entry.Model:Destroy()
		end
		table.remove(list, 1)
		collected += 1
	end
	renderNest(session)
	S.Players.MarkDirty(session)
	if collected == 0 then
		return false, "Рюкзак полон (" .. Config.Inventory.MaxEggs .. "). Продайте яйца или освободите место."
	end
	playSoundAt(nestPart(session), "Collect", 0.6)
	local ring = nestPart(session):FindFirstChild("ReadyRing")
	local fx = ring and ring:FindFirstChild("ReadySparkle") :: ParticleEmitter?
	if fx then
		fx:Emit(30)
	end
	S.Players.Fx(session.Player, "EggCollected", { Count = collected })
	return true, string.format("Собрано яиц: %d", collected)
end

-- ---------------------------------------------------------------------
-- Модель курицы и подписи
-- ---------------------------------------------------------------------
local function destroyModel(session: any)
	local m = session.ChickenModel
	if m then
		m:Destroy()
		session.ChickenModel = nil
	end
end

local function makeStatusGui(model: Model)
	local body = model.PrimaryPart :: BasePart
	local gui = Instance.new("BillboardGui")
	gui.Name = "Status"
	gui.Size = UDim2.fromOffset(230, 52)
	gui.StudsOffsetWorldSpace = Vector3.new(0, 7.2, 0)
	gui.MaxDistance = 70
	gui.LightInfluence = 0
	local frame = Instance.new("Frame")
	frame.Size = UDim2.fromScale(1, 1)
	frame.BackgroundColor3 = Color3.fromRGB(26, 22, 36)
	frame.BackgroundTransparency = 0.2
	frame.Parent = gui
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 10)
	corner.Parent = frame
	local stroke = Instance.new("UIStroke")
	stroke.Color = Color3.fromRGB(255, 200, 70)
	stroke.Thickness = 1.5
	stroke.Transparency = 0.3
	stroke.Parent = frame
	local label = Instance.new("TextLabel")
	label.Name = "Text"
	label.BackgroundTransparency = 1
	label.Position = UDim2.fromOffset(6, 3)
	label.Size = UDim2.new(1, -12, 1, -6)
	label.Font = Enum.Font.GothamBold
	label.TextScaled = true
	label.RichText = true
	label.TextColor3 = Color3.new(1, 1, 1)
	label.Text = ""
	label.Parent = frame
	gui.Parent = body
end

local function addMud(model: Model)
	local body = model:FindFirstChild("Body") :: BasePart?
	if not body then
		return
	end
	local spots = {
		Vector3.new(0.9, 0.3, 0.4),
		Vector3.new(-0.8, -0.2, 0.7),
		Vector3.new(0.4, -0.6, -0.6),
		Vector3.new(-0.5, 0.6, -0.1),
		Vector3.new(0.1, 0.2, 1.2),
	}
	for i, offset in spots do
		local mud = S.Models.Part({
			Name = "Mud",
			Size = Vector3.new(0.9, 0.55, 0.9) * (0.8 + (i % 3) * 0.15),
			Color = MUD_COLOR,
			Material = Enum.Material.Mud,
			CFrame = body.CFrame * CFrame.new(offset * Vector3.new(1.05, 0.95, 1.1)),
			Mesh = Enum.MeshType.Sphere,
			Transparency = 1,
		})
		mud.Parent = model
	end
	local flies = Instance.new("ParticleEmitter")
	flies.Name = "DirtFlies"
	flies.Texture = "rbxasset://textures/particles/sparkles_main.dds"
	flies.Color = ColorSequence.new(Color3.fromRGB(60, 50, 40))
	flies.Rate = 5
	flies.Lifetime = NumberRange.new(1.2, 2)
	flies.Speed = NumberRange.new(0.6, 1.4)
	flies.SpreadAngle = Vector2.new(180, 180)
	flies.Size = NumberSequence.new(0.25)
	flies.Enabled = false
	flies.Parent = body
end

-- Обновляет грязь, иконку «голодна» и подпись над курицей.
function ChickenService.RefreshVisuals(session: any)
	if not session.Plot then
		return
	end
	local chicken = session.Data.Chicken
	-- Кормушка и мойка: подсказки только когда есть что делать.
	local feeder = session.Plot.Feeder
	local feedPrompt = feeder and feeder:FindFirstChild("FeedPrompt") :: ProximityPrompt?
	if feedPrompt then
		feedPrompt.Enabled = chicken ~= nil and not chicken.Fed
		feedPrompt.ActionText = string.format("Покормить (корма: %d)", session.Data.Feed)
	end
	local food = feeder and feeder:FindFirstChild("Food") :: BasePart?
	if food then
		food.Transparency = (chicken and chicken.Fed) and 0 or 1
	end
	local tub = session.Plot.WashTub
	local washPrompt = tub and tub:FindFirstChild("WashPrompt") :: ProximityPrompt?
	if washPrompt then
		washPrompt.Enabled = chicken ~= nil and not chicken.Clean
	end

	local model = session.ChickenModel
	if not model or not chicken then
		return
	end
	for _, d in model:GetChildren() do
		if d.Name == "Mud" and d:IsA("BasePart") then
			d.Transparency = chicken.Clean and 1 or 0
		end
	end
	local body = model.PrimaryPart
	local flies = body and body:FindFirstChild("DirtFlies") :: ParticleEmitter?
	if flies then
		flies.Enabled = not chicken.Clean
	end
	ChickenService.RefreshStatusText(session)
end

function ChickenService.RefreshStatusText(session: any)
	local model = session.ChickenModel
	local chicken = session.Data.Chicken
	if not model or not chicken or not model.PrimaryPart then
		return
	end
	local gui = (model.PrimaryPart :: BasePart):FindFirstChild("Status")
	local label = gui and gui:FindFirstChild("Text", true) :: TextLabel?
	if not label then
		return
	end
	local eggs = string.format("🥚 %d/%d", chicken.EggsLaid, chicken.MaxEggs)
	local text: string
	if ChickenService.CanLay(chicken) then
		local left = ChickenService.LayInterval() - chicken.Progress
		text = string.format("%s · ⏳ %s", eggs, GameData.FormatTime(left))
	else
		local needs = {}
		if not chicken.Fed then
			table.insert(needs, "<font color=\"#FFB050\">🌾 покормить</font>")
		end
		if not chicken.Clean then
			table.insert(needs, "<font color=\"#7FD0FF\">🧼 помыть</font>")
		end
		text = string.format("%s · %s", eggs, table.concat(needs, " · "))
	end
	if label.Text ~= text then
		label.Text = text
	end
end

local function buildChickenModel(session: any)
	destroyModel(session)
	local chicken = session.Data.Chicken
	if not chicken or not session.Plot then
		return
	end
	local stage = chicken.Upgraded and "Royal" or "Hen"
	local model = S.Models.BuildChicken(nestRoot(session), stage, {
		Name = chicken.Name,
	})
	addMud(model)
	makeStatusGui(model)
	model.Parent = session.Plot.Model
	session.ChickenModel = model
	ChickenService.RefreshVisuals(session)
end

local function refreshNestSign(session: any)
	local sign = session.Plot.Model:FindFirstChild("MainNest_Sign") :: BasePart?
	local gui = sign and sign:FindFirstChild("Gui") :: SurfaceGui?
	local frame = gui and gui:FindFirstChildOfClass("Frame")
	local title = frame and frame:FindFirstChild("Title") :: TextLabel?
	if title then
		local chicken = session.Data.Chicken
		title.Text = chicken and ("Гнездо: " .. chicken.Name) or "Пустое гнездо"
	end
end

-- ---------------------------------------------------------------------
-- Кладка и конец жизни
-- ---------------------------------------------------------------------
local function retireChicken(session: any)
	local data = session.Data
	local chicken = data.Chicken
	if not chicken then
		return
	end
	data.Chicken = nil
	data.Stats.ChickensRetired += 1
	local model = session.ChickenModel
	if model and model.PrimaryPart then
		local poof = Instance.new("ParticleEmitter")
		poof.Texture = "rbxasset://textures/particles/smoke_main.dds"
		poof.Color = ColorSequence.new(Color3.new(1, 1, 1))
		poof.Speed = NumberRange.new(4, 8)
		poof.SpreadAngle = Vector2.new(180, 180)
		poof.Lifetime = NumberRange.new(0.8, 1.4)
		poof.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1.5), NumberSequenceKeypoint.new(1, 0) })
		poof.Rate = 0
		poof.Parent = nestPart(session)
		poof:Emit(40)
		task.delay(2, function()
			poof:Destroy()
		end)
	end
	destroyModel(session)
	refreshNestSign(session)
	ChickenService.RefreshVisuals(session)
	playSoundAt(nestPart(session), "Rebirth", 0.6)
	S.Players.Fx(session.Player, "ChickenRetired", { Name = chicken.Name, Eggs = chicken.EggsLaid })
	S.Players.Notify(session.Player, string.format("%s снесла все %d яиц и ушла на покой. Вылупите новую курицу из яйца!", chicken.Name, chicken.EggsLaid), "gold")
	S.Players.MarkDirty(session)
	S.Players.SaveSoon(session)
end

local function layEgg(session: any)
	local data = session.Data
	local chicken = data.Chicken
	if not chicken then
		return
	end
	chicken.EggsLaid += 1
	chicken.Progress = 0
	chicken.Fed = false
	chicken.Clean = false
	data.EggsLaid += 1
	local egg = ChickenService.NewEgg(session)

	playSoundAt(nestPart(session), "Lay", 0.5)
	playSoundAt(nestPart(session), "Cluck", 0.7)

	if session.Owns.Auto_Collect and addToInventory(session, egg) then
		S.Players.Fx(session.Player, "EggCollected", { Count = 1 })
	else
		table.insert(session.NestEggs, { Egg = egg })
		renderNest(session)
	end

	if chicken.EggsLaid >= chicken.MaxEggs then
		retireChicken(session)
	else
		S.Players.Notify(session.Player, string.format("%s снесла яйцо (%d/%d)! Покормите и помойте её, чтобы она снесла следующее.", chicken.Name, chicken.EggsLaid, chicken.MaxEggs), "success")
		ChickenService.RefreshVisuals(session)
	end
	S.Players.MarkDirty(session)
	S.Players.SaveSoon(session)
end

-- Прибавляет время к таймеру и сносит яйцо, если пора. Возвращает true, если снесла.
local function advance(session: any, seconds: number): boolean
	local chicken = session.Data.Chicken
	if not ChickenService.CanLay(chicken) or seconds <= 0 then
		return false
	end
	if #session.NestEggs >= Config.Chicken.MaxEggsInNest then
		return false -- гнездо переполнено: ждём, пока соберут
	end
	chicken.Progress = math.min(chicken.Progress + seconds, ChickenService.LayInterval())
	if chicken.Progress >= ChickenService.LayInterval() then
		layEgg(session)
		return true
	end
	return false
end

-- ---------------------------------------------------------------------
-- Уход: корм и мытьё
-- ---------------------------------------------------------------------
function ChickenService.Feed(session: any): (boolean, string?)
	local data = session.Data
	local chicken = data.Chicken
	if not chicken then
		return false, "Сначала вылупите курицу из яйца"
	end
	if chicken.Fed then
		return false, "Курица уже сыта до следующего яйца"
	end
	if data.Feed <= 0 then
		S.Players.Fx(session.Player, "NeedFeed")
		return false, "Корм закончился. Купите корм в Магазине."
	end
	data.Feed -= 1
	chicken.Fed = true
	playSoundAt(nestPart(session), "Cluck", 0.8)
	ChickenService.RefreshVisuals(session)
	S.Players.MarkDirty(session)
	S.Players.SaveSoon(session)
	if chicken.Clean then
		return true, string.format("Курица сыта и чистая — яйцо будет через %s.", GameData.FormatDuration(ChickenService.LayInterval() - chicken.Progress))
	end
	return true, "Курица сыта! Теперь помойте её."
end

function ChickenService.Wash(session: any): (boolean, string?)
	local chicken = session.Data.Chicken
	if not chicken then
		return false, "Сначала вылупите курицу из яйца"
	end
	if chicken.Clean then
		return false, "Курица и так чистая"
	end
	chicken.Clean = true
	local tub = session.Plot.WashTub
	if tub then
		local s = Sounds.Make("Wash", 0.6, tub)
		s:Play()
		task.delay(2.5, function()
			s:Destroy()
		end)
		local splash = tub:FindFirstChild("Splash") :: ParticleEmitter?
		if splash then
			splash:Emit(35)
		end
	end
	ChickenService.RefreshVisuals(session)
	S.Players.MarkDirty(session)
	if chicken.Fed then
		return true, string.format("Курица чистая и сытая — яйцо будет через %s.", GameData.FormatDuration(ChickenService.LayInterval() - chicken.Progress))
	end
	return true, "Курица чистая! Теперь покормите её."
end

function ChickenService.AddFeed(session: any, amount: number)
	session.Data.Feed += amount
	session.Data.Stats.FeedBought += amount
	ChickenService.RefreshVisuals(session)
	S.Players.MarkDirty(session)
end

-- Улучшение «Крепкая курица»: +1 яйцо текущей курице или следующей, если курицы нет.
function ChickenService.ApplyExtraEgg(session: any): boolean
	local chicken = session.Data.Chicken
	if chicken and not chicken.Upgraded then
		chicken.Upgraded = true
		chicken.MaxEggs += Config.Chicken.ExtraEggs
		buildChickenModel(session)
		S.Players.Fx(session.Player, "Upgrade", { Name = chicken.Name })
		S.Players.Notify(session.Player, string.format("%s теперь снесёт %d яиц!", chicken.Name, chicken.MaxEggs), "gold")
		S.Players.MarkDirty(session)
		return true
	end
	session.Data.ExtraEggCredits += 1
	S.Players.Notify(session.Player, "Улучшение сохранено: следующая вылупленная курица снесёт на 1 яйцо больше.", "gold")
	S.Players.MarkDirty(session)
	return false
end

-- ---------------------------------------------------------------------
-- Рюкзак и вылупление
-- ---------------------------------------------------------------------
function ChickenService.FindInventoryEgg(session: any, eggId: string): (any?, number?)
	for i, egg in session.Data.Inventory do
		if egg.EggId == eggId then
			return egg, i
		end
	end
	return nil, nil
end

function ChickenService.RemoveInventoryEgg(session: any, eggId: string): any?
	local egg, index = ChickenService.FindInventoryEgg(session, eggId)
	if egg and index then
		table.remove(session.Data.Inventory, index)
		S.Booths.OnEggRemoved(session, eggId)
	end
	return egg
end

function ChickenService.Hatch(session: any, eggId: string): (boolean, string?)
	local data = session.Data
	if data.Chicken then
		return false, string.format("У вас уже есть курица (%s). Новую можно вылупить, когда она снесёт все яйца.", data.Chicken.Name)
	end
	local egg = ChickenService.FindInventoryEgg(session, eggId)
	if not egg then
		return false, "Яйцо не найдено"
	end
	ChickenService.RemoveInventoryEgg(session, eggId)
	local extra = 0
	if data.ExtraEggCredits > 0 then
		data.ExtraEggCredits -= 1
		extra = Config.Chicken.ExtraEggs
	end
	local chicken = S.Data.NewChicken(extra)
	data.Chicken = chicken
	data.Stats.ChickensHatched += 1
	buildChickenModel(session)
	refreshNestSign(session)
	playSoundAt(nestPart(session), "Hatch", 0.9)
	S.Players.Fx(session.Player, "Hatch", { Name = chicken.Name })
	S.Players.MarkDirty(session)
	S.Players.SaveSoon(session)
	return true, string.format("Вылупилась %s! Покормите и помойте её — тогда через %s будет первое яйцо.", chicken.Name, GameData.FormatDuration(ChickenService.LayInterval()))
end

-- ---------------------------------------------------------------------
-- Жизненный цикл участка
-- ---------------------------------------------------------------------
function ChickenService.Setup(session: any)
	local data = session.Data
	local chicken = data.Chicken
	-- Время, пока игрока не было: таймер шёл, если курица была сыта и чистая.
	if chicken and Config.Chicken.OfflineProgress then
		local away = os.time() - (chicken.LastTick or os.time())
		if away > 0 and ChickenService.CanLay(chicken) then
			if advance(session, away) and data.Chicken then
				S.Players.Notify(session.Player, "Пока вас не было, курица снесла яйцо — оно в гнезде.", "gold")
			end
		end
	end
	if data.Chicken then
		data.Chicken.LastTick = os.time()
	end
	buildChickenModel(session)
	ChickenService.RefreshVisuals(session)
	refreshNestSign(session)
	refreshNestPrompt(session)
end

function ChickenService.Cleanup(session: any)
	for _, entry in session.NestEggs do
		-- Несобранные яйца не теряются: переносим в рюкзак.
		table.insert(session.Data.Inventory, entry.Egg)
		if entry.Model then
			entry.Model:Destroy()
		end
	end
	session.NestEggs = {}
	destroyModel(session)
	if session.Data.Chicken then
		session.Data.Chicken.LastTick = os.time()
	end
	if session.Plot then
		refreshNestPrompt(session)
		local sign = session.Plot.Model:FindFirstChild("MainNest_Sign") :: BasePart?
		local gui = sign and sign:FindFirstChild("Gui") :: SurfaceGui?
		local frame = gui and gui:FindFirstChildOfClass("Frame")
		local title = frame and frame:FindFirstChild("Title") :: TextLabel?
		if title then
			title.Text = "Гнездо"
		end
		local food = session.Plot.Feeder and session.Plot.Feeder:FindFirstChild("Food") :: BasePart?
		if food then
			food.Transparency = 1
		end
		for _, pair in { { session.Plot.Feeder, "FeedPrompt" }, { session.Plot.WashTub, "WashPrompt" } } do
			local prompt = pair[1] and (pair[1] :: Instance):FindFirstChild(pair[2] :: string) :: ProximityPrompt?
			if prompt then
				prompt.Enabled = false
			end
		end
	end
end

function ChickenService.Init(services: any)
	S = services
	local P = S.Players

	P.RegisterAction("Collect", function(session): ...any
		return ChickenService.Collect(session)
	end)
	P.RegisterAction("CollectAll", function(session): ...any
		return ChickenService.Collect(session)
	end)
	P.RegisterAction("Hatch", function(session, payload): ...any
		if type(payload) ~= "string" then
			return false, "Некорректное яйцо"
		end
		return ChickenService.Hatch(session, payload)
	end)
	P.RegisterAction("Feed", function(session): ...any
		return ChickenService.Feed(session)
	end)
	P.RegisterAction("Wash", function(session): ...any
		return ChickenService.Wash(session)
	end)
	P.RegisterAction("DiscardEgg", function(session, payload): ...any
		if type(payload) ~= "string" then
			return false, "Некорректное яйцо"
		end
		local egg = ChickenService.RemoveInventoryEgg(session, payload)
		if not egg then
			return false, "Яйцо не найдено"
		end
		P.MarkDirty(session)
		return true, "Яйцо выброшено"
	end)
end

function ChickenService.Start()
	local last = os.clock()
	local textTimer = 0
	task.spawn(function()
		while true do
			task.wait(0.5)
			local now = os.clock()
			local dt = now - last
			last = now
			textTimer += dt
			local updateText = textTimer >= 1
			if updateText then
				textTimer = 0
			end
			for _, session in S.Players.All() do
				local chicken = session.Data.Chicken
				if session.Plot and chicken then
					advance(session, dt)
					if session.Data.Chicken then
						session.Data.Chicken.LastTick = os.time()
						if updateText then
							ChickenService.RefreshStatusText(session)
						end
					end
				end
			end
		end
	end)
end

-- Для отладки в Studio: яйцо прямо сейчас (если курица сыта и чистая — без ожидания).
function ChickenService.DebugLay(session: any): (boolean, string?)
	local chicken = session.Data.Chicken
	if not chicken then
		return false, "Нет курицы"
	end
	chicken.Fed = true
	chicken.Clean = true
	advance(session, ChickenService.LayInterval())
	return true, "Яйцо снесено"
end

return ChickenService
