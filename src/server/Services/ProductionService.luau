--!strict
-- Постройки: кормовой завод, пекарня, молочная, сахарный завод, швейная мастерская.
-- У каждой — очередь работ (по одной за раз) и полка готовых товаров, которые нужно забрать.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local GameData = require(ReplicatedStorage.Shared.GameData)
local Decor = require(script.Parent.Decor)

local ProductionService = {}
local S: any = nil

function ProductionService.QueueSize(session: any): number
	return Config.QueueSize + (if session.Owns.VIP_Farmer then 1 else 0)
end

-- Переносит завершённые работы на полку. Возвращает true, если что-то изменилось.
local function update(b: any, now: number): boolean
	local changed = false
	while #b.Queue > 0 do
		local job = b.Queue[1]
		local finishAt = b.StartedAt + job.D
		if now < finishAt then
			break
		end
		if #b.Ready >= Config.ReadySlots then
			-- полка заполнена: работа ждёт
			b.StartedAt = now - job.D
			break
		end
		table.insert(b.Ready, job.R)
		table.remove(b.Queue, 1)
		b.StartedAt = finishAt
		changed = true
	end
	if #b.Queue == 0 then
		b.StartedAt = now
	end
	return changed
end

function ProductionService.Start(session: any, buildingId: any, recipeId: any): (boolean, string?)
	local data = session.Data
	local b = type(buildingId) == "string" and data.Buildings[buildingId]
	if not b then
		return false, "Постройка не построена"
	end
	local recipe = type(recipeId) == "string" and GameData.Recipe(recipeId)
	if not recipe or recipe.Building ~= buildingId then
		return false, "Этот товар здесь не делают"
	end
	local lock = GameData.RecipeLock(data.Level, data.Expansions or 0, recipe)
	if lock then
		return false, string.format("%s: %s", GameData.ItemLabel(recipe.Id), lock)
	end
	update(b, os.time())
	if #b.Queue >= ProductionService.QueueSize(session) then
		return false, "Очередь заполнена"
	end
	if not S.Farm.Has(session, recipe.In) then
		return false, "Не хватает: " .. S.Farm.Missing(session, recipe.In)
	end
	S.Farm.RemoveItems(session, recipe.In)
	if #b.Queue == 0 then
		b.StartedAt = os.time()
	end
	table.insert(b.Queue, { R = recipe.Id, D = S.Farm.Duration(session, recipe.Time, "Production") })
	ProductionService.RenderBuilding(session, buildingId)
	S.Players.MarkDirty(session)
	return true, string.format("%s: начали делать %s", (Config.Buildings :: any)[buildingId].Name, GameData.ItemLabel(recipe.Id))
end

function ProductionService.Collect(session: any, buildingId: any, silent: boolean?): (boolean, string?)
	local b = type(buildingId) == "string" and session.Data.Buildings[buildingId]
	if not b then
		return false, "Постройка не построена"
	end
	update(b, os.time())
	if #b.Ready == 0 then
		return false, "Пока ничего не готово"
	end
	local got: { [string]: number } = {}
	local xp = 0
	local full = false
	while #b.Ready > 0 do
		local recipe = GameData.Recipe(b.Ready[1])
		if not recipe then
			table.remove(b.Ready, 1)
			continue
		end
		if S.Farm.FreeSpace(session) < recipe.Count then
			full = true
			break
		end
		S.Farm.AddItems(session, { [recipe.Id] = recipe.Count })
		table.remove(b.Ready, 1)
		got[recipe.Id] = (got[recipe.Id] or 0) + recipe.Count
		xp += GameData.Item(recipe.Id).Xp * recipe.Count
		session.Data.Stats.Produced += 1
		S.Rewards.Track(session, "Produce", 1)
	end
	update(b, os.time())
	ProductionService.RenderBuilding(session, buildingId)
	if next(got) == nil then
		if not silent then
			S.Players.Fx(session.Player, "BarnFull")
		end
		return false, "В амбаре нет места"
	end
	S.Farm.AddXp(session, xp)
	if not silent then
		S.Players.Fx(session.Player, "Collect", { Items = got })
	end
	S.Players.MarkDirty(session)
	return true, "Забрали: " .. GameData.FormatItems(got) .. (if full then " (амбар полон)" else "")
end

