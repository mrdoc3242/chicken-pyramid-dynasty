--!strict
-- «Живые» животные и питомцы (только визуально, на клиенте).
-- Животные фермы (тег CP_Chicken) гуляют по своему месту в загоне, переставляют лапы,
-- останавливаются, клюют и осматриваются. Питомцы (Workspace.FarmPets) шагают лапами,
-- подпрыгивают на ходу, виляют хвостом, а совёнок летает и машет крыльями.

local CollectionService = game:GetService("CollectionService")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Creatures = {}

local CULL = 160
local WALK_SPEED = 1.6 -- стадов в секунду
local TURN_SPEED = 3 -- радиан в секунду

type Leg = { Index: number, Hinge: CFrame, Sign: number }
type Animal = {
	Model: Model,
	Parts: { BasePart },
	Rel: { CFrame },
	Legs: { Leg },
	Dirty: boolean,
	Off: Vector3,
	Target: Vector3,
	Yaw: number,
	Pause: number,
	Phase: number,
	Walk: number,
	Seed: number,
	Conns: { RBXScriptConnection },
}

local animals: { [Model]: Animal } = {}

local function isLeg(name: string): boolean
	return name == "Leg" or name == "Foot" or name == "Hoof" or name == "Paw"
end

-- Собирает детали модели и их положение относительно «домашней» точки.
-- Новые детали (например, грязь) берутся в положении, в котором их поставил сервер.
local function rebuild(a: Animal, home: CFrame)
	local parts: { BasePart } = {}
	local rel: { CFrame } = {}
	local oldRel: { [BasePart]: CFrame } = {}
	for i, p in a.Parts do
		oldRel[p] = a.Rel[i]
	end
	for _, d in a.Model:GetDescendants() do
		if d:IsA("BasePart") then
			table.insert(parts, d)
			table.insert(rel, oldRel[d] or home:ToObjectSpace(d.CFrame))
		end
	end
	a.Parts = parts
	a.Rel = rel
	-- лапы: шарнир сверху каждой ноги, копыта и ступни идут за ближайшей ногой
	local legs: { Leg } = {}
	local legInfo: { { Pos: Vector3, Hinge: CFrame, Sign: number } } = {}
	for i, p in parts do
		if p.Name == "Leg" then
			local r = rel[i]
			local hinge = CFrame.new((r * CFrame.new(0, p.Size.Y / 2, 0)).Position)
			local sx = if r.Position.X >= 0 then 1 else -1
			local sz = if math.abs(r.Position.Z) < 0.3 then 1 elseif r.Position.Z > 0 then 1 else -1
			local info = { Pos = r.Position, Hinge = hinge, Sign = sx * sz }
			table.insert(legInfo, info)
			table.insert(legs, { Index = i, Hinge = hinge, Sign = info.Sign })
		end
	end
	for i, p in parts do
		if p.Name ~= "Leg" and isLeg(p.Name) then
			local r = rel[i].Position
			local best = nil
			local bestD = math.huge
			for _, info in legInfo do
				local dd = Vector3.new(info.Pos.X - r.X, 0, info.Pos.Z - r.Z).Magnitude
				if dd < bestD then
					bestD = dd
					best = info
				end
			end
			if best then
				table.insert(legs, { Index = i, Hinge = best.Hinge, Sign = best.Sign })
			end
		end
	end
	a.Legs = legs
	a.Dirty = false
end

local function randomIn(box: Vector3, rng: Random): Vector3
	return Vector3.new(rng:NextNumber(-box.X, box.X), 0, rng:NextNumber(-box.Z, box.Z))
end

local rng = Random.new()

local SPARK = "rbxasset://textures/particles/sparkles_main.dds"

local function fxPart(parent: Instance, size: Vector3, cf: CFrame, color: Color3, shape: Enum.PartType?): Part
	local p = Instance.new("Part")
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.Size = size
	p.CFrame = cf
	p.Color = color
	p.Material = Enum.Material.SmoothPlastic
	if shape then
		p.Shape = shape
	end
	p.Parent = parent
	return p
end

