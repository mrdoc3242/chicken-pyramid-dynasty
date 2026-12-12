--!strict
-- Развитие фермы за монеты (внутриигровая валюта): курятник побольше (ещё гнёзда),
-- грядки, на которых удобрение из протухших яиц превращается в урожай и монеты,
-- и украшения участка.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local GameData = require(ReplicatedStorage.Shared.GameData)
local Sounds = require(ReplicatedStorage.Shared.Sounds)
local Decor = require(script.Parent.Decor)

local FarmService = {}
local S: any = nil

local MAX_BEDS = 3

local function upgradeDef(id: string): any
	for _, def in Config.Upgrades do
		if def.Id == id then
			return def
		end
	end
	return nil
end
FarmService.UpgradeDef = upgradeDef

function FarmService.BedCount(session: any): number
	local n = Config.Farm.BaseBeds
	for _, def in Config.Upgrades do
		if def.Kind == "Bed" and session.Data.Upgrades[def.Id] then
			n += 1
		end
	end
	return math.min(n, MAX_BEDS)
end

function FarmService.AddCoins(session: any, amount: number, reason: string?)
	session.Data.Coins += amount
	if amount > 0 then
		S.Players.Fx(session.Player, "Coins", { Amount = amount, Reason = reason })
	end
	S.Players.MarkDirty(session)
end

-- ---------------------------------------------------------------------
-- Грядки
-- ---------------------------------------------------------------------
local function bedState(session: any, index: number): (string, number)
	if index > FarmService.BedCount(session) then
		return "Locked", 0
	end
	local plant = session.Data.Garden[tostring(index)]
	if not plant then
		return "Empty", 0
	end
	local grow = GameData.Seconds("GrowTime")
	local progress = math.clamp((os.time() - plant.PlantedAt) / grow, 0, 1)
	if progress >= 1 then
		return "Ripe", 1
	end
	return "Growing", progress
end
FarmService.BedState = bedState

local function cropPart(parent: Instance, cf: CFrame, size: Vector3, color: Color3, material: Enum.Material?, ball: boolean?)
	local p = Instance.new("Part")
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.Size = size
	p.CFrame = cf
	p.Color = color
	p.Material = material or Enum.Material.SmoothPlastic
	if ball then
		p.Shape = Enum.PartType.Ball
	end
	p.Parent = parent
end

local function renderBed(session: any, index: number)
	local bed = session.Plot.Beds[index] :: BasePart
	local state, progress = bedState(session, index)
	-- Растения перестраиваются только при смене стадии роста.
	local stageKey = state .. tostring(math.floor(progress * 4))
	local crops = bed:FindFirstChild("Crops")
	local rebuild = not crops or bed:GetAttribute("StageKey") ~= stageKey
	bed:SetAttribute("State", state)
	bed:SetAttribute("StageKey", stageKey)
	local folder: Instance = crops or Instance.new("Folder")
	if rebuild then
		if crops then
			crops:Destroy()
		end
		folder = Instance.new("Folder")
		folder.Name = "Crops"
		folder.Parent = bed
	end
	if rebuild and (state == "Growing" or state == "Ripe") then
		local stageScale = state == "Ripe" and 1 or (0.3 + progress * 0.5)
		for row = -1, 1 do
			for col = -1, 1 do
				local base = bed.CFrame * CFrame.new(col * 2.6, bed.Size.Y / 2, row * 1.6)
				local h = 3.2 * stageScale
				cropPart(folder, base * CFrame.new(0, h / 2, 0), Vector3.new(0.35, h, 0.35), Color3.fromRGB(90, 170, 70), Enum.Material.Grass)
				cropPart(folder, base * CFrame.new(0.4, h * 0.6, 0) * CFrame.Angles(0, 0, math.rad(-35)), Vector3.new(0.15, 1.2 * stageScale, 0.6 * stageScale), Color3.fromRGB(110, 190, 80), Enum.Material.Grass)
				if state == "Ripe" then
					cropPart(folder, base * CFrame.new(0, h * 0.75, -0.3), Vector3.new(0.6, 1.3, 0.6), Color3.fromRGB(255, 210, 60), Enum.Material.SmoothPlastic)
				end
			end
		end
	end
	local prompt = bed:FindFirstChild("GardenPrompt") :: ProximityPrompt?
	if prompt then
		if state == "Empty" then
			prompt.Enabled = true
			prompt.ActionText = string.format("Посадить (удобрение: %d)", session.Data.Fertilizer)
		elseif state == "Ripe" then
			prompt.Enabled = true
			prompt.ActionText = string.format("Собрать урожай (+%d монет)", Config.Farm.HarvestCoins)
		else
			prompt.Enabled = false
		end
	end
	local gui = bed:FindFirstChild("Label") :: BillboardGui?
	local label = gui and gui:FindFirstChild("Text", true) :: TextLabel?
	if gui and label then
		gui.Enabled = true
		if state == "Locked" then
			label.Text = "🔒 Грядка: улучшение фермы"
		elseif state == "Empty" then
			label.Text = "🌱 Пустая грядка"
		elseif state == "Ripe" then
			label.Text = "🌽 Урожай готов!"
		else
			local plant = session.Data.Garden[tostring(index)]
			local left = plant.PlantedAt + GameData.Seconds("GrowTime") - os.time()
			label.Text = "🌱 " .. GameData.FormatTime(left)
		end
	end
	bed.Transparency = state == "Locked" and 0.5 or 0
