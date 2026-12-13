--!strict
-- Фоновая музыка: плейлист по кругу с плавными переходами и кнопкой «без звука».

local SoundService = game:GetService("SoundService")
local TweenService = game:GetService("TweenService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)

local Music = {}

local current: Sound? = nil
local enabled = true
local index = 0
local token = 0

local function fade(sound: Sound, volume: number, time: number): Tween
	local t = TweenService:Create(sound, TweenInfo.new(time), { Volume = volume })
	t:Play()
	return t
end

local function playNext()
	token += 1
	local my = token
	local list = Config.Music.Playlist
	if #list == 0 then
		return
	end
	index = index % #list + 1
	local old = current
	if old then
		fade(old, 0, 1.5).Completed:Once(function()
			old:Destroy()
		end)
	end
	local s = Instance.new("Sound")
	s.Name = "CP_Music"
	s.SoundId = list[index]
	s.Volume = 0
	s.Parent = SoundService
	current = s
	s:Play()
	fade(s, enabled and Config.Music.Volume or 0, 2)
	s.Ended:Once(function()
		if my == token then
			playNext()
		end
	end)
	-- Если трек не загрузился — переходим к следующему.
	task.delay(12, function()
		if my == token and s.Parent and not s.IsLoaded then
			playNext()
		end
	end)
end

function Music.IsEnabled(): boolean
	return enabled
end

function Music.SetEnabled(on: boolean)
	enabled = on
	if current then
		fade(current, on and Config.Music.Volume or 0, 0.6)
	end
end

function Music.Toggle(): boolean
	Music.SetEnabled(not enabled)
	return enabled
end

function Music.Init()
	task.delay(3, playNext)
end

return Music
