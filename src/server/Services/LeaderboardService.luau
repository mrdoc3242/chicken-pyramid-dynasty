--!strict
-- Рейтинги и соседи: leaderstats (уровень, лайки), лайки фермам соседей,
-- глобальные доски «Лучшие фермеры» (по опыту) и «Самые уютные фермы» (по лайкам) на площади.

local DataStoreService = game:GetService("DataStoreService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local GameData = require(ReplicatedStorage.Shared.GameData)

local LeaderboardService = {}
local S: any = nil

local topXpStore: OrderedDataStore? = nil
local topLikesStore: OrderedDataStore? = nil
local nameCache: { [number]: string } = {}
LeaderboardService.Top = { Xp = {} :: { any }, Likes = {} :: { any } }

local function today(): number
	return math.floor(os.time() / 86400)
end

function LeaderboardService.UpdateStats(session: any)
	local player = session.Player
	local stats = player:FindFirstChild("leaderstats")
	if not stats then
		stats = Instance.new("Folder")
		stats.Name = "leaderstats"
		stats.Parent = player
	end
	local function value(name: string, v: number)
		local obj = stats:FindFirstChild(name) :: IntValue?
		if not obj then
			local newObj = Instance.new("IntValue")
			newObj.Name = name
			newObj.Parent = stats
			obj = newObj
		end
		(obj :: IntValue).Value = v
	end
	value("Уровень", session.Data.Level)
	value("Лайки", session.Data.Likes)
	if session.Plot then
		S.Farm.RenderSign(session)
	end
end

function LeaderboardService.LikesLeft(session: any): number
	local g = session.Data.LikesGiven
	if g.Day ~= today() then
		return Config.Likes.PerDay
	end
	return math.max(0, Config.Likes.PerDay - g.Count)
end

function LeaderboardService.Like(session: any, targetUserId: any): (boolean, string?)
	if type(targetUserId) ~= "number" then
		return false, "Некорректный запрос"
	end
	if targetUserId == session.UserId then
		return false, "Своей ферме лайк поставить нельзя 🙂"
	end
	local target = S.Players.GetByUserId(targetUserId)
	if not target or not target.Loaded then
		return false, "Фермер уже ушёл"
	end
	local g = session.Data.LikesGiven
	if g.Day ~= today() then
		g.Day = today()
		g.Count = 0
		g.Farms = {}
	end
	local key = tostring(targetUserId)
	if g.Farms[key] then
		return false, "Вы уже ставили лайк этой ферме сегодня"
	end
	if g.Count >= Config.Likes.PerDay then
		return false, "Лайки на сегодня закончились"
	end
	g.Count += 1
	g.Farms[key] = true
	target.Data.Likes += 1
	S.Farm.AddXp(target, Config.Likes.XpForOwner)
	S.Farm.AddCoins(session, Config.Likes.CoinsForLiker, "Лайк")
	S.Rewards.Track(session, "Like", 1)
	S.Players.Fx(target.Player, "Liked", { Name = session.Player.DisplayName })
	S.Players.Notify(target.Player, string.format("❤ %s поставил(а) лайк вашей ферме!", session.Player.DisplayName), "gold")
	S.Social.Log(target, session.Player.DisplayName, "поставил(а) ❤ вашей ферме")
	LeaderboardService.UpdateStats(target)
	S.Players.MarkDirty(target)
	S.Players.MarkDirty(session)
	return true, string.format("❤ Лайк ферме %s! +%d 💰", target.Player.DisplayName, Config.Likes.CoinsForLiker)
end

-- Соседи на сервере (для окна «Соседи»).
function LeaderboardService.Neighbors(session: any): { any }
	local out = {}
	local g = session.Data.LikesGiven
	for _, s in S.Players.All() do
		if s ~= session then
			local listings = 0
			for _ in s.Data.Stall do
				listings += 1
			end
			local ready = 0
			for _, o in s.Data.Orders do
				if o.NextAt == 0 then
					ready += 1
				end
			end
			table.insert(out, {
				UserId = s.UserId,
				Name = s.Player.DisplayName,
				Friend = S.Social.IsFriend(session.Player, s.UserId),
				Orders = ready,
				Level = s.Data.Level,
				Likes = s.Data.Likes,
				Liked = g.Day == today() and g.Farms[tostring(s.UserId)] == true,
				Listings = listings,
			})
		end
	end
	table.sort(out, function(a, b)
		if a.Friend ~= b.Friend then
			return a.Friend
		end
		return a.Level > b.Level
	end)
	return out
end

local function getName(userId: number): string
	if nameCache[userId] then
		return nameCache[userId]
	end
	local p = Players:GetPlayerByUserId(userId)
	if p then
		nameCache[userId] = p.DisplayName
		return p.DisplayName
	end
	local ok, name = pcall(function()
		return Players:GetNameFromUserIdAsync(userId)
	end)
	local result = if ok and type(name) == "string" then name else ("Фермер " .. userId)
	nameCache[userId] = result
	return result
end

local function fetchTop(store: OrderedDataStore?, field: string): { any }
	local out = {}
	if store then
		local ok, pages = pcall(function()
			return (store :: OrderedDataStore):GetSortedAsync(false, 10)
		end)
		if ok and pages then
			for _, entry in (pages :: DataStorePages):GetCurrentPage() do
				local userId = tonumber(entry.key)
				if userId then
					table.insert(out, { Name = getName(userId), Value = entry.value })
				end
			end
			return out
		end
	end
	-- Без DataStore: только игроки на сервере.
	for _, s in S.Players.All() do
		table.insert(out, { Name = s.Player.DisplayName, Value = s.Data[field] })
	end
	table.sort(out, function(a, b)
		return a.Value > b.Value
	end)
	while #out > 10 do
		table.remove(out)
	end
	return out
end

local function renderBoard(name: string, entries: { any }, suffix: string)
	local map = S.Map and S.Map.Square
	local board = map and map:FindFirstChild("Leaderboards") and map.Leaderboards:FindFirstChild(name)
	local body = board and board:FindFirstChild("Body", true) :: TextLabel?
	if not body then
		return
	end
	if #entries == 0 then
		body.Text = "Пока пусто. Станьте первым!"
		return
	end
	local lines = {}
	local medals = { "🥇", "🥈", "🥉" }
	for i, e in entries do
		table.insert(lines, string.format("%s %s — %s%s", medals[i] or (i .. "."), e.Name, GameData.FormatNumber(e.Value), suffix))
	end
	body.Text = table.concat(lines, "\n")
end

function LeaderboardService.Refresh()
	for _, s in S.Players.All() do
		if topXpStore and s.Data.TotalXp > 0 then
			pcall(function()
				(topXpStore :: OrderedDataStore):SetAsync(tostring(s.UserId), s.Data.TotalXp)
			end)
		end
		if topLikesStore and s.Data.Likes > 0 then
			pcall(function()
				(topLikesStore :: OrderedDataStore):SetAsync(tostring(s.UserId), s.Data.Likes)
			end)
		end
	end
	LeaderboardService.Top.Xp = fetchTop(topXpStore, "TotalXp")
	LeaderboardService.Top.Likes = fetchTop(topLikesStore, "Likes")
	renderBoard("TopXp", LeaderboardService.Top.Xp, " ⭐")
	renderBoard("TopLikes", LeaderboardService.Top.Likes, " ❤")
end

function LeaderboardService.Init(services: any)
	S = services
	if S.Data.Mode == "DataStore" then
		local ok = pcall(function()
			topXpStore = DataStoreService:GetOrderedDataStore(Config.Data.TopXpStore)
			topLikesStore = DataStoreService:GetOrderedDataStore(Config.Data.TopLikesStore)
		end)
		if not ok then
			topXpStore = nil
			topLikesStore = nil
		end
	end
	local P = S.Players
	P.RegisterAction("Like", function(session, payload): ...any
		return LeaderboardService.Like(session, payload)
	end)
	P.RegisterAction("GetSocial", function(session): ...any
		return true, nil, {
			Neighbors = LeaderboardService.Neighbors(session),
			TopXp = LeaderboardService.Top.Xp,
			TopLikes = LeaderboardService.Top.Likes,
			LikesLeft = LeaderboardService.LikesLeft(session),
			HelpsLeft = S.Social.HelpsLeft(session),
			Visitors = session.Data.Visitors,
		}
	end)
	P.RegisterAction("Visit", function(session, payload): ...any
		local target = type(payload) == "number" and S.Players.GetByUserId(payload)
		if not target or not target.Plot then
			return false, "Фермер уже ушёл"
		end
		if target == session then
			S.Players.TeleportCharacter(session.Player, target.Plot.Spawn)
			return true, "Вы дома"
		end
		S.Players.TeleportCharacter(session.Player, target.Plot.Spawn)
		local now = os.time()
		session.LastVisit = session.LastVisit or {}
		if (session.LastVisit[target.UserId] or 0) + 300 < now then
			session.LastVisit[target.UserId] = now
			S.Social.Log(target, session.Player.DisplayName, "заглянул(а) в гости")
			S.Players.Notify(target.Player, string.format("👋 %s пришёл(ла) к вам в гости!", session.Player.DisplayName), "info")
		end
		return true, "Вы в гостях у " .. target.Player.DisplayName .. ". Можно помочь с заказами на доске и поставить ❤ у входа!"
	end)
	P.RegisterPrompt("Like", false, function(session, _prompt, owner)
		if not owner then
			P.Notify(session.Player, "Эта ферма пока свободна", "info")
			return
		end
		if owner == session then
			P.Notify(session.Player, string.format("У вашей фермы ❤ %d. Соседи ставят лайки у этой арки.", session.Data.Likes), "info")
			return
		end
		local ok, msg = LeaderboardService.Like(session, owner.UserId)
		if msg then
			P.Notify(session.Player, msg, if ok then "success" else "warn")
		end
	end)
end

function LeaderboardService.Start()
	task.spawn(function()
		task.wait(10)
		while true do
			LeaderboardService.Refresh()
			task.wait(Config.Data.LeaderboardRefresh)
		end
	end)
end

return LeaderboardService