end

function FarmService.Plant(session: any, index: number): (boolean, string?)
	local state = bedState(session, index)
	if state == "Locked" then
		return false, "Эта грядка ещё закрыта. Откройте её в окне «Ферма»."
	elseif state ~= "Empty" then
		return false, "На грядке уже растёт урожай"
	end
	if session.Data.Fertilizer < Config.Farm.FertilizerPerPlant then
		return false, "Нужно удобрение. Оно получается из протухших яиц."
	end
	session.Data.Fertilizer -= Config.Farm.FertilizerPerPlant
	session.Data.Garden[tostring(index)] = { PlantedAt = os.time() }
	S.Rewards.Track(session, "Plant", 1)
	renderBed(session, index)
	Sounds.Play("Collect", 0.5, session.Plot.Beds[index])
	S.Players.MarkDirty(session)
	return true, string.format("Посажено! Урожай будет через %s.", GameData.FormatDuration(GameData.Seconds("GrowTime")))
end

function FarmService.Harvest(session: any, index: number): (boolean, string?)
	if bedState(session, index) ~= "Ripe" then
		return false, "Урожай ещё не созрел"
	end
	session.Data.Garden[tostring(index)] = nil
	session.Data.Stats.Harvests += 1
	FarmService.AddCoins(session, Config.Farm.HarvestCoins, "Урожай")
	S.Rewards.Track(session, "Harvest", 1)
	renderBed(session, index)
	Sounds.Play("Sale", 0.6, session.Plot.Beds[index])
	S.Players.SaveSoon(session)
	return true, string.format("Урожай собран: +%d монет", Config.Farm.HarvestCoins)
end

-- ---------------------------------------------------------------------
-- Украшения участка
-- ---------------------------------------------------------------------
local function part(parent: Instance, props: { [string]: any }): BasePart
	local p = Instance.new(props.ClassName or "Part") :: BasePart
	p.Anchored = true
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	for k, v in props do
		if k ~= "ClassName" then
			(p :: any)[k] = v
		end
	end
	p.Parent = parent
	return p
end

