--!strict
-- Жизненный цикл игрока: загрузка профиля, выдача участка, снимок состояния для клиента,
-- маршрутизация действий клиента (с лимитом частоты), начисления, автосейв, BindToClose.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Config = require(ReplicatedStorage.Shared.Config)
local GameData = require(ReplicatedStorage.Shared.GameData)
local Remotes = require(ReplicatedStorage.Shared.Remotes)

local PlayerService = {}

local S: any = nil
local Sessions: { [Player]: any } = {}
local plotOwners: { [number]: Player } = {}
local actionHandlers: { [string]: (session: any, payload: any) -> ...any } = {}
local rateBuckets: { [Player]: { Count: number, Reset: number } } = {}

local StateEvent: RemoteEvent
local NotifyEvent: RemoteEvent
local GlobalEvent: RemoteEvent
local FxEvent: RemoteEvent

PlayerService.Sessions = Sessions

function PlayerService.Get(player: Player): any
	return Sessions[player]
end

function PlayerService.GetByUserId(userId: number): any
	local p = Players:GetPlayerByUserId(userId)
	if p then
		return Sessions[p]
	end
	return nil
end

function PlayerService.All(): { any }
	local out = {}
	for _, s in Sessions do
		if s.Loaded then
			table.insert(out, s)
		end
	end
	return out
end

function PlayerService.WaitForSession(player: Player, timeout: number): any
	local deadline = os.clock() + timeout
	while os.clock() < deadline do
		local s = Sessions[player]
		if s and s.Loaded then
			return s
		end
		if not player.Parent then
			return nil
		end
		task.wait(0.25)
	end
	return nil
end

function PlayerService.RegisterAction(name: string, handler: (session: any, payload: any) -> ...any)
	actionHandlers[name] = handler
end

function PlayerService.Notify(player: Player, text: string, kind: string?)
	NotifyEvent:FireClient(player, text, kind or "info")
end

function PlayerService.Fx(player: Player, kind: string, payload: any?)
	FxEvent:FireClient(player, kind, payload)
end

function PlayerService.Global(kind: string, payload: any?)
	GlobalEvent:FireAllClients(kind, payload)
end

function PlayerService.MarkDirty(session: any)
	if not session or session.PushQueued then
		return
	end
	session.PushQueued = true
	task.delay(0.15, function()
		session.PushQueued = false
		if Sessions[session.Player] == session then
			PlayerService.PushState(session)
		end
	end)
end

function PlayerService.ServerLuckUntil(): number
	return (Workspace:GetAttribute("ServerLuckUntil") :: number?) or 0
end

local function eggForClient(egg: any): any
	return {
		EggId = egg.EggId,
		Rarity = egg.Rarity,
		Tier = egg.Tier,
		CreatorName = egg.CreatorName,
		CreatorUserId = egg.CreatorUserId,
		AncestorName = egg.AncestorName,
		AncestorUserId = egg.AncestorUserId,
		Generation = egg.Generation,
		IsRoyalty = egg.IsRoyalty,
		Purchased = egg.Purchased,
		PurchasedFrom = egg.PurchasedFrom,
		DisplayName = GameData.GetEggDisplayName(egg),
		MinPrice = GameData.GetEggMinPrice(egg),
		MaxPrice = if egg.Rarity == "Deathbed" or egg.Rarity == "Apex" then nil else GameData.GetTierPrice(egg.Tier).Max,
	}
end

