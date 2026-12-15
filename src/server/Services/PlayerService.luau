--!strict
-- Жизненный цикл игрока: загрузка профиля, выдача фермы, снимок состояния для клиента,
-- маршрутизация действий клиента (с лимитом частоты) и подсказок ProximityPrompt,
-- автосейв, BindToClose.

local Players = game:GetService("Players")
local ProximityPromptService = game:GetService("ProximityPromptService")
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
local promptHandlers: { [string]: { OwnerOnly: boolean, Fn: (session: any, prompt: ProximityPrompt, owner: any) -> () } } = {}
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

-- ownerOnly = true: подсказка работает только на своей ферме.
function PlayerService.RegisterPrompt(kind: string, ownerOnly: boolean, handler: (session: any, prompt: ProximityPrompt, owner: any) -> ())
	promptHandlers[kind] = { OwnerOnly = ownerOnly, Fn = handler }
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

function PlayerService.BuildSnapshot(session: any): any
	local data = session.Data
	local F = S.Farm
	local fields = {}
	if session.Plot then
		for i = 1, #session.Plot.Fields do
			local state, f = F.FieldState(session, i)
			table.insert(fields, {
				Index = i,
				State = state,
				Crop = f and f.Crop,
				RipeAt = if f and f.Crop then f.PlantedAt + f.Duration else 0,
				Fertilized = f and f.Fertilized == true,
			})
		end
	end
	local nextField, nextFieldIndex = F.NextFieldCost(session)
	local stall = {}
	for i = 1, S.Stall.SlotCount(session) do
		local l = data.Stall[tostring(i)]
		if l then
			table.insert(stall, { Slot = i, Id = l.Id, Item = l.Item, Qty = l.Qty, Price = l.Price, ListedAt = l.ListedAt })
		end
	end
	local nextBarnCost = if data.BarnUpgrades < Config.Barn.MaxUpgrades then Config.Barn.UpgradeCost(data.BarnUpgrades + 1) else 0
	return {
		UserId = session.UserId,
		Coins = data.Coins,
		Level = data.Level,
		Xp = data.Xp,
		XpNeed = GameData.XpToNext(data.Level),
		TotalXp = data.TotalXp,
		Items = data.Items,
		BarnUsed = F.BarnUsed(session),
		BarnCap = F.BarnCapacity(session),
		NextBarnCost = nextBarnCost,
		Fertilizer = data.Fertilizer,
		Fields = fields,
		NextField = if nextField then { Cost = nextField.Cost, Level = nextField.Level, Index = nextFieldIndex } else nil,
		Pens = S.Animals.Snapshot(session),
		PendingAnimals = data.PendingAnimals,
		Buildings = S.Production.Snapshot(session),
		Orders = data.Orders,
		Stall = stall,
		StallSlots = S.Stall.SlotCount(session),
		Painted = data.Painted,
		Decor = data.Decor,
		BoostUntil = data.BoostUntil,
		Likes = data.Likes,
		LikesLeft = S.Leaderboard.LikesLeft(session),
		NextRotAt = F.NextRotAt(session),
		Owns = session.Owns,
		Vehicle = session.Vehicle,
		Rewards = S.Rewards.Snapshot(session),
		Expansion = S.Expansion.Snapshot(session),
		Event = S.Events.Snapshot(session),
		Pets = S.Pets.Snapshot(session),
		Trade = S.Trade.Snapshot(session),
		HelpsLeft = S.Social.HelpsLeft(session),
		Visitors = data.Visitors,
		MiniGame = S.MiniGame.Snapshot(session),
		Stats = data.Stats,
		ServerTime = os.time(),
		StarveTime = GameData.Seconds("StarveTime"),
		RotTime = GameData.Seconds("RotTime"),
		TutorialDone = data.TutorialDone == true,
		DataMode = S.Data.Mode,
		IsStudio = RunService:IsStudio(),
		GamePasses = Config.GamePasses,
		DevProducts = Config.DevProducts,
	}