-- Миска с кормом перед мордой и зёрнышки, которые сыплются в неё.
local function eatEffect(model: Model, duration: number)
	local root = model.PrimaryPart
	if not root then
		return
	end
	local ext = model:GetExtentsSize()
	local pivot = model:GetPivot()
	local front = pivot * CFrame.new(0, 0, -(ext.Z / 2 + 0.4))
	local folder = Instance.new("Folder")
	folder.Name = "EatFx"
	local bowlR = math.clamp(ext.X * 0.35, 0.8, 1.6)
	fxPart(folder, Vector3.new(0.5, bowlR * 2, bowlR * 2), front * CFrame.new(0, 0.25, 0) * CFrame.Angles(0, 0, math.rad(90)), Color3.fromRGB(150, 96, 56), Enum.PartType.Cylinder)
	local grain = fxPart(folder, Vector3.new(0.08, bowlR * 1.7, bowlR * 1.7), front * CFrame.new(0, 0.52, 0) * CFrame.Angles(0, 0, math.rad(90)), Color3.fromRGB(240, 200, 90), Enum.PartType.Cylinder)
	grain.Material = Enum.Material.Sand
	local att = Instance.new("Attachment")
	att.Position = Vector3.new(0, 0, 0)
	att.Parent = grain
	local pe = Instance.new("ParticleEmitter")
	pe.Texture = SPARK
	pe.Color = ColorSequence.new(Color3.fromRGB(250, 210, 90))
	pe.Size = NumberSequence.new(0.25)
	pe.Lifetime = NumberRange.new(0.5, 0.9)
	pe.Speed = NumberRange.new(2, 4)
	pe.SpreadAngle = Vector2.new(40, 40)
	pe.Acceleration = Vector3.new(0, -12, 0)
	pe.Rate = 18
	pe.EmissionDirection = Enum.NormalId.Top
	pe.Parent = att
	folder.Parent = Workspace
	task.delay(duration * 0.4, function()
		pe.Enabled = false
	end)
	task.delay(duration, function()
		-- корм съеден: миска пустеет и исчезает
		grain:Destroy()
		task.wait(0.6)
		folder:Destroy()
	end)
end

-- Пена и брызги воды при мытье.
local function washEffect(model: Model, duration: number)
	local root = model.PrimaryPart
	if not root then
		return
	end
	local att = Instance.new("Attachment")
	att.Name = "WashFx"
	att.Parent = root
	local bubbles = Instance.new("ParticleEmitter")
	bubbles.Texture = SPARK
	bubbles.Color = ColorSequence.new(Color3.fromRGB(235, 245, 255), Color3.fromRGB(160, 210, 255))
	bubbles.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.3), NumberSequenceKeypoint.new(1, 0.7) })
	bubbles.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.1), NumberSequenceKeypoint.new(1, 1) })
	bubbles.Lifetime = NumberRange.new(0.8, 1.4)
	bubbles.Speed = NumberRange.new(1, 2.5)
	bubbles.SpreadAngle = Vector2.new(180, 180)
	bubbles.Acceleration = Vector3.new(0, 2, 0)
	bubbles.Rate = 30
	bubbles.LightEmission = 0.3
	bubbles.Parent = att
	local drops = Instance.new("ParticleEmitter")
	drops.Texture = SPARK
	drops.Color = ColorSequence.new(Color3.fromRGB(90, 170, 255))
	drops.Size = NumberSequence.new(0.2)
	drops.Lifetime = NumberRange.new(0.5, 0.8)
	drops.Speed = NumberRange.new(4, 7)
	drops.SpreadAngle = Vector2.new(60, 60)
	drops.Acceleration = Vector3.new(0, -25, 0)
	drops.EmissionDirection = Enum.NormalId.Top
	drops.Rate = 25
	drops.Parent = att
	task.delay(duration, function()
		bubbles.Enabled = false
		drops.Enabled = false
		task.wait(1.5)
		att:Destroy()
	end)
end

local function untilOf(model: Model, kind: string): number
	local v = model:GetAttribute(kind .. "Until")
	return if type(v) == "number" then v else 0
end

