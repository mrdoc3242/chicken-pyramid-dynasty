--!strict
-- Единая точка доступа к RemoteEvent / RemoteFunction.
-- Сервер создаёт их, клиент ждёт появления.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local FOLDER_NAME = "ChickenPyramidRemotes"

local EVENTS = {
	"State", -- сервер -> владелец: снимок личного состояния
	"Notify", -- сервер -> игрок: всплывающее сообщение
	"Global", -- сервер -> все: финал, глашатай, удача сервера, баннеры
	"Fx", -- сервер -> игрок: локальные эффекты (звук, вспышка)
	"InviteResult", -- клиент -> сервер: окно приглашения закрыто (кол-во получателей)
}

local FUNCTIONS = {
	"Action", -- клиент -> сервер: действие (name, payload) -> (ok, message, data)
}

local Remotes = {}

local folder: Folder

if RunService:IsServer() then
	local existing = ReplicatedStorage:FindFirstChild(FOLDER_NAME)
	if existing and existing:IsA("Folder") then
		folder = existing
	else
		folder = Instance.new("Folder")
		folder.Name = FOLDER_NAME
		folder.Parent = ReplicatedStorage
	end
	for _, name in EVENTS do
		if not folder:FindFirstChild(name) then
			local e = Instance.new("RemoteEvent")
			e.Name = name
			e.Parent = folder
		end
	end
	for _, name in FUNCTIONS do
		if not folder:FindFirstChild(name) then
			local f = Instance.new("RemoteFunction")
			f.Name = name
			f.Parent = folder
		end
	end
else
	folder = ReplicatedStorage:WaitForChild(FOLDER_NAME) :: Folder
end

function Remotes.Event(name: string): RemoteEvent
	return folder:WaitForChild(name) :: RemoteEvent
end

function Remotes.Function(name: string): RemoteFunction
	return folder:WaitForChild(name) :: RemoteFunction
end

return Remotes
