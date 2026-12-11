--!strict
-- «Эстафета Вершины»: курица поднимается на пик, сносит Предсмертное яйцо,
-- (опционально «Продлить жизнь»: ещё 3 яйца Вершины), становится золотой статуей.
-- Затем «Письмо счастья» запускает новый круг: Circle + 1, новый материал, x1.25 кладки,
-- титул и горячая цепь.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Config = require(ReplicatedStorage.Shared.Config)
local Sounds = require(ReplicatedStorage.Shared.Sounds)
local GameData = require(ReplicatedStorage.Shared.GameData)

local FinaleService = {}
local S: any = nil

local MAX_MEMORIALS = 20

local function apexRoot(session: any): CFrame
	local apex = S.Pyramid.ApexCFrame(session)
	return CFrame.new(apex.Position) * session.Plot.CFrame.Rotation
end

local function nestRootCF(session: any): CFrame
	return CFrame.new(session.Plot.MainNest.Position + Vector3.new(0, 1.0, 0)) * session.Plot.CFrame.Rotation
end

local function statueLabel(model: Model, text: string)
	local body = model.PrimaryPart
	if not body then
		return
	end
	local old = body:FindFirstChild("NameTag")
	if old then
		old:Destroy()
	end
	local gui = Instance.new("BillboardGui")
	gui.Name = "NameTag"
	gui.Size = UDim2.fromOffset(240, 54)
	gui.StudsOffset = Vector3.new(0, 4.5, 0)
	gui.MaxDistance = 250
	gui.LightInfluence = 0
	local label = Instance.new("TextLabel")
	label.BackgroundTransparency = 1
	label.Size = UDim2.fromScale(1, 1)
	label.Font = Enum.Font.GothamBlack
	label.TextScaled = true
	label.TextColor3 = Color3.fromRGB(255, 210, 80)
	label.TextStrokeTransparency = 0.2
	label.Text = text
	label.Parent = gui
	gui.Parent = body
end

local function clearNamed(session: any, name: string)
	if session.Plot then
		local inst = session.Plot.Model:FindFirstChild(name)
		if inst then
			inst:Destroy()
		end
	end
end

local function buildFx(session: any): Folder
	clearNamed(session, "FinaleFx")
	local folder = Instance.new("Folder")
	folder.Name = "FinaleFx"
	folder.Parent = session.Plot.Model
	local apex = apexRoot(session)

	local pillar = Instance.new("Part")
	pillar.Name = "LightPillar"
	pillar.Anchored = true
	pillar.CanCollide = false
	pillar.CanQuery = false
	pillar.Shape = Enum.PartType.Cylinder
	pillar.Size = Vector3.new(220, 7, 7)
	pillar.CFrame = apex * CFrame.new(0, 110, 0) * CFrame.Angles(0, 0, math.rad(90))
	pillar.Material = Enum.Material.Neon
	pillar.Color = Color3.fromRGB(255, 225, 120)
	pillar.Transparency = 0.55
	pillar.CastShadow = false
	pillar.Parent = folder

	local emitterPart = Instance.new("Part")
	emitterPart.Name = "Feathers"
	emitterPart.Anchored = true
	emitterPart.CanCollide = false
	emitterPart.CanQuery = false
	emitterPart.Transparency = 1
	emitterPart.Size = Vector3.new(6, 1, 6)
	emitterPart.CFrame = apex * CFrame.new(0, 6, 0)
	emitterPart.Parent = folder

	local feathers = Instance.new("ParticleEmitter")
	feathers.Name = "FeatherEmitter"
	feathers.Rate = 40
	feathers.Lifetime = NumberRange.new(3, 5)
	feathers.Speed = NumberRange.new(6, 14)
	feathers.SpreadAngle = Vector2.new(70, 70)
	feathers.Acceleration = Vector3.new(0, -4, 0)
	feathers.Rotation = NumberRange.new(0, 360)
	feathers.RotSpeed = NumberRange.new(-120, 120)
	feathers.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.6), NumberSequenceKeypoint.new(1, 0.3) })
	feathers.Color = ColorSequence.new(Color3.fromRGB(255, 255, 255), Color3.fromRGB(255, 220, 120))
	feathers.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0), NumberSequenceKeypoint.new(1, 1) })
	feathers.Parent = emitterPart

	local sparks = Instance.new("ParticleEmitter")
	sparks.Name = "GoldSparks"
	sparks.Rate = 60
	sparks.Lifetime = NumberRange.new(1, 2)
	sparks.Speed = NumberRange.new(10, 25)
	sparks.SpreadAngle = Vector2.new(180, 180)
	sparks.LightEmission = 1
	sparks.Size = NumberSequence.new(0.35, 0)
	sparks.Color = ColorSequence.new(Color3.fromRGB(255, 200, 50))
	sparks.Parent = emitterPart

	local light = Instance.new("PointLight")
	light.Range = 40
	light.Brightness = 4
	light.Color = Color3.fromRGB(255, 220, 140)
	light.Parent = emitterPart

	local sound = Instance.new("Sound")
	sound.SoundId = Sounds.Id("Finale")
	sound.Volume = 1
	sound.RollOffMaxDistance = 600
	sound.Parent = emitterPart
	sound:Play()

	return folder