local function track(model: Instance)
	if not model:IsA("Model") or animals[model] then
		return
	end
	local a: Animal = {
		Model = model,
		Parts = {},
		Rel = {},
		Legs = {},
		Dirty = true,
		Off = Vector3.zero,
		Target = Vector3.zero,
		Yaw = 0,
		Pause = rng:NextNumber(0.5, 3),
		Phase = rng:NextNumber(0, math.pi * 2),
		Walk = 0,
		Seed = rng:NextNumber(0, 100),
		Conns = {},
	}
	for _, kind in { "Eat", "Wash" } do
		table.insert(a.Conns, model:GetAttributeChangedSignal(kind .. "Until"):Connect(function()
			local left = untilOf(model, kind) - Workspace:GetServerTimeNow()
			if left > 0 then
				if kind == "Eat" then
					eatEffect(model, left)
				else
					washEffect(model, left)
				end
			end
		end))
	end
	table.insert(a.Conns, model.DescendantAdded:Connect(function(d)
		if d:IsA("BasePart") then
			a.Dirty = true
		end
	end))
	table.insert(a.Conns, model.DescendantRemoving:Connect(function(d)
		if d:IsA("BasePart") then
			a.Dirty = true
		end
	end))
	animals[model] = a
end

local function untrack(model: Instance)
	local a = animals[model :: Model]
	if a then
		for _, c in a.Conns do
			c:Disconnect()
		end
		animals[model :: Model] = nil
	end
end

