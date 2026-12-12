--!strict
-- Курицы игрока (по одной на гнездо; гнёзда открываются улучшениями фермы).
-- Курица вылупляется из яйца, сносит 3 яйца (4 с улучшением) и уходит на покой.
-- Яйцо зреет 2 часа, и таймер идёт только пока курица сыта (корм из магазина) и чистая
-- (мытьё бесплатно). Голодная курица умирает через 12 часов без корма.
-- Яйца протухают через 3 дня и превращаются в удобрение. На яйцах своей курицы
-- владелец может нарисовать пиксельный рисунок.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local Sounds = require(ReplicatedStorage.Shared.Sounds)
local GameData = require(ReplicatedStorage.Shared.GameData)

local ChickenService = {}
local S: any = nil

local MUD_COLOR = Color3.fromRGB(110, 78, 46)
local MAX_NESTS = 3
local SLOTS = { "1", "2", "3" }

-- ---------------------------------------------------------------------
-- Вспомогательное
-- ---------------------------------------------------------------------
function ChickenService.LayInterval(): number
	return GameData.Seconds("LayInterval")
end

function ChickenService.NestCount(session: any): number
	local n = Config.Farm.BaseNests
	for _, def in Config.Upgrades do
		if def.Kind == "Nest" and session.Data.Upgrades[def.Id] then
			n += 1
		end
	end
	return math.min(n, MAX_NESTS)
end

local function nestPart(session: any, slot: string): BasePart
	return session.Plot.Nests[tonumber(slot) :: number]
end

local function nestRoot(session: any, slot: string): CFrame
	local nest = nestPart(session, slot)
	return CFrame.new(nest.Position + Vector3.new(0, 1.0, 0)) * session.Plot.CFrame.Rotation
end

local function playSoundAt(part: BasePart, name: string, volume: number)
	Sounds.Play(name, volume, part, 0.9 + math.random() * 0.2)
end

-- Сыта и чистая — значит яйцо зреет.
function ChickenService.CanLay(chicken: any): boolean
	return chicken ~= nil and chicken.Fed == true and chicken.Clean == true
end

-- Когда голодная курица умрёт (0, если сыта).
function ChickenService.StarveAt(chicken: any): number
	if not chicken or chicken.Fed then
		return 0
	end
	return (chicken.HungrySince or os.time()) + GameData.Seconds("StarveTime")
end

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

function ChickenService.RotAt(egg: any): number
	return (egg.LaidAt or os.time()) + GameData.Seconds("RotTime")
end

-- Рисовать можно только на яйцах, которые снесла своя курица.
function ChickenService.CanDraw(session: any, egg: any): boolean
	return egg.Source == "Laid" and egg.CreatorUserId == session.UserId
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
-- Гнёзда
-- ---------------------------------------------------------------------
local function refreshNestPrompt(session: any, slot: string)
	local nest = nestPart(session, slot)
	local count = #session.NestEggs[slot]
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

local function nestSpotCFrame(session: any, slot: string, index: number): CFrame
	local angle = (index - 1) / Config.Chicken.MaxEggsInNest * math.pi * 2 + math.pi / 6
	return nestRoot(session, slot) * CFrame.new(math.cos(angle) * 2.9, -0.2, math.sin(angle) * 2.9)
end

local function renderNest(session: any, slot: string)
	for i, entry in session.NestEggs[slot] do
		if entry.Model then
			entry.Model:Destroy()
		end
		local model = S.Models.BuildEgg(nestSpotCFrame(session, slot, i), "Common", false, 0.75)
		model.Parent = session.Plot.Model
		entry.Model = model
	end
	refreshNestPrompt(session, slot)
end

local function nestEggCount(session: any): number
	local n = 0
	for _, list in session.NestEggs do
		n += #list
	end
	return n
end
ChickenService.NestEggCount = nestEggCount
ChickenService.NestEggCount = nestEggCount