local DECOR_BUILDERS: { [string]: (folder: Instance, cf: CFrame) -> () } = {
	Flowerbed = function(folder, cf)
		local base = cf * CFrame.new(12, 0, -20)
		part(folder, { Shape = Enum.PartType.Cylinder, Size = Vector3.new(0.8, 8, 8), CFrame = base * CFrame.new(0, 0.4, 0) * CFrame.Angles(0, 0, math.rad(90)), Color = Color3.fromRGB(110, 80, 50), Material = Enum.Material.Ground })
		Decor.Flowers(folder, (base * CFrame.new(0, 0.6, 0)).Position, 14)
	end,
	Scarecrow = function(folder, cf)
		local base = cf * CFrame.new(30, 0, 36)
		part(folder, { Size = Vector3.new(0.6, 8, 0.6), CFrame = base * CFrame.new(0, 4, 0), Color = Color3.fromRGB(120, 85, 50), Material = Enum.Material.Wood })
		part(folder, { Size = Vector3.new(6, 0.5, 0.5), CFrame = base * CFrame.new(0, 5.8, 0), Color = Color3.fromRGB(120, 85, 50), Material = Enum.Material.Wood })
		part(folder, { Size = Vector3.new(2.6, 3, 1.4), CFrame = base * CFrame.new(0, 5, 0), Color = Color3.fromRGB(190, 70, 60), Material = Enum.Material.Fabric })
		part(folder, { Shape = Enum.PartType.Ball, Size = Vector3.one * 2, CFrame = base * CFrame.new(0, 7.6, 0), Color = Color3.fromRGB(240, 200, 120), Material = Enum.Material.Fabric })
		part(folder, { Shape = Enum.PartType.Cylinder, Size = Vector3.new(0.2, 3.6, 3.6), CFrame = base * CFrame.new(0, 8.4, 0) * CFrame.Angles(0, 0, math.rad(90)), Color = Color3.fromRGB(200, 170, 90), Material = Enum.Material.Fabric })
		part(folder, { Shape = Enum.PartType.Cylinder, Size = Vector3.new(1.2, 1.6, 1.6), CFrame = base * CFrame.new(0, 9, 0) * CFrame.Angles(0, 0, math.rad(90)), Color = Color3.fromRGB(200, 170, 90), Material = Enum.Material.Fabric })
	end,
	Lanterns = function(folder, cf)
		for _, z in { -34, -22, -10 } do
			for _, x in { -7, 7 } do
				Decor.Torch(folder, (cf * CFrame.new(x, 0, z)).Position, 5)
			end
		end
	end,
	Windmill = function(folder, cf)
		local base = cf * CFrame.new(40, 0, 2)
		part(folder, { Shape = Enum.PartType.Cylinder, Size = Vector3.new(16, 7, 7), CFrame = base * CFrame.new(0, 8, 0) * CFrame.Angles(0, 0, math.rad(90)), Color = Color3.fromRGB(235, 225, 205), Material = Enum.Material.Plaster })
		part(folder, { ClassName = "WedgePart", Size = Vector3.new(8, 4, 4), CFrame = base * CFrame.new(0, 18, 2) , Color = Color3.fromRGB(170, 70, 55), Material = Enum.Material.WoodPlanks })
		part(folder, { ClassName = "WedgePart", Size = Vector3.new(8, 4, 4), CFrame = base * CFrame.new(0, 18, -2) * CFrame.Angles(0, math.pi, 0), Color = Color3.fromRGB(170, 70, 55), Material = Enum.Material.WoodPlanks })
		local hubCF = base * CFrame.new(0, 15, -4.2)
		local blades = Instance.new("Model")
		blades.Name = "Blades"
		local hub = part(blades, { Shape = Enum.PartType.Cylinder, Size = Vector3.new(1, 1.6, 1.6), CFrame = hubCF * CFrame.Angles(0, math.rad(90), 0), Color = Color3.fromRGB(90, 60, 40), Material = Enum.Material.Wood, CanCollide = false })
		blades.PrimaryPart = hub
		-- Точка вращения модели — центр втулки в ориентации мельницы.
		hub.PivotOffset = CFrame.Angles(0, math.rad(-90), 0)
		for i = 0, 3 do
			part(blades, { Size = Vector3.new(1.4, 9, 0.2), CFrame = hubCF * CFrame.Angles(0, 0, i * math.pi / 2) * CFrame.new(0, 5, -0.3), Color = Color3.fromRGB(245, 240, 225), Material = Enum.Material.Fabric, CanCollide = false })
		end
		blades:SetAttribute("SpinHome", hubCF)
		blades:SetAttribute("SpinSpeed", 0.8)
		blades:AddTag("CP_Spin")
		blades.Parent = folder
	end,
	Pond = function(folder, cf)
		local base = cf * CFrame.new(36, 0, -34)
		part(folder, { Shape = Enum.PartType.Cylinder, Size = Vector3.new(0.6, 14, 14), CFrame = base * CFrame.new(0, 0.1, 0) * CFrame.Angles(0, 0, math.rad(90)), Color = Color3.fromRGB(140, 120, 90), Material = Enum.Material.Slate })
		part(folder, { Shape = Enum.PartType.Cylinder, Size = Vector3.new(0.3, 12, 12), CFrame = base * CFrame.new(0, 0.3, 0) * CFrame.Angles(0, 0, math.rad(90)), Color = Color3.fromRGB(70, 160, 220), Material = Enum.Material.Glass, Transparency = 0.2, CanCollide = false })
		for i, offset in { Vector3.new(-2, 0, 1), Vector3.new(2.5, 0, -1.5) } do
			local d = base * CFrame.new(offset) * CFrame.Angles(0, i * 1.7, 0)
			part(folder, { Shape = Enum.PartType.Ball, Size = Vector3.new(1.4, 1.4, 1.4), CFrame = d * CFrame.new(0, 0.9, 0), Color = Color3.new(1, 1, 1), CanCollide = false })
			part(folder, { Shape = Enum.PartType.Ball, Size = Vector3.one * 0.8, CFrame = d * CFrame.new(0, 1.6, -0.6), Color = Color3.fromRGB(60, 130, 70), CanCollide = false })
			part(folder, { Size = Vector3.new(0.3, 0.2, 0.5), CFrame = d * CFrame.new(0, 1.5, -1.1), Color = Color3.fromRGB(255, 170, 40), CanCollide = false })
		end
	end,
}