local function stepAnimal(a: Animal, dt: number, t: number, camPos: Vector3)
	local model = a.Model
	if not model.Parent or not model:GetAttribute("Animating") then
		return
	end
	local home = model:GetAttribute("HomeCFrame")
	if typeof(home) ~= "CFrame" then
		return
	end
	if (home.Position - camPos).Magnitude > CULL then
		return
	end
	if a.Dirty then
		rebuild(a, home)
	end
	local box = model:GetAttribute("WanderBox")
	local moving = false
	local serverNow = Workspace:GetServerTimeNow()
	local eating = untilOf(model, "Eat") > serverNow
	local washing = untilOf(model, "Wash") > serverNow
	if eating or washing then
		-- во время еды и мытья стоим на месте
		a.Pause = math.max(a.Pause, 0.8)
		box = nil
	end
	if typeof(box) == "Vector3" then
		if a.Pause > 0 then
			a.Pause -= dt
			if a.Pause <= 0 then
				a.Target = randomIn(box, rng)
			end
		else
			local to = a.Target - a.Off
			if to.Magnitude < 0.25 then
				a.Pause = rng:NextNumber(1.5, 5)
			else
				-- поворачиваемся к цели и идём туда, куда смотрим
				local want = math.atan2(-to.X, -to.Z)
				local diff = (want - a.Yaw + math.pi) % (math.pi * 2) - math.pi
				local turn = math.clamp(diff, -TURN_SPEED * dt, TURN_SPEED * dt)
				a.Yaw += turn
				if math.abs(diff) < 0.7 then
					local look = Vector3.new(-math.sin(a.Yaw), 0, -math.cos(a.Yaw))
					local nextOff = a.Off + look * WALK_SPEED * dt
					a.Off = Vector3.new(math.clamp(nextOff.X, -box.X, box.X), 0, math.clamp(nextOff.Z, -box.Z, box.Z))
				end
				moving = true
			end
		end
	end
	-- плавный переход между ходьбой и стоянием
	a.Walk += ((if moving then 1 else 0) - a.Walk) * math.min(1, dt * 6)
	if a.Walk > 0.02 then
		a.Phase += dt * 9
	end
	local p = a.Seed
	local walkBob = math.abs(math.sin(a.Phase)) * 0.12 * a.Walk
	local idleBob = math.abs(math.sin(t * 2.2 + p)) * 0.06 * (1 - a.Walk)
	local peck = (math.max(0, math.sin(t * 0.9 + p * 3)) ^ 8) * 0.25 * (1 - a.Walk)
	local look = math.sin(t * 0.6 + p) * 0.15 * (1 - a.Walk)
	local roll = 0
	local hop = 0
	if eating then
		-- клюёт / жуёт: голова то вниз, то вверх
		peck = (math.sin(t * 9 + p) + 1) / 2 * 0.3
		look = 0
	elseif washing then
		-- отряхивается от воды
		roll = math.sin(t * 24 + p) * 0.09
		hop = math.abs(math.sin(t * 6 + p)) * 0.12
		peck = 0
	end
	local base = home * CFrame.new(a.Off) * CFrame.Angles(0, a.Yaw + look, 0) * CFrame.new(0, walkBob + idleBob + hop, 0) * CFrame.Angles(peck, 0, roll)

	local cfs = table.create(#a.Parts) :: { CFrame }
	for i, r in a.Rel do
		cfs[i] = base * r
	end
	local swingAmp = 0.55 * a.Walk
	if swingAmp > 0.01 then
		local s = math.sin(a.Phase)
		for _, leg in a.Legs do
			local h = leg.Hinge
			cfs[leg.Index] = base * h * CFrame.Angles(s * swingAmp * leg.Sign, 0, 0) * h:Inverse() * a.Rel[leg.Index]
		end
	end
	Workspace:BulkMoveTo(a.Parts, cfs, Enum.BulkMoveMode.FireCFrameChanged)
end

-- ---------------------------------------------------------------------
-- Питомцы: двигаем шарниры Motor6D, которые собрал сервер (BrickModels.Rig).

type PetState = { Phase: number, Walk: number, Seed: number, Motors: { Motor6D } }
local petStates: { [Model]: PetState } = {}

local function stepPet(model: Model, dt: number, t: number, camPos: Vector3)
	local root = model.PrimaryPart
	if not root or (root.Position - camPos).Magnitude > CULL then
		return
	end
	local st = petStates[model]
	if not st then
		local motors: { Motor6D } = {}
		for _, d in model:GetDescendants() do
			if d:IsA("Motor6D") and d.Name ~= "BodyJoint" then
				table.insert(motors, d)
			end
		end
		st = { Phase = 0, Walk = 0, Seed = rng:NextNumber(0, 10), Motors = motors }
		petStates[model] = st
	end
	local v = root.AssemblyLinearVelocity
	local speed = Vector3.new(v.X, 0, v.Z).Magnitude
	local moving = speed > 1.2
	st.Walk += ((if moving then 1 else 0) - st.Walk) * math.min(1, dt * 8)
	st.Phase += dt * (6 + math.min(speed, 20) * 0.5)
	local flying = model:GetAttribute("Flying") == true
	local s = math.sin(st.Phase)
	local body = root:FindFirstChild("BodyJoint") :: Motor6D?
	if body then
		if flying then
			local hover = math.sin(t * 2.4 + st.Seed) * 0.35
			body.Transform = CFrame.new(0, hover, 0) * CFrame.Angles(-0.25 * st.Walk, 0, math.sin(t * 1.3 + st.Seed) * 0.08)
		else
			local hop = math.abs(s) * 0.35 * st.Walk
			local breathe = math.sin(t * 3 + st.Seed) * 0.03 * (1 - st.Walk)
			body.Transform = CFrame.new(0, hop + breathe, 0) * CFrame.Angles(math.cos(st.Phase) * 0.08 * st.Walk, 0, 0)
		end
	end
	for _, d in (st :: PetState).Motors do
		do
			local kind = d:GetAttribute("Kind")
			local side = (d:GetAttribute("Side") :: number?) or 1
			local front = (d:GetAttribute("Front") :: number?) or 1
			if kind == "Leg" then
				if flying then
					d.Transform = CFrame.Angles(0.5 + math.sin(t * 3 + side) * 0.15, 0, 0)
				else
					local sign = side * (if front == 0 then 1 else front)
					d.Transform = CFrame.Angles(s * 0.7 * sign * st.Walk, 0, 0)
				end
			elseif kind == "Wing" then
				if flying then
					d.Transform = CFrame.Angles(0, 0, side * (0.5 + math.sin(t * 14 + st.Seed) * 0.6))
				else
					d.Transform = CFrame.Angles(0, 0, side * math.max(0, math.sin(t * 2)) * 0.2)
				end
			elseif kind == "Tail" then
				local wag = if model.Name == "Pet_Dog" then 14 else 5
				d.Transform = CFrame.Angles(0, math.sin(t * wag + st.Seed) * (0.35 + 0.2 * st.Walk), 0)
			end
		end
	end
end

-- ---------------------------------------------------------------------
-- Свои питомцы гуляют рядом: клиент хозяина (он же владелец физики питомцев)
-- переставляет точку, к которой тянется питомец. Отходим от игрока не дальше 7 стадов,
-- а если игрок ушёл далеко — догоняем.

type Roam = { Target: Vector3, NextPick: number, Facing: CFrame }
local roams: { [Attachment]: Roam } = {}
local localPlayer = game:GetService("Players").LocalPlayer

local function pickNear(center: Vector3, minR: number, maxR: number): Vector3
	local a = rng:NextNumber(0, math.pi * 2)
	local r = rng:NextNumber(minR, maxR)
	return center + Vector3.new(math.cos(a) * r, 0, math.sin(a) * r)
end

local function stepOwnPets(now: number)
	local character = localPlayer.Character
	local hrp = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not hrp then
		return
	end
	local folder = Workspace:FindFirstChild("FarmPets")
	local holder = folder and folder:FindFirstChild("Pets_" .. localPlayer.UserId)
	local center = Vector3.new(hrp.Position.X, 0, hrp.Position.Z)
	local moving = Vector3.new(hrp.AssemblyLinearVelocity.X, 0, hrp.AssemblyLinearVelocity.Z).Magnitude > 2
	for _, a1 in hrp:GetChildren() do
		if a1:IsA("Attachment") and string.sub(a1.Name, 1, 7) == "PetSlot" then
			local baseY = a1:GetAttribute("BaseY")
			if type(baseY) ~= "number" or not holder then
				continue
			end
			local r = roams[a1]
			if not r then
				r = { Target = pickNear(center, 3, 6), NextPick = now + rng:NextNumber(1, 3), Facing = CFrame.new() }
				roams[a1] = r
			end
			local dist = (Vector3.new(r.Target.X, 0, r.Target.Z) - center).Magnitude
			if dist > 8 or (moving and dist > 5.5) then
				-- хозяин ушёл: бежим за ним, держась немного позади и сбоку
				local back = -Vector3.new(hrp.CFrame.LookVector.X, 0, hrp.CFrame.LookVector.Z)
				local side = Vector3.new(hrp.CFrame.RightVector.X, 0, hrp.CFrame.RightVector.Z) * rng:NextNumber(-3, 3)
				r.Target = center + back * rng:NextNumber(2.5, 4.5) + side
				r.NextPick = now + rng:NextNumber(1.5, 3)
			elseif now > r.NextPick then
				-- хозяин стоит: питомец бродит вокруг, иногда присаживается
				r.Target = pickNear(center, 2.5, 6.5)
				r.NextPick = now + rng:NextNumber(2, 5)
			end
			local worldY = hrp.Position.Y + (baseY :: number)
			local goal = Vector3.new(r.Target.X, worldY, r.Target.Z)
			-- смотрим туда, куда идём; на месте — на хозяина
			local petModel: Model? = nil
			for _, m in holder:GetChildren() do
				local root = m:IsA("Model") and m.PrimaryPart
				local a0 = root and root:FindFirstChildOfClass("AlignPosition")
				if a0 and (a0 :: AlignPosition).Attachment1 == a1 then
					petModel = m :: Model
					break
				end
			end
			local petPos = if petModel and petModel.PrimaryPart then petModel.PrimaryPart.Position else goal
			local dir = Vector3.new(goal.X - petPos.X, 0, goal.Z - petPos.Z)
			if dir.Magnitude > 0.6 then
				r.Facing = CFrame.lookAt(Vector3.zero, dir.Unit)
			elseif dir.Magnitude <= 0.6 then
				local toOwner = Vector3.new(center.X - petPos.X, 0, center.Z - petPos.Z)
				if toOwner.Magnitude > 0.5 then
					r.Facing = CFrame.lookAt(Vector3.zero, toOwner.Unit)
				end
			end
			a1.WorldCFrame = CFrame.new(goal) * r.Facing
		end
	end
	for att in roams do
		if not att.Parent then
			roams[att] = nil
		end
	end
end

function Creatures.Init()
	for _, m in CollectionService:GetTagged("CP_Chicken") do
		track(m)
	end
	CollectionService:GetInstanceAddedSignal("CP_Chicken"):Connect(track)
	CollectionService:GetInstanceRemovedSignal("CP_Chicken"):Connect(untrack)

	local start = os.clock()
	local last = os.clock()
	RunService.PreSimulation:Connect(function()
		local now = os.clock()
		local dt = math.min(0.1, now - last)
		last = now
		local t = now - start
		local camera = Workspace.CurrentCamera
		local camPos = camera and camera.CFrame.Position or Vector3.zero
		for _, a in animals do
			stepAnimal(a, dt, t, camPos)
		end
		local folder = Workspace:FindFirstChild("FarmPets")
		if folder then
			for _, holder in folder:GetChildren() do
				for _, m in holder:GetChildren() do
					if m:IsA("Model") then
						stepPet(m, dt, t, camPos)
					end
				end
			end
		end
		stepOwnPets(now)
		for m in petStates do
			if not m.Parent then
				petStates[m] = nil
			end
		end
	end)
end

return Creatures
