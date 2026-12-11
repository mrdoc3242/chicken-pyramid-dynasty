--!strict
-- Курицы: основная курица династии и наследники (вылупленные из купленных яиц).
-- Кладка по таймеру, мутации, Яйца Роялти (каждое 5-е у наследника), сбор, автосбор,
-- вылупление, музей.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local GameData = require(ReplicatedStorage.Shared.GameData)

local ChickenService = {}
local S: any = nil

local NEST_KEYS = { "main", "heir1", "heir2" }

local function nestPart(session: any, key: string): BasePart
	if key == "main" then
		return session.Plot.MainNest
	elseif key == "heir1" then
		return session.Plot.HeirNests[1]
	end
	return session.Plot.HeirNests[2]
end

local function nestRoot(session: any, key: string): CFrame
	local nest = nestPart(session, key)
	return CFrame.new(nest.Position + Vector3.new(0, 1.0, 0)) * session.Plot.CFrame.Rotation
end

local function playSoundAt(part: BasePart, soundId: string, volume: number)
	local sound = Instance.new("Sound")
	sound.SoundId = soundId
	sound.Volume = volume
	sound.RollOffMaxDistance = 120
	sound.Parent = part
	sound:Play()
	task.delay(4, function()
		sound:Destroy()
	end)
end

function ChickenService.HeirSlotCount(session: any): number
	return 1 + (session.Owns.Second_Chicken and 1 or 0)
end

-- Интервал кладки с учётом круга, горячей цепи и удачи сервера.
function ChickenService.GetInterval(session: any, isHeir: boolean): number
	local data = session.Data
	local speed = Config.Laying.CircleMultiplier ^ (data.Circle - 1)
	local bonus = 1
	if S.Chain.IsHot(session) then
		bonus += Config.Laying.HotChainBonus
	end
	if S.Players.ServerLuckUntil() > os.time() then
		bonus += Config.Laying.ServerLuckBonus
	end
	local interval = Config.Laying.BaseInterval / (speed * bonus)
	if isHeir then
		interval *= Config.Laying.HeirIntervalMultiplier
	end
	return interval
end

local function rollRarity(session: any): string
	local genes = session.Owns.Golden_Genes and 2 or 1
	local tierBonus = 1 + session.Data.PyramidTier * 0.05
	local weights: { [string]: number } = {}
	local total = 0
	for _, id in GameData.RollOrder do
		local r = GameData.Rarities[id]
		local w = r.Weight
		if r.IsMutation then
			w *= genes * tierBonus
		end
		weights[id] = w
		total += w
	end
	local roll = math.random() * total
	for _, id in GameData.RollOrder do
		roll -= weights[id]
		if roll <= 0 then
			return id
		end
	end
	return "Common"
end

local function currentEggTier(data: any): number
	-- Яйца несутся «под строящийся ярус»; яйца 9-го яруса достраивают Вершину.
	return math.clamp(data.PyramidTier + 1, 1, Config.Pyramid.Tiers - 1)
end

function ChickenService.NewEgg(session: any, fields: { [string]: any }): any
	local data = session.Data
	local egg = {
		EggId = S.Data.NewEggId(data, session.UserId),
		Rarity = "Common",
		Tier = currentEggTier(data),
		CreatorUserId = session.UserId,
		CreatorName = session.Player.DisplayName,
		AncestorUserId = session.UserId,
		AncestorName = session.Player.DisplayName,
		AncestorAssetId = 0,
		AncestorAssetType = "",
		Generation = 1,
		IsRoyalty = false,
		Purchased = false,
		LaidAt = os.time(),
	}
	for k, v in fields do
		(egg :: any)[k] = v
	end
	return egg
end