function PlayerService.BuildSnapshot(session: any): any
	local data = session.Data
	local style = GameData.GetCircleStyle(data.Circle)
	local inventory = {}
	for _, egg in data.Inventory do
		table.insert(inventory, eggForClient(egg))
	end
	local museum = {}
	for _, egg in data.Museum do
		table.insert(museum, eggForClient(egg))
	end
	local heirs = {}
	for i, h in data.HeirChickens do
		heirs[i] = {
			Name = h.Name,
			AncestorName = h.AncestorName,
			Generation = h.Generation,
			EggsLaid = h.EggsLaid,
			NextRoyaltyIn = Config.Royalty.EveryNth - (h.EggsLaid % Config.Royalty.EveryNth),
		}
	end
	local nestCounts = {}
	for key, list in session.NestEggs do
		nestCounts[key] = #list
	end
	local tierBuilding = math.min(data.PyramidTier + 1, Config.Pyramid.Tiers)
	return {
		UserId = session.UserId,
		Circle = data.Circle,
		CircleRoman = GameData.Roman(data.Circle),
		MaterialName = style.Name,
		Title = style.Title,
		PyramidTier = data.PyramidTier,
		PyramidSteps = data.PyramidSteps,
		StepsNeeded = GameData.StepsForTier(Config.Pyramid.StepsPerTier, tierBuilding),
		MaxTiers = Config.Pyramid.Tiers,
		TotalRobuxEarned = data.TotalRobuxEarned,
		RoyaltyRobuxEarned = data.RoyaltyRobuxEarned,
		EggsSold = data.EggsSold,
		EggsLaid = data.EggsLaid,
		ChainExpiresAt = data.ChainExpiresAt,
		ServerLuckUntil = PlayerService.ServerLuckUntil(),
		Inventory = inventory,
		InventoryMax = Config.Inventory.MaxEggs,
		Museum = museum,
		MuseumMax = Config.Inventory.MaxMuseum,
		Listings = data.Listings,
		BoothSlots = S.Booths.SlotCount(session),
		Owns = session.Owns,
		Chicken = {
			Name = data.ActiveChicken.Name,
			State = data.ActiveChicken.State,
			EggsLaid = data.ActiveChicken.EggsLaid,
			Generation = data.ActiveChicken.Generation,
		},
		Heirs = heirs,
		HeirSlots = S.Chickens.HeirSlotCount(session),
		NestCounts = nestCounts,
		PendingLetter = data.PendingLetter,
		TutorialDone = data.TutorialDone == true,
		FinaleDeadline = session.FinaleDeadline or 0,
		ExtendCredits = data.ExtendCredits,
		RoyaltySkipCredits = data.RoyaltySkipCredits,
		Memorials = data.MemorialList,
		AncestorData = data.AncestorData,
		LayInterval = S.Chickens.GetInterval(session, false),
		Hot = S.Chain.IsHot(session),
		DataMode = S.Data.Mode,
		IsStudio = RunService:IsStudio(),
		GamePasses = Config.GamePasses,
		DevProducts = Config.DevProducts,
		PlatformFee = Config.PlatformFee,
		AutoFetch = Config.AutoFetch.Enabled,
	}
end

function PlayerService.PushState(session: any)
	if not session.Loaded then
		return
	end
	StateEvent:FireClient(session.Player, PlayerService.BuildSnapshot(session))
end

-- Начисление пользователю: напрямую, если он на этом сервере, иначе через почтовый ящик.
function PlayerService.Credit(userId: number, delta: any)
	local session = PlayerService.GetByUserId(userId)
	if session and session.Loaded then
		PlayerService.ApplyDelta(session, delta)
	else
		task.spawn(S.Data.AddToInbox, userId, delta)
	end
end

function PlayerService.ApplyDelta(session: any, delta: any)
	local data = session.Data
	local robux = delta.Robux or 0
	local royalty = delta.Royalty or 0
	data.TotalRobuxEarned += robux + royalty
	data.RoyaltyRobuxEarned += royalty
	data.EggsSold += delta.Sold or 0
	data.AncestorData.RoyaltyEggsSold += delta.RoyaltySold or 0
	data.AncestorData.DescendantsHatched += delta.Descendants or 0
	if royalty > 0 then
		PlayerService.Notify(session.Player, string.format("Роялти создателя: ваша династия принесла %d R$ (до комиссии Roblox).", royalty), "gold")
	end
	if (delta.Descendants or 0) > 0 then
		PlayerService.Notify(session.Player, "Из вашего яйца вылупился наследник! Династия растёт.", "gold")
	end
	if (delta.ChainSeconds or 0) > 0 then
		S.Chain.Extend(session, delta.ChainSeconds, nil)
	end
	if (delta.Steps or 0) > 0 then
		S.Pyramid.AddSteps(session, delta.Steps)
	end
	PlayerService.MarkDirty(session)
end

function PlayerService.SaveSession(session: any, release: boolean?): boolean
	if not session.Loaded then
		return false
	end
	return S.Data.Save(session.UserId, session.Data, release)
end

function PlayerService.SaveSoon(session: any)
	if session.SaveQueued then
		return
	end
	session.SaveQueued = true
	task.delay(3, function()
		session.SaveQueued = false
		if Sessions[session.Player] == session then
			PlayerService.SaveSession(session, false)
		end
	end)
end

