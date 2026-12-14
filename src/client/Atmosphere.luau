--!strict
-- Клиентская атмосфера: плавная смена дня и ночи (рассвет, золотой час, закат, лунная ночь),
-- фонари и гирлянды, которые загораются вечером, пыльца днём и светлячки ночью,
-- бабочки рядом с игроком, стая птиц в небе и утки на прудах.
-- Время суток считается от серверных часов, поэтому у всех игроков на сервере оно одинаковое.

local CollectionService = game:GetService("CollectionService")
local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Config = require(ReplicatedStorage.Shared.Config)

local Atmosphere = {}

local G = Config.Graphics

-- ---------------------------------------------------------------------
-- Ключевые кадры освещения
-- ---------------------------------------------------------------------
type Key = {
	Clock: number,
	Brightness: number,
	Exposure: number,
	Ambient: Color3,
	Outdoor: Color3,
	Shift: Color3,
	AtmColor: Color3,
	AtmDecay: Color3,
	AtmDensity: number,
	AtmHaze: number,
	AtmGlare: number,
	Tint: Color3,
	Saturation: number,
	Contrast: number,
	Bloom: number,
	Rays: number,
	Cloud: Color3,
	CloudCover: number,
}

local rgb = Color3.fromRGB

local function key(clock: number, brightness: number, exposure: number, ambient: Color3, outdoor: Color3, shift: Color3, atmColor: Color3, atmDecay: Color3, density: number, haze: number, glare: number, tint: Color3, saturation: number, contrast: number, bloom: number, rays: number, cloud: Color3, cover: number): Key
	return {
		Clock = clock,
		Brightness = brightness,
		Exposure = exposure,
		Ambient = ambient,
		Outdoor = outdoor,
		Shift = shift,
		AtmColor = atmColor,
		AtmDecay = atmDecay,
		AtmDensity = density,
		AtmHaze = haze,
		AtmGlare = glare,
		Tint = tint,
		Saturation = saturation,
		Contrast = contrast,
		Bloom = bloom,
		Rays = rays,
		Cloud = cloud,
		CloudCover = cover,
	}
end

-- stylua: ignore
local NIGHT = key(0, 1.1, 0.1, rgb(46, 50, 78), rgb(96, 108, 160), rgb(150, 170, 255), rgb(60, 80, 130), rgb(30, 40, 80), 0.32, 0.8, 0, rgb(205, 218, 255), 0, 0.1, 0.9, 0, rgb(90, 100, 130), 0.5)

-- stylua: ignore
local KEYS: { Key } = {
	NIGHT,
	key(5.3, 1.5, 0.1, rgb(60, 55, 80), rgb(120, 115, 150), rgb(255, 170, 140), rgb(190, 150, 170), rgb(120, 90, 130), 0.34, 1.4, 0.2, rgb(255, 228, 228), 0.05, 0.1, 0.7, 0.02, rgb(240, 190, 190), 0.55),
	key(6.5, 2.4, 0.15, rgb(70, 58, 60), rgb(160, 140, 130), rgb(255, 190, 130), rgb(255, 200, 170), rgb(200, 140, 120), 0.3, 1.6, 0.8, rgb(255, 236, 215), 0.15, 0.12, 0.6, 0.1, rgb(255, 215, 190), 0.55),
	key(9, 3, 0.15, rgb(60, 54, 58), rgb(150, 150, 145), rgb(255, 236, 205), rgb(205, 228, 255), rgb(115, 150, 200), 0.27, 1, 0.3, rgb(255, 248, 238), 0.2, 0.12, 0.5, 0.05, rgb(255, 252, 248), 0.55),
	key(14.5, 3.2, 0.15, rgb(60, 52, 58), rgb(150, 150, 140), rgb(255, 232, 196), rgb(205, 228, 255), rgb(110, 150, 200), 0.28, 1.1, 0.3, rgb(255, 247, 234), 0.2, 0.12, 0.5, 0.05, rgb(255, 252, 248), 0.55),
	key(17.6, 2.8, 0.15, rgb(70, 56, 52), rgb(165, 145, 120), rgb(255, 196, 130), rgb(255, 214, 170), rgb(210, 150, 110), 0.3, 1.5, 0.7, rgb(255, 234, 206), 0.24, 0.14, 0.6, 0.12, rgb(255, 220, 180), 0.55),
	key(18.9, 2, 0.15, rgb(70, 52, 60), rgb(150, 115, 120), rgb(255, 150, 110), rgb(250, 160, 140), rgb(170, 90, 110), 0.33, 1.8, 0.9, rgb(255, 220, 205), 0.2, 0.14, 0.75, 0.14, rgb(250, 170, 150), 0.6),
	key(20, 1.3, 0.1, rgb(50, 46, 72), rgb(105, 100, 150), rgb(170, 150, 230), rgb(110, 100, 160), rgb(60, 50, 110), 0.33, 1.2, 0.1, rgb(215, 215, 255), 0.05, 0.1, 0.9, 0, rgb(120, 110, 150), 0.55),
}
do
	local wrap = table.clone(NIGHT)
	wrap.Clock = 24
	table.insert(KEYS, wrap)