local function refreshNestPrompt(session: any, key: string)
	local nest = nestPart(session, key)
	local prompt = nest:FindFirstChild("CollectPrompt") :: ProximityPrompt?
	if prompt then
		local count = #session.NestEggs[key]
		prompt.Enabled = count > 0
		prompt.ActionText = string.format("Собрать яйца (%d)", count)
	end
	-- Подсветка гнезда и счётчик яиц над ним
	local ring = nest:FindFirstChild("ReadyRing") :: BasePart?
	if ring then
		local count = #session.NestEggs[key]
		ring.Transparency = count > 0 and 0.55 or 1
		local fx = ring:FindFirstChild("ReadySparkle") :: ParticleEmitter?
		if fx then
			fx.Enabled = count > 0
		end
	end
	local gui = nest:FindFirstChild("EggCount") :: BillboardGui?
	if gui then
		local count = #session.NestEggs[key]
		gui.Enabled = count > 0
		local label = gui:FindFirstChild("Count", true) :: TextLabel?
		if label then
			label.Text = string.format("🥚 x%d", count)
		end
	end
end

local function nestSpotCFrame(session: any, key: string, index: number): CFrame
	local angle = (index - 1) / Config.Laying.MaxEggsInNest * math.pi * 2 + math.pi / 6
	return nestRoot(session, key) * CFrame.new(math.cos(angle) * 2.9, -0.2, math.sin(angle) * 2.9)
end

local function renderNest(session: any, key: string)
	local list = session.NestEggs[key]
	for i, entry in list do
		if entry.Model then
			entry.Model:Destroy()
		end
		local model = S.Models.BuildEgg(nestSpotCFrame(session, key, i), entry.Egg.Rarity, entry.Egg.IsRoyalty, 0.75)
		model.Parent = session.Plot.Model
		entry.Model = model
	end
	refreshNestPrompt(session, key)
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

local function layEgg(session: any, key: string)
	local data = session.Data
	local egg
	if key == "main" then
		local chicken = data.ActiveChicken
		chicken.EggsLaid += 1
		egg = ChickenService.NewEgg(session, {
			Rarity = rollRarity(session),
			Generation = chicken.Generation,
		})
	else
		local index = key == "heir1" and 1 or 2
		local heir = data.HeirChickens[tostring(index)]
		if not heir then
			return
		end
		heir.EggsLaid += 1
		local isRoyalty = heir.EggsLaid % Config.Royalty.EveryNth == 0
		if isRoyalty and data.RoyaltySkipCredits > 0 then
			data.RoyaltySkipCredits -= 1
			isRoyalty = false
			S.Players.Notify(session.Player, "Слот роялти выкуплен: это яйцо полностью ваше.", "gold")
		end
		egg = ChickenService.NewEgg(session, {
			Rarity = rollRarity(session),
			Generation = heir.Generation,
			AncestorUserId = heir.AncestorUserId,
			AncestorName = heir.AncestorName,
			AncestorAssetId = isRoyalty and heir.AncestorAssetId or 0,
			AncestorAssetType = isRoyalty and heir.AncestorAssetType or "",
			IsRoyalty = isRoyalty,
		})
		if isRoyalty then
			S.Players.Notify(session.Player, string.format("Яйцо Роялти! Его продажа целиком идёт создателю рода — %s.", heir.AncestorName), "gold")
		end
	end
	data.EggsLaid += 1

	playSoundAt(nestPart(session, key), Config.Sounds.Lay, 0.5)

	if session.Owns.Auto_Collect and addToInventory(session, egg) then
		S.Players.Fx(session.Player, "EggCollected", { Count = 1, Rarity = egg.Rarity })
	else
		table.insert(session.NestEggs[key], { Egg = egg })
		renderNest(session, key)
	end
	if egg.Rarity ~= "Common" then
		S.Players.Notify(session.Player, "Мутация! " .. GameData.GetEggDisplayName(egg), "gold")
	end
	S.Players.MarkDirty(session)
end

function ChickenService.Collect(session: any, key: string): (boolean, string?)
	local list = session.NestEggs[key]
	if not list or #list == 0 then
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
	renderNest(session, key)
	S.Players.MarkDirty(session)
	if collected == 0 then
		return false, "Рюкзак полон (" .. Config.Inventory.MaxEggs .. "). Продайте или освободите место."
	end
	playSoundAt(nestPart(session, key), Config.Sounds.Collect, 0.6)
	local ring = nestPart(session, key):FindFirstChild("ReadyRing")
	local fx = ring and ring:FindFirstChild("ReadySparkle") :: ParticleEmitter?
	if fx then
		fx:Emit(30)
	end
	S.Players.Fx(session.Player, "EggCollected", { Count = collected })
	return true, string.format("Собрано яиц: %d", collected)