function PlayerService.UpdateTitle(session: any)
	local character = session.Player.Character
	if not character then
		return
	end
	local head = character:FindFirstChild("Head")
	if not head then
		return
	end
	local gui = head:FindFirstChild("CP_Title") :: BillboardGui?
	if not gui then
		local g = Instance.new("BillboardGui")
		g.Name = "CP_Title"
		g.Size = UDim2.fromOffset(260, 44)
		g.StudsOffset = Vector3.new(0, 2.6, 0)
		g.MaxDistance = 90
		g.LightInfluence = 0
		local label = Instance.new("TextLabel")
		label.Name = "Label"
		label.BackgroundTransparency = 1
		label.Size = UDim2.fromScale(1, 1)
		label.Font = Enum.Font.GothamBold
		label.TextScaled = true
		label.TextStrokeTransparency = 0.3
		label.Parent = g
		g.Parent = head
		gui = g
	end
	local label = (gui :: BillboardGui):FindFirstChild("Label") :: TextLabel
	local style = GameData.GetCircleStyle(session.Data.Circle)
	local hot = S.Chain.IsHot(session)
	label.Text = string.format("Круг %s · %s%s", GameData.Roman(session.Data.Circle), style.Title, hot and " 🔥" or "")
	label.TextColor3 = hot and Color3.fromRGB(255, 190, 60) or Color3.fromRGB(235, 235, 245)
end

local function teleportToPlot(session: any)
	local character = session.Player.Character
	if character and session.Plot then
		character:PivotTo(session.Plot.Spawn)
	end
end

function PlayerService.TeleportCharacter(player: Player, cf: CFrame)
	local character = player.Character
	if character then
		character:PivotTo(cf)
	end
end

local function claimInbox(session: any)
	local delta = S.Data.ClaimInbox(session.UserId)
	if delta and Sessions[session.Player] == session then
		local robux = (delta.Robux or 0) + (delta.Royalty or 0)
		if robux > 0 or (delta.Steps or 0) > 0 then
			PlayerService.Notify(session.Player, string.format("Пока вас не было: +%d R$ продаж/роялти, +%d шагов пирамиды.", robux, delta.Steps or 0), "gold")
		end
		PlayerService.ApplyDelta(session, delta)
	end
end

local function assignPlot(player: Player): any
	for _, plot in S.Plots do
		if not plotOwners[plot.Index] then
			plotOwners[plot.Index] = player
			return plot
		end
	end
	return nil
end

local function onPlayerAdded(player: Player)
	local session = {
		Player = player,
		UserId = player.UserId,
		Name = player.DisplayName,
		Loaded = false,
		Owns = {},
		NestEggs = { main = {}, heir1 = {}, heir2 = {} },
		LayProgress = { main = 0, heir1 = 0, heir2 = 0 },
		ChickenModels = {},
		LastInvite = 0,
		FinaleDeadline = 0,
	}
	Sessions[player] = session

	local data, err = S.Data.Load(player.UserId)
	if not player.Parent then
		if data then
			S.Data.Save(player.UserId, data, true)
		end
		Sessions[player] = nil
		return
	end
	if not data then
		player:Kick("Не удалось загрузить прогресс (" .. tostring(err) .. "). Пожалуйста, перезайдите через минуту.")
		Sessions[player] = nil
		return
	end
	session.Data = data

	local plot = assignPlot(player)
	if not plot then
		player:Kick("Сервер заполнен: все участки заняты.")
		Sessions[player] = nil
		return
	end
	session.Plot = plot
	plot.Model:SetAttribute("OwnerUserId", player.UserId)
	plot.OwnerLabel.Text = player.DisplayName

	S.Market.RefreshOwnership(session)
	session.Loaded = true

	S.Booths.Sanitize(session)
	S.Pyramid.Render(session, false)
	S.Finale.OnLoad(session)
	S.Chickens.Setup(session)
	S.Chickens.RenderMuseum(session)
	S.Finale.RenderMemorials(session)
	S.Booths.AssignVip(session)
	S.Booths.Render(session)
	S.Chain.OnPlayerJoined(session)

	if player.Character then
		teleportToPlot(session)
		PlayerService.UpdateTitle(session)
	end
	PlayerService.PushState(session)
	if S.Data.Mode == "Memory" then
		PlayerService.Notify(player, "Режим теста: DataStore недоступен, прогресс не сохранится. Включите API Services.", "warn")
	end
	task.spawn(claimInbox, session)
end

local function onCharacterAdded(player: Player, character: Model)
	local session = Sessions[player]
	character:WaitForChild("HumanoidRootPart", 10)
	task.wait(0.1)
	if session and session.Loaded then
		teleportToPlot(session)
		PlayerService.UpdateTitle(session)
	end
end

local function onPlayerRemoving(player: Player)
	local session = Sessions[player]
	if not session then
		return
	end
	session.Left = true
	if session.Loaded then
		S.Chickens.Cleanup(session)
		S.Booths.Cleanup(session)
		S.Pyramid.Clear(session)
		S.Finale.Cleanup(session)
		if session.Plot then
			session.Plot.Model:SetAttribute("OwnerUserId", nil)
			session.Plot.OwnerLabel.Text = "Свободный прилавок"
			session.Plot.BoardBody.Text = ""
			plotOwners[session.Plot.Index] = nil
		end
		session.Data.ActiveChicken.LastSeen = os.time()
		PlayerService.SaveSession(session, true)
		session.Loaded = false
	end
	Sessions[player] = nil
	rateBuckets[player] = nil
