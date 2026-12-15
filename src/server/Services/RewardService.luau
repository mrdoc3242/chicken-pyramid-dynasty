--!strict
-- Ежедневная награда за серию входов, три ежедневных задания на монеты
-- и недельные цели (5 больших целей + сундук за все).

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local GameData = require(ReplicatedStorage.Shared.GameData)

local RewardService = {}
local S: any = nil

local function today(): number
	return os.time() // 86400
end
RewardService.Today = today

local function questDef(id: string): any
	for _, def in Config.Quests do
		if def.Id == id then
			return def
		end
	end
	return nil
end

-- Задания на сегодня: одинаковые для игрока весь день, разные у разных игроков.
local function ensureQuests(session: any)
	local q = session.Data.Quests
	local day = today()
	if q.Day == day and #q.List > 0 then
		return
	end
	local rng = Random.new(day * 7919 + session.UserId % 100000)
	local pool = {}
	for _, def in Config.Quests do
		table.insert(pool, def.Id)
	end
	local list = {}
	for _ = 1, math.min(Config.Daily.QuestsPerDay, #pool) do
		local i = rng:NextInteger(1, #pool)
		table.insert(list, { Id = pool[i], Progress = 0, Claimed = false })
		table.remove(pool, i)
	end
	session.Data.Quests = { Day = day, List = list }
end

-- Неделя начинается в понедельник 00:00 UTC (1 января 1970 — четверг).
local function thisWeek(): number
	return (os.time() // 86400 + 3) // 7
end
RewardService.Week = thisWeek

local function weeklyDef(id: string): any
	for _, def in Config.Weekly.Pool do
		if def.Id == id then
			return def
		end
	end
	return nil
end

local function ensureWeekly(session: any)
	local w = session.Data.Weekly
	local week = thisWeek()
	if w.Week == week and #w.List > 0 then
		return
	end
	local rng = Random.new(week * 104729 + session.UserId % 100000)
	local pool = {}
	for _, def in Config.Weekly.Pool do
		table.insert(pool, def.Id)
	end
	local list = {}
	for _ = 1, math.min(Config.Weekly.Count, #pool) do
		local i = rng:NextInteger(1, #pool)
		table.insert(list, { Id = pool[i], Progress = 0, Claimed = false })
		table.remove(pool, i)
	end
	session.Data.Weekly = { Week = week, List = list, Chest = false }
end

function RewardService.ClaimWeekly(session: any, id: any): (boolean, string?)
	ensureWeekly(session)
	for _, g in session.Data.Weekly.List do
		if g.Id == id then
			local def = weeklyDef(g.Id)
			if not def then
				return false, "Неизвестная цель"
			end
			if g.Claimed then
				return false, "Награда уже получена"
			end
			if g.Progress < def.Goal then
				return false, "Цель ещё не выполнена"
			end
			g.Claimed = true
			S.Farm.AddCoins(session, def.Coins, "Цель недели")
			S.Farm.AddXp(session, def.Xp or 0)
			S.Players.SaveSoon(session)
			return true, string.format("Цель недели выполнена! +%d 💰 +%d ⭐", def.Coins, def.Xp or 0)
		end
	end
	return false, "Цель не найдена"
end

function RewardService.ClaimChest(session: any): (boolean, string?)
	ensureWeekly(session)
	local w = session.Data.Weekly
	if w.Chest then
		return false, "Сундук этой недели уже открыт"
	end
	for _, g in w.List do
		if not g.Claimed then
			return false, "Сначала заберите награды всех целей недели"
		end
	end
	w.Chest = true
	local c = Config.Weekly.Chest
	S.Farm.AddCoins(session, c.Coins, "Сундук недели")
	session.Data.Fertilizer += c.Fertilizer or 0
	S.Farm.AddXp(session, c.Xp or 0)
	S.Players.Fx(session.Player, "Chest", { Coins = c.Coins, Fertilizer = c.Fertilizer, Xp = c.Xp })
	S.Players.SaveSoon(session)
	S.Players.MarkDirty(session)
	return true, string.format("🎁 Сундук недели: +%d 💰, 🌱 ×%d, +%d ⭐", c.Coins, c.Fertilizer or 0, c.Xp or 0)
end

-- Номер дня серии, который игрок получит сегодня (1..7), и можно ли забрать.
function RewardService.DailyStatus(session: any): (number, boolean)
	local d = session.Data.Daily
	local day = today()
	if d.LastDay == day then
		return ((d.Streak - 1) % #Config.Daily.Rewards) + 1, false
	end
	local streak = if d.LastDay == day - 1 then d.Streak + 1 else 1
	return ((streak - 1) % #Config.Daily.Rewards) + 1, true
end

function RewardService.ClaimDaily(session: any): (boolean, string?)
	local d = session.Data.Daily
	local day = today()
	if d.LastDay == day then
		return false, "Сегодняшняя награда уже получена. Приходите завтра!"
	end
	d.Streak = if d.LastDay == day - 1 then d.Streak + 1 else 1
	d.LastDay = day
	local index = ((d.Streak - 1) % #Config.Daily.Rewards) + 1
	local reward = Config.Daily.Rewards[index]
	local parts = {}
	if reward.Coins then
		S.Farm.AddCoins(session, reward.Coins, "Ежедневная награда")
		table.insert(parts, string.format("+%d монет", reward.Coins))
	end
	if reward.Fertilizer then
		session.Data.Fertilizer += reward.Fertilizer
		table.insert(parts, string.format("+%d удобрение", reward.Fertilizer))
	end
	if reward.Items then
		S.Farm.AddItems(session, reward.Items, true)
		table.insert(parts, GameData.FormatItems(reward.Items))
	end
	S.Players.MarkDirty(session)
	S.Players.SaveSoon(session)
	return true, string.format("День %d: %s", index, table.concat(parts, ", "))
end

-- Засчитать действие для заданий.
function RewardService.Track(session: any, id: string, amount: number)
	if amount <= 0 then
		return
	end
	ensureQuests(session)
	for _, q in session.Data.Quests.List do
		if q.Id == id and not q.Claimed then
			local def = questDef(id)
			local before = q.Progress
			q.Progress = math.min(q.Progress + amount, def and def.Goal or q.Progress + amount)
			if def and before < def.Goal and q.Progress >= def.Goal then
				S.Players.Notify(session.Player, "Задание выполнено: «" .. def.Title .. "». Заберите награду в окне «Награды».", "gold")
			end
			S.Players.MarkDirty(session)
		end
	end
	ensureWeekly(session)
	for _, g in session.Data.Weekly.List do
		if g.Id == id and not g.Claimed then
			local def = weeklyDef(id)
			local before = g.Progress
			g.Progress = math.min(g.Progress + amount, def and def.Goal or g.Progress + amount)
			if def and before < def.Goal and g.Progress >= def.Goal then
				S.Players.Notify(session.Player, "📅 Цель недели выполнена: «" .. def.Title .. "». Заберите награду в окне «События».", "gold")
			end
			S.Players.MarkDirty(session)
		end
	end
end

function RewardService.ClaimQuest(session: any, id: any): (boolean, string?)
	ensureQuests(session)
	for _, q in session.Data.Quests.List do
		if q.Id == id then
			local def = questDef(q.Id)
			if not def then
				return false, "Неизвестное задание"
			end
			if q.Claimed then
				return false, "Награда уже получена"
			end
			if q.Progress < def.Goal then
				return false, "Задание ещё не выполнено"
			end
			q.Claimed = true
			S.Farm.AddCoins(session, def.Coins, "Задание")
			S.Players.SaveSoon(session)
			return true, string.format("+%d монет за задание", def.Coins)
		end
	end
	return false, "Задание не найдено"
end

function RewardService.Snapshot(session: any): any
	ensureQuests(session)
	local index, canClaim = RewardService.DailyStatus(session)
	local quests = {}
	for _, q in session.Data.Quests.List do
		local def = questDef(q.Id)
		if def then
			table.insert(quests, { Id = q.Id, Title = def.Title, Goal = def.Goal, Coins = def.Coins, Progress = q.Progress, Claimed = q.Claimed })
		end
	end
	ensureWeekly(session)
	local weekly = {}
	local allClaimed = true
	for _, g in session.Data.Weekly.List do
		local def = weeklyDef(g.Id)
		if def then
			table.insert(weekly, { Id = g.Id, Title = def.Title, Goal = def.Goal, Coins = def.Coins, Xp = def.Xp or 0, Progress = g.Progress, Claimed = g.Claimed })
			allClaimed = allClaimed and g.Claimed
		end
	end
	return {
		Weekly = weekly,
		WeeklyChest = session.Data.Weekly.Chest == true,
		WeeklyChestReady = allClaimed and not session.Data.Weekly.Chest,
		NextWeekAt = ((thisWeek() + 1) * 7 - 3) * 86400,
		DailyIndex = index,
		DailyCanClaim = canClaim,
		Streak = session.Data.Daily.Streak,
		Quests = quests,
		NextDayAt = (today() + 1) * 86400,
	}
end

function RewardService.Init(services: any)
	S = services
	local P = S.Players
	P.RegisterAction("ClaimDaily", function(session): ...any
		return RewardService.ClaimDaily(session)
	end)
	P.RegisterAction("ClaimQuest", function(session, payload): ...any
		return RewardService.ClaimQuest(session, payload)
	end)
	P.RegisterAction("ClaimWeekly", function(session, payload): ...any
		return RewardService.ClaimWeekly(session, payload)
	end)
	P.RegisterAction("ClaimChest", function(session): ...any
		return RewardService.ClaimChest(session)
	end)
end

return RewardService