end

local function lerp(a: number, b: number, t: number): number
	return a + (b - a) * t
end

local function sample(clock: number): Key
	for i = 1, #KEYS - 1 do
		local a, b = KEYS[i], KEYS[i + 1]
		if clock >= a.Clock and clock <= b.Clock then
			local t = (clock - a.Clock) / (b.Clock - a.Clock)
			t = t * t * (3 - 2 * t) -- мягкий переход
			return key(
				clock,
				lerp(a.Brightness, b.Brightness, t),
				lerp(a.Exposure, b.Exposure, t),
				a.Ambient:Lerp(b.Ambient, t),
				a.Outdoor:Lerp(b.Outdoor, t),
				a.Shift:Lerp(b.Shift, t),
				a.AtmColor:Lerp(b.AtmColor, t),
				a.AtmDecay:Lerp(b.AtmDecay, t),
				lerp(a.AtmDensity, b.AtmDensity, t),
				lerp(a.AtmHaze, b.AtmHaze, t),
				lerp(a.AtmGlare, b.AtmGlare, t),
				a.Tint:Lerp(b.Tint, t),
				lerp(a.Saturation, b.Saturation, t),
				lerp(a.Contrast, b.Contrast, t),
				lerp(a.Bloom, b.Bloom, t),
				lerp(a.Rays, b.Rays, t),
				a.Cloud:Lerp(b.Cloud, t),
				lerp(a.CloudCover, b.CloudCover, t)
			)
		end
	end
	return NIGHT
end

-- Часы игры по серверному времени: длинный день и короткая ночь.
local DAY_START, DAY_END = 6, 19.5
local function currentClock(): number
	if not G.DayNight then
		return G.FixedClockTime
	end
	local daySec = math.max(1, G.DayMinutes * 60)
	local nightSec = math.max(1, G.NightMinutes * 60)
	local phase = Workspace:GetServerTimeNow() % (daySec + nightSec)
	if phase < daySec then
		return DAY_START + (DAY_END - DAY_START) * (phase / daySec)
	end
	local nightLen = 24 - DAY_END + DAY_START
	return (DAY_END + nightLen * ((phase - daySec) / nightSec)) % 24
end

local function isNight(clock: number): boolean
	return clock >= G.LampsOnAt or clock < G.LampsOffAt
end

local function find(className: string): any
	return Lighting:FindFirstChildOfClass(className)
end

local function applyLighting(k: Key)
	Lighting.ClockTime = k.Clock
	Lighting.Brightness = k.Brightness
	Lighting.ExposureCompensation = k.Exposure
	Lighting.Ambient = k.Ambient
	Lighting.OutdoorAmbient = k.Outdoor
	Lighting.ColorShift_Top = k.Shift
	local atm = find("Atmosphere") :: Atmosphere?
	if atm then
		atm.Color = k.AtmColor
		atm.Decay = k.AtmDecay
		atm.Density = k.AtmDensity
		atm.Haze = k.AtmHaze
		atm.Glare = k.AtmGlare
	end
	local cc = find("ColorCorrectionEffect") :: ColorCorrectionEffect?
	if cc then
		cc.TintColor = k.Tint
		cc.Saturation = k.Saturation
		cc.Contrast = k.Contrast
	end
	local bloom = find("BloomEffect") :: BloomEffect?
	if bloom then
		bloom.Intensity = k.Bloom
	end
	local rays = find("SunRaysEffect") :: SunRaysEffect?
	if rays then
		rays.Intensity = k.Rays
	end
	local clouds = Workspace.Terrain:FindFirstChildOfClass("Clouds")
	if clouds then
		clouds.Color = k.Cloud
		clouds.Cover = k.CloudCover
	end
