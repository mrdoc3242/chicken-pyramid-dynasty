--!strict
-- Доска заказов: жители просят наборы товаров и платят монетами и опытом.
-- Заказ можно отклонить — новый появится через некоторое время.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Config = require(ReplicatedStorage.Shared.Config)
local GameData = require(ReplicatedStorage.Shared.GameData)

local OrderService = {}
local S: any = nil

local rng = Random.new()

function OrderService.SlotCount(level: number): number
	local n = 0
	for _, s in Config.Orders.Slots do
		if level >= s.Level then
			n = s.Count
		end
	end
	return n
end

local function discardDelay(): number
	return if RunService:IsStudio() then Config.Studio.OrderDelay else Config.Orders.DiscardDelay
end

-- Что игрок уже умеет делать: культуры по уровню, продукция своих животных, рецепты построенных построек.
local function pool(session: any): { { Id: string, Kind: string } }
	local data = session.Data
	local out = {}
	for _, c in Config.Crops do
		if data.Level >= c.Level and (not c.Event or GameData.EventActive(c.Event)) then
			table.insert(out, { Id = c.Id, Kind = "Crop" })
		end
	end
	local products: { [string]: boolean } = {}
	for _, pen in data.Pens do
		for _, a in pen.Animals do
			products[(Config.Animals :: any)[a.Type].Product] = true
		end
	end
	for id in products do
		table.insert(out, { Id = id, Kind = "Animal" })
	end
	for _, r in Config.Recipes do
		if data.Buildings[r.Building] and r.Building ~= "FeedMill" and not GameData.RecipeLock(data.Level, data.Expansions or 0, r) then
			table.insert(out, { Id = r.Id, Kind = "Goods" })
		end
	end
	return out
end

