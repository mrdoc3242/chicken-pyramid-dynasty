--!strict
-- Животные: курицы, коровы, овечки и редкие животные из магазина.
-- Цикл: сытое и чистое животное работает Time секунд → даёт продукцию → снова голодное
-- и грязное. Таймер идёт, только пока животное сыто и чисто (в том числе пока игрок не в игре).
-- Без корма StarveTime животное погибает. Помощник фермера (пропуск) ухаживает сам.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local GameData = require(ReplicatedStorage.Shared.GameData)

local AnimalService = {}
local S: any = nil

local SPOTS = {
	Vector3.new(-6, 0, -3.5),
	Vector3.new(0, 0, -3.5),
	Vector3.new(6, 0, -3.5),
	Vector3.new(-6, 0, 3.5),
	Vector3.new(0, 0, 3.5),
	Vector3.new(6, 0, 3.5),
}

-- Сколько животное может отойти от своего места (полуразмеры). Места стоят через 6 стадов,
-- поэтому соседи не сталкиваются.
local WANDER: { [string]: Vector3 } = {
	Chicken = Vector3.new(2, 0, 2.4),
	GoldenHen = Vector3.new(2, 0, 2.4),
	Pig = Vector3.new(1.3, 0, 2),
	Sheep = Vector3.new(1.1, 0, 2),
	RainbowSheep = Vector3.new(1.1, 0, 2),
	Cow = Vector3.new(0.6, 0, 1.8),
}

local function animalDef(a: any): any
	return (Config.Animals :: any)[a.Type]
end

function AnimalService.Interval(session: any, a: any): number
	local t = math.floor(GameData.Scaled(animalDef(a).Time) * S.Pets.TimeFactor(session, "Animals"))
	if session.FastTimers then
		t = math.max(5, math.floor(t * Config.Testers.FastFactor))
	end
	return t
end

function AnimalService.Working(a: any): boolean
	return a.Fed and a.Clean and not a.Ready
end

function AnimalService.StarveAt(a: any): number
	return a.HungrySince + GameData.Seconds("StarveTime")
end

-- Продвигает животное во времени. Возвращает "Ready", "Starved" или nil.
local function advance(session: any, a: any, now: number): string?
	local dt = math.max(0, now - (a.LastTick or now))
	a.LastTick = now
	local result: string? = nil
	if AnimalService.Working(a) then
		local speed = if S.Farm.BoostActive(session) then Config.Boost.Multiplier else 1
		local interval = AnimalService.Interval(session, a)
		local need = (interval - a.Progress) / speed
		if dt >= need then
			a.Ready = true
			a.Progress = 0
			a.Fed = false
			a.Clean = false
			a.HungrySince = now - math.floor(dt - need)
			result = "Ready"
		else
			a.Progress += dt * speed
		end
	end
	if not a.Fed and now >= AnimalService.StarveAt(a) then
		return "Starved"
	end
	return result
end

-- ---------------------------------------------------------------------
-- Модели
-- ---------------------------------------------------------------------
local function make(className: string, props: { [string]: any }, parent: Instance?): any
	local inst = Instance.new(className)
	for k, v in props do
		(inst :: any)[k] = v
	end
	if inst:IsA("BasePart") then
		inst.Anchored = true
		inst.TopSurface = Enum.SurfaceType.Smooth
		inst.BottomSurface = Enum.SurfaceType.Smooth
	end
	inst.Parent = parent
	return inst
end

