--!strict
-- Сезонные события (сейчас — «Зимняя ярмарка»): сезонная культура и рецепты,
-- ярмарочные заказы за очки события (снежинки), шкала наград с сезонным декором.
-- Очки и заказы сбрасываются с новым сезоном; полученные украшения остаются навсегда.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local GameData = require(ReplicatedStorage.Shared.GameData)

local EventService = {}
local S: any = nil

local rng = Random.new()

local FAIR_CUSTOMERS = { "Дед Мороз", "Снегурочка", "Ярмарочный повар", "Тётушка Метелица", "Сосед с санками" }

-- Состояние события у игрока (или nil, если событие не идёт). Новый сезон — новый счёт.
local function eventState(session: any): (any?, any?)
	local def = GameData.ActiveEvent()
	if not def then
		return nil, nil
	end
	local data = session.Data
	local season = GameData.EventSeason(def)
	if data.Event.Season ~= season then
		data.Event = { Season = season, Points = 0, Claimed = 0, Orders = {} }
	end
	return def, data.Event
end

-- Ярмарочный заказ: сезонный товар + что-то из того, что игрок уже умеет делать.
local function generateOrder(session: any, def: any): any
	local data = session.Data
	local items: { [string]: number } = {}
	local seasonal = {}
	for _, c in Config.Crops do
		if c.Event == def.Id then
			table.insert(seasonal, { Id = c.Id, Qty = rng:NextInteger(3, 6) })
		end
	end
	for _, r in Config.Recipes do
		if r.Event == def.Id and data.Buildings[r.Building] and not GameData.RecipeLock(data.Level, data.Expansions or 0, r) then
			table.insert(seasonal, { Id = r.Id, Qty = rng:NextInteger(1, 2) })
		end
	end
	local pick = seasonal[rng:NextInteger(1, #seasonal)]
	items[pick.Id] = pick.Qty
	-- добавка из обычных товаров
	local extra = S.Orders.Generate(session)
	local types = 1
	for id, n in extra.Items do
		if not items[id] and types < 2 then
			items[id] = math.max(1, math.ceil(n / 2))
			types += 1
		end
	end
	local value = 0
	for id, n in items do
		value += GameData.Item(id).Value * n
	end
	return {
		Items = items,
		Points = math.clamp(math.floor(value / 10), 6, 30),
		Coins = math.floor(value * 1.2),
		Customer = FAIR_CUSTOMERS[rng:NextInteger(1, #FAIR_CUSTOMERS)],
		NextAt = 0,
	}
end

local function ensureOrders(session: any, def: any, state: any): boolean
	local changed = false
	local now = os.time()
	for i = 1, def.FairOrders do
		local o = state.Orders[i]
		if not o or (o.NextAt > 0 and now >= o.NextAt) then
			state.Orders[i] = generateOrder(session, def)
			changed = true
		end
	end
	return changed
end

-- Выдаёт награды шкалы, до которых игрок дошёл.
local function grantTrack(session: any, def: any, state: any)
	while state.Claimed < #def.Track do
		local step = def.Track[state.Claimed + 1]
		if state.Points < step.Points then
			break
		end
		state.Claimed += 1
		local parts = {}
		if step.Coins then
			S.Farm.AddCoins(session, step.Coins, def.Name)
			table.insert(parts, string.format("+%d 💰", step.Coins))
		end
		if step.Fertilizer then
			session.Data.Fertilizer += step.Fertilizer
			table.insert(parts, string.format("🌱 ×%d", step.Fertilizer))
		end
		if step.Items then
			S.Farm.AddItems(session, step.Items, true)
			table.insert(parts, GameData.FormatItems(step.Items))
		end
		if step.Decor then
			S.Farm.GrantDecor(session, step.Decor)
			local d = GameData.Decor(step.Decor)
			table.insert(parts, string.format("%s %s", d.Icon, d.Title))
		end
		S.Players.Fx(session.Player, "EventReward", { Event = def.Name, Icon = def.Icon, Text = table.concat(parts, ", "), Decor = step.Decor })
	end
end

-- Начислить очки события (обычный заказ, помощь соседу, ярмарочный заказ).
function EventService.AddPoints(session: any, amount: number)
	local def, state = eventState(session)
	if not def or amount <= 0 then
		return
	end
	state.Points += amount
	S.Players.Fx(session.Player, "EventPoints", { Amount = amount, Icon = def.CurrencyIcon })
	grantTrack(session, def, state)
	S.Players.MarkDirty(session)
end

function EventService.OnOrderDelivered(session: any)
	local def = GameData.ActiveEvent()
	if def then
		EventService.AddPoints(session, def.PerOrder)
	end
end

function EventService.OnHelp(session: any)
	local def = GameData.ActiveEvent()
	if def then
		EventService.AddPoints(session, def.PerHelp)
	end
end

function EventService.DeliverFair(session: any, slot: any): (boolean, string?)
	local def, state = eventState(session)
	if not def then
		return false, "Сейчас нет сезонного события"
	end
	local o = type(slot) == "number" and state.Orders[slot]
	if not o or o.NextAt > 0 then
		return false, "Заказ уже недоступен"
	end
	if not S.Farm.Has(session, o.Items) then
		return false, "Не хватает: " .. S.Farm.Missing(session, o.Items)
	end
	S.Farm.RemoveItems(session, o.Items)
	S.Farm.AddCoins(session, o.Coins, def.Name)
	S.Farm.AddXp(session, math.floor(o.Coins / 4))
	state.Orders[slot] = { Items = {}, Points = 0, Coins = 0, Customer = o.Customer, NextAt = os.time() + GameData.Seconds("FairOrderDelay") }
	S.Rewards.Track(session, "Order", 1)
	EventService.AddPoints(session, o.Points)
	S.Players.Fx(session.Player, "OrderDone", { Customer = o.Customer, Coins = o.Coins, Xp = math.floor(o.Coins / 4) })
	S.Players.SaveSoon(session)
	return true, string.format("%s благодарит вас! +%d %s", o.Customer, o.Points, def.CurrencyIcon)
end

function EventService.Snapshot(session: any): any
	local def, state = eventState(session)
	if not def then
		return nil
	end
	ensureOrders(session, def, state)
	return {
		Id = def.Id,
		Points = state.Points,
		Claimed = state.Claimed,
		Orders = state.Orders,
		EndsAt = GameData.EventEndsAt(def),
	}
end

function EventService.Init(services: any)
	S = services
	S.Players.RegisterAction("DeliverFair", function(session, payload): ...any
		return EventService.DeliverFair(session, payload)
	end)
end

function EventService.Start()
	task.spawn(function()
		while true do
			task.wait(5)
			for _, session in S.Players.All() do
				local def, state = eventState(session)
				if def and ensureOrders(session, def, state) then
					S.Players.MarkDirty(session)
				end
			end
		end
	end)
end

return EventService
