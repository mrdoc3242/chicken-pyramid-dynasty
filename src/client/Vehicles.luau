--!strict
-- Транспорт на клиенте: поза персонажа (руки на руле, сидя в тракторе, баланс на скейте)
-- и вращение колёс по скорости. Модель транспорта и скорость задаёт сервер (VehicleService).

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")

local Vehicles = {}

local localPlayer = Players.LocalPlayer

-- Повороты суставов R15 для каждой позы (градусы вокруг осей X, Z).
local POSES: { [string]: { [string]: { number } } } = {
	Balance = {
		RightShoulder = { 0, 40 },
		LeftShoulder = { 0, -40 },
		RightHip = { 18, 0 },
		LeftHip = { 18, 0 },
		RightKnee = { -30, 0 },
		LeftKnee = { -30, 0 },
	},
	Handle = {
		RightShoulder = { 55, 0 },
		LeftShoulder = { 55, 0 },
	},
	Sit = {
		RightShoulder = { 50, 0 },
		LeftShoulder = { 50, 0 },
		RightHip = { 90, 0 },
		LeftHip = { 90, 0 },
		RightKnee = { -90, 0 },
		LeftKnee = { -90, 0 },
	},
}

type Rider = { Pose: string, Saved: { [Motor6D]: CFrame } }
local riders: { [Model]: Rider } = {}
local spinAngle: { [Motor6D]: number } = setmetatable({}, { __mode = "k" }) :: any

local function findJoint(character: Model, name: string): Motor6D?
	for _, d in character:GetDescendants() do
		if d:IsA("Motor6D") and d.Name == name then
			return d
		end
	end
	return nil
end

local function setAnimate(character: Model, enabled: boolean)
	if character ~= localPlayer.Character then
		return
	end
	local animate = character:FindFirstChild("Animate")
	if animate and animate:IsA("BaseScript") then
		animate.Enabled = enabled
	end
	if not enabled then
		local hum = character:FindFirstChildOfClass("Humanoid")
		local animator = hum and hum:FindFirstChildOfClass("Animator")
		if animator then
			for _, t in animator:GetPlayingAnimationTracks() do
				t:Stop(0.15)
			end
		end
	end
end

local function release(character: Model)
	local r = riders[character]
	if not r then
		return
	end
	for joint, c0 in r.Saved do
		if joint.Parent then
			joint.C0 = c0
		end
	end
	riders[character] = nil
	setAnimate(character, true)
end

local function mount(character: Model, pose: string)
	release(character)
	local hum = character:FindFirstChildOfClass("Humanoid")
	if not hum or hum.RigType ~= Enum.HumanoidRigType.R15 then
		return
	end
	local r: Rider = { Pose = pose, Saved = {} }
	for name, rot in POSES[pose] or {} do
		local joint = findJoint(character, name)
		if joint then
			r.Saved[joint] = joint.C0
			joint.C0 = joint.C0 * CFrame.Angles(math.rad(rot[1]), 0, math.rad(rot[2]))
		end
	end
	riders[character] = r
	setAnimate(character, false)
end

local function sync(character: Model)
	local riding = character:GetAttribute("Riding")
	local pose = character:GetAttribute("RidePose")
	if riding and type(pose) == "string" then
		local r = riders[character]
		if not r or r.Pose ~= pose then
			mount(character, pose)
		end
	else
		release(character)
	end
end

local function watch(character: Model)
	character:GetAttributeChangedSignal("Riding"):Connect(function()
		task.defer(sync, character)
	end)
	character:GetAttributeChangedSignal("RidePose"):Connect(function()
		task.defer(sync, character)
	end)
	sync(character)
	character.Destroying:Connect(function()
		riders[character] = nil
	end)
end

local function hookPlayer(p: Player)
	if p.Character then
		watch(p.Character)
	end
	p.CharacterAdded:Connect(watch)
end

function Vehicles.Init()
	Players.PlayerAdded:Connect(hookPlayer)
	for _, p in Players:GetPlayers() do
		hookPlayer(p)
	end
	RunService.PreSimulation:Connect(function(dt)
		for character in riders do
			local hrp = character:FindFirstChild("HumanoidRootPart") :: BasePart?
			local vehicle = character:FindFirstChild("Vehicle")
			if not hrp or not vehicle then
				continue
			end
			local speed = hrp.AssemblyLinearVelocity:Dot(hrp.CFrame.LookVector)
			for _, d in vehicle:GetDescendants() do
				if d:IsA("Motor6D") and d.Name == "Spin" then
					local radius = (d:GetAttribute("Radius") :: number?) or 0.5
					local a = (spinAngle[d] or 0) - speed * dt / radius
					spinAngle[d] = a % (math.pi * 2)
					d.Transform = CFrame.Angles(a, 0, 0)
				end
			end
			-- если Animate что-то снова запустил (эмоция и т.п.) — гасим, пока едем
			if character == localPlayer.Character then
				local hum = character:FindFirstChildOfClass("Humanoid")
				local animator = hum and hum:FindFirstChildOfClass("Animator")
				if animator then
					for _, t in animator:GetPlayingAnimationTracks() do
						t:Stop(0.15)
					end
				end
			end
		end
	end)
end

return Vehicles
