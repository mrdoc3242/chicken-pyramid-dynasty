--!strict
-- Соседи и друзья: помощь с заказами на чужой ферме, журнал гостей фермы,
-- отметка друзей на сервере и переход на сервер друга.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TeleportService = game:GetService("TeleportService")

local Config = require(ReplicatedStorage.Shared.Config)
local GameData = require(ReplicatedStorage.Shared.GameData)

local SocialService = {}
local S: any = nil

local friendCache: { [string]: boolean } = {}

local function today(): number
	return os.time() // 86400
end

function SocialService.HelpsLeft(session: any): number
	local h = session.Data.HelpsGiven
	if h.Day ~= today() then
		return Config.Social.HelpsPerDay
	end
	return math.max(0, Config.Social.HelpsPerDay - h.Count)
end

-- Запись в журнал гостей фермы.
function SocialService.Log(owner: any, name: string, text: string)
	local list = owner.Data.Visitors
	table.insert(list, 1, { Name = name, Text = text, At = os.time() })
	while #list > Config.Social.VisitorLog do
		table.remove(list)
	end
	S.Players.MarkDirty(owner)
end

function SocialService.IsFriend(a: Player, userId: number): boolean
	local key = if a.UserId < userId then a.UserId .. ":" .. userId else userId .. ":" .. a.UserId
	local cached = friendCache[key]
	if cached ~= nil then
		return cached
	end
	local ok, result = pcall(function()
		return a:IsFriendsWithAsync(userId)
	end)
	if not ok then
		ok, result = pcall(function()
			return (a :: any):IsFriendsWith(userId)
		end)
	end
	local value = ok and result == true
	friendCache[key] = value
	return value
end

local function ownerSession(userId: any): any
	if type(userId) ~= "number" then
		return nil
	end
	local s = S.Players.GetByUserId(userId)
	if s and s.Loaded and s.Plot then
		return s
	end
	return nil
end

-- Заказы соседа для окна «Помочь соседу».
function SocialService.FarmOrders(session: any, userId: any): (boolean, string?, any?)
	local owner = ownerSession(userId)
	if not owner then
		return false, "Фермер уже ушёл"
	end
	if owner == session then
		return false, "Это ваша доска заказов"
	end
	local orders = {}
	for slot, o in owner.Data.Orders do
		if o.NextAt == 0 then
			table.insert(orders, { Slot = slot, Items = o.Items, Coins = o.Coins, Xp = o.Xp, Customer = o.Customer })
		end
	end
	return true, nil, {
		Name = owner.Player.DisplayName,
		Level = owner.Data.Level,
		Orders = orders,
		HelpsLeft = SocialService.HelpsLeft(session),
	}
end

function SocialService.Help(session: any, payload: any): (boolean, string?)
	if type(payload) ~= "table" or type(payload.Slot) ~= "number" then
		return false, "Некорректный запрос"
	end
	local owner = ownerSession(payload.UserId)
	if not owner then
		return false, "Фермер уже ушёл"
	end
	if owner == session then
		return false, "Свои заказы выполняйте на своей доске"
	end
	if SocialService.HelpsLeft(session) <= 0 then
		return false, "Сегодня вы уже много помогали. Приходите завтра!"
	end
	local o = owner.Data.Orders[payload.Slot]
	if not o or o.NextAt > 0 then
		return false, "Этот заказ уже выполнен"
	end
	if not S.Farm.Has(session, o.Items) then
		return false, "Не хватает: " .. S.Farm.Missing(session, o.Items)
	end
	-- гость отдаёт свои товары и получает награду заказа
	S.Farm.RemoveItems(session, o.Items)
	S.Farm.AddCoins(session, o.Coins, "Помощь соседу")
	S.Farm.AddXp(session, o.Xp)
	local h = session.Data.HelpsGiven
	if h.Day ~= today() then
		h.Day = today()
		h.Count = 0
	end
	h.Count += 1
	session.Data.Stats.Helps = (session.Data.Stats.Helps or 0) + 1
	S.Rewards.Track(session, "Help", 1)
	S.Events.OnHelp(session)
	-- хозяин: заказ выполнен, бонусный опыт и запись в журнал
	owner.Data.Orders[payload.Slot] = { Items = {}, Coins = 0, Xp = 0, Customer = o.Customer, NextAt = os.time() + GameData.Seconds("OrderDelay") }
	owner.Data.Stats.Orders += 1
	S.Farm.AddXp(owner, Config.Social.HostXp)
	S.Orders.RenderBoard(owner)
	SocialService.Log(owner, session.Player.DisplayName, string.format("помог(ла) с заказом для %s", o.Customer))
	S.Players.Notify(owner.Player, string.format("🤝 %s выполнил(а) ваш заказ для %s! +%d ⭐", session.Player.DisplayName, o.Customer, Config.Social.HostXp), "gold")
	S.Players.Fx(owner.Player, "Helped", { Name = session.Player.DisplayName })
	S.Players.Fx(session.Player, "OrderDone", { Customer = o.Customer, Coins = o.Coins, Xp = o.Xp })
	S.Players.SaveSoon(owner)
	S.Players.SaveSoon(session)
	S.Players.MarkDirty(owner)
	S.Players.MarkDirty(session)
	return true, string.format("Спасибо за помощь! %s доволен. +%d 💰 +%d ⭐", o.Customer, o.Coins, o.Xp)
end

-- Переход на сервер друга (только эта же игра).
function SocialService.JoinFriend(session: any, payload: any): (boolean, string?)
	if type(payload) ~= "table" or type(payload.UserId) ~= "number" or type(payload.JobId) ~= "string" then
		return false, "Некорректный запрос"
	end
	if payload.JobId == game.JobId then
		return false, "Друг уже на этом сервере"
	end
	if not SocialService.IsFriend(session.Player, payload.UserId) then
		return false, "Можно переходить только к друзьям"
	end
	local ok, err = pcall(function()
		TeleportService:TeleportToPlaceInstance(game.PlaceId, payload.JobId, session.Player)
	end)
	if not ok then
		warn("[HenHaven] Teleport failed: " .. tostring(err))
		return false, "Не получилось перейти на сервер друга"
	end
	return true, "Переходим на ферму друга…"
end

function SocialService.Init(services: any)
	S = services
	local P = S.Players
	P.RegisterAction("GetFarmOrders", function(session, payload): ...any
		return SocialService.FarmOrders(session, payload)
	end)
	P.RegisterAction("HelpOrder", function(session, payload): ...any
		return SocialService.Help(session, payload)
	end)
	P.RegisterAction("JoinFriend", function(session, payload): ...any
		return SocialService.JoinFriend(session, payload)
	end)
	Players.PlayerRemoving:Connect(function(player)
		for key in friendCache do
			if string.find(key, tostring(player.UserId), 1, true) then
				friendCache[key] = nil
			end
		end
	end)
end

return SocialService