function OrderService.Generate(session: any): any
	local items = pool(session)
	local level = session.Data.Level
	local types = math.clamp(rng:NextInteger(1, 1 + math.floor(level / 4)), 1, 3)
	local chosen: { [string]: number } = {}
	local value = 0
	for _ = 1, types do
		local pick = items[rng:NextInteger(1, #items)]
		if pick and not chosen[pick.Id] then
			local qty: number
			if pick.Kind == "Crop" then
				qty = rng:NextInteger(2, 3 + math.floor(level / 2))
			elseif pick.Kind == "Animal" then
				qty = rng:NextInteger(1, 2 + math.floor(level / 6))
			else
				qty = rng:NextInteger(1, if level >= 8 then 2 else 1)
			end
			chosen[pick.Id] = qty
			value += GameData.Item(pick.Id).Value * qty
		end
	end
	if next(chosen) == nil then
		chosen.Wheat = 3
		value = GameData.Item("Wheat").Value * 3
	end
	local customers = Config.Orders.Customers
	return {
		Items = chosen,
		Coins = math.max(5, math.floor(value * Config.Orders.CoinMultiplier + 0.5)),
		Xp = math.max(2, math.floor(value * Config.Orders.XpMultiplier + 0.5)),
		Customer = customers[rng:NextInteger(1, #customers)],
		NextAt = 0,
	}
end

function OrderService.EnsureSlots(session: any)
	local orders = session.Data.Orders
	local count = OrderService.SlotCount(session.Data.Level)
	for i = 1, count do
		if not orders[i] then
			orders[i] = OrderService.Generate(session)
		end
	end
end

local function refill(session: any): boolean
	local now = os.time()
	local changed = false
	for i, o in session.Data.Orders do
		if o.NextAt > 0 and now >= o.NextAt then
			session.Data.Orders[i] = OrderService.Generate(session)
			changed = true
		end
	end
	return changed
end

function OrderService.Deliver(session: any, slot: any): (boolean, string?)
	local o = type(slot) == "number" and session.Data.Orders[slot]
	if not o or o.NextAt > 0 then
		return false, "Заказ уже недоступен"
	end
	if not S.Farm.Has(session, o.Items) then
		return false, "Не хватает: " .. S.Farm.Missing(session, o.Items)
	end
	S.Farm.RemoveItems(session, o.Items)
	-- Питомцы (лисичка, совёнок) добавляют монеты и опыт за заказ.
	local coins = math.floor(o.Coins * S.Pets.RewardFactor(session, "Coins") + 0.5)
	local xp = math.floor(o.Xp * S.Pets.RewardFactor(session, "Xp") + 0.5)
	S.Farm.AddCoins(session, coins, "Заказ")
	S.Farm.AddXp(session, xp)
	session.Data.Stats.Orders += 1
	S.Rewards.Track(session, "Order", 1)
	S.Events.OnOrderDelivered(session)
	S.Players.Fx(session.Player, "OrderDone", { Customer = o.Customer, Coins = coins, Xp = xp })
	session.Data.Orders[slot] = { Items = {}, Coins = 0, Xp = 0, Customer = o.Customer, NextAt = os.time() + GameData.Seconds("OrderDelay") }
	OrderService.RenderBoard(session)
	S.Players.SaveSoon(session)
	return true, string.format("%s благодарит вас! +%d 💰 +%d ⭐", o.Customer, coins, xp)
end

function OrderService.Discard(session: any, slot: any): (boolean, string?)
	local o = type(slot) == "number" and session.Data.Orders[slot]
	if not o or o.NextAt > 0 then
		return false, "Заказ уже недоступен"
	end
	session.Data.Orders[slot] = { Items = {}, Coins = 0, Xp = 0, Customer = o.Customer, NextAt = os.time() + discardDelay() }
	OrderService.RenderBoard(session)
	S.Players.MarkDirty(session)
	return true, "Заказ отклонён. Скоро появится новый."
end

function OrderService.ReadyCount(session: any): number
	local n = 0
	for _, o in session.Data.Orders do
		if o.NextAt == 0 and S.Farm.Has(session, o.Items) then
			n += 1
		end
	end
	return n
end

function OrderService.RenderBoard(session: any)
	if not session.Plot then
		return
	end
	local body = session.Plot.OrderBoard:FindFirstChild("Body", true) :: TextLabel?
	if not body then
		return
	end
	local active = 0
	for _, o in session.Data.Orders do
		if o.NextAt == 0 then
			active += 1
		end
	end
	local ready = OrderService.ReadyCount(session)
	body.Text = string.format("Заказов: %d\n%s", active, if ready > 0 then string.format("<font color=\"#7CFF8A\">Можно выполнить: %d</font>", ready) else "Соберите товары для заказов")
end

function OrderService.Cleanup(session: any)
	if session.Plot then
		local body = session.Plot.OrderBoard:FindFirstChild("Body", true) :: TextLabel?
		if body then
			body.Text = "Подойдите и нажмите E, чтобы посмотреть заказы жителей."
		end
	end
end

function OrderService.Setup(session: any)
	OrderService.EnsureSlots(session)
	refill(session)
	OrderService.RenderBoard(session)
end

function OrderService.Init(services: any)
	S = services
	local P = S.Players
	P.RegisterAction("DeliverOrder", function(session, payload): ...any
		return OrderService.Deliver(session, payload)
	end)
	P.RegisterAction("DiscardOrder", function(session, payload): ...any
		return OrderService.Discard(session, payload)
	end)
	P.RegisterPrompt("Orders", false, function(session, _prompt, owner)
		if owner and owner ~= session then
			-- доска соседа: можно помочь с его заказами
			P.Fx(session.Player, "Open", { Name = "Help", Arg = owner.UserId })
			return
		end
		if not owner then
			P.Notify(session.Player, "Эта ферма свободна", "info")
			return
		end
		P.Fx(session.Player, "Open", { Name = "Orders" })
	end)
end

function OrderService.Start()
	task.spawn(function()
		while true do
			task.wait(2)
			for _, session in S.Players.All() do
				if refill(session) then
					S.Players.MarkDirty(session)
				end
				OrderService.RenderBoard(session)
			end
		end
	end)
end

return OrderService