function ChickenService.Collect(session: any, onlySlot: string?): (boolean, string?)
	if nestEggCount(session) == 0 then
		return false, "Гнёзда пусты"
	end
	local collected = 0
	local full = false
	for _, slot in SLOTS do
		if onlySlot == nil or onlySlot == slot then
			local list = session.NestEggs[slot]
			local had = #list > 0
			while #list > 0 do
				local entry = list[1]
				if not addToInventory(session, entry.Egg) then
					full = true
					break
				end
				if entry.Model then
					entry.Model:Destroy()
				end
				table.remove(list, 1)
				collected += 1
			end
			if had then
				renderNest(session, slot)
				local ring = nestPart(session, slot):FindFirstChild("ReadyRing")
				local fx = ring and ring:FindFirstChild("ReadySparkle") :: ParticleEmitter?
				if fx then
					fx:Emit(30)
				end
				playSoundAt(nestPart(session, slot), "Collect", 0.6)
			end
		end
	end
	S.Players.MarkDirty(session)
	if collected == 0 then
		return false, full and ("Рюкзак полон (" .. Config.Inventory.MaxEggs .. "). Освободите место.") or "Гнездо пусто"
	end
	S.Rewards.Track(session, "Collect", collected)
	S.Players.Fx(session.Player, "EggCollected", { Count = collected })
	return true, string.format("Собрано яиц: %d", collected)
end

-- ---------------------------------------------------------------------
-- Модели куриц и подписи
-- ---------------------------------------------------------------------
local function destroyModel(session: any, slot: string)
	local m = session.ChickenModels[slot]
	if m then
		m:Destroy()
		session.ChickenModels[slot] = nil
	end
end

local function makeStatusGui(model: Model)
	local body = model.PrimaryPart :: BasePart
	local gui = Instance.new("BillboardGui")
	gui.Name = "Status"
	gui.Size = UDim2.fromOffset(240, 52)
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

function ChickenService.RefreshStatusText(session: any, slot: string)
	local model = session.ChickenModels[slot]
	local chicken = session.Data.Chickens[slot]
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
			local left = ChickenService.StarveAt(chicken) - os.time()
			table.insert(needs, string.format("<font color=\"#FFB050\">🌾 покормить (%s)</font>", GameData.FormatTime(left)))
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

-- Кормушка, мойка, грязь на курицах.
function ChickenService.RefreshVisuals(session: any)
	if not session.Plot or not session.ChickenModels then
		return
	end
	local anyHungry, anyDirty, anyFed = false, false, false
	for _, slot in SLOTS do
		local chicken = session.Data.Chickens[slot]
		if chicken then
			anyHungry = anyHungry or not chicken.Fed
			anyDirty = anyDirty or not chicken.Clean
			anyFed = anyFed or chicken.Fed
			local model = session.ChickenModels[slot]
			if model then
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
			end
			ChickenService.RefreshStatusText(session, slot)
		end
	end
	local feeder = session.Plot.Feeder
	local feedPrompt = feeder and feeder:FindFirstChild("FeedPrompt") :: ProximityPrompt?
	if feedPrompt then
		feedPrompt.Enabled = anyHungry
		feedPrompt.ActionText = string.format("Покормить (корма: %d)", session.Data.Feed)
	end
	local food = feeder and feeder:FindFirstChild("Food") :: BasePart?
	if food then
		food.Transparency = anyFed and 0 or 1
	end
	local tub = session.Plot.WashTub
	local washPrompt = tub and tub:FindFirstChild("WashPrompt") :: ProximityPrompt?
	if washPrompt then
		washPrompt.Enabled = anyDirty
	end
end

local function setNestSign(session: any, slot: string, text: string)
	local nest = nestPart(session, slot)
	local sign = session.Plot.Model:FindFirstChild(nest.Name .. "_Sign") :: BasePart?
	local gui = sign and sign:FindFirstChild("Gui") :: SurfaceGui?
	local frame = gui and gui:FindFirstChildOfClass("Frame")
	local title = frame and frame:FindFirstChild("Title") :: TextLabel?
	if title then
		title.Text = text
	end
end

function ChickenService.RefreshNestSigns(session: any)
	if not session.Plot then
		return
	end
	local open = ChickenService.NestCount(session)
	for i, slot in SLOTS do
		local chicken = session.Data.Chickens[slot]
		if i > open then
			setNestSign(session, slot, "🔒 Улучшите курятник")
		elseif chicken then
			setNestSign(session, slot, "Гнездо: " .. chicken.Name)
		else
			setNestSign(session, slot, "Пустое гнездо")
		end
	end