local function buildPenStructure(folder: Instance, lotCF: CFrame, penId: string)
	local w, d = 26, 14
	local wood = Color3.fromRGB(236, 226, 206)
	-- забор
	local function rail(a: Vector3, b: Vector3)
		local len = (b - a).Magnitude
		local cf = lotCF * CFrame.lookAt((a + b) / 2, b)
		for _, y in { 1, 2.2 } do
			make("Part", { Name = "Rail", Size = Vector3.new(0.25, 0.4, len), CFrame = cf * CFrame.new(0, y, 0), Color = wood, Material = Enum.Material.WoodPlanks }, folder)
		end
		local posts = math.max(1, math.floor(len / 4.5))
		for i = 0, posts do
			local p = a:Lerp(b, i / posts)
			make("Part", { Name = "Post", Size = Vector3.new(0.5, 3, 0.5), CFrame = lotCF * CFrame.new(p + Vector3.new(0, 1.5, 0)), Color = wood:Lerp(Color3.new(0, 0, 0), 0.1), Material = Enum.Material.Wood }, folder)
		end
	end
	local hw, hd = w / 2, d / 2
	rail(Vector3.new(-hw, 0, -hd), Vector3.new(hw, 0, -hd))
	rail(Vector3.new(-hw, 0, hd), Vector3.new(hw, 0, hd))
	rail(Vector3.new(-hw, 0, -hd), Vector3.new(-hw, 0, hd))
	rail(Vector3.new(hw, 0, -hd), Vector3.new(hw, 0, -2.5))
	rail(Vector3.new(hw, 0, 2.5), Vector3.new(hw, 0, hd))
	-- пол
	local floorColor = if penId == "Coop" then Color3.fromRGB(214, 186, 120) elseif penId == "CowBarn" then Color3.fromRGB(150, 120, 80) elseif penId == "PigPen" then Color3.fromRGB(128, 96, 64) else Color3.fromRGB(120, 180, 90)
	make("Part", { Name = "Floor", Size = Vector3.new(w - 0.6, 0.3, d - 0.6), CFrame = lotCF * CFrame.new(0, 0.45, 0), Color = floorColor, Material = if penId == "SheepPen" then Enum.Material.Grass elseif penId == "PigPen" then Enum.Material.Mud else Enum.Material.Ground, CanCollide = false }, folder)
	if penId == "PigPen" then
		-- лужица, в которой любят валяться поросята
		make("Part", { Name = "Puddle", Shape = Enum.PartType.Cylinder, Size = Vector3.new(0.2, 5, 5), CFrame = lotCF * CFrame.new(-6, 0.62, 3) * CFrame.Angles(0, 0, math.rad(90)), Color = Color3.fromRGB(96, 70, 44), Material = Enum.Material.Mud, CanCollide = false }, folder)
	end
	-- домик в глубине загона
	local shedColor = if penId == "Coop" then Color3.fromRGB(196, 140, 80) elseif penId == "CowBarn" then Color3.fromRGB(176, 56, 48) elseif penId == "PigPen" then Color3.fromRGB(236, 150, 160) else Color3.fromRGB(110, 150, 200)
	local shed = lotCF * CFrame.new(-hw - 3.5, 0, 0)
	make("Part", { Name = "Shed", Size = Vector3.new(6, 6, 10), CFrame = shed * CFrame.new(0, 3, 0), Color = shedColor, Material = Enum.Material.WoodPlanks }, folder)
	make("WedgePart", { Name = "ShedRoofL", Size = Vector3.new(10.6, 2.6, 3.4), CFrame = shed * CFrame.new(-1.6, 7.3, 0) * CFrame.Angles(0, math.rad(-90), 0) * CFrame.Angles(0, math.pi, 0), Color = Color3.fromRGB(70, 60, 60), Material = Enum.Material.Slate }, folder)
	make("WedgePart", { Name = "ShedRoofR", Size = Vector3.new(10.6, 2.6, 3.4), CFrame = shed * CFrame.new(1.6, 7.3, 0) * CFrame.Angles(0, math.rad(-90), 0), Color = Color3.fromRGB(70, 60, 60), Material = Enum.Material.Slate }, folder)
	make("Part", { Name = "ShedDoor", Size = Vector3.new(0.3, 4, 3), CFrame = shed * CFrame.new(3.05, 2, 0), Color = Color3.fromRGB(60, 40, 26) }, folder)
	-- кормушка и мойка у входа
	make("Part", { Name = "Trough", Size = Vector3.new(1.6, 1, 4), CFrame = lotCF * CFrame.new(hw - 1.6, 0.8, -4.8), Color = Color3.fromRGB(140, 96, 56), Material = Enum.Material.WoodPlanks }, folder)
	make("Part", { Name = "TroughFeed", Size = Vector3.new(1.2, 0.3, 3.6), CFrame = lotCF * CFrame.new(hw - 1.6, 1.25, -4.8), Color = Color3.fromRGB(230, 200, 110), Material = Enum.Material.Grass, CanCollide = false }, folder)
	make("Part", { Name = "WashTub", Shape = Enum.PartType.Cylinder, Size = Vector3.new(1.4, 3, 3), CFrame = lotCF * CFrame.new(hw - 1.8, 0.9, 4.6) * CFrame.Angles(0, 0, math.rad(90)), Color = Color3.fromRGB(170, 175, 185), Material = Enum.Material.Metal }, folder)
	make("Part", { Name = "WashWater", Shape = Enum.PartType.Cylinder, Size = Vector3.new(0.06, 2.5, 2.5), CFrame = lotCF * CFrame.new(hw - 1.8, 1.64, 4.6) * CFrame.Angles(0, 0, math.rad(90)), Color = Color3.fromRGB(110, 190, 240), Material = Enum.Material.Glass, Transparency = 0.25, CanCollide = false }, folder)
	local _ = w
