--!strict
-- Жизненный цикл игрока: загрузка профиля, выдача участка, снимок состояния для клиента,
-- маршрутизация действий клиента (с лимитом частоты), начисления, автосейв, BindToClose.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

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

local function eggForClient(session: any, egg: any): any
	return {
		RotAt = S.Chickens.RotAt(egg),
		Drawing = egg.Drawing,
		CanDraw = S.Chickens.CanDraw(session, egg),
		EggId = egg.EggId,
		CreatorName = egg.CreatorName,
		CreatorUserId = egg.CreatorUserId,
		Source = egg.Source,
		PurchasedFrom = egg.PurchasedFrom,
		DisplayName = GameData.GetEggDisplayName(egg),
	}
end

function PlayerService.BuildSnapshot(session: any): any
	local data = session.Data
	local inventory = {}
	for _, egg in data.Inventory do
		table.insert(inventory, eggForClient(session, egg))
	end
	local chickens = {}
	for _, slot in { "1", "2", "3" } do
		local c = data.Chickens[slot]
		if c then
			table.insert(chickens, {
				Slot = slot,
				Name = c.Name,
				EggsLaid = c.EggsLaid,
				MaxEggs = c.MaxEggs,
				Upgraded = c.Upgraded == true,
				Fed = c.Fed == true,
				Clean = c.Clean == true,
				-- Серверное время, когда созреет яйцо (0 — пока не сыта/не чистая).
				ReadyAt = if S.Chickens.CanLay(c) then os.time() + (S.Chickens.LayInterval() - c.Progress) else 0,
				-- Серверное время голодной смерти (0 — сыта).
				StarveAt = if c.Fed then 0 else S.Chickens.StarveAt(c),
			})
		end
	end
	local beds = {}
	for i = 1, 3 do
		local state, progress = S.Farm.BedState(session, i)
		local plant = data.Garden[tostring(i)]
		table.insert(beds, {
			State = state,
			Progress = progress,
			RipeAt = if plant then plant.PlantedAt + GameData.Seconds("GrowTime") else 0,
		})
	end
	return {
		UserId = session.UserId,
		TotalRobuxEarned = data.TotalRobuxEarned,
		EggsSold = data.EggsSold,
		EggsLaid = data.EggsLaid,
		Inventory = inventory,
		InventoryMax = Config.Inventory.MaxEggs,
		Listings = data.Listings,
		BoothSlots = S.Booths.SlotCount(session),
		Owns = session.Owns,
		Chickens = chickens,
		NestSlots = S.Chickens.NestCount(session),
		Coins = data.Coins,
		Fertilizer = data.Fertilizer,
		Upgrades = data.Upgrades,
		Beds = beds,
		BedCount = S.Farm.BedCount(session),
		Rewards = S.Rewards.Snapshot(session),
		MiniGame = S.MiniGame.Snapshot(session),
		ServerTime = os.time(),
		StarveTime = GameData.Seconds("StarveTime"),
		RotTime = GameData.Seconds("RotTime"),
		Feed = data.Feed,
		ExtraEggCredits = data.ExtraEggCredits,
		Stats = data.Stats,
		NestCount = S.Chickens.NestEggCount(session),
		TutorialDone = data.TutorialDone == true,
		LayInterval = S.Chickens.LayInterval(),
		BaseEggs = Config.Chicken.BaseEggs,
		EggPrice = Config.Egg.Price,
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
	data.TotalRobuxEarned += delta.Robux or 0
	data.EggsSold += delta.Sold or 0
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
		if (delta.Sold or 0) > 0 then
			PlayerService.Notify(session.Player, string.format("Пока вас не было, купили яиц: %d (R$ %d до комиссии Roblox).", delta.Sold or 0, delta.Robux or 0), "gold")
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
		NestEggs = {},
		ChickenModels = nil,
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
	S.Chickens.Setup(session)
	S.Farm.Setup(session)
	S.Booths.AssignVip(session)
	S.Booths.Render(session)

	if player.Character then
		teleportToPlot(session)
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
		S.Farm.Cleanup(session)
		S.MiniGame.Cleanup(session)
		S.Booths.Cleanup(session)
		if session.Plot then
			session.Plot.Model:SetAttribute("OwnerUserId", nil)
			session.Plot.OwnerLabel.Text = "Свободный прилавок"
			session.Plot.BoardBody.Text = ""
			plotOwners[session.Plot.Index] = nil
		end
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
			warn("[HenHaven] Action " .. name .. " failed: " .. tostring(a))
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

	-- Табло фермы.
	task.spawn(function()
		while true do
			task.wait(3)
			for _, session in PlayerService.All() do
				S.Booths.UpdateBoard(session)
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