end

local function destroyModel(session: any, key: string)
	local m = session.ChickenModels[key]
	if m then
		m:Destroy()
		session.ChickenModels[key] = nil
	end
end

function ChickenService.RefreshMainModel(session: any)
	destroyModel(session, "main")
	local chicken = session.Data.ActiveChicken
	if chicken.State ~= "Alive" then
		return
	end
	local stage = S.Models.StageForTier(session.Data.PyramidTier)
	local model = S.Models.BuildChicken(nestRoot(session, "main"), stage, {
		Name = string.format("%s · Круг %s", chicken.Name, GameData.Roman(session.Data.Circle)),
	})
	model.Parent = session.Plot.Model
	session.ChickenModels.main = model
end

local function spawnHeirModel(session: any, index: number)
	local key = "heir" .. index
	destroyModel(session, key)
	local heir = session.Data.HeirChickens[tostring(index)]
	if not heir then
		return
	end
	local model = S.Models.BuildChicken(nestRoot(session, key), "Hen", {
		Heir = true,
		Name = string.format("%s · род %s · пок. %d", heir.Name, heir.AncestorName, heir.Generation),
	})
	model.Parent = session.Plot.Model
	session.ChickenModels[key] = model
end

local function refreshNestSigns(session: any)
	local slots = ChickenService.HeirSlotCount(session)
	for i, nest in session.Plot.HeirNests do
		local sign = session.Plot.Model:FindFirstChild(nest.Name .. "_Sign") :: BasePart?
		if sign then
			local gui = sign:FindFirstChild("Gui") :: SurfaceGui?
			local frame = gui and gui:FindFirstChildOfClass("Frame")
			local title = frame and frame:FindFirstChild("Title") :: TextLabel?
			if title then
				if i > slots then
					title.Text = "🔒 Второе гнездо"
				elseif session.Data.HeirChickens[tostring(i)] then
					title.Text = "Наследник"
				else
					title.Text = "Свободно: вылупите яйцо"
				end
			end
		end
	end
end

function ChickenService.Setup(session: any)
	for _, key in NEST_KEYS do
		nestPart(session, key):SetAttribute("NestKey", key)
	end
	ChickenService.RefreshMainModel(session)
	for i = 1, 2 do
		if i <= ChickenService.HeirSlotCount(session) then
			spawnHeirModel(session, i)
		end
	end
	refreshNestSigns(session)
	for _, key in NEST_KEYS do
		refreshNestPrompt(session, key)
	end
end

function ChickenService.OnOwnershipChanged(session: any)
	if session.Loaded and session.Plot then
		for i = 1, 2 do
			if i <= ChickenService.HeirSlotCount(session) then
				if not session.ChickenModels["heir" .. i] then
					spawnHeirModel(session, i)
				end
			end
		end
		refreshNestSigns(session)
	end
end

function ChickenService.Cleanup(session: any)
	for _, key in NEST_KEYS do
		local list = session.NestEggs[key]
		for _, entry in list do
			-- Несобранные яйца не теряются: переносим в рюкзак (с небольшим запасом сверх лимита).
			if #session.Data.Inventory < Config.Inventory.MaxEggs + Config.Laying.MaxEggsInNest then
				table.insert(session.Data.Inventory, entry.Egg)
			end
			if entry.Model then
				entry.Model:Destroy()
			end
		end
		session.NestEggs[key] = {}
		destroyModel(session, key)
		if session.Plot then
			refreshNestPrompt(session, key)
		end
	end
	if session.Plot then
		local museumFolder = session.Plot.Model:FindFirstChild("MuseumEggs")
		if museumFolder then
			museumFolder:Destroy()
		end
	end
end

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

