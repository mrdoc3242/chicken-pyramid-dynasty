--!strict
-- Звуки по имени из Config.Sounds. На клиенте проверяет загрузку и при ошибке
-- подменяет звук на встроенный запасной (Config.SoundFallback).

local ContentProvider = game:GetService("ContentProvider")
local RunService = game:GetService("RunService")
local SoundService = game:GetService("SoundService")
local Workspace = game:GetService("Workspace")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)

local Sounds = {}

local failed: { [string]: string } = {} -- primary id -> fallback id

function Sounds.Id(name: string): string
	local id = (Config.Sounds :: any)[name]
	if not id then
		return ""
	end
	return failed[id] or id
end

-- Создаёт Sound (не запускает). parent = часть для 3D-звука, иначе SoundService.
function Sounds.Make(name: string, volume: number?, parent: Instance?): Sound
	local s = Instance.new("Sound")
	s.Name = "CP_" .. name
	s.SoundId = Sounds.Id(name)
	s.Volume = volume or 0.5
	s.RollOffMode = Enum.RollOffMode.InverseTapered
	s.RollOffMinDistance = 10
	s.RollOffMaxDistance = 150
	s.Parent = parent or SoundService
	return s
end

-- Одноразовый звук: 3D у parent или «в ушах» игрока (только клиент).
function Sounds.Play(name: string, volume: number?, parent: Instance?, pitch: number?)
	local s = Sounds.Make(name, volume, parent)
	if pitch then
		s.PlaybackSpeed = pitch
	end
	if parent == nil and RunService:IsClient() then
		SoundService:PlayLocalSound(s)
	else
		s:Play()
	end
	task.delay(12, function()
		s:Destroy()
	end)
end

local function swapIfFailed(inst: Instance)
	if inst:IsA("Sound") then
		local fb = failed[inst.SoundId]
		if fb then
			local wasPlaying = inst.IsPlaying
			inst.SoundId = fb
			if wasPlaying then
				inst:Play()
			end
		end
	end
end

-- Клиент: проверить все звуки заранее и подменять неработающие.
function Sounds.InitClient()
	task.spawn(function()
		local probes = {}
		local byId: { [string]: string } = {}
		for name, id in Config.Sounds :: any do
			local fb = (Config.SoundFallback :: any)[name]
			local probe = Instance.new("Sound")
			probe.SoundId = id
			table.insert(probes, probe)
			byId[id] = fb or ""
		end
		pcall(function()
			ContentProvider:PreloadAsync(probes, function(assetId: string, status: Enum.AssetFetchStatus)
				if status ~= Enum.AssetFetchStatus.Success then
					local fb = byId[assetId]
					if fb and fb ~= "" then
						failed[assetId] = fb
						warn("[ChickenPyramid] Звук не загрузился, используем запасной: " .. assetId)
					end
				end
			end)
		end)
		for _, d in Workspace:GetDescendants() do
			swapIfFailed(d)
		end
	end)
	Workspace.DescendantAdded:Connect(function(inst)
		if inst:IsA("Sound") then
			task.defer(swapIfFailed, inst)
		end
	end)
end

return Sounds