end

local function rateLimited(player: Player): boolean
	local now = os.clock()
	local bucket = rateBuckets[player]
	local b: { Count: number, Reset: number }
	if not bucket or now > bucket.Reset then
		b = { Count = 0, Reset = now + 3 }
		rateBuckets[player] = b
	else
		b = bucket
	end
	b.Count += 1
	return b.Count > 20
end

function PlayerService.Init(services: any)
	S = services
	StateEvent = Remotes.Event("State")
	NotifyEvent = Remotes.Event("Notify")
	GlobalEvent = Remotes.Event("Global")
	FxEvent = Remotes.Event("Fx")

	local actionFn = Remotes.Function("Action")
	actionFn.OnServerInvoke = function(player: Player, name: any, payload: any)
		if type(name) ~= "string" then
			return false, "Некорректный запрос"
		end
		if rateLimited(player) then
			return false, "Слишком часто, подождите секунду"
		end
		local session = Sessions[player]
		if not session or not session.Loaded then
			return false, "Профиль ещё загружается"
		end
		local handler = actionHandlers[name]
		if not handler then
			return false, "Неизвестное действие"
		end
		local ok, a, b, c = pcall(handler, session, payload)
		if not ok then
			warn("[ChickenPyramid] Action " .. name .. " failed: " .. tostring(a))
			return false, "Ошибка сервера, попробуйте ещё раз"
		end
		return a, b, c
	end

	PlayerService.RegisterAction("GetState", function(session): ...any
		PlayerService.PushState(session)
		return true
	end)
	PlayerService.RegisterAction("Tutorial", function(session, payload): ...any
		if payload == "done" then
			if not session.Data.TutorialDone then
				session.Data.TutorialDone = true
				PlayerService.MarkDirty(session)
			end
			return true
		elseif payload == "start" then
			-- Первое яйцо сразу, чтобы новичку не ждать кладки.
			local data = session.Data
			local now = os.clock()
			if
				session.Plot
				and now - (session.TutorialEggAt or -math.huge) > 45
				and #session.NestEggs.main == 0
				and data.ActiveChicken.State == "Alive"
				and data.PyramidTier < Config.Pyramid.Tiers
			then
				session.TutorialEggAt = now
				S.Chickens.LayNow(session)
			end
			return true
		end
		return false, "Некорректный запрос"
	end)
	PlayerService.RegisterAction("TeleportHome", function(session): ...any
		teleportToPlot(session)
		return true
	end)
	PlayerService.RegisterAction("TeleportToBooth", function(session, payload): ...any
		if type(payload) ~= "number" then
			return false, "Некорректный игрок"
		end
		local target = PlayerService.GetByUserId(payload)
		if not target or not target.Plot then
			return false, "Игрок уже покинул сервер"
		end
		local counter = target.Plot.Booth.Model:FindFirstChild("Counter") :: BasePart
		PlayerService.TeleportCharacter(session.Player, counter.CFrame * CFrame.new(0, 2, -9) * CFrame.Angles(0, math.pi, 0))
		return true
	end)
end

function PlayerService.Start()
	Players.PlayerAdded:Connect(function(player)
		player.CharacterAdded:Connect(function(character)
			onCharacterAdded(player, character)
		end)
		onPlayerAdded(player)
	end)
	for _, player in Players:GetPlayers() do
		player.CharacterAdded:Connect(function(character)
			onCharacterAdded(player, character)
		end)
		task.spawn(onPlayerAdded, player)
	end
	Players.PlayerRemoving:Connect(onPlayerRemoving)

	-- Автосейв + проверка почтового ящика.
	task.spawn(function()
		while true do
			task.wait(Config.Data.AutosaveInterval)
			for _, session in PlayerService.All() do
				task.spawn(function()
					PlayerService.SaveSession(session, false)
					claimInbox(session)
				end)
				task.wait(0.5)
			end
		end
	end)

	-- Табло «Зал Династии» и титулы.
	task.spawn(function()
		while true do
			task.wait(3)
			for _, session in PlayerService.All() do
				S.Booths.UpdateBoard(session)
				PlayerService.UpdateTitle(session)
			end
		end
	end)

	game:BindToClose(function()
		local pending = 0
		for _, session in PlayerService.All() do
			pending += 1
			task.spawn(function()
				S.Chickens.Cleanup(session)
				PlayerService.SaveSession(session, true)
				pending -= 1
			end)
		end
		local deadline = os.clock() + 25
		while pending > 0 and os.clock() < deadline do
			task.wait(0.2)
		end
	end)
end

return PlayerService