function ProductionService.ApplyBoost(session: any)
	local now = os.time()
	for _, b in session.Data.Buildings do
		update(b, now)
		for i, job in b.Queue do
			if i == 1 then
				local left = b.StartedAt + job.D - now
				if left > 0 then
					job.D -= math.floor(left / 2)
				end
			else
				job.D = math.max(2, math.floor(job.D / 2))
			end
		end
	end
end

function ProductionService.FinishAll(session: any)
	local now = os.time()
	for id, b in session.Data.Buildings do
		local total = 0
		for _, job in b.Queue do
			total += job.D
		end
		if #b.Queue > 0 then
			b.StartedAt = now - total
		end
		update(b, now)
		ProductionService.RenderBuilding(session, id)
	end
end

-- ---------------------------------------------------------------------
-- Модели построек
-- ---------------------------------------------------------------------
local function make(className: string, props: { [string]: any }, parent: Instance?): any
	local inst = Instance.new(className)
	for k, v in props do
		(inst :: any)[k] = v
	end
	if inst:IsA("BasePart") then
		inst.Anchored = true
		inst.TopSurface = Enum.SurfaceType.Smooth
		inst.BottomSurface = Enum.SurfaceType.Smooth
	end
	inst.Parent = parent
	return inst
end

local function buildHouse(folder: Instance, cf: CFrame, id: string)
	local def = (Config.Buildings :: any)[id]
	local wall = def.Color
	local white = Color3.fromRGB(245, 240, 230)
	make("Part", { Name = "Walls", Size = Vector3.new(13, 8, 9), CFrame = cf * CFrame.new(0, 4, 0.5), Color = wall, Material = Enum.Material.Plaster }, folder)
	make("WedgePart", { Name = "RoofF", Size = Vector3.new(14, 3.6, 5.2), CFrame = cf * CFrame.new(0, 9.8, -1.6), Color = Color3.fromRGB(150, 60, 50), Material = Enum.Material.Slate }, folder)
	make("WedgePart", { Name = "RoofB", Size = Vector3.new(14, 3.6, 5.2), CFrame = cf * CFrame.new(0, 9.8, 2.6) * CFrame.Angles(0, math.pi, 0), Color = Color3.fromRGB(150, 60, 50), Material = Enum.Material.Slate }, folder)
	make("Part", { Name = "Door", Size = Vector3.new(3, 5, 0.3), CFrame = cf * CFrame.new(0, 2.5, -4.1), Color = Color3.fromRGB(90, 60, 36), Material = Enum.Material.WoodPlanks }, folder)
	for _, x in { -4, 4 } do
		make("Part", { Name = "Window", Size = Vector3.new(2.2, 2.2, 0.3), CFrame = cf * CFrame.new(x, 4.6, -4.1), Color = Color3.fromRGB(255, 230, 150), Material = Enum.Material.Neon, Transparency = 0.2 }, folder)
		make("Part", { Name = "WindowFrame", Size = Vector3.new(2.6, 0.3, 0.35), CFrame = cf * CFrame.new(x, 4.6, -4.15), Color = white }, folder)
	end
	local sign = make("Part", { Name = "Sign", Size = Vector3.new(9, 1.8, 0.3), CFrame = cf * CFrame.new(0, 7.2, -4.2), Color = white }, folder)
	local gui = make("SurfaceGui", { Face = Enum.NormalId.Front, SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud, PixelsPerStud = 40, LightInfluence = 0 }, sign)
	make("TextLabel", { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Font = Enum.Font.GothamBlack, TextScaled = true, TextColor3 = Color3.fromRGB(110, 60, 30), Text = def.Icon .. " " .. def.Name }, gui)
	local chimney = make("Part", { Name = "Chimney", Size = Vector3.new(1.6, 4, 1.6), CFrame = cf * CFrame.new(4, 11, 2), Color = Color3.fromRGB(120, 110, 105), Material = Enum.Material.Brick }, folder)
	make("ParticleEmitter", {
		Name = "Smoke",
		Texture = Decor.SmokeTexture,
		Rate = 6,
		Lifetime = NumberRange.new(2, 3),
		Speed = NumberRange.new(2, 3),
		SpreadAngle = Vector2.new(10, 10),
		Color = ColorSequence.new(Color3.fromRGB(230, 230, 230)),
		Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.4), NumberSequenceKeypoint.new(1, 1) }),
		Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(1, 3) }),
		EmissionDirection = Enum.NormalId.Top,
		Enabled = false,
	}, chimney)
	-- особенности построек
	if id == "FeedMill" then
		make("Part", { Name = "Silo", Shape = Enum.PartType.Cylinder, Size = Vector3.new(12, 4, 4), CFrame = cf * CFrame.new(-8.4, 6, 2) * CFrame.Angles(0, 0, math.rad(90)), Color = Color3.fromRGB(190, 195, 200), Material = Enum.Material.Metal }, folder)
		make("Part", { Name = "SiloTop", Shape = Enum.PartType.Ball, Size = Vector3.new(4, 4, 4), CFrame = cf * CFrame.new(-8.4, 12, 2), Color = Color3.fromRGB(170, 60, 50) }, folder)
	elseif id == "Dairy" then
		make("Part", { Name = "Tank", Shape = Enum.PartType.Cylinder, Size = Vector3.new(4, 3, 3), CFrame = cf * CFrame.new(-8, 1.6, -2) * CFrame.Angles(0, 0, math.rad(90)), Color = Color3.fromRGB(240, 240, 245), Material = Enum.Material.Metal }, folder)
	elseif id == "TruffleKitchen" then
		make("Part", { Name = "Pot", Shape = Enum.PartType.Cylinder, Size = Vector3.new(1.8, 2.6, 2.6), CFrame = cf * CFrame.new(-8, 0.9, -2) * CFrame.Angles(0, 0, math.rad(90)), Color = Color3.fromRGB(70, 70, 76), Material = Enum.Material.Metal }, folder)
		for i = 0, 2 do
			make("Part", { Name = "Mushroom", Shape = Enum.PartType.Ball, Size = Vector3.new(0.9, 0.9, 0.9), CFrame = cf * CFrame.new(-8.6 + i * 0.6, 2, -2 + (i % 2) * 0.4), Color = Color3.fromRGB(120, 86, 60) }, folder)
		end
	elseif id == "Loom" then
		make("Part", { Name = "Spool", Shape = Enum.PartType.Cylinder, Size = Vector3.new(2.4, 3, 3), CFrame = cf * CFrame.new(-8, 1.6, -2), Color = Color3.fromRGB(190, 110, 230), Material = Enum.Material.Fabric }, folder)
	elseif id == "Bakery" then
		make("Part", { Name = "Awning", Size = Vector3.new(13.5, 0.3, 2.5), CFrame = cf * CFrame.new(0, 6.2, -5.2) * CFrame.Angles(math.rad(-15), 0, 0), Color = Color3.fromRGB(240, 120, 90), Material = Enum.Material.Fabric }, folder)
	elseif id == "SugarMill" then
		for i = 0, 2 do
			make("Part", { Name = "Cane", Size = Vector3.new(0.4, 4, 0.4), CFrame = cf * CFrame.new(-8 + i * 0.7, 2, -2.5), Color = Color3.fromRGB(150, 210, 90) }, folder)
		end
	end
