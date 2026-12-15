--!strict
-- Обмен между игроками: только питомцы и игровые монеты (без Robux).
-- Приглашение → окно обмена у обоих → каждый выбирает, что отдаёт → оба жмут «Готов» →
-- короткий отсчёт (можно отменить) → сервер ещё раз всё проверяет и меняет атомарно.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local GameData = require(ReplicatedStorage.Shared.GameData)

local TradeService = {}
local S: any = nil

local T = Config.Pets.Trade

type Offer = { Pets: { string }, Coins: number, Ready: boolean }
type Trade = { Id: number, A: any, B: any, Offers: { [any]: Offer }, Version: number, EndsAt: number }

local trades: { [any]: Trade } = {} -- session → обмен
local invites: { [Player]: { From: Player, At: number } } = {} -- кому → от кого
local lastInvite: { [Player]: number } = {}
local nextId = 0

local function partnerOf(tr: Trade, session: any): any
	return if tr.A == session then tr.B else tr.A
end

local function petView(session: any, ids: { string }): { any }
	local out = {}
	for _, id in ids do
		local p = S.Pets.Find(session, id)
		if p then
			table.insert(out, { Id = p.Id, Type = p.Type, Rarity = p.Rarity })
		end
	end
	return out
end

-- Что видит игрок: своё предложение и предложение партнёра.
function TradeService.Snapshot(session: any): any
	local tr = trades[session]
	if not tr then
		return nil
	end
	local other = partnerOf(tr, session)
	local mine, theirs = tr.Offers[session], tr.Offers[other]
	return {
		Id = tr.Id,
		Partner = other.Player.DisplayName,
		PartnerId = other.UserId,
		Mine = { Pets = mine.Pets, Coins = mine.Coins, Ready = mine.Ready },
		Theirs = { Pets = petView(other, theirs.Pets), Coins = theirs.Coins, Ready = theirs.Ready },
		EndsAt = tr.EndsAt,
	}
end

local function push(tr: Trade)
	S.Players.MarkDirty(tr.A)
	S.Players.MarkDirty(tr.B)
end

function TradeService.IsOffered(session: any, petId: string): boolean
	local tr = trades[session]
	return tr ~= nil and table.find(tr.Offers[session].Pets, petId) ~= nil
end

local function close(tr: Trade, reason: string?)
	if trades[tr.A] ~= tr then
		return
	end
	trades[tr.A] = nil
	trades[tr.B] = nil
	for _, s in { tr.A, tr.B } do
		if reason and s.Player.Parent then
			S.Players.Notify(s.Player, reason, "warn")
		end
		S.Players.Fx(s.Player, "TradeClosed", {})
		S.Players.MarkDirty(s)
	end
end

local function unready(tr: Trade)
	tr.Offers[tr.A].Ready = false
	tr.Offers[tr.B].Ready = false
	tr.EndsAt = 0
	tr.Version += 1
end

-- Проверка, что каждая сторона всё ещё владеет тем, что предлагает, и у получателя есть место.
local function validate(tr: Trade): (boolean, string?)
	for _, s in { tr.A, tr.B } do
		local offer = tr.Offers[s]
		local other = partnerOf(tr, s)
		if s.Data.Coins < offer.Coins then
			return false, s.Player.DisplayName .. ": не хватает монет"
		end
		for _, id in offer.Pets do
			if not S.Pets.Find(s, id) then
				return false, s.Player.DisplayName .. ": питомца больше нет"
			end
		end
		local incoming = #offer.Pets - #tr.Offers[other].Pets
		if incoming > 0 and not S.Pets.HasRoom(other, incoming) then
			return false, other.Player.DisplayName .. ": нет места для питомцев"
		end
	end
	return true
end

local function execute(tr: Trade)
	local ok, err = validate(tr)
	if not ok then
		unready(tr)
		push(tr)
		S.Players.Notify(tr.A.Player, "Обмен не прошёл: " .. tostring(err), "warn")
		S.Players.Notify(tr.B.Player, "Обмен не прошёл: " .. tostring(err), "warn")
		return
	end
	-- Снимаем у обеих сторон, затем выдаём.
	local moved: { [any]: { any } } = {}
	for _, s in { tr.A, tr.B } do
		local offer = tr.Offers[s]
		s.Data.Coins -= offer.Coins
		moved[s] = {}
		for _, id in offer.Pets do
			local p = S.Pets.Remove(s, id)
			if p then
				table.insert(moved[s], p)
			end
		end
	end
	local summary: { [any]: string } = {}
	for _, s in { tr.A, tr.B } do
		local other = partnerOf(tr, s)
		local offer = tr.Offers[other]
		s.Data.Coins += offer.Coins
		local parts = {}
		if offer.Coins > 0 then
			table.insert(parts, string.format("%d 💰", offer.Coins))
		end
		for _, p in moved[other] do
			p.At = os.time()
			table.insert(s.Data.Pets, p)
			table.insert(parts, GameData.PetLabel(p))
		end
		summary[s] = if #parts > 0 then table.concat(parts, ", ") else "ничего"
	end
	trades[tr.A] = nil
	trades[tr.B] = nil
	for _, s in { tr.A, tr.B } do
		S.Pets.RenderFollowers(s)
		S.Leaderboard.UpdateStats(s)
		S.Players.Fx(s.Player, "TradeDone", { Partner = partnerOf(tr, s).Player.DisplayName, Got = summary[s] })
		S.Players.SaveSoon(s)
		S.Players.MarkDirty(s)
	end