end

local function layApexEgg(session: any)
	local egg = S.Chickens.NewEgg(session, {
		Rarity = "Apex",
		Tier = Config.Pyramid.Tiers,
		Generation = session.Data.ActiveChicken.Generation,
	})
	S.Chickens.AddToInventory(session, egg, true)
	session.Data.ActiveChicken.ExtendEggsLeft = math.max(0, (session.Data.ActiveChicken.ExtendEggsLeft or 0) - 1)
	S.Players.Notify(session.Player, "Яйцо Вершины снесено! Его можно выставить на пьедестал (от 750 R$).", "gold")
	S.Booths.Render(session)
	S.Players.MarkDirty(session)
end

function FinaleService.RenderApexStatue(session: any)
	clearNamed(session, "ApexStatue")
	local data = session.Data
	local model = S.Models.BuildChicken(apexRoot(session), "Royal", {})
	S.Models.MakeStatue(model)
	model.Name = "ApexStatue"
	local last = data.MemorialList[#data.MemorialList]
	statueLabel(model, last and string.format("%s · Круг %s", last.Name, GameData.Roman(last.Circle)) or data.ActiveChicken.Name)
	model.Parent = session.Plot.Model
end

local function becomeStatue(session: any, model: Model?)
	local data = session.Data
	data.ActiveChicken.State = "Dead"
	data.PendingLetter = true
	session.FinaleActive = false
	session.FinaleDeadline = 0
	if model then
		model:Destroy()
	end
	FinaleService.RenderApexStatue(session)
	local fx = session.Plot.Model:FindFirstChild("FinaleFx")
	if fx then
		for _, d in fx:GetDescendants() do
			if d:IsA("ParticleEmitter") then
				d.Enabled = false
			end
		end
		task.delay(6, function()
			if fx.Parent then
				fx:Destroy()
			end
		end)
	end
	FinaleService.RenderMemorials(session)
	S.Players.Fx(session.Player, "OpenLetter")
	S.Players.MarkDirty(session)
	S.Players.SaveSoon(session)
end

function FinaleService.Start(session: any)
	local data = session.Data
	local chicken: any = data.ActiveChicken
	if chicken.State ~= "Alive" then
		return
	end
	chicken.State = "Finale"
	session.FinaleActive = true

	-- Всё, что важно для данных, фиксируется сразу (на случай выхода игрока).
	local deathbed = S.Chickens.NewEgg(session, {
		Rarity = "Deathbed",
		Tier = Config.Pyramid.Tiers,
		Generation = chicken.Generation,
	})
	S.Chickens.AddToInventory(session, deathbed, true)
	table.insert(data.MemorialList, {
		Name = chicken.Name,
		Circle = data.Circle,
		Material = GameData.GetCircleStyle(data.Circle).Name,
		Date = os.time(),
		EggsLaid = chicken.EggsLaid,
	})
	while #data.MemorialList > MAX_MEMORIALS do
		table.remove(data.MemorialList, 1)
	end
	if (data.ExtendCredits or 0) > 0 then
		data.ExtendCredits -= 1
		chicken.ExtendEggsLeft = (chicken.ExtendEggsLeft or 0) + Config.Finale.ExtendEggs
		S.Players.Notify(session.Player, "Сработало сохранённое «Продлить жизнь»: +3 яйца Вершины!", "gold")
	end
	S.Players.SaveSoon(session)

	-- Курица поднимается на вершину.
	S.Chickens.RefreshMainModel(session) -- убирает курицу из гнезда (State ~= Alive)
	local target = apexRoot(session)
	local model = S.Models.BuildChicken(target, "Royal", {
		Name = string.format("%s · Вершина круга %s", chicken.Name, GameData.Roman(data.Circle)),
	})
	model:SetAttribute("Animating", false)
	model.Name = "FinaleChicken"
	local targetPivot = model:GetPivot()
	local startPivot = nestRootCF(session) * target:ToObjectSpace(targetPivot)
	model:PivotTo(startPivot)
	model.Parent = session.Plot.Model

	local cfv = Instance.new("CFrameValue")
	cfv.Value = startPivot
	cfv.Changed:Connect(function(v)
		if model.Parent then
			model:PivotTo(v)
		end
	end)
	local mid = startPivot:Lerp(targetPivot, 0.5) * CFrame.new(0, 12, 0)
	local t1 = TweenService:Create(cfv, TweenInfo.new(Config.Finale.RiseTime * 0.5, Enum.EasingStyle.Sine, Enum.EasingDirection.Out), { Value = mid })
	local t2 = TweenService:Create(cfv, TweenInfo.new(Config.Finale.RiseTime * 0.5, Enum.EasingStyle.Sine, Enum.EasingDirection.In), { Value = targetPivot })
	t1:Play()
	t1.Completed:Wait()
	t2:Play()
	t2.Completed:Wait()
	cfv:Destroy()

	if session.Left or not session.Loaded or not session.Plot then
		return
	end
	buildFx(session)
	S.Players.Global("Finale", {
		PlayerName = session.Player.DisplayName,
		UserId = session.UserId,
		ChickenName = chicken.Name,
		Circle = data.Circle,
		Position = target.Position,
	})
	S.Players.Notify(session.Player, "Предсмертное яйцо снесено! Привяжите товар от 500 R$ на пьедестале прилавка.", "gold")
	S.Booths.Render(session)

	session.FinaleDeadline = os.time() + Config.Finale.ExtendWindow
	S.Players.Fx(session.Player, "FinaleOffer", { Deadline = session.FinaleDeadline })
	S.Players.MarkDirty(session)

	task.spawn(function()
		while session.Loaded and session.FinaleActive and not session.Left do
			if (chicken.ExtendEggsLeft or 0) > 0 then
				task.wait(Config.Finale.ExtendEggInterval)
				if session.Left or not session.Loaded then
					return
				end
				layApexEgg(session)
				session.FinaleDeadline = math.max(session.FinaleDeadline, os.time() + Config.Finale.ExtendEggInterval + 1)
			elseif os.time() >= session.FinaleDeadline then
				break
			else
				task.wait(0.5)
			end
		end
		if not session.Left and session.Loaded and session.Plot and (chicken :: any).State == "Finale" then
			becomeStatue(session, model)
		end
	end)
end

-- Покупка «Продлить жизнь» во время финала.
function FinaleService.ApplyExtend(session: any): boolean
	local chicken = session.Data.ActiveChicken
	if chicken.State == "Finale" and session.FinaleActive then
		chicken.ExtendEggsLeft = (chicken.ExtendEggsLeft or 0) + Config.Finale.ExtendEggs
		S.Players.Notify(session.Player, "Жизнь продлена! Курица снесёт ещё 3 яйца Вершины.", "gold")
		S.Players.MarkDirty(session)
		return true
	end
	return false
end

-- Восстановление после перезахода.
function FinaleService.OnLoad(session: any)
	local data = session.Data
	local chicken = data.ActiveChicken
	if chicken.State == "Finale" then
		local left = chicken.ExtendEggsLeft or 0
		for _ = 1, left do
			local egg = S.Chickens.NewEgg(session, { Rarity = "Apex", Tier = Config.Pyramid.Tiers, Generation = chicken.Generation })
			S.Chickens.AddToInventory(session, egg, true)
		end
		chicken.ExtendEggsLeft = 0
		chicken.State = "Dead"
		data.PendingLetter = true
	end
	if chicken.State == "Dead" then
		data.PendingLetter = true
		FinaleService.RenderApexStatue(session)
	end
end

function FinaleService.RenderMemorials(session: any)
	clearNamed(session, "MemorialStatues")
	local folder = Instance.new("Folder")
	folder.Name = "MemorialStatues"
	folder.Parent = session.Plot.Model
	local list = session.Data.MemorialList
	local spots = session.Plot.MemorialSpots
	local startIndex = math.max(1, #list - #spots + 1)
	local spotIndex = 1
	for i = startIndex, #list do
		local memorial = list[i]
		local spot = spots[spotIndex]
		spotIndex += 1
		if spot then
			local root = CFrame.new(spot.Position + Vector3.new(0, spot.Size.Y / 2, 0)) * spot.CFrame.Rotation
			local model = S.Models.BuildChicken(root, "Hen", {})
			S.Models.MakeStatue(model)
			statueLabel(model, string.format("%s\nКруг %s · %s", memorial.Name, GameData.Roman(memorial.Circle), memorial.Material or ""))
			model.Parent = folder
		end
	end
end

function FinaleService.ActivateLetter(session: any): (boolean, string?)
	local data = session.Data
	if not data.PendingLetter or data.ActiveChicken.State ~= "Dead" then
		return false, "Письмо счастья откроется, когда курица достигнет вершины"
	end
	data.Circle += 1
	data.PyramidTier = 0
	data.PyramidSteps = 0
	data.PendingLetter = false
	data.ActiveChicken = S.Data.NewChicken(data.Circle)
	clearNamed(session, "ApexStatue")
	S.Pyramid.Restyle(session)
	S.Chickens.RefreshMainModel(session)
	S.Chain.StartRebirth(session)
	S.Players.UpdateTitle(session)

	local style = GameData.GetCircleStyle(data.Circle)
	S.Players.Global("Rebirth", {
		PlayerName = session.Player.DisplayName,
		Circle = data.Circle,
		Material = style.Name,
		Title = style.Title,
	})
	S.Players.Fx(session.Player, "Rebirth", { Circle = data.Circle })

	local banked = data.BankedSteps or 0
	if banked > 0 then
		data.BankedSteps = 0
		task.delay(2, function()
			if session.Loaded then
				S.Pyramid.AddSteps(session, banked)
			end
		end)
	end
	S.Players.MarkDirty(session)
	S.Players.SaveSoon(session)
	return true, string.format("Круг %s начался! Материал: %s. Кладка x%.2f.", GameData.Roman(data.Circle), style.Name, Config.Laying.CircleMultiplier ^ (data.Circle - 1))
end

function FinaleService.Cleanup(session: any)
	session.FinaleActive = false
	clearNamed(session, "ApexStatue")
	clearNamed(session, "MemorialStatues")
	clearNamed(session, "FinaleFx")
	clearNamed(session, "FinaleChicken")
end

function FinaleService.Init(services: any)
	S = services
	S.Players.RegisterAction("ActivateLetter", function(session): ...any
		return FinaleService.ActivateLetter(session)
	end)
end

return FinaleService
