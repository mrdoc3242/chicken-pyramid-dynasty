--!strict
-- Ежедневная награда за серию входов и три ежедневных задания на монеты.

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
	return {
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
end

return RewardService