end

function PlayerService.PushState(session: any)
	if not session.Loaded then
		return
	end
	StateEvent:FireClient(session.Player, PlayerService.BuildSnapshot(session))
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

	S.Shop.RefreshOwnership(session)
	session.Loaded = true

	S.Expansion.Setup(session)
	S.Animals.Setup(session)
	S.Farm.Setup(session)
	S.Orders.Setup(session)
	S.Stall.Setup(session)
	S.Leaderboard.UpdateStats(session)
	S.Pets.RenderFollowers(session)

	if player.Character then
		teleportToPlot(session)
	end
	PlayerService.PushState(session)
	if S.Data.Mode == "Memory" then
		PlayerService.Notify(player, "Режим теста: DataStore недоступен, прогресс не сохранится. Включите API Services.", "warn")
	end
end

local function cleanupFarm(session: any)
	S.MiniGame.Cleanup(session)
	S.Farm.Cleanup(session)
	S.Animals.Cleanup(session)
	S.Production.Cleanup(session)
	S.Orders.Cleanup(session)
	S.Stall.Cleanup(session)
	S.Expansion.Cleanup(session)
	S.Pets.Cleanup(session.Player)
end

-- Сброс фермы (панель отладки в Studio).
function PlayerService.ResetFarm(session: any)
	cleanupFarm(session)
	session.Data = S.Data.Default()
	session.Data.TutorialDone = true
	session.MiniGameReadyAt = nil
	S.Expansion.Setup(session)
	S.Animals.Setup(session)
	S.Farm.Setup(session)
	S.Orders.Setup(session)
	S.Stall.Setup(session)
	S.Leaderboard.UpdateStats(session)
	PlayerService.MarkDirty(session)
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
		S.Animals.Flush(session)
		cleanupFarm(session)
		if session.Plot then
			session.Plot.Model:SetAttribute("OwnerUserId", nil)
			plotOwners[session.Plot.Index] = nil
		end
		PlayerService.SaveSession(session, true)
		session.Loaded = false
	end
	Sessions[player] = nil
	rateBuckets[player] = nil
end

local function plotIndexOf(inst: Instance): number?
	local node: Instance? = inst
	while node do
		local idx = node:GetAttribute("PlotIndex")
		if type(idx) == "number" then
			return idx
		end
		node = node.Parent
	end
	return nil
end

local function onPrompt(prompt: ProximityPrompt, player: Player)
	local kind = prompt:GetAttribute("Kind")
	if type(kind) ~= "string" then
		return
	end
	local handler = promptHandlers[kind]
	local session = Sessions[player]
	if not handler or not session or not session.Loaded then
		return
	end
	local idx = plotIndexOf(prompt)
	local ownerPlayer = idx and plotOwners[idx]
	local owner = ownerPlayer and Sessions[ownerPlayer]
	if handler.OwnerOnly and owner ~= session then
		if owner then
			PlayerService.Notify(player, string.format("Это ферма игрока %s. Можно поставить ей ❤ у входа!", owner.Player.DisplayName), "info")
		else
			PlayerService.Notify(player, "Эта ферма свободна", "info")
		end
		return
	end
	local ok, err = pcall(function()
		handler.Fn(session, prompt, owner)
	end)
	if not ok then
		warn("[HenHaven] Prompt " .. kind .. " failed: " .. tostring(err))
	end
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
	ProximityPromptService.PromptTriggered:Connect(onPrompt)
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

	-- Автосейв.
	task.spawn(function()
		while true do
			task.wait(Config.Data.AutosaveInterval)
			for _, session in PlayerService.All() do
				task.spawn(function()
					PlayerService.SaveSession(session, false)
				end)
				task.wait(0.5)
			end
		end
	end)

	game:BindToClose(function()
		local pending = 0
		for _, session in PlayerService.All() do
			pending += 1
			task.spawn(function()
				S.Animals.Flush(session)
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