end

local function station(session: any, id: string): BasePart
	return session.Plot.BuildingLots[id]:FindFirstChild("Station") :: BasePart
end

function ProductionService.RenderBuilding(session: any, id: string)
	if not session.Plot then
		return
	end
	local dyn = session.Plot.Dynamic
	local name = "Building_" .. id
	local lot = session.Plot.BuildingLots[id]
	local b = session.Data.Buildings[id]
	local def = (Config.Buildings :: any)[id]
	local folder = dyn:FindFirstChild(name)
	if not S.Expansion.IsOpen(session, GameData.ZoneOfBuilding(id)) then
		-- постройка в заросшей зоне расширения: площадки не видно
		if folder then
			folder:Destroy()
		end
		lot.Transparency = 1
		local st0 = station(session, id)
		local l0 = st0:FindFirstChild("Text", true) :: TextLabel?
		if l0 then
			l0.Text = ""
		end
		local p0 = st0:FindFirstChild("LotPrompt") :: ProximityPrompt?
		if p0 then
			p0.Enabled = false
		end
		return
	end
	if b and not folder then
		local f = Instance.new("Folder")
		f.Name = name
		buildHouse(f, lot.CFrame * CFrame.new(0, -0.2, 0), id)
		f.Parent = dyn
		folder = f
	elseif not b and folder then
		folder:Destroy()
		folder = nil
	end
	lot.Transparency = if b then 1 else 0.15
	local st = station(session, id)
	local label = st:FindFirstChild("Text", true) :: TextLabel?
	local prompt = st:FindFirstChild("LotPrompt") :: ProximityPrompt?
	if prompt then
		prompt.Enabled = true
	end
	if not b then
		if label then
			label.Text = if session.Data.Level >= def.Level then string.format("🔨 %s %s · %d 💰", def.Icon, def.Name, def.Cost) else string.format("🔒 %s %s · ур. %d · %d 💰", def.Icon, def.Name, def.Level, def.Cost)
		end
		if prompt then
			prompt.ActionText = "Построить"
		end
		return
	end
	local now = os.time()
	update(b, now)
	local text: string
	if #b.Ready > 0 then
		text = string.format("✅ Готово: %d", #b.Ready)
	elseif #b.Queue > 0 then
		local job = b.Queue[1]
		text = string.format("%s %s", GameData.Item(job.R).Icon, GameData.FormatTime(b.StartedAt + job.D - now))
		if #b.Queue > 1 then
			text ..= string.format("  +%d", #b.Queue - 1)
		end
	else
		text = def.Icon .. " Свободно"
	end
	if label then
		label.Text = text
	end
	if prompt then
		prompt.ActionText = if #b.Ready > 0 then "Забрать" else "Открыть"
	end
	if folder then
		local chimney = folder:FindFirstChild("Chimney")
		local smoke = chimney and chimney:FindFirstChild("Smoke") :: ParticleEmitter?
		if smoke then
			smoke.Enabled = #b.Queue > 0
		end
	end
end

function ProductionService.RenderAll(session: any)
	for _, id in Config.BuildingOrder do
		ProductionService.RenderBuilding(session, id)
	end
end

function ProductionService.Snapshot(session: any): any
	local out = {}
	local now = os.time()
	for id, b in session.Data.Buildings do
		update(b, now)
		local queue = {}
		local t = b.StartedAt
		for _, job in b.Queue do
			t += job.D
			table.insert(queue, { Recipe = job.R, FinishAt = t, Duration = job.D })
		end
		out[id] = { Queue = queue, Ready = b.Ready, QueueSize = ProductionService.QueueSize(session) }
	end
	return out
end

function ProductionService.Cleanup(session: any)
	if not session.Plot then
		return
	end
	for _, id in Config.BuildingOrder do
		local lot = session.Plot.BuildingLots[id]
		lot.Transparency = if GameData.ZoneOfBuilding(id) then 1 else 0.15
		local label = station(session, id):FindFirstChild("Text", true) :: TextLabel?
		if label then
			label.Text = ""
		end
	end
end

function ProductionService.Init(services: any)
	S = services
	local P = S.Players
	P.RegisterAction("Produce", function(session, payload): ...any
		if type(payload) ~= "table" then
			return false, "Некорректный запрос"
		end
		return ProductionService.Start(session, payload.Building, payload.Recipe)
	end)
	P.RegisterAction("CollectBuilding", function(session, payload): ...any
		return ProductionService.Collect(session, payload)
	end)
	P.RegisterPrompt("Building", true, function(session, prompt)
		local id = prompt:GetAttribute("Id")
		if type(id) ~= "string" then
			return
		end
		local b = session.Data.Buildings[id]
		if not b then
			P.Fx(session.Player, "Open", { Name = "Build", Arg = { Kind = "Building", Id = id } })
			return
		end
		update(b, os.time())
		if #b.Ready > 0 then
			local ok, msg = ProductionService.Collect(session, id)
			if msg then
				P.Notify(session.Player, msg, if ok then "success" else "warn")
			end
		end
		P.Fx(session.Player, "Open", { Name = "Building", Arg = id })
	end)
end

function ProductionService.Run()
	task.spawn(function()
		while true do
			task.wait(1)
			for _, session in S.Players.All() do
				local changed = false
				for id, b in session.Data.Buildings do
					if update(b, os.time()) then
						changed = true
					end
					local _ = id
				end
				if session.Owns.Farm_Helper then
					for id, b in session.Data.Buildings do
						if #b.Ready > 0 then
							ProductionService.Collect(session, id, true)
						end
					end
				end
				ProductionService.RenderAll(session)
				if changed then
					S.Players.MarkDirty(session)
				end
			end
		end
	end)
end

return ProductionService