end

local function buildChickenModel(session: any, slot: string)
	destroyModel(session, slot)
	local chicken = session.Data.Chickens[slot]
	if not chicken or not session.Plot then
		return
	end
	local stage = chicken.Upgraded and "Royal" or "Hen"
	local model = S.Models.BuildChicken(nestRoot(session, slot), stage, {
		Name = chicken.Name,
	})
	addMud(model)
	makeStatusGui(model)
	model.Parent = session.Plot.Model
	session.ChickenModels[slot] = model
end

-- ---------------------------------------------------------------------
-- Кладка и конец жизни
-- ---------------------------------------------------------------------
local function poofAt(part: BasePart)
	local poof = Instance.new("ParticleEmitter")
	poof.Texture = "rbxasset://textures/particles/smoke_main.dds"
	poof.Color = ColorSequence.new(Color3.new(1, 1, 1))
	poof.Speed = NumberRange.new(4, 8)
	poof.SpreadAngle = Vector2.new(180, 180)
	poof.Lifetime = NumberRange.new(0.8, 1.4)
	poof.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1.5), NumberSequenceKeypoint.new(1, 0) })
	poof.Rate = 0
	poof.Parent = part
	poof:Emit(40)
	task.delay(2, function()
		poof:Destroy()
	end)
end

-- reason: "Retired" (снесла все яйца) или "Starved" (умерла от голода).
local function removeChicken(session: any, slot: string, reason: string)
	local data = session.Data
	local chicken = data.Chickens[slot]
	if not chicken then
		return
	end
	data.Chickens[slot] = nil
	if reason == "Starved" then
		data.Stats.ChickensStarved += 1
	else
		data.Stats.ChickensRetired += 1
	end
	if session.Plot then
		poofAt(nestPart(session, slot))
		destroyModel(session, slot)
		ChickenService.RefreshNestSigns(session)
		ChickenService.RefreshVisuals(session)
		playSoundAt(nestPart(session, slot), "Rebirth", 0.6)
	end
	S.Players.Fx(session.Player, "ChickenGone", { Name = chicken.Name, Eggs = chicken.EggsLaid, Reason = reason })
	if reason == "Starved" then
		S.Players.Notify(session.Player, string.format("%s умерла от голода: её не кормили %s.", chicken.Name, GameData.FormatDuration(GameData.Seconds("StarveTime"))), "warn")
	else
		S.Players.Notify(session.Player, string.format("%s снесла все яйца (%d) и ушла на покой. Вылупите новую курицу из яйца!", chicken.Name, chicken.EggsLaid), "gold")
	end
	S.Players.MarkDirty(session)
	S.Players.SaveSoon(session)
end

local function layEgg(session: any, slot: string)
	local data = session.Data
	local chicken = data.Chickens[slot]
	if not chicken then
		return
	end
	chicken.EggsLaid += 1
	chicken.Progress = 0
	chicken.Fed = false
	chicken.HungrySince = os.time()
	chicken.Clean = false
	data.EggsLaid += 1
	local egg = ChickenService.NewEgg(session)

	playSoundAt(nestPart(session, slot), "Lay", 0.5)
	playSoundAt(nestPart(session, slot), "Cluck", 0.7)

	if session.Owns.Auto_Collect and addToInventory(session, egg) then
		S.Players.Fx(session.Player, "EggCollected", { Count = 1 })
	else
		table.insert(session.NestEggs[slot], { Egg = egg })
		renderNest(session, slot)
	end

	if chicken.EggsLaid >= chicken.MaxEggs then
		removeChicken(session, slot, "Retired")
	else
		S.Players.Notify(session.Player, string.format("%s снесла яйцо (%d/%d)! Покормите и помойте её, чтобы она снесла следующее.", chicken.Name, chicken.EggsLaid, chicken.MaxEggs), "success")
		ChickenService.RefreshVisuals(session)
	end
	S.Players.MarkDirty(session)
	S.Players.SaveSoon(session)
end