function ChickenService.RenderMuseum(session: any)
	local plotModel = session.Plot.Model
	local folder = plotModel:FindFirstChild("MuseumEggs")
	if folder then
		folder:Destroy()
	end
	local f = Instance.new("Folder")
	f.Name = "MuseumEggs"
	f.Parent = plotModel
	for i, egg in session.Data.Museum do
		local spot = session.Plot.MuseumSpots[i]
		if spot then
			local model = S.Models.BuildEgg(spot.CFrame, egg.Rarity, egg.IsRoyalty, 1)
			model.Parent = f
			local gui = Instance.new("BillboardGui")
			gui.Size = UDim2.fromOffset(150, 40)
			gui.StudsOffset = Vector3.new(0, 2.6, 0)
			gui.MaxDistance = 40
			gui.LightInfluence = 0
			local label = Instance.new("TextLabel")
			label.BackgroundTransparency = 1
			label.Size = UDim2.fromScale(1, 1)
			label.TextScaled = true
			label.Font = Enum.Font.GothamMedium
			label.TextColor3 = Color3.new(1, 1, 1)
			label.TextStrokeTransparency = 0.4
			label.Text = string.format("%s\nот %s", GameData.Rarities[egg.Rarity] and GameData.Rarities[egg.Rarity].Name or egg.Rarity, egg.CreatorName)
			label.Parent = gui
			gui.Parent = model.PrimaryPart
		end
	end
end

-- Вылупление купленного яйца: курица-наследник с сохранением предка.
function ChickenService.Hatch(session: any, eggId: string): (boolean, string?)
	local egg = ChickenService.FindInventoryEgg(session, eggId)
	if not egg then
		return false, "Яйцо не найдено"
	end
	if not egg.Purchased then
		return false, "Вылупить можно только купленное яйцо"
	end
	local slots = ChickenService.HeirSlotCount(session)
	local freeIndex: number? = nil
	for i = 1, slots do
		if not session.Data.HeirChickens[tostring(i)] then
			freeIndex = i
			break
		end
	end
	if not freeIndex then
		return false, slots < 2 and "Гнездо наследника занято. Второе гнездо — пропуск «Второе гнездо»." or "Оба гнезда наследников заняты"
	end
	ChickenService.RemoveInventoryEgg(session, eggId)
	local heir = {
		Name = S.Data.RandomChickenName(),
		AncestorUserId = egg.HatchAncestorUserId or egg.CreatorUserId,
		AncestorName = egg.HatchAncestorName or egg.CreatorName,
		AncestorAssetId = egg.HatchAssetId or 0,
		AncestorAssetType = egg.HatchAssetType or "GamePass",
		Generation = (egg.Generation or 1) + 1,
		EggsLaid = 0,
		HatchedAt = os.time(),
		FromRarity = egg.Rarity,
	}
	session.Data.HeirChickens[tostring(freeIndex)] = heir
	session.Data.Stats.EggsHatched += 1
	session.LayProgress["heir" .. freeIndex] = 0
	spawnHeirModel(session, freeIndex)
	refreshNestSigns(session)
	S.Players.Credit(heir.AncestorUserId, { Descendants = 1 })
	S.Players.Fx(session.Player, "Hatch", { Name = heir.Name })
	S.Players.MarkDirty(session)
	S.Players.SaveSoon(session)
	return true, string.format("Вылупилась %s! Каждое %d-е её яйцо — Яйцо Роялти для рода %s.", heir.Name, Config.Royalty.EveryNth, heir.AncestorName)
end

function ChickenService.PutInMuseum(session: any, eggId: string): (boolean, string?)
	local egg = ChickenService.FindInventoryEgg(session, eggId)
	if not egg then
		return false, "Яйцо не найдено"
	end
	if not egg.Purchased then
		return false, "В музей ставятся купленные яйца"
	end
	if #session.Data.Museum >= Config.Inventory.MaxMuseum then
		return false, "Музей заполнен"
	end
	ChickenService.RemoveInventoryEgg(session, eggId)
	table.insert(session.Data.Museum, egg)
	ChickenService.RenderMuseum(session)
	S.Players.MarkDirty(session)
	return true, "Яйцо выставлено в Музее"
end