end

local function mud(model: Model, on: boolean)
	local existing = model:FindFirstChild("Mud")
	if on and not existing then
		local root = model.PrimaryPart
		if not root then
			return
		end
		local folder = Instance.new("Folder")
		folder.Name = "Mud"
		for i = 1, 4 do
			local a = i * 1.7
			make("Part", {
				Name = "MudSpot",
				Shape = Enum.PartType.Ball,
				Size = Vector3.one * (root.Size.X * 0.32),
				CFrame = root.CFrame * CFrame.new(math.cos(a) * root.Size.X * 0.42, -root.Size.Y * 0.15 + (i % 2) * 0.3, math.sin(a) * root.Size.Z * 0.38),
				Color = Color3.fromRGB(96, 70, 44),
				Material = Enum.Material.Mud,
				CanCollide = false,
				CanQuery = false,
			}, folder)
		end
		folder.Parent = model
	elseif not on and existing then
		existing:Destroy()
	end
end

local function statusText(session: any, a: any, now: number): string
	local def = animalDef(a)
	if a.Ready then
		local item = GameData.Item(def.Product)
		return string.format("✅ %s готово!", item.Icon)
	end
	local parts = {}
	if not a.Fed then
		table.insert(parts, string.format("🍽 голодна · ☠ %s", GameData.FormatTime(AnimalService.StarveAt(a) - now)))
	end
	if not a.Clean then
		table.insert(parts, "🧼 грязная")
	end
	if #parts > 0 then
		return table.concat(parts, "\n")
	end
	local speed = if S.Farm.BoostActive(session) then Config.Boost.Multiplier else 1
	return string.format("⏳ %s", GameData.FormatTime((AnimalService.Interval(session, a) - a.Progress) / speed))
end

local function statusLabel(model: Model): TextLabel?
	local root = model.PrimaryPart
	local gui = root and root:FindFirstChild("Status")
	return gui and gui:FindFirstChild("Text", true) :: TextLabel?
end

local function addStatus(model: Model)
	local root = model.PrimaryPart
	if not root then
		return
	end
	local tagY = model:GetAttribute("TagY")
	local y = if type(tagY) == "number" then tagY else root.Size.Y + 2.6
	-- над именем: та же точка, но сдвиг вверх на экране (имя сдвинуто вниз)
	local gui = make("BillboardGui", { Name = "Status", Size = UDim2.fromOffset(170, 44), StudsOffsetWorldSpace = Vector3.new(0, y, 0), SizeOffset = Vector2.new(0, 0.6), LightInfluence = 0, MaxDistance = 55 }, root)
	local frame = make("Frame", { Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.fromRGB(26, 22, 36), BackgroundTransparency = 0.25 }, gui)
	make("UICorner", { CornerRadius = UDim.new(0, 10) }, frame)
	make("TextLabel", { Name = "Text", BackgroundTransparency = 1, Size = UDim2.new(1, -10, 1, -4), Position = UDim2.fromOffset(5, 2), Font = Enum.Font.GothamBold, TextScaled = true, TextColor3 = Color3.new(1, 1, 1), Text = "" }, frame)
