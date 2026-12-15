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
	local base = home * CFrame.new(a.Off) * CFrame.Angles(0, a.Yaw + look, 0) * CFrame.new(0, walkBob + idleBob, 0) * CFrame.Angles(peck, 0, 0)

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
		for m in petStates do
			if not m.Parent then
				petStates[m] = nil
			end
		end
	end)
end

return Creatures
