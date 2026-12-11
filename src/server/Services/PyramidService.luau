--!strict
-- Пирамида из 10 ярусов. Каждый ярус состоит из «рядов» блоков (оптимизация:
-- один Part на ряд вместо сотен кубиков). Ряды появляются плавно (TweenService) со звуком.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Config = require(ReplicatedStorage.Shared.Config)
local GameData = require(ReplicatedStorage.Shared.GameData)

local PyramidService = {}
local S: any = nil

local BLOCK = Config.Pyramid.BlockSize
local TIERS = Config.Pyramid.Tiers

local function sideBlocks(tier: number): number
	return TIERS + 1 - tier -- ярус 1 = 10x10 блоков, ярус 10 = 1 блок
end

local function rowsVisible(data: any, tier: number): number
	local n = sideBlocks(tier)
	if tier <= data.PyramidTier then
		return n
	end
	if tier == data.PyramidTier + 1 then
		local needed = GameData.StepsForTier(Config.Pyramid.StepsPerTier, tier)
		return math.floor(n * math.clamp(data.PyramidSteps / needed, 0, 1))
	end
	return 0
end

function PyramidService.ApexCFrame(session: any): CFrame
	return session.Plot.PyramidOrigin * CFrame.new(0, TIERS * BLOCK, 0)
end

local function rowCFrame(origin: CFrame, tier: number, row: number): CFrame
	local n = sideBlocks(tier)
	local y = (tier - 1) * BLOCK + BLOCK / 2
	local z = (row - (n + 1) / 2) * BLOCK
	return origin * CFrame.new(0, y, z)
end

local function playBlockSound(parent: BasePart)
	local sound = Instance.new("Sound")
	sound.SoundId = Config.Sounds.Block
	sound.Volume = 0.6
	sound.PlaybackSpeed = 0.8 + math.random() * 0.4
	sound.RollOffMaxDistance = 200
	sound.Parent = parent
	sound:Play()
	sound.Ended:Once(function()
		sound:Destroy()
	end)
	task.delay(5, function()
		if sound.Parent then
			sound:Destroy()
		end
	end)
end

local function makeRow(session: any, tier: number, row: number, animate: boolean): BasePart
	local style = GameData.GetCircleStyle(session.Data.Circle)
	local n = sideBlocks(tier)
	local target = rowCFrame(session.Plot.PyramidOrigin, tier, row)
	local p = Instance.new("Part")
	p.Name = string.format("T%02d_R%02d", tier, row)
	p.Anchored = true
	p.Size = Vector3.new(n * BLOCK - 0.12, BLOCK - 0.12, BLOCK - 0.12)
	p.Material = style.Material
	-- лёгкая вариация оттенка для «кладки»
	local shade = ((tier + row) % 3) * 0.04
	p.Color = style.Color:Lerp(Color3.new(0, 0, 0), shade)
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	if tier == TIERS then
		-- Вершина: золотой «пирамидион»
		p.Material = Enum.Material.Foil
		p.Color = Color3.fromRGB(255, 205, 70)
		local light = Instance.new("PointLight")
		light.Color = Color3.fromRGB(255, 220, 120)
		light.Range = 24
		light.Brightness = 2
		light.Parent = p
	end
	p.Parent = session.Plot.PyramidFolder
	if animate then
		p.Transparency = 1
		p.CFrame = target * CFrame.new(0, 6, 0)
		local tween = TweenService:Create(p, TweenInfo.new(0.7, Enum.EasingStyle.Back, Enum.EasingDirection.Out), {
			CFrame = target,
			Transparency = (style.Material == Enum.Material.Glass and tier ~= TIERS) and 0.25 or 0,
		})
		tween:Play()
		playBlockSound(p)
	else
		p.CFrame = target
		p.Transparency = (style.Material == Enum.Material.Glass and tier ~= TIERS) and 0.25 or 0
	end
	return p
end

-- Приводит визуал пирамиды к данным. animate = анимировать новые ряды.
function PyramidService.Render(session: any, animate: boolean)
	local folder: Folder = session.Plot.PyramidFolder
	local existing: { [string]: Instance } = {}
	for _, child in folder:GetChildren() do
		existing[child.Name] = child
	end
	local delay = 0
	for tier = 1, TIERS do
		local visible = rowsVisible(session.Data, tier)
		for row = 1, sideBlocks(tier) do
			local name = string.format("T%02d_R%02d", tier, row)
			if row <= visible then
				if not existing[name] then
					if animate then
						local t, r = tier, row
						task.delay(delay, function()
							if session.Plot and session.Loaded and not session.Plot.PyramidFolder:FindFirstChild(name) then
								makeRow(session, t, r, true)
							end
						end)
						delay += 0.12
					else
						makeRow(session, tier, row, false)
					end
				end
				existing[name] = nil
			end
		end
	end
	for _, leftover in existing do
		leftover:Destroy()
	end
end

-- Мгновенно перекрашивает все ряды (смена материала после нового круга).
function PyramidService.Restyle(session: any)
	PyramidService.Clear(session)
	PyramidService.Render(session, false)
end

function PyramidService.Clear(session: any)
	if session.Plot then
		session.Plot.PyramidFolder:ClearAllChildren()
	end
end

-- Добавляет шаги стройки (подтверждённые продажи). Может запустить финал.
function PyramidService.AddSteps(session: any, steps: number)
	local data = session.Data
	if data.PyramidTier >= TIERS or data.ActiveChicken.State ~= "Alive" then
		-- Пирамида на вершине: шаги откладываются и достанутся следующему кругу.
		data.BankedSteps = (data.BankedSteps or 0) + steps
		S.Players.Notify(session.Player, string.format("Пирамида на вершине: +%d шаг(ов) отложено для следующего круга.", steps), "info")
		S.Players.MarkDirty(session)
		return
	end
	local tierBefore = data.PyramidTier
	data.PyramidSteps += steps
	while data.PyramidTier < TIERS do
		local needed = GameData.StepsForTier(Config.Pyramid.StepsPerTier, data.PyramidTier + 1)
		if data.PyramidSteps < needed then
			break
		end
		data.PyramidSteps -= needed
		data.PyramidTier += 1
	end
	if data.PyramidTier >= TIERS then
		data.PyramidSteps = 0
	end
	PyramidService.Render(session, true)

	if data.PyramidTier > tierBefore then
		S.Players.Notify(session.Player, string.format("Ярус %d/%d достроен!", data.PyramidTier, TIERS), "gold")
		S.Players.Fx(session.Player, "TierUp", { Tier = data.PyramidTier })
		S.Chickens.RefreshMainModel(session)
	end
	S.Players.MarkDirty(session)
	S.Players.SaveSoon(session)

	if data.PyramidTier >= TIERS then
		task.delay(1.5, function()
			if session.Loaded and session.Plot then
				S.Finale.Start(session)
			end
		end)
	end
end

function PyramidService.Init(services: any)
	S = services
end

return PyramidService
