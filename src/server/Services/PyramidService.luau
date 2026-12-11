--!strict
-- Пирамида из 10 ярусов. Каждый ярус состоит из «рядов» блоков (оптимизация:
-- один Part на ряд вместо сотен кубиков). Ряды появляются плавно (TweenService) со звуком.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Config = require(ReplicatedStorage.Shared.Config)
local Sounds = require(ReplicatedStorage.Shared.Sounds)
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

local SPARKLE = "rbxasset://textures/particles/sparkles_main.dds"
local SMOKE = "rbxasset://textures/particles/smoke_main.dds"

-- Одноразовый всплеск частиц в точке.
local function burst(position: Vector3, color: Color3, texture: string, count: number, speed: number, size: number, parent: Instance)
	local holder = Instance.new("Part")
	holder.Name = "Burst"
	holder.Anchored = true
	holder.CanCollide = false
	holder.CanQuery = false
	holder.CanTouch = false
	holder.Transparency = 1
	holder.Size = Vector3.one
	holder.CFrame = CFrame.new(position)
	holder.Parent = parent
	local emitter = Instance.new("ParticleEmitter")
	emitter.Texture = texture
	emitter.Rate = 0
	emitter.Lifetime = NumberRange.new(0.8, 1.6)
	emitter.Speed = NumberRange.new(speed * 0.5, speed)
	emitter.SpreadAngle = Vector2.new(180, 180)
	emitter.Acceleration = Vector3.new(0, texture == SMOKE and 2 or -6, 0)
	emitter.Color = ColorSequence.new(color)
	emitter.LightEmission = texture == SPARKLE and 1 or 0
	emitter.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, texture == SMOKE and 0.4 or 0), NumberSequenceKeypoint.new(1, 1) })
	emitter.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, size), NumberSequenceKeypoint.new(1, size * (texture == SMOKE and 2 or 0.2)) })
	emitter.Parent = holder
	emitter:Emit(count)
	task.delay(3, function()
		holder:Destroy()
	end)
end

-- Полупрозрачный «контур» будущей пирамиды: показывает цель стройки.
local function ghostFolder(session: any): Folder?
	if not session.Plot then
		return nil
	end
	local model: Model = session.Plot.Model
	local folder = model:FindFirstChild("PyramidGhost") :: Folder?
	if not folder then
		local f = Instance.new("Folder")
		f.Name = "PyramidGhost"
		f.Parent = model
		folder = f
	end
	return folder
end

local function renderGhost(session: any)
	local folder = ghostFolder(session)
	if not folder then
		return
	end
	local data = session.Data
	for tier = 1, TIERS do
		local name = string.format("G%02d", tier)
		local existing = folder:FindFirstChild(name) :: BasePart?
		local show = tier > data.PyramidTier
		if show and not existing then
			local n = TIERS + 1 - tier
			local g = Instance.new("Part")
			g.Name = name
			g.Anchored = true
			g.CanCollide = false
			g.CanQuery = false
			g.CanTouch = false
			g.CastShadow = false
			g.Material = Enum.Material.ForceField
			g.Color = Color3.fromRGB(255, 214, 120)
			g.Size = Vector3.new(n * BLOCK, BLOCK, n * BLOCK)
			g.CFrame = session.Plot.PyramidOrigin * CFrame.new(0, (tier - 1) * BLOCK + BLOCK / 2, 0)
			g.Parent = folder
		elseif not show and existing then
			existing:Destroy()
		end
	end
end

local function playBlockSound(parent: BasePart)
	local sound = Instance.new("Sound")
	sound.SoundId = Sounds.Id("Block")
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
		tween.Completed:Once(function()
			if p.Parent then
				burst(p.Position - Vector3.new(0, BLOCK / 2, 0), Color3.fromRGB(230, 205, 160), SMOKE, 8, 6, 1.5, p)
			end
		end)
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
	renderGhost(session)
end

-- Мгновенно перекрашивает все ряды (смена материала после нового круга).
function PyramidService.Restyle(session: any)
	PyramidService.Clear(session)
	PyramidService.Render(session, false)
end

function PyramidService.Clear(session: any)
	if session.Plot then
		session.Plot.PyramidFolder:ClearAllChildren()
		local ghost = session.Plot.Model:FindFirstChild("PyramidGhost")
		if ghost then
			ghost:Destroy()
		end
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
		local tierTop = session.Plot.PyramidOrigin * CFrame.new(0, data.PyramidTier * BLOCK + 1, 0)
		burst(tierTop.Position, Color3.fromRGB(255, 215, 90), SPARKLE, 70, 22, 1.4, session.Plot.Model)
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
