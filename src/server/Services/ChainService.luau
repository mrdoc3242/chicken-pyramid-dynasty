--!strict
-- «Горячая / Холодная цепь»: таймер активности. Пока цепь горячая — +30% к скорости кладки
-- и золотое свечение прилавка. Продлевается продажами, приглашениями друзей и их приходом.
-- При простое цепь «остывает», прогресс при этом не теряется.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local Remotes = require(ReplicatedStorage.Shared.Remotes)

local ChainService = {}
local S: any = nil

function ChainService.IsHot(session: any): boolean
	return os.time() < (session.Data.ChainExpiresAt or 0)
end

function ChainService.Extend(session: any, seconds: number, reason: string?)
	local data = session.Data
	local now = os.time()
	local wasHot = ChainService.IsHot(session)
	local base = math.max(now, data.ChainExpiresAt or 0)
	data.ChainExpiresAt = math.min(base + seconds, now + Config.Chain.MaxDuration)
	session.WasHot = true
	if reason then
		S.Players.Notify(session.Player, string.format("Цепь Счастья +%d мин: %s", math.floor(seconds / 60), reason), "chain")
	end
	if not wasHot then
		S.Players.Notify(session.Player, "Цепь снова горячая! +30% к скорости кладки.", "chain")
	end
	S.Players.UpdateTitle(session)
	S.Booths.UpdateGlow(session)
	S.Players.MarkDirty(session)
end

-- Новый круг «Письма счастья» запускает горячую цепь.
function ChainService.StartRebirth(session: any)
	local data = session.Data
	local now = os.time()
	data.ChainExpiresAt = math.max(data.ChainExpiresAt or 0, now + Config.Chain.RebirthDuration)
	session.WasHot = true
	S.Players.UpdateTitle(session)
	S.Booths.UpdateGlow(session)
	S.Players.MarkDirty(session)
end

-- Друг зашёл по приглашению или «следуя» за игроком.
function ChainService.OnPlayerJoined(newSession: any)
	local player = newSession.Player
	local candidates: { number } = {}
	if player.FollowUserId and player.FollowUserId ~= 0 then
		table.insert(candidates, player.FollowUserId)
	end
	local ok, joinData = pcall(function()
		return player:GetJoinData()
	end)
	if ok and type(joinData) == "table" then
		local referrer = tonumber((joinData :: any).ReferredByPlayerId)
		if referrer and referrer ~= 0 and not table.find(candidates, referrer) then
			table.insert(candidates, referrer)
		end
	end
	for _, hostId in candidates do
		local host = S.Players.GetByUserId(hostId)
		if host and host ~= newSession and host.Loaded then
			ChainService.Extend(host, Config.Chain.FriendJoinExtend, "к вам присоединился " .. player.DisplayName)
			S.Players.Notify(player, "Вы присоединились к " .. host.Player.DisplayName .. " — его Цепь Счастья разогрета!", "chain")
			break
		end
	end
	newSession.WasHot = ChainService.IsHot(newSession)
end

function ChainService.Init(services: any)
	S = services
	Remotes.Event("InviteResult").OnServerEvent:Connect(function(player: Player, count: any)
		local session = S.Players.Get(player)
		if not session or not session.Loaded then
			return
		end
		if type(count) ~= "number" or count <= 0 then
			return
		end
		local now = os.clock()
		if now - (session.LastInvite or 0) < Config.Chain.InviteCooldown then
			S.Players.Notify(player, "Приглашение отправлено. Бонус цепи доступен раз в 90 секунд.", "info")
			return
		end
		session.LastInvite = now
		ChainService.Extend(session, Config.Chain.InviteExtend, "приглашение друзей")
	end)
end

function ChainService.Start()
	task.spawn(function()
		while true do
			task.wait(1)
			for _, session in S.Players.All() do
				local hot = ChainService.IsHot(session)
				if session.WasHot and not hot then
					S.Players.Notify(session.Player, "Цепь остыла. Продажа яйца или приглашение друга разогреют её снова.", "info")
					S.Players.UpdateTitle(session)
					S.Booths.UpdateGlow(session)
					S.Players.MarkDirty(session)
				end
				session.WasHot = hot
			end
		end
	end)
end

return ChainService