end

-- ---------------------------------------------------------------------
-- Фонари и гирлянды
-- ---------------------------------------------------------------------
local lampsOn = false

local function setLamp(inst: Instance, on: boolean)
	if not inst:IsA("BasePart") then
		return
	end
	inst.Material = if on then Enum.Material.Neon else Enum.Material.Glass
	inst.Transparency = if on then 0 else 0.25
	local light = inst:FindFirstChildOfClass("PointLight")
	if light then
		light.Enabled = on
	end
end

local function setBulb(inst: Instance, on: boolean)
	if inst:IsA("BasePart") then
		inst.Material = if on then Enum.Material.Neon else Enum.Material.SmoothPlastic
	end
end

local function setAllLamps(on: boolean)
	lampsOn = on
	for _, inst in CollectionService:GetTagged("CP_Lamp") do
		setLamp(inst, on)
	end
	for _, inst in CollectionService:GetTagged("CP_Bulb") do
		setBulb(inst, on)
	end
end

-- ---------------------------------------------------------------------
-- Мелкие детали вокруг камеры
-- ---------------------------------------------------------------------
local ambientFolder = Instance.new("Folder")
ambientFolder.Name = "CP_Ambient"

local function newPart(props: { [string]: any }, parent: Instance): BasePart
	local p = Instance.new(props.ClassName or "Part") :: BasePart
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	p.Material = Enum.Material.SmoothPlastic
	for k, v in props do
		if k ~= "ClassName" then
			(p :: any)[k] = v
		end
	end
	p.Parent = parent
	return p
end

local function makeEmitter(holder: BasePart, color: Color3, rate: number, size: number, emission: number): ParticleEmitter
	local emitter = Instance.new("ParticleEmitter")
	emitter.Texture = "rbxasset://textures/particles/sparkles_main.dds"
	emitter.Shape = Enum.ParticleEmitterShape.Box
	emitter.ShapeStyle = Enum.ParticleEmitterShapeStyle.Volume
	emitter.Rate = rate
	emitter.Lifetime = NumberRange.new(4, 7)
	emitter.Speed = NumberRange.new(0.2, 0.9)
	emitter.SpreadAngle = Vector2.new(180, 180)
	emitter.Acceleration = Vector3.new(0.3, 0.1, 0.2)
	emitter.Color = ColorSequence.new(color)
	emitter.LightEmission = emission
	emitter.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1),
		NumberSequenceKeypoint.new(0.25, 0.3),
		NumberSequenceKeypoint.new(0.45, 0.8),
		NumberSequenceKeypoint.new(0.65, 0.25),
		NumberSequenceKeypoint.new(1, 1),
	})
	emitter.Size = NumberSequence.new(size)
	emitter.Parent = holder
	return emitter
end

type Flyer = {
	Body: BasePart,
	WingL: BasePart,
	WingR: BasePart,
	Pos: Vector3,
	Target: Vector3,
	Speed: number,
	Phase: number,
	WingSize: Vector3,
}

local BUTTERFLY_COLORS = {
	rgb(255, 170, 60),
	rgb(255, 240, 120),
	rgb(120, 190, 255),
	rgb(255, 140, 200),
	rgb(250, 250, 250),
	rgb(190, 140, 255),
}

local rayParams = RaycastParams.new()
rayParams.FilterType = Enum.RaycastFilterType.Exclude

local function groundY(x: number, z: number, fallback: number): number
	local character = Players.LocalPlayer.Character
	rayParams.FilterDescendantsInstances = if character then { ambientFolder, character } else { ambientFolder }
	local hit = Workspace:Raycast(Vector3.new(x, fallback + 60, z), Vector3.new(0, -140, 0), rayParams)
	return if hit then hit.Position.Y else fallback