function ChickenService.Init(services: any)
	S = services
	local P = S.Players

	P.RegisterAction("Collect", function(session, payload): ...any
		local key: string = if type(payload) == "string" then payload else "main"
		if not table.find(NEST_KEYS, key) then
			return false, "Неизвестное гнездо"
		end
		return ChickenService.Collect(session, key)
	end)
	P.RegisterAction("CollectAll", function(session): ...any
		local total = 0
		for _, key in NEST_KEYS do
			if #session.NestEggs[key] > 0 then
				local before = #session.Data.Inventory
				ChickenService.Collect(session, key)
				total += #session.Data.Inventory - before
			end
		end
		return total > 0, total > 0 and ("Собрано: " .. total) or "Нечего собирать или рюкзак полон"
	end)
	P.RegisterAction("Hatch", function(session, payload): ...any
		if type(payload) ~= "string" then
			return false, "Некорректное яйцо"
		end
		return ChickenService.Hatch(session, payload)
	end)
	P.RegisterAction("Museum", function(session, payload): ...any
		if type(payload) ~= "string" then
			return false, "Некорректное яйцо"
		end
		return ChickenService.PutInMuseum(session, payload)
	end)
	P.RegisterAction("MuseumRemove", function(session, payload): ...any
		if type(payload) ~= "number" then
			return false, "Некорректный слот"
		end
		local egg = session.Data.Museum[payload]
		if not egg then
			return false, "Пусто"
		end
		if not addToInventory(session, egg) then
			return false, "Рюкзак полон"
		end
		table.remove(session.Data.Museum, payload)
		ChickenService.RenderMuseum(session)
		P.MarkDirty(session)
		return true, "Яйцо возвращено в рюкзак"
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
		return true, "Яйцо отпущено"
	end)
	P.RegisterAction("ReleaseHeir", function(session, payload): ...any
		if payload ~= 1 and payload ~= 2 then
			return false, "Некорректное гнездо"
		end
		if not session.Data.HeirChickens[tostring(payload)] then
			return false, "Гнездо пусто"
		end
		local key = "heir" .. payload
		ChickenService.Collect(session, key)
		for _, entry in session.NestEggs[key] do
			if entry.Model then
				entry.Model:Destroy()
			end
		end
		session.NestEggs[key] = {}
		refreshNestPrompt(session, key)
		session.Data.HeirChickens[tostring(payload)] = nil
		destroyModel(session, key)
		refreshNestSigns(session)
		P.MarkDirty(session)
		return true, "Наследник отпущен на волю"
	end)
end

function ChickenService.Start()
	local last = os.clock()
	task.spawn(function()
		while true do
			task.wait(0.5)
			local now = os.clock()
			local dt = now - last
			last = now
			for _, session in S.Players.All() do
				if session.Plot then
					local data = session.Data
					-- Основная курица несётся только пока жива и не на вершине.
					if data.ActiveChicken.State == "Alive" and data.PyramidTier < Config.Pyramid.Tiers then
						if #session.NestEggs.main < Config.Laying.MaxEggsInNest then
							session.LayProgress.main += dt / ChickenService.GetInterval(session, false)
							if session.LayProgress.main >= 1 then
								session.LayProgress.main = 0
								layEgg(session, "main")
							end
						end
					end
					for i = 1, ChickenService.HeirSlotCount(session) do
						local key = "heir" .. i
						if data.HeirChickens[tostring(i)] and #session.NestEggs[key] < Config.Laying.MaxEggsInNest then
							session.LayProgress[key] += dt / ChickenService.GetInterval(session, true)
							if session.LayProgress[key] >= 1 then
								session.LayProgress[key] = 0
								layEgg(session, key)
							end
						end
					end
				end
			end
		end
	end)
end

-- Мгновенная кладка основной курицы (первое яйцо в обучении).
function ChickenService.LayNow(session: any)
	layEgg(session, "main")
end

-- Для отладки в Studio: мгновенная кладка.
function ChickenService.DebugLay(session: any)
	layEgg(session, "main")
	for i = 1, ChickenService.HeirSlotCount(session) do
		if session.Data.HeirChickens[tostring(i)] then
			layEgg(session, "heir" .. i)
		end
	end
end

return ChickenService