function FarmService.RenderDecor(session: any)
	local plotModel = session.Plot.Model
	local old = plotModel:FindFirstChild("FarmDecor")
	if old then
		old:Destroy()
	end
	local folder = Instance.new("Folder")
	folder.Name = "FarmDecor"
	folder.Parent = plotModel
	for _, def in Config.Upgrades do
		if def.Kind == "Decor" and session.Data.Upgrades[def.Id] then
			local builder = DECOR_BUILDERS[def.Id]
			if builder then
				builder(folder, session.Plot.CFrame)
			end
		end
	end
end

-- ---------------------------------------------------------------------
-- Покупка улучшений
-- ---------------------------------------------------------------------
function FarmService.BuyUpgrade(session: any, id: any): (boolean, string?)
	if type(id) ~= "string" then
		return false, "Неизвестное улучшение"
	end
	local def = upgradeDef(id)
	if not def then
		return false, "Неизвестное улучшение"
	end
	local data = session.Data
	if data.Upgrades[id] then
		return false, "Уже куплено"
	end
	if def.Requires and not data.Upgrades[def.Requires] then
		local req = upgradeDef(def.Requires)
		return false, "Сначала купите «" .. (req and req.Title or def.Requires) .. "»"
	end
	if data.Coins < def.Cost then
		return false, string.format("Не хватает монет: нужно %d, у вас %d", def.Cost, data.Coins)
	end
	data.Coins -= def.Cost
	data.Upgrades[id] = true
	if def.Kind == "Nest" then
		S.Chickens.OnNestsChanged(session)
	end
	FarmService.Refresh(session)
	FarmService.RenderDecor(session)
	S.Players.Fx(session.Player, "Upgrade", { Name = def.Title, Kind = "Farm" })
	S.Players.MarkDirty(session)
	S.Players.SaveSoon(session)
	return true, "Куплено: " .. def.Title
end

function FarmService.Refresh(session: any)
	if not session.Plot then
		return
	end
	for i = 1, MAX_BEDS do
		renderBed(session, i)
	end
end

function FarmService.Setup(session: any)
	FarmService.Refresh(session)
	FarmService.RenderDecor(session)
end

function FarmService.Cleanup(session: any)
	if not session.Plot then
		return
	end
	local decor = session.Plot.Model:FindFirstChild("FarmDecor")
	if decor then
		decor:Destroy()
	end
	for _, bed in session.Plot.Beds do
		local crops = bed:FindFirstChild("Crops")
		if crops then
			crops:Destroy()
		end
		bed:SetAttribute("StageKey", nil)
		bed:SetAttribute("State", nil)
		local prompt = bed:FindFirstChild("GardenPrompt") :: ProximityPrompt?
		if prompt then
			prompt.Enabled = false
		end
		local gui = bed:FindFirstChild("Label") :: BillboardGui?
		if gui then
			gui.Enabled = false
		end
	end
end

function FarmService.OnGardenPrompt(session: any, index: number): (boolean, string?)
	local state = bedState(session, index)
	if state == "Ripe" then
		return FarmService.Harvest(session, index)
	end
	return FarmService.Plant(session, index)
end

function FarmService.Init(services: any)
	S = services
	local P = S.Players
	P.RegisterAction("BuyUpgrade", function(session, payload): ...any
		return FarmService.BuyUpgrade(session, payload)
	end)
	P.RegisterAction("Garden", function(session, payload): ...any
		if type(payload) ~= "number" or payload < 1 or payload > MAX_BEDS or payload % 1 ~= 0 then
			return false, "Некорректная грядка"
		end
		return FarmService.OnGardenPrompt(session, payload)
	end)
end

function FarmService.Start()
	-- Обновление таймеров грядок и переход «растёт → созрело».
	task.spawn(function()
		while true do
			task.wait(1)
			for _, session in S.Players.All() do
				if session.Plot then
					for i = 1, FarmService.BedCount(session) do
						local bed = session.Plot.Beds[i]
						local state = bedState(session, i)
						if state == "Growing" or bed:GetAttribute("State") ~= state then
							local wasGrowing = bed:GetAttribute("State") == "Growing"
							renderBed(session, i)
							if wasGrowing and state == "Ripe" then
								S.Players.Notify(session.Player, "Урожай на грядке созрел!", "success")
								S.Players.MarkDirty(session)
							end
						end
					end
				end
			end
		end
	end)
end

return FarmService