end

local function newFlyer(color: Color3, bodySize: Vector3, wingSize: Vector3, wingMaterial: Enum.Material): Flyer
	local body = newPart({ Name = "Body", Size = bodySize, Color = color:Lerp(Color3.new(0, 0, 0), 0.6) }, ambientFolder)
	local wingL = newPart({ Name = "Wing", Size = wingSize, Color = color, Material = wingMaterial }, ambientFolder)
	local wingR = newPart({ Name = "Wing", Size = wingSize, Color = color, Material = wingMaterial }, ambientFolder)
	return {
		Body = body,
		WingL = wingL,
		WingR = wingR,
		Pos = Vector3.zero,
		Target = Vector3.zero,
		Speed = 1,
		Phase = math.random() * 10,
		WingSize = wingSize,
	}
end

local function placeFlyer(f: Flyer, cf: CFrame, flap: number)
	local half = f.WingSize.X / 2
	f.Body.CFrame = cf
	f.WingL.CFrame = cf * CFrame.Angles(0, 0, flap) * CFrame.new(-half, 0, 0)
	f.WingR.CFrame = cf * CFrame.Angles(0, 0, -flap) * CFrame.new(half, 0, 0)
end

-- ---------------------------------------------------------------------
-- Запуск
-- ---------------------------------------------------------------------
function Atmosphere.Init()
	ambientFolder.Parent = Workspace
	local rng = Random.new()

	-- Частицы: пыльца днём, светлячки ночью
	local holder = newPart({ Name = "Particles", Size = Vector3.new(80, 16, 80), Transparency = 1 }, ambientFolder)
	local pollen = makeEmitter(holder, rgb(255, 246, 214), 10, 0.14, 0.4)
	local fireflies = makeEmitter(holder, rgb(200, 255, 110), 18, 0.32, 1)
	fireflies.Lifetime = NumberRange.new(3, 6)
	fireflies.Enabled = false

	-- Бабочки
	local butterflies: { Flyer } = {}
	for i = 1, G.Butterflies do
		local f = newFlyer(BUTTERFLY_COLORS[(i - 1) % #BUTTERFLY_COLORS + 1], Vector3.new(0.12, 0.12, 0.5), Vector3.new(0.5, 0.04, 0.55), Enum.Material.SmoothPlastic)
		f.Speed = rng:NextNumber(3, 5)
		f.Pos = Vector3.new(0, -500, 0)
		f.Target = f.Pos
		table.insert(butterflies, f)
	end

	-- Птицы: летят клином по большому кругу над долиной
	local birds: { Flyer } = {}
	for _ = 1, G.Birds do
		local f = newFlyer(rgb(70, 66, 72), Vector3.new(0.6, 0.5, 2), Vector3.new(2.4, 0.1, 1), Enum.Material.SmoothPlastic)
		table.insert(birds, f)
	end

	-- Утки
	local function swimAll(t: number, camPos: Vector3)
		for _, model in CollectionService:GetTagged("CP_Swim") do
			if model:IsA("Model") then
				local center = model:GetAttribute("SwimCenter")
				if typeof(center) == "Vector3" and (center - camPos).Magnitude < 220 then
					local radius = (model:GetAttribute("SwimRadius") or 5) :: number
					local speed = (model:GetAttribute("SwimSpeed") or 0.15) :: number
					local phase = (model:GetAttribute("SwimPhase") or 0) :: number
					local a = phase + t * speed
					local pos = center + Vector3.new(math.cos(a) * radius, math.sin(t * 2 + phase) * 0.05, math.sin(a) * radius)
					local dir = Vector3.new(-math.sin(a), 0, math.cos(a)) * (if speed >= 0 then 1 else -1)
					model:PivotTo(CFrame.lookAt(pos, pos + dir))
				end
			end
		end
	end

	-- Свет: один раз сразу, потом 10 раз в секунду
	local clock = currentClock()
	applyLighting(sample(clock))
	setAllLamps(isNight(clock))
	CollectionService:GetInstanceAddedSignal("CP_Lamp"):Connect(function(inst)
		setLamp(inst, lampsOn)
	end)
	CollectionService:GetInstanceAddedSignal("CP_Bulb"):Connect(function(inst)
		setBulb(inst, lampsOn)
	end)

	local lastLight = 0
	local start = os.clock()
	local hiddenDay = false
	RunService.RenderStepped:Connect(function(dt)
		local now = os.clock()
		local t = now - start
		local camera = Workspace.CurrentCamera
		if not camera then
			return
		end
		local camPos = camera.CFrame.Position

		if G.DayNight and now - lastLight > 0.1 then
			lastLight = now
			clock = currentClock()
			applyLighting(sample(clock))
			local night = isNight(clock)
			if night ~= lampsOn then
				setAllLamps(night)
			end
		end
		local night = isNight(clock)
		pollen.Enabled = not night
		fireflies.Enabled = night
		holder.CFrame = CFrame.new(camPos.X, groundY(camPos.X, camPos.Z, camPos.Y - 10) + 7, camPos.Z)

		-- Бабочки и птицы видны только днём
		if night ~= hiddenDay then
			hiddenDay = night
			for _, f in butterflies do
				f.Body.Transparency = if night then 1 else 0
				f.WingL.Transparency = if night then 1 else 0
				f.WingR.Transparency = if night then 1 else 0
			end
			for _, f in birds do
				f.Body.Transparency = if night then 1 else 0
				f.WingL.Transparency = if night then 1 else 0
				f.WingR.Transparency = if night then 1 else 0
			end
		end
		if not night then
			for _, f in butterflies do
				local flat = Vector3.new(f.Pos.X - camPos.X, 0, f.Pos.Z - camPos.Z)
				if flat.Magnitude > 55 or (f.Target - f.Pos).Magnitude < 1 then
					if flat.Magnitude > 55 then
						local a = rng:NextNumber(0, math.pi * 2)
						local r = rng:NextNumber(12, 40)
						local x, z = camPos.X + math.cos(a) * r, camPos.Z + math.sin(a) * r
						f.Pos = Vector3.new(x, groundY(x, z, camPos.Y - 5) + rng:NextNumber(1.5, 4), z)
					end
					local x, z = f.Pos.X + rng:NextNumber(-10, 10), f.Pos.Z + rng:NextNumber(-10, 10)
					f.Target = Vector3.new(x, groundY(x, z, f.Pos.Y) + rng:NextNumber(1.2, 4.5), z)
				end
				local to = f.Target - f.Pos
				local step = math.min(to.Magnitude, f.Speed * dt)
				local dir = if to.Magnitude > 0.001 then to.Unit else Vector3.zAxis
				f.Pos += dir * step
				local wobble = Vector3.new(0, math.sin(t * 5 + f.Phase) * 0.25, 0)
				local flat2 = Vector3.new(dir.X, 0, dir.Z)
				local look = if flat2.Magnitude > 0.01 then flat2.Unit else Vector3.zAxis
				local base = f.Pos + wobble
				placeFlyer(f, CFrame.lookAt(base, base + look), math.sin(t * 22 + f.Phase) * 1.1)
			end

			local ringCenter = Vector3.new(math.cos(t * 0.01) * 60, 0, math.sin(t * 0.01) * 60)
			local a = t * 0.045
			local lead = ringCenter + Vector3.new(math.cos(a) * 230, 95 + math.sin(t * 0.2) * 6, math.sin(a) * 230)
			local forward = Vector3.new(-math.sin(a), 0, math.cos(a))
			local right = Vector3.new(math.cos(a), 0, math.sin(a))
			for i, f in birds do
				local row = math.floor(i / 2)
				local side = if i % 2 == 0 then 1 else -1
				local pos = lead - forward * row * 5 + right * side * row * 4 + Vector3.new(0, math.sin(t * 0.8 + i) * 0.6, 0)
				placeFlyer(f, CFrame.lookAt(pos, pos + forward), math.sin(t * 7 + i * 0.7) * 0.6)
			end
		end

		swimAll(t, camPos)
	end)
end

return Atmosphere
