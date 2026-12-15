--!strict
-- Расширения фермы: земля за задним забором делится на три зоны (свиная полянка,
-- коровий луг, овечий холм). Зоны открываются по порядку: бесплатно по достижении
-- уровня или сразу за Robux (продукт Farm_Expansion). При открытии заросли исчезают,
-- загон строится сам, первое животное и корм — в подарок.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local GameData = require(ReplicatedStorage.Shared.GameData)

local ExpansionService = {}
local S: any = nil

function ExpansionService.Count(session: any): number
	return session.Data.Expansions or 0
end

function ExpansionService.IsOpen(session: any, zone: number?): boolean
	return zone == nil or ExpansionService.Count(session) >= zone
end

-- Следующая зона (номер и описание) или nil, если открыто всё.
function ExpansionService.Next(session: any): (number?, any)
	local n = ExpansionService.Count(session) + 1
	local def = Config.Expansions[n]
	if not def then
		return nil, nil
	end
	return n, def
end

-- Открывает следующую зону. viaRobux = покупка в магазине (без проверки уровня).
function ExpansionService.Unlock(session: any, viaRobux: boolean?): (boolean, string?)
	local index, def = ExpansionService.Next(session)
	if not index then
		return false, "Вся земля уже ваша!"
	end
	local data = session.Data
	if not viaRobux and data.Level < def.Level then
		return false, string.format("«%s» откроется на уровне %d", def.Name, def.Level)
	end
	data.Expansions = index
	local penDef = (Config.Pens :: any)[def.Pen]
	local animalDef = (Config.Animals :: any)[penDef.Animal]
	if not data.Pens[def.Pen] then
		data.Pens[def.Pen] = { Animals = { S.Data.NewAnimal(penDef.Animal, true) } }
	end
	if def.GiftFeed and def.GiftFeed > 0 then
		S.Farm.AddItems(session, { [animalDef.Feed] = def.GiftFeed }, true)
	end
	S.Animals.PlacePending(session)
	ExpansionService.RenderZones(session)
	S.Animals.RenderPen(session, def.Pen)
	S.Production.RenderBuilding(session, def.Building)
	S.Players.Fx(session.Player, "Expansion", { Index = index, Name = def.Name, Icon = def.Icon })
	S.Players.SaveSoon(session)
	S.Players.MarkDirty(session)
	return true, string.format("%s «%s» теперь ваша! %s %s уже ждёт в загоне.", def.Icon, def.Name, animalDef.Icon, animalDef.Name)
end

-- Таблички и заросли зон на участке игрока.
function ExpansionService.RenderZones(session: any)
	local plot = session.Plot
	if not plot then
		return
	end
	local count = ExpansionService.Count(session)
	local level = session.Data.Level
	for i, zone in plot.Zones do
		local def = Config.Expansions[i]
		local open = i <= count
		zone.Overgrowth.Parent = if open then nil else zone.Folder
		zone.Sign.Parent = if open then nil else zone.Folder
		if not open then
			if i == count + 1 then
				if level >= def.Level then
					zone.Body.Text = string.format("<font color=\"#7CFF8A\">Можно открыть!</font>\nПодойдите и нажмите E")
				else
					zone.Body.Text = string.format("Откроется на уровне %d\nили сразу — в Магазине ✨", def.Level)
				end
			else
				zone.Body.Text = string.format("Сначала откройте «%s»\nУровень %d", Config.Expansions[i - 1].Name, def.Level)
			end
		end
	end
end

-- Игрок ушёл: участок снова зарастает.
function ExpansionService.Cleanup(session: any)
	local plot = session.Plot
	if not plot then
		return
	end
	for i, zone in plot.Zones do
		zone.Overgrowth.Parent = zone.Folder
		zone.Sign.Parent = zone.Folder
		zone.Body.Text = string.format("Уровень %d", Config.Expansions[i].Level)
	end
end

function ExpansionService.Setup(session: any)
	ExpansionService.RenderZones(session)
end

-- Подсказка при новом уровне: зона стала доступна.
function ExpansionService.OnLevelUp(session: any)
	local index, def = ExpansionService.Next(session)
	if index and session.Data.Level >= def.Level then
		-- Чуть позже, чтобы не перекрыть баннер нового уровня.
		task.delay(10, function()
			local nowIndex = ExpansionService.Next(session)
			if nowIndex == index and session.Player.Parent then
				S.Players.Fx(session.Player, "ExpansionReady", { Index = index, Name = def.Name, Icon = def.Icon })
			end
		end)
	end
	ExpansionService.RenderZones(session)
end

function ExpansionService.Snapshot(session: any): any
	local index = ExpansionService.Next(session)
	return { Count = ExpansionService.Count(session), Next = index }
end

function ExpansionService.Init(services: any)
	S = services
	local P = S.Players
	P.RegisterAction("Expand", function(session): ...any
		return ExpansionService.Unlock(session, false)
	end)
	P.RegisterPrompt("Expansion", true, function(session, prompt)
		local id = prompt:GetAttribute("Id")
		P.Fx(session.Player, "Open", { Name = "Expand", Arg = id })
	end)
	local _ = GameData
end

return ExpansionService
