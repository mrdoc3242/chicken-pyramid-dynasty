--!strict
-- Транспорт за пропуска: скейтборд, самокат, трактор. Модель из кубиков приваривается
-- под персонажа, скорость ходьбы растёт, персонаж чуть приподнимается.
-- Позу персонажа и вращение колёс рисует клиент (client/Vehicles.luau) по атрибуту Riding.

local Players = game:GetService("Players")
local ReplicatedFirst = game:GetService("ReplicatedFirst")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local BrickModels = require(ReplicatedFirst:WaitForChild("First"):WaitForChild("BrickModels"))

local VehicleService = {}
local S: any = nil

local BASE_SPEED = 16

local function def(id: string?): any
	if not id then
		return nil
	end
	for _, v in Config.Vehicles do
		if v.Id == id then
			return v
		end
	end
	return nil
end

local function owns(session: any, v: any): boolean
	return session.Owns[v.Pass] == true
end

local function clear(character: Model)
	local old = character:FindFirstChild("Vehicle")
	if old then
		old:Destroy()
	end
	local hum = character:FindFirstChildOfClass("Humanoid")
	if hum then
		local baseHip = hum:GetAttribute("BaseHip")
		if type(baseHip) == "number" then
			hum.HipHeight = baseHip
		end
		hum.WalkSpeed = BASE_SPEED
		local jh = hum:GetAttribute("BaseJump")
		if type(jh) == "number" then
			hum.JumpHeight = jh
			hum.JumpPower = (hum:GetAttribute("BaseJumpPower") :: number?) or 50
		end
	end
	character:SetAttribute("Riding", nil)
end

local function build(character: Model, v: any)
	local hrp = character:FindFirstChild("HumanoidRootPart") :: BasePart?
	local hum = character:FindFirstChildOfClass("Humanoid")
	if not hrp or not hum then
		return
	end
	if hum:GetAttribute("BaseHip") == nil then
		hum:SetAttribute("BaseHip", hum.HipHeight)
		hum:SetAttribute("BaseJump", hum.JumpHeight)
		hum:SetAttribute("BaseJumpPower", hum.JumpPower)
	end
	local baseHip: number = hum:GetAttribute("BaseHip") :: any
	local legs = if hum.RigType == Enum.HumanoidRigType.R6 then 2 else 0
	local newHip = baseHip + v.Lift
	-- точка на земле под персонажем после подъёма
	local _, yaw, _ = hrp.CFrame:ToOrientation()
	local ground = CFrame.new(hrp.Position) * CFrame.Angles(0, yaw, 0) * CFrame.new(0, -(newHip + legs + hrp.Size.Y / 2), 0)

	local model = Instance.new("Model")
	model.Name = "Vehicle"
	local bricks, colors, unit = BrickModels.Vehicle(v.Id)
	local primary = BrickModels.Build(model, bricks, { Root = ground, Unit = unit, Colors = colors, Anchored = true })
	local wheels: { BasePart } = {}
	for _, p in model:GetChildren() do
		if p:IsA("Part") and (p.Name == "Wheel" or p.Name == "Hub") then
			p.Shape = Enum.PartType.Cylinder
			if p.Name == "Wheel" then
				table.insert(wheels, p)
			end
		end
	end
	for _, p in model:GetChildren() do
		if not p:IsA("BasePart") or p == primary then
			continue
		end
		if p.Name == "Wheel" then
			local m = Instance.new("Motor6D")
			m.Name = "Spin"
			m.Part0 = primary
			m.Part1 = p
			m.C0 = primary.CFrame:ToObjectSpace(p.CFrame)
			m:SetAttribute("Radius", p.Size.Y / 2)
			m.Parent = p
		elseif p.Name == "Hub" then
			local best = primary
			local bestD = math.huge
			for _, w in wheels do
				local d = (w.Position - p.Position).Magnitude
				if d < bestD then
					bestD = d
					best = w
				end
			end
			local w = Instance.new("WeldConstraint")
			w.Part0 = best
			w.Part1 = p
			w.Parent = p
		else
			local w = Instance.new("WeldConstraint")
			w.Part0 = primary
			w.Part1 = p
			w.Parent = p
		end
	end
	if v.Id == "Tractor" then
		local pipe = model:FindFirstChild("PipeTop") :: BasePart?
		if pipe then
			local a = Instance.new("Attachment")
			a.Position = Vector3.new(0, 0.2, 0)
			a.Parent = pipe
			local pe = Instance.new("ParticleEmitter")
			pe.Name = "Puff"
			pe.Texture = "rbxasset://textures/particles/smoke_main.dds"
			pe.Color = ColorSequence.new(Color3.fromRGB(200, 200, 205))
			pe.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.5), NumberSequenceKeypoint.new(1, 1) })
			pe.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.3), NumberSequenceKeypoint.new(1, 1.2) })
			pe.Lifetime = NumberRange.new(0.8, 1.2)
			pe.Rate = 3
			pe.Speed = NumberRange.new(1.5, 2.5)
			pe.SpreadAngle = Vector2.new(10, 10)
			pe.Parent = a
		end
	end
	for _, p in model:GetDescendants() do
		if p:IsA("BasePart") then
			p.CanCollide = false
			p.CanTouch = false
			p.CanQuery = false
			p.Massless = true
			p.Anchored = false
		end
	end
	local weld = Instance.new("Weld")
	weld.Name = "RideWeld"
	weld.Part0 = hrp
	weld.Part1 = primary
	weld.C0 = hrp.CFrame:ToObjectSpace(primary.CFrame)
	weld.Parent = primary
	model.Parent = character

	hum.HipHeight = newHip
	hum.WalkSpeed = v.Speed
	if v.Pose == "Sit" then
		hum.JumpHeight = 0
		hum.JumpPower = 0
	end
	character:SetAttribute("Riding", v.Id)
	character:SetAttribute("RidePose", v.Pose)