end

local function lotStation(session: any, penId: string): BasePart
	return session.Plot.PenLots[penId]:FindFirstChild("Station") :: BasePart
end

local function penSummary(session: any, penId: string): string
	local def = (Config.Pens :: any)[penId]
	local pen = session.Data.Pens[penId]
	if not pen then
		return ""
	end
	local hungry, dirty, ready = 0, 0, 0
	for _, a in pen.Animals do
		if a.Ready then
			ready += 1
		end
		if not a.Fed then
			hungry += 1
		end
		if not a.Clean then
			dirty += 1
		end
	end
	local text = string.format("%s %s %d/%d", def.Icon, def.Name, #pen.Animals, def.Capacity)
	if ready > 0 then
		text ..= string.format("  ✅%d", ready)
	end
	if hungry > 0 then
		text ..= string.format("  🍽%d", hungry)
	end
	if dirty > 0 then
		text ..= string.format("  🧼%d", dirty)
	end
	return text
end

-- Что сделает кнопка ухода: собрать / покормить / помыть.
local function careAction(session: any, penId: string): string
	local pen = session.Data.Pens[penId]
	if not pen then
		return "Загон"
	end
	local feedId = (Config.Animals :: any)[(Config.Pens :: any)[penId].Animal].Feed
	local ready, hungry, dirty = false, false, false
	for _, a in pen.Animals do
		ready = ready or a.Ready
		hungry = hungry or not a.Fed
		dirty = dirty or not a.Clean
	end
	if ready then
		return "Собрать"
	elseif hungry and S.Farm.Count(session, feedId) > 0 then
		return "Покормить"
	elseif dirty then
		return "Помыть"
	elseif hungry then
		return "Нужен корм"
	end
	return "Загон"
end

function AnimalService.RefreshPenStatus(session: any, penId: string)
	if not session.Plot then
		return
	end
	local station = lotStation(session, penId)
	local label = station:FindFirstChild("Text", true) :: TextLabel?
	local pen = session.Data.Pens[penId]
	local def = (Config.Pens :: any)[penId]
	local lotPrompt = station:FindFirstChild("LotPrompt") :: ProximityPrompt?
	local care = station:FindFirstChild("CarePrompt") :: ProximityPrompt?
	local zoneOpen = S.Expansion.IsOpen(session, GameData.ZoneOfPen(penId))
	if lotPrompt then
		lotPrompt.Enabled = zoneOpen and not session.Data.Pens[penId]
	end
	if not zoneOpen then
		-- зона расширения ещё заросла: загона не видно
		if label then
			label.Text = ""
		end
		if care then
			care:Destroy()
		end
		return
	end
	if pen then
		if label then
			label.Text = penSummary(session, penId)
		end
		-- загон построен: всё делается одной кнопкой E (уход; если делать нечего — окно загона)
		if lotPrompt then
			lotPrompt.Enabled = false
		end
		if not care then
			local p = make("ProximityPrompt", { Name = "CarePrompt", ObjectText = def.Name, HoldDuration = 0.25, MaxActivationDistance = 11, RequiresLineOfSight = false }, nil)
			p:SetAttribute("Kind", "Care")
			p:SetAttribute("Id", penId)
			p.Parent = station
			care = p
		end
		(care :: ProximityPrompt).ActionText = careAction(session, penId)
	else
		if label then
			label.Text = string.format("🔒 %s %s · ур. %d · %d 💰", def.Icon, def.Name, def.Level, def.Cost)
		end
		if lotPrompt then
			lotPrompt.ActionText = "Построить"
			lotPrompt.KeyboardKeyCode = Enum.KeyCode.E
			lotPrompt.GamepadKeyCode = Enum.KeyCode.ButtonX
		end
		if care then
			care:Destroy()
		end
	end
end

function AnimalService.RenderPen(session: any, penId: string)
	if not session.Plot then
		return
	end
	local dyn = session.Plot.Dynamic
	local name = "Pen_" .. penId
	local old = dyn:FindFirstChild(name)
	if old then
		old:Destroy()
	end
	session.AnimalModels = session.AnimalModels or {}
	session.AnimalModels[penId] = {}
	local lot = session.Plot.PenLots[penId]
	local pen = session.Data.Pens[penId]
	local zoneOpen = S.Expansion.IsOpen(session, GameData.ZoneOfPen(penId))
	lot.Transparency = if pen or not zoneOpen then 1 else 0.15
	if pen and zoneOpen then
		local folder = Instance.new("Folder")
		folder.Name = name
		local lotCF = lot.CFrame * CFrame.new(0, -0.2, 0)
		buildPenStructure(folder, lotCF, penId)
		local now = os.time()
		for i, a in pen.Animals do
			local spot = SPOTS[i]
			if spot then
				local root = lotCF * CFrame.new(spot + Vector3.new(0, 0.6, 0)) * CFrame.Angles(0, -math.pi / 2, 0)
				local model = S.Models.BuildAnimal(a.Type, root, a.Name)
				-- область, по которой животное гуляет (в осях модели: X — поперёк загона, Z — вдоль)
				local box = WANDER[a.Type] or WANDER.Chicken
				model:SetAttribute("WanderBox", box)
				addStatus(model)
				local label = statusLabel(model)
				if label then
					label.Text = statusText(session, a, now)
				end
				mud(model, not a.Clean)
				model.Parent = folder
				session.AnimalModels[penId][i] = model
			end
		end
		folder.Parent = dyn
	end
	AnimalService.RefreshPenStatus(session, penId)
end

function AnimalService.RenderAll(session: any)
	for _, penId in Config.PenOrder do
		AnimalService.RenderPen(session, penId)
	end
end

local function refreshModels(session: any, penId: string)
	local pen = session.Data.Pens[penId]
	local models = session.AnimalModels and session.AnimalModels[penId]
	if not pen or not models then
		return
	end
	local now = os.time()
	for i, a in pen.Animals do
		local model = models[i]
		if model then
			local label = statusLabel(model)
			if label then
				label.Text = statusText(session, a, now)
				label.TextColor3 = if a.Ready then Color3.fromRGB(140, 255, 140) elseif not a.Fed then Color3.fromRGB(255, 170, 120) else Color3.new(1, 1, 1)
			end
			mud(model, not a.Clean)
		end
	end
	AnimalService.RefreshPenStatus(session, penId)
end

-- ---------------------------------------------------------------------
-- Действия
-- ---------------------------------------------------------------------
-- Анимация кормления или мытья: клиент (Creatures.luau) видит атрибут и проигрывает её.
local function playAnim(session: any, penId: string, index: number, kind: string)
	local models = session.AnimalModels and session.AnimalModels[penId]
	local model = models and models[index]
	if model then
		model:SetAttribute(kind .. "Until", workspace:GetServerTimeNow() + (if kind == "Eat" then 4 else 3))
	end
end

local function penOf(session: any, penId: any): any
	if type(penId) ~= "string" then
		return nil
	end
	return session.Data.Pens[penId]
end

function AnimalService.Feed(session: any, penId: any, silent: boolean?): (boolean, string?)
	local pen = penOf(session, penId)
	if not pen then
		return false, "Загон не построен"
	end
	local fed = 0
	local lacking: string? = nil
	for i, a in pen.Animals do
		if not a.Fed then
			local feedId = animalDef(a).Feed
			if S.Farm.Count(session, feedId) > 0 then
				S.Farm.RemoveItems(session, { [feedId] = 1 })
				a.Fed = true
				a.LastTick = os.time()
				fed += 1
				playAnim(session, penId, i, "Eat")
			else
				lacking = feedId
			end
		end
	end
	if fed == 0 then
		if lacking then
			if not silent then
				S.Players.Fx(session.Player, "NeedFeed", { Item = lacking })
			end
			return false, string.format("Нет корма: %s. Сделайте его на кормовом заводе.", GameData.ItemLabel(lacking))
		end
		return false, "Все животные сыты"
	end
	S.Rewards.Track(session, "Feed", fed)
	refreshModels(session, penId)
	if not silent then
		S.Players.Fx(session.Player, "Feed", { Count = fed })
	end
	S.Players.MarkDirty(session)
	return true, string.format("Покормлено: %d", fed)
end

function AnimalService.Wash(session: any, penId: any, silent: boolean?): (boolean, string?)
	local pen = penOf(session, penId)
	if not pen then
		return false, "Загон не построен"
	end
	local washed = 0
	for i, a in pen.Animals do
		if not a.Clean then
			a.Clean = true
			a.LastTick = os.time()
			washed += 1
			playAnim(session, penId, i, "Wash")
		end
	end
	if washed == 0 then
		return false, "Все животные чистые"
	end
	S.Rewards.Track(session, "Wash", washed)
	refreshModels(session, penId)
	if not silent then
		S.Players.Fx(session.Player, "Wash", { Count = washed })
	end
	S.Players.MarkDirty(session)
	return true, string.format("Помыто: %d", washed)
end

function AnimalService.Collect(session: any, penId: any, silent: boolean?): (boolean, string?)
	local pen = penOf(session, penId)
	if not pen then
		return false, "Загон не построен"
	end
	local got: { [string]: number } = {}
	local xp = 0
	local full = false
	for _, a in pen.Animals do
		if a.Ready then
			local product = animalDef(a).Product
			if S.Farm.FreeSpace(session) < 1 then
				full = true
				break
			end
			S.Farm.AddItems(session, { [product] = 1 })
			a.Ready = false
			got[product] = (got[product] or 0) + 1
			xp += GameData.Item(product).Xp
		end
	end
	local count = 0
	for _, n in got do
		count += n
	end
	if count == 0 then
		if full then
			if not silent then
				S.Players.Fx(session.Player, "BarnFull")
			end
			return false, "В амбаре нет места"
		end
		return false, "Пока нечего собирать"
	end
	S.Farm.AddXp(session, xp)
	S.Rewards.Track(session, "Collect", count)
	refreshModels(session, penId)
	if not silent then
		S.Players.Fx(session.Player, "Collect", { Items = got })
	end
	S.Players.MarkDirty(session)
	return true, "Собрано: " .. GameData.FormatItems(got) .. (if full then " (амбар полон)" else "")
end

-- Умная кнопка у загона: собрать → покормить → помыть.
function AnimalService.Care(session: any, penId: string): (boolean, string?)
	local action = careAction(session, penId)
	if action == "Собрать" then
		return AnimalService.Collect(session, penId)
	elseif action == "Покормить" then
		return AnimalService.Feed(session, penId)
	elseif action == "Помыть" then
		return AnimalService.Wash(session, penId)
	elseif action == "Нужен корм" then
		return AnimalService.Feed(session, penId)
	end
	S.Players.Fx(session.Player, "Open", { Name = "Pen", Arg = penId })
	return true
end

function AnimalService.BuyAnimal(session: any, kind: any): (boolean, string?)
	local def = type(kind) == "string" and (Config.Animals :: any)[kind]
	if not def or def.Rare then
		return false, "Это животное нельзя купить за монеты"
	end
	local data = session.Data
	local pen = data.Pens[def.Pen]
	local penDef = (Config.Pens :: any)[def.Pen]
	if not pen then
		return false, "Сначала постройте: " .. penDef.Name
	end
	if #pen.Animals >= penDef.Capacity then
		return false, penDef.Name .. " заполнен"
	end
	if data.Level < def.Level then
		return false, string.format("Нужен уровень %d", def.Level)
	end
	if not S.Farm.Spend(session, def.Cost) then
		return false, string.format("Нужно %d монет", def.Cost)
	end
	local a = S.Data.NewAnimal(kind, false)
	table.insert(pen.Animals, a)
	AnimalService.RenderPen(session, def.Pen)
	S.Players.Fx(session.Player, "NewAnimal", { Type = kind, Name = a.Name })
	S.Players.SaveSoon(session)
	return true, string.format("%s %s теперь живёт на ферме! Покормите и помойте её.", def.Icon, a.Name)
end

-- Редкое животное за Robux: сразу в загон или в очередь, если места нет.
function AnimalService.AddRare(session: any, kind: string)
	table.insert(session.Data.PendingAnimals, kind)
	local placed = AnimalService.PlacePending(session)
	if placed == 0 then
		local def = (Config.Animals :: any)[kind]
		local penDef = (Config.Pens :: any)[def.Pen]
		S.Players.Notify(session.Player, string.format("%s ждёт места: постройте или освободите %s.", def.Name, penDef.Name), "warn")
	end
end

function AnimalService.PlacePending(session: any): number
	local data = session.Data
	local placed = 0
	local i = 1
	while i <= #data.PendingAnimals do
		local kind = data.PendingAnimals[i]
		local def = (Config.Animals :: any)[kind]
		local pen = def and data.Pens[def.Pen]
		local penDef = def and (Config.Pens :: any)[def.Pen]
		if pen and #pen.Animals < penDef.Capacity then
			local a = S.Data.NewAnimal(kind, true)
			table.insert(pen.Animals, a)
			table.remove(data.PendingAnimals, i)
			placed += 1
			if session.Plot then
				AnimalService.RenderPen(session, def.Pen)
			end
			S.Players.Fx(session.Player, "NewAnimal", { Type = kind, Name = a.Name, Rare = true })
		elseif not def then
			table.remove(data.PendingAnimals, i)
		else
			i += 1
		end
	end
	if placed > 0 then
		S.Players.MarkDirty(session)
	end
	return placed
end

function AnimalService.Release(session: any, penId: any, index: any): (boolean, string?)
	local pen = penOf(session, penId)
	if not pen or type(index) ~= "number" or not pen.Animals[index] then
		return false, "Животное не найдено"
	end
	local a = table.remove(pen.Animals, index)
	AnimalService.RenderPen(session, penId)
	AnimalService.PlacePending(session)
	S.Players.MarkDirty(session)
	return true, string.format("%s переехала на соседнюю ферму", a.Name)
end

function AnimalService.FinishAll(session: any)
	local now = os.time()
	for penId, pen in session.Data.Pens do
		for _, a in pen.Animals do
			if AnimalService.Working(a) then
				a.Progress = AnimalService.Interval(session, a)
				a.LastTick = now - 1
			end
		end
		local _ = penId
	end
	AnimalService.Tick(session)
end

function AnimalService.Tick(session: any)
	local now = os.time()
	local data = session.Data
	for _, penId in Config.PenOrder do
		local pen = data.Pens[penId]
		if pen then
			local changed = false
			local i = 1
			while i <= #pen.Animals do
				local a = pen.Animals[i]
				local result = advance(session, a, now)
				if result == "Starved" then
					table.remove(pen.Animals, i)
					data.Stats.AnimalsStarved += 1
					changed = true
					S.Players.Fx(session.Player, "AnimalGone", { Name = a.Name, Type = a.Type })
				else
					if result == "Ready" then
						S.Players.Fx(session.Player, "AnimalReady", { Type = a.Type })
					end
					i += 1
				end
			end
			-- Помощник фермера
			if session.Owns.Farm_Helper and session.Plot then
				AnimalService.Collect(session, penId, true)
				AnimalService.Feed(session, penId, true)
				AnimalService.Wash(session, penId, true)
			end
			if changed then
				AnimalService.RenderPen(session, penId)
				S.Players.MarkDirty(session)
			elseif session.Plot then
				refreshModels(session, penId)
			end
		end
	end
end

-- Сводка для клиента.
function AnimalService.Snapshot(session: any): any
	local out = {}
	local now = os.time()
	for _, penId in Config.PenOrder do
		local pen = session.Data.Pens[penId]
		if pen then
			local animals = {}
			for i, a in pen.Animals do
				local speed = if S.Farm.BoostActive(session) then Config.Boost.Multiplier else 1
				table.insert(animals, {
					Index = i,
					Type = a.Type,
					Name = a.Name,
					Fed = a.Fed,
					Clean = a.Clean,
					Ready = a.Ready,
					ReadyAt = if AnimalService.Working(a) then now + (AnimalService.Interval(session, a) - a.Progress) / speed else 0,
					StarveAt = if a.Fed then 0 else AnimalService.StarveAt(a),
				})
			end
			out[penId] = animals
		end
	end
	return out
end

function AnimalService.Setup(session: any)
	AnimalService.Tick(session)
	AnimalService.PlacePending(session)
end

function AnimalService.Cleanup(session: any)
	if session.Plot then
		for _, penId in Config.PenOrder do
			local lot = session.Plot.PenLots[penId]
			lot.Transparency = if GameData.ZoneOfPen(penId) then 1 else 0.15
			local station = lot:FindFirstChild("Station")
			if station then
				local label = station:FindFirstChild("Text", true) :: TextLabel?
				if label then
					label.Text = ""
				end
				local care = station:FindFirstChild("CarePrompt")
				if care then
					care:Destroy()
				end
			end
		end
	end
	session.AnimalModels = nil
end

-- Сохранение времени при выходе: прогресс считается до момента выхода.
function AnimalService.Flush(session: any)
	local now = os.time()
	for _, pen in session.Data.Pens do
		for _, a in pen.Animals do
			advance(session, a, now)
		end
	end
end

function AnimalService.Init(services: any)
	S = services
	local P = S.Players
	P.RegisterAction("Feed", function(session, payload): ...any
		return AnimalService.Feed(session, payload)
	end)
	P.RegisterAction("Wash", function(session, payload): ...any
		return AnimalService.Wash(session, payload)
	end)
	P.RegisterAction("Collect", function(session, payload): ...any
		return AnimalService.Collect(session, payload)
	end)
	P.RegisterAction("BuyAnimal", function(session, payload): ...any
		return AnimalService.BuyAnimal(session, payload)
	end)
	P.RegisterAction("ReleaseAnimal", function(session, payload): ...any
		if type(payload) ~= "table" then
			return false, "Некорректный запрос"
		end
		return AnimalService.Release(session, payload.Pen, payload.Index)
	end)
	P.RegisterPrompt("Care", true, function(session, prompt)
		local id = prompt:GetAttribute("Id")
		if type(id) ~= "string" then
			return
		end
		local ok, msg = AnimalService.Care(session, id)
		if msg then
			P.Notify(session.Player, msg, if ok then "success" else "warn")
		end
	end)
	P.RegisterPrompt("Pen", true, function(session, prompt)
		local id = prompt:GetAttribute("Id")
		if type(id) ~= "string" then
			return
		end
		if session.Data.Pens[id] then
			P.Fx(session.Player, "Open", { Name = "Pen", Arg = id })
		else
			P.Fx(session.Player, "Open", { Name = "Build", Arg = { Kind = "Pen", Id = id } })
		end
	end)
end

function AnimalService.Start()
	task.spawn(function()
		while true do
			task.wait(1)
			for _, session in S.Players.All() do
				AnimalService.Tick(session)
			end
		end
	end)
end

return AnimalService