-- Прибавляет время к таймеру курицы: яйцо, если пора; смерть, если голодала слишком долго.
local function advance(session: any, slot: string, seconds: number)
	local chicken = session.Data.Chickens[slot]
	if not chicken or seconds <= 0 then
		return
	end
	if not chicken.Fed then
		if os.time() >= ChickenService.StarveAt(chicken) then
			removeChicken(session, slot, "Starved")
		end
		return
	end
	if not chicken.Clean then
		return
	end
	if #session.NestEggs[slot] >= Config.Chicken.MaxEggsInNest then
		return -- гнездо переполнено: ждём, пока соберут
	end
	chicken.Progress = math.min(chicken.Progress + seconds, ChickenService.LayInterval())
	if chicken.Progress >= ChickenService.LayInterval() then
		layEgg(session, slot)
	end
end

-- ---------------------------------------------------------------------
-- Протухание яиц
-- ---------------------------------------------------------------------
function ChickenService.RotEggs(session: any)
	local data = session.Data
	local now = os.time()
	local rotted = 0
	for i = #data.Inventory, 1, -1 do
		local egg = data.Inventory[i]
		if now >= ChickenService.RotAt(egg) then
			table.remove(data.Inventory, i)
			S.Booths.OnEggRemoved(session, egg.EggId)
			rotted += 1
		end
	end
	if session.Plot and session.NestEggs then
		for _, slot in SLOTS do
			local list = session.NestEggs[slot]
			local changed = false
			for i = #list, 1, -1 do
				if now >= ChickenService.RotAt(list[i].Egg) then
					if list[i].Model then
						list[i].Model:Destroy()
					end
					table.remove(list, i)
					rotted += 1
					changed = true
				end
			end
			if changed then
				renderNest(session, slot)
			end
		end
	end
	if rotted > 0 then
		local fert = rotted * Config.Egg.FertilizerPerEgg
		data.Fertilizer += fert
		data.Stats.EggsRotted += rotted
		S.Players.Notify(session.Player, string.format("Протухло яиц: %d. Они стали удобрением (+%d) — посадите что-нибудь на грядке!", rotted, fert), "info")
		S.Farm.Refresh(session)
		S.Players.MarkDirty(session)
	end
end

-- ---------------------------------------------------------------------
-- Уход: корм и мытьё (всех куриц сразу)
-- ---------------------------------------------------------------------
function ChickenService.Feed(session: any): (boolean, string?)
	local data = session.Data
	if next(data.Chickens) == nil then
		return false, "Сначала вылупите курицу из яйца"
	end
	local hungry = {}
	for _, slot in SLOTS do
		local c = data.Chickens[slot]
		if c and not c.Fed then
			table.insert(hungry, c)
		end
	end
	if #hungry == 0 then
		return false, "Все курицы сыты до следующего яйца"
	end
	if data.Feed <= 0 then
		S.Players.Fx(session.Player, "NeedFeed")
		return false, "Корм закончился. Купите корм в Магазине."
	end
	local fed = 0
	for _, c in hungry do
		if data.Feed <= 0 then
			break
		end
		data.Feed -= 1
		c.Fed = true
		fed += 1
	end
	S.Rewards.Track(session, "Feed", fed)
	playSoundAt(session.Plot.Feeder, "Cluck", 0.8)
	ChickenService.RefreshVisuals(session)
	S.Players.MarkDirty(session)
	S.Players.SaveSoon(session)
	if fed < #hungry then
		return true, string.format("Накормлено куриц: %d. Корм закончился — купите ещё в Магазине.", fed)
	end
	return true, fed == 1 and "Курица сыта!" or string.format("Накормлено куриц: %d", fed)
end

function ChickenService.Wash(session: any): (boolean, string?)
	local data = session.Data
	if next(data.Chickens) == nil then
		return false, "Сначала вылупите курицу из яйца"
	end
	local washed = 0
	for _, c in data.Chickens do
		if not c.Clean then
			c.Clean = true
			washed += 1
		end
	end
	if washed == 0 then
		return false, "Все курицы и так чистые"
	end
	S.Rewards.Track(session, "Wash", washed)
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
	return true, washed == 1 and "Курица чистая!" or string.format("Помыто куриц: %d", washed)