end

local function start(a: any, b: any)
	nextId += 1
	local tr: Trade = {
		Id = nextId,
		A = a,
		B = b,
		Offers = { [a] = { Pets = {}, Coins = 0, Ready = false }, [b] = { Pets = {}, Coins = 0, Ready = false } },
		Version = 0,
		EndsAt = 0,
	}
	trades[a] = tr
	trades[b] = tr
	for _, s in { a, b } do
		S.Players.Fx(s.Player, "TradeOpen", {})
		S.Players.MarkDirty(s)
	end
end

local function canTrade(session: any): (boolean, string?)
	if session.Data.Level < T.Level then
		return false, string.format("Обмен открывается на уровне %d", T.Level)
	end
	if trades[session] then
		return false, "Вы уже в обмене"
	end
	return true
end

function TradeService.Init(services: any)
	S = services
	local A = S.Players

	A.RegisterAction("TradeRequest", function(session, payload): ...any
		local target = type(payload) == "number" and Players:GetPlayerByUserId(payload)
		if not target or target == session.Player then
			return false, "Игрок не найден"
		end
		local ok, err = canTrade(session)
		if not ok then
			return false, err
		end
		local other = S.Players.Get(target)
		if not other or not other.Loaded then
			return false, "Игрок ещё загружается"
		end
		if other.Data.Level < T.Level then
			return false, string.format("У %s ещё нет %d уровня", target.DisplayName, T.Level)
		end
		if trades[other] then
			return false, target.DisplayName .. " уже меняется с кем-то"
		end
		local now = os.clock()
		if lastInvite[session.Player] and now - lastInvite[session.Player] < T.InviteCooldown then
			return false, "Подождите немного перед новым приглашением"
		end
		lastInvite[session.Player] = now
		invites[target] = { From = session.Player, At = now }
		S.Players.Fx(target, "TradeInvite", { From = session.Player.DisplayName, UserId = session.UserId })
		return true, "Приглашение к обмену отправлено: " .. target.DisplayName
	end)

	A.RegisterAction("TradeAnswer", function(session, payload): ...any
		if type(payload) ~= "table" or type(payload.UserId) ~= "number" then
			return false, "Некорректный запрос"
		end
		local inv = invites[session.Player]
		if not inv or inv.From.UserId ~= payload.UserId or os.clock() - inv.At > 60 then
			return false, "Приглашение уже не действует"
		end
		invites[session.Player] = nil
		local from = S.Players.Get(inv.From)
		if not from or not from.Loaded then
			return false, "Игрок вышел"
		end
		if payload.Accept ~= true then
			S.Players.Notify(inv.From, session.Player.DisplayName .. " отказался от обмена", "info")
			return true
		end
		local ok, err = canTrade(session)
		if not ok then
			return false, err
		end
		if trades[from] then
			return false, inv.From.DisplayName .. " уже меняется с кем-то"
		end
		start(from, session)
		return true
	end)

	A.RegisterAction("TradeOffer", function(session, payload): ...any
		local tr = trades[session]
		if not tr then
			return false, "Обмен закрыт"
		end
		if type(payload) ~= "table" then
			return false, "Некорректный запрос"
		end
		local pets: { string } = {}
		if type(payload.Pets) == "table" then
			for _, id in payload.Pets do
				if type(id) == "string" and S.Pets.Find(session, id) and not table.find(pets, id) then
					table.insert(pets, id)
				end
			end
		end
		if #pets > T.MaxPets then
			return false, string.format("За раз можно отдать до %d питомцев", T.MaxPets)
		end
		local coins = if type(payload.Coins) == "number" then math.floor(payload.Coins) else 0
		coins = math.clamp(coins, 0, math.min(T.MaxCoins, session.Data.Coins))
		local offer = tr.Offers[session]
		offer.Pets = pets
		offer.Coins = coins
		unready(tr)
		push(tr)
		return true
	end)

	A.RegisterAction("TradeReady", function(session, payload): ...any
		local tr = trades[session]
		if not tr then
			return false, "Обмен закрыт"
		end
		local other = partnerOf(tr, session)
		if payload ~= true then
			tr.Offers[session].Ready = false
			tr.EndsAt = 0
			tr.Version += 1
			push(tr)
			return true
		end
		local offer, theirs = tr.Offers[session], tr.Offers[other]
		if #offer.Pets == 0 and offer.Coins == 0 and #theirs.Pets == 0 and theirs.Coins == 0 then
			return false, "Добавьте в обмен питомцев или монеты"
		end
		offer.Ready = true
		if theirs.Ready then
			tr.Version += 1
			local version = tr.Version
			tr.EndsAt = os.time() + T.Countdown
			task.delay(T.Countdown, function()
				if trades[tr.A] == tr and tr.Version == version and tr.Offers[tr.A].Ready and tr.Offers[tr.B].Ready then
					execute(tr)
				end
			end)
		end
		push(tr)
		return true
	end)

	A.RegisterAction("TradeCancel", function(session): ...any
		local tr = trades[session]
		if tr then
			close(tr, session.Player.DisplayName .. " отменил обмен")
		end
		return true
	end)

	Players.PlayerRemoving:Connect(function(player)
		invites[player] = nil
		lastInvite[player] = nil
		for s, tr in trades do
			if s.Player == player then
				close(tr, player.DisplayName .. " вышел из игры — обмен отменён")
				break
			end
		end
	end)
end

return TradeService