end

-- Применяет текущий выбранный транспорт к персонажу (или снимает его).
function VehicleService.Apply(session: any)
	local character = session.Player.Character
	local v = def(session.Vehicle)
	if v and not owns(session, v) then
		session.Vehicle = nil
		v = nil
	end
	session.HarvestReach = if v then v.HarvestReach else nil
	if not character or not character.Parent then
		return
	end
	clear(character)
	if v then
		build(character, v)
	end
	if S.Pets and S.Pets.RenderFollowers then
		-- питомцы считают высоту земли от роста персонажа
		task.defer(function()
			S.Pets.RenderFollowers(session)
		end)
	end
	S.Players.MarkDirty(session)
end

-- Пропуск пропал (тест-переключатель): слезаем.
function VehicleService.Validate(session: any)
	local v = def(session.Vehicle)
	if session.Vehicle and (not v or not owns(session, v)) then
		session.Vehicle = nil
		VehicleService.Apply(session)
	end
end

function VehicleService.Init(services: any)
	S = services
	local P = S.Players

	P.RegisterAction("Ride", function(session: any, payload: any): ...any
		if payload == nil or payload == "" then
			if not session.Vehicle then
				return true
			end
			session.Vehicle = nil
			VehicleService.Apply(session)
			return true, "Вы слезли с транспорта"
		end
		local v = def(payload)
		if not v then
			return false, "Такого транспорта нет"
		end
		if not owns(session, v) then
			return false, "Сначала купите «" .. v.Title .. "» в магазине"
		end
		local character: Model? = session.Player.Character
		local hum: Humanoid? = if character then character:FindFirstChildOfClass("Humanoid") else nil
		if not hum or hum.Health <= 0 then
			return false, "Подождите, персонаж ещё не появился"
		end
		session.Vehicle = v.Id
		VehicleService.Apply(session)
		return true, v.Icon .. " " .. v.Title .. ": поехали!"
	end)

	local function hook(player: Player)
		player.CharacterAdded:Connect(function(character)
			character:WaitForChild("HumanoidRootPart", 10)
			task.wait(0.6)
			local session = P.Get(player)
			if session and session.Loaded and session.Vehicle then
				VehicleService.Apply(session)
			end
		end)
	end
	Players.PlayerAdded:Connect(hook)
	for _, p in Players:GetPlayers() do
		hook(p)
	end
end

return VehicleService