end

function ChickenService.AddFeed(session: any, amount: number)
	session.Data.Feed += amount
	session.Data.Stats.FeedBought += amount
	ChickenService.RefreshVisuals(session)
	S.Players.MarkDirty(session)
end

-- Улучшение «Крепкая курица»: +1 яйцо первой курице без улучшения или следующей вылупленной.
function ChickenService.ApplyExtraEgg(session: any): boolean
	for _, slot in SLOTS do
		local chicken = session.Data.Chickens[slot]
		if chicken and not chicken.Upgraded then
			chicken.Upgraded = true
			chicken.MaxEggs += Config.Chicken.ExtraEggs
			buildChickenModel(session, slot)
			ChickenService.RefreshVisuals(session)
			S.Players.Fx(session.Player, "Upgrade", { Name = chicken.Name })
			S.Players.Notify(session.Player, string.format("%s теперь снесёт %d яйца!", chicken.Name, chicken.MaxEggs), "gold")
			S.Players.MarkDirty(session)
			return true
		end
	end
	session.Data.ExtraEggCredits += 1
	S.Players.Notify(session.Player, "Улучшение сохранено: следующая вылупленная курица снесёт на 1 яйцо больше.", "gold")
	S.Players.MarkDirty(session)
	return false
end

-- ---------------------------------------------------------------------
-- Рюкзак, вылупление, рисунки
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
	local freeSlot: string? = nil
	for i = 1, ChickenService.NestCount(session) do
		if not data.Chickens[tostring(i)] then
			freeSlot = tostring(i)
			break
		end
	end
	if not freeSlot then
		if ChickenService.NestCount(session) < MAX_NESTS then
			return false, "Все гнёзда заняты. Улучшите курятник в окне «Ферма», чтобы держать больше куриц."
		end
		return false, "Все гнёзда заняты. Новую курицу можно вылупить, когда одна из куриц снесёт все яйца."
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
	local slot = freeSlot :: string
	data.Chickens[slot] = chicken
	data.Stats.ChickensHatched += 1
	buildChickenModel(session, slot)
	ChickenService.RefreshVisuals(session)
	ChickenService.RefreshNestSigns(session)
	playSoundAt(nestPart(session, slot), "Hatch", 0.9)
	S.Players.Fx(session.Player, "Hatch", { Name = chicken.Name })
	S.Players.MarkDirty(session)
	S.Players.SaveSoon(session)
	return true, string.format("Вылупилась %s! Покормите и помойте её — тогда через %s будет первое яйцо.", chicken.Name, GameData.FormatDuration(ChickenService.LayInterval()))
end

function ChickenService.SetDrawing(session: any, eggId: any, drawing: any): (boolean, string?)
	if type(eggId) ~= "string" or not GameData.IsValidDrawing(drawing) then
		return false, "Некорректный рисунок"
	end
	local egg = ChickenService.FindInventoryEgg(session, eggId)
	if not egg then
		return false, "Яйцо не найдено"
	end
	if not ChickenService.CanDraw(session, egg) then
		return false, "Рисовать можно только на яйцах, которые снесла ваша курица"
	end
	local first = egg.Drawing == nil
	if GameData.IsEmptyDrawing(drawing) then
		egg.Drawing = nil
	else
		egg.Drawing = drawing
		if first then
			S.Rewards.Track(session, "Draw", 1)
		end
	end
	S.Booths.Render(session)
	S.Players.MarkDirty(session)
	S.Players.SaveSoon(session)
	return true, egg.Drawing and "Рисунок сохранён!" or "Рисунок стёрт"
end

-- ---------------------------------------------------------------------
-- Жизненный цикл участка
-- ---------------------------------------------------------------------
function ChickenService.Setup(session: any)
	local data = session.Data
	session.NestEggs = {}
	session.ChickenModels = {}
	for _, slot in SLOTS do
		session.NestEggs[slot] = {}
	end
	-- Время, пока игрока не было: таймер шёл, если курица была сыта и чистая; голод тоже шёл.
	for _, slot in SLOTS do
		local chicken = data.Chickens[slot]
		if chicken then
			local away = os.time() - (chicken.LastTick or os.time())
			local eggsBefore = chicken.EggsLaid
			if away > 0 and (Config.Chicken.OfflineProgress or not chicken.Fed) then
				advance(session, slot, away)
			end
			if chicken.EggsLaid > eggsBefore then
				S.Players.Notify(session.Player, string.format("Пока вас не было, %s снесла яйцо — оно в гнезде.", chicken.Name), "gold")
			end
			local still = data.Chickens[slot]
			if still then
				still.LastTick = os.time()
			end
		end
	end
	for _, slot in SLOTS do
		buildChickenModel(session, slot)
		refreshNestPrompt(session, slot)
	end
	ChickenService.RefreshVisuals(session)
	ChickenService.RefreshNestSigns(session)
	ChickenService.RotEggs(session)
end

function ChickenService.Cleanup(session: any)
	if not session.NestEggs then
		return
	end
	for _, slot in SLOTS do
		local list = session.NestEggs[slot]
		if list then
			for _, entry in list do
				-- Несобранные яйца не теряются: переносим в рюкзак.
				table.insert(session.Data.Inventory, entry.Egg)
				if entry.Model then
					entry.Model:Destroy()
				end
			end
		end
		session.NestEggs[slot] = {}
		destroyModel(session, slot)
		if session.Plot then
			refreshNestPrompt(session, slot)
			setNestSign(session, slot, "Гнездо")
		end
	end
	for _, c in session.Data.Chickens do
		c.LastTick = os.time()
	end
	if session.Plot then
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
	P.RegisterAction("DrawEgg", function(session, payload): ...any
		if type(payload) ~= "table" then
			return false, "Некорректный рисунок"
		end
		return ChickenService.SetDrawing(session, payload.EggId, payload.Drawing)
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
	local rotTimer = 0
	task.spawn(function()
		while true do
			task.wait(0.5)
			local now = os.clock()
			local dt = now - last
			last = now
			textTimer += dt
			rotTimer += dt
			local updateText = textTimer >= 1
			if updateText then
				textTimer = 0
			end
			local checkRot = rotTimer >= 5
			if checkRot then
				rotTimer = 0
			end
			for _, session in S.Players.All() do
				if session.Plot and session.NestEggs then
					for _, slot in SLOTS do
						if session.Data.Chickens[slot] then
							advance(session, slot, dt)
							local c = session.Data.Chickens[slot]
							if c then
								c.LastTick = os.time()
								if updateText then
									ChickenService.RefreshStatusText(session, slot)
								end
							end
						end
					end
					if checkRot then
						ChickenService.RotEggs(session)
					end
				end
			end
		end
	end)
end

-- Для отладки в Studio: всем курицам яйцо прямо сейчас.
function ChickenService.DebugLay(session: any): (boolean, string?)
	if next(session.Data.Chickens) == nil then
		return false, "Нет курицы"
	end
	for _, slot in SLOTS do
		local c = session.Data.Chickens[slot]
		if c then
			c.Fed = true
			c.Clean = true
			advance(session, slot, ChickenService.LayInterval())
		end
	end
	return true, "Яйца снесены"
end

-- Отладка: состарить яйца в рюкзаке (проверка протухания).
function ChickenService.DebugAgeEggs(session: any): (boolean, string?)
	if #session.Data.Inventory == 0 then
		return false, "Рюкзак пуст"
	end
	for _, egg in session.Data.Inventory do
		egg.LaidAt = os.time() - GameData.Seconds("RotTime") - 1
	end
	ChickenService.RotEggs(session)
	return true, "Яйца протухли"
end

-- Отладка: голодной курице осталось 10 секунд до смерти.
function ChickenService.DebugStarve(session: any): (boolean, string?)
	if next(session.Data.Chickens) == nil then
		return false, "Нет курицы"
	end
	for _, c in session.Data.Chickens do
		c.Fed = false
		c.HungrySince = os.time() - GameData.Seconds("StarveTime") + 10
	end
	ChickenService.RefreshVisuals(session)
	S.Players.MarkDirty(session)
	return true, "Голодные курицы умрут через 10 с"
end

return ChickenService
