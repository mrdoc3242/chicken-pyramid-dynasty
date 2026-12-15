--!strict
-- Питомцы-помощники: яйца (за монеты или Robux, шансы всегда видны), коллекция,
-- до 3 питомцев с собой — их бусты ускоряют ферму. Взятые питомцы бегают за игроком.

local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Config = require(ReplicatedStorage.Shared.Config)
local GameData = require(ReplicatedStorage.Shared.GameData)
local BrickModels = require(game:GetService("ReplicatedFirst"):WaitForChild("First"):WaitForChild("BrickModels"))

local PetService = {}
local S: any = nil

local rng = Random.new()

local P = Config.Pets

function PetService.Slots(session: any): number
	return P.Slots + (if session.Owns and session.Owns.VIP_Farmer then P.VipSlots else 0)
end

function PetService.Boosts(session: any): { [string]: number }
	return GameData.PetBoosts(session.Data.Pets, session.Data.PetsEquipped)
end

-- Множитель времени (0.4..1) для Crops / Animals / Production.
function PetService.TimeFactor(session: any, kind: string): number
	local b = PetService.Boosts(session)[kind] or 0
	return 1 - b
end

-- Множитель награды (1..1.6) для Coins / Xp.
function PetService.RewardFactor(session: any, kind: string): number
	local b = PetService.Boosts(session)[kind] or 0
	return 1 + b
end

local function find(session: any, id: string): (any, number?)
	for i, p in session.Data.Pets do
		if p.Id == id then
			return p, i
		end
	end
	return nil, nil
end
PetService.Find = find

local function rollRarity(egg: any): string
	local total = 0
	for _, r in P.Rarities do
		total += egg.Odds[r.Id] or 0
	end
	local roll = rng:NextNumber() * total
	for _, r in P.Rarities do
		roll -= egg.Odds[r.Id] or 0
		if roll < 0 then
			return r.Id
		end
	end
	return P.Rarities[1].Id
end

function PetService.NewPet(typeId: string, rarity: string): any
	return { Id = HttpService:GenerateGUID(false):sub(1, 13), Type = typeId, Rarity = rarity, At = os.time() }
end

function PetService.HasRoom(session: any, count: number?): boolean
	return #session.Data.Pets + (count or 1) <= P.MaxOwned
end

-- Добавляет питомца (если есть место) и сам берёт его с собой, если есть свободное место.
function PetService.Add(session: any, pet: any): boolean
	if not PetService.HasRoom(session) then
		return false
	end
	table.insert(session.Data.Pets, pet)
	if #session.Data.PetsEquipped < PetService.Slots(session) then
		table.insert(session.Data.PetsEquipped, pet.Id)
		PetService.RenderFollowers(session)
	end
	return true
end

-- Удаляет питомца из коллекции (и из взятых с собой).
function PetService.Remove(session: any, id: string): any
	local pet, index = find(session, id)
	if not pet or not index then
		return nil
	end
	table.remove(session.Data.Pets, index)
	local e = table.find(session.Data.PetsEquipped, id)
	if e then
		table.remove(session.Data.PetsEquipped, e)
	end
	return pet
end

function PetService.Hatch(session: any, egg: any): any
	local types = P.Types
	local t = types[rng:NextInteger(1, #types)]
	local pet = PetService.NewPet(t.Id, rollRarity(egg))
	PetService.Add(session, pet)
	S.Players.Fx(session.Player, "PetHatched", { Type = pet.Type, Rarity = pet.Rarity, Egg = egg.Name })
	S.Players.SaveSoon(session)
	S.Players.MarkDirty(session)
	return pet
end

local function eggById(id: string): any
	for _, e in P.Eggs do
		if e.Id == id then
			return e
		end
	end
	return nil
end

-- Покупка «Звёздного яйца» за Robux (вызывает ShopService).
function PetService.HatchProduct(session: any)
	for _, e in P.Eggs do
		if e.Product == "Pet_Egg" then
			PetService.Hatch(session, e)
			return
		end
	end
end

function PetService.Snapshot(session: any): any
	return {
		List = session.Data.Pets,
		Equipped = session.Data.PetsEquipped,
		Slots = PetService.Slots(session),
		Boosts = PetService.Boosts(session),
	}
end

-- ---------------------------------------------------------------------
-- Питомцы бегут за игроком
-- ---------------------------------------------------------------------
local folder: Folder? = nil
local function petsFolder(): Folder
	if folder and folder.Parent then
		return folder
	end
	local f = Instance.new("Folder")
	f.Name = "FarmPets"
	f.Parent = Workspace
	folder = f
	return f
end

-- Питомец из кубиков. Возвращает модель, корневую деталь и высоту центра тела над землёй.
local function buildPet(pet: any): (Model, BasePart, number)
	local t = GameData.PetType(pet.Type) or P.Types[1]
	local r, rIndex = GameData.PetRarity(pet.Rarity)
	local model = Instance.new("Model")
	model.Name = "Pet_" .. pet.Type
	-- питомец из кубиков; детали приварены к телу, чтобы он мог ходить за игроком
	local bricks, colors, unit, center = BrickModels.Pet(pet.Type, t.Color, r.Color, rIndex)
	local root = BrickModels.Build(model, bricks, { Root = CFrame.new(), Unit = unit, Colors = colors, Anchored = false })
	local head = (model:FindFirstChild("Head") or root) :: BasePart
	-- Свечение по редкости
	if rIndex >= 2 then
		local light = Instance.new("PointLight")
		light.Color = r.Color
		light.Range = 4 + rIndex * 2
		light.Brightness = 0.6 + rIndex * 0.3
		light.Parent = root
	end
	if rIndex >= 4 then
		local sp = Instance.new("Sparkles")
		sp.SparkleColor = r.Color
		sp.Parent = root
	end
	-- Табличка
	local bb = Instance.new("BillboardGui")
	-- размер в стадах: вдали табличка уменьшается и не наезжает на соседних питомцев
	bb.Size = UDim2.new(4.5, 0, 0.8, 0)
	bb.StudsOffset = Vector3.new(0, head.Size.Y / 2 + 0.9, 0)
	bb.MaxDistance = 45
	bb.AlwaysOnTop = false
	bb.Parent = head
	local l = Instance.new("TextLabel")
	l.Size = UDim2.fromScale(1, 1)
	l.BackgroundTransparency = 1
	l.Font = Enum.Font.GothamBold
	l.TextScaled = true
	l.TextColor3 = r.Color
	l.TextStrokeTransparency = 0.3
	l.Text = string.format("%s %s", t.Name, r.Name)
	l.Parent = bb
	model:SetAttribute("Flying", pet.Type == "Owl")
	return model, root, center * unit + (if pet.Type == "Owl" then 2.6 else 0)
end

local OFFSETS = { Vector3.new(-3.2, 0, 2.6), Vector3.new(3.2, 0, 2.6), Vector3.new(0, 0, 4.6), Vector3.new(-5.5, 0, 4.5) }

function PetService.RenderFollowers(session: any)
	local player: Player = session.Player
	local holderName = "Pets_" .. player.UserId
	local old = petsFolder():FindFirstChild(holderName)
	if old then
		old:Destroy()
	end
	local character = player.Character
	local hrp = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not hrp or #session.Data.PetsEquipped == 0 then
		return
	end
	-- высота земли относительно HumanoidRootPart: так питомцы стоят лапами на земле
	local hum = character and character:FindFirstChildOfClass("Humanoid")
	local groundY = -3
	if hum and hum.RigType == Enum.HumanoidRigType.R15 then
		groundY = -(hum.HipHeight + hrp.Size.Y / 2)
	end
	local holder = Instance.new("Folder")
	holder.Name = holderName
	holder.Parent = petsFolder()
	for i, id in session.Data.PetsEquipped do
		local pet = find(session, id)
		if pet then
			local model, root, centerY = buildPet(pet)
			local offset = OFFSETS[i] or OFFSETS[#OFFSETS]
			model:PivotTo(hrp.CFrame * CFrame.new(offset))
			local a0 = Instance.new("Attachment")
			a0.Parent = root
			local a1 = Instance.new("Attachment")
			a1.Name = "PetSlot" .. i
			a1.Position = offset + Vector3.new(0, groundY + centerY, 0)
			-- клиент хозяина двигает эту точку: питомец гуляет рядом, а не висит на привязи
			a1:SetAttribute("BaseY", groundY + centerY)
			a1.Parent = hrp
			local ap = Instance.new("AlignPosition")
			ap.Attachment0 = a0
			ap.Attachment1 = a1
			ap.MaxForce = 1e6
			ap.Responsiveness = 9
			ap.MaxVelocity = 28
			ap.Parent = root
			local ao = Instance.new("AlignOrientation")
			ao.Attachment0 = a0
			ao.Attachment1 = a1
			ao.MaxTorque = 1e6
			ao.Responsiveness = 8
			ao.Parent = root
			model.Parent = holder
			pcall(function()
				root:SetNetworkOwner(player)
			end)
			-- старые точки крепления удаляются вместе с персонажем; при перерисовке — вручную
			holder.Destroying:Connect(function()
				a1:Destroy()
			end)
		end
	end
end

function PetService.Cleanup(player: Player)
	local old = petsFolder():FindFirstChild("Pets_" .. player.UserId)
	if old then
		old:Destroy()
	end
end

-- ---------------------------------------------------------------------
function PetService.Init(services: any)
	S = services
	local A = S.Players
	A.RegisterAction("HatchEgg", function(session, payload): ...any
		local egg = type(payload) == "string" and eggById(payload)
		if not egg or not egg.Price then
			return false, "Это яйцо продаётся в Магазине"
		end
		if session.Data.Level < P.Level then
			return false, string.format("Питомцы открываются на уровне %d", P.Level)
		end
		if not PetService.HasRoom(session) then
			return false, "Нет места для питомцев: отпустите кого-нибудь"
		end
		if not S.Farm.Spend(session, egg.Price) then
			return false, string.format("Нужно %d 💰", egg.Price)
		end
		local pet = PetService.Hatch(session, egg)
		return true, "Из яйца вылупился: " .. GameData.PetLabel(pet)
	end)
	A.RegisterAction("EquipPet", function(session, payload): ...any
		local pet = type(payload) == "string" and find(session, payload)
		if not pet then
			return false, "Питомец не найден"
		end
		local eq = session.Data.PetsEquipped
		if table.find(eq, pet.Id) then
			return true
		end
		if #eq >= PetService.Slots(session) then
			return false, string.format("С собой можно взять %d питомцев. Сначала уберите одного.", PetService.Slots(session))
		end
		table.insert(eq, pet.Id)
		PetService.RenderFollowers(session)
		S.Players.MarkDirty(session)
		return true, GameData.PetLabel(pet) .. " теперь с вами!"
	end)
	A.RegisterAction("UnequipPet", function(session, payload): ...any
		local i = type(payload) == "string" and table.find(session.Data.PetsEquipped, payload)
		if not i then
			return false, "Питомец не с вами"
		end
		table.remove(session.Data.PetsEquipped, i)
		PetService.RenderFollowers(session)
		S.Players.MarkDirty(session)
		return true
	end)
	A.RegisterAction("ReleasePet", function(session, payload): ...any
		if type(payload) ~= "string" then
			return false, "Питомец не найден"
		end
		if S.Trade and S.Trade.IsOffered(session, payload) then
			return false, "Этот питомец сейчас в обмене"
		end
		local pet = PetService.Remove(session, payload)
		if not pet then
			return false, "Питомец не найден"
		end
		local r = GameData.PetRarity(pet.Rarity)
		S.Farm.AddCoins(session, r.Release, "Питомец")
		PetService.RenderFollowers(session)
		S.Players.SaveSoon(session)
		return true, string.format("%s ушёл в лес к друзьям. +%d 💰", GameData.PetLabel(pet), r.Release)
	end)

	local function hook(player: Player)
		player.CharacterAdded:Connect(function()
			task.wait(0.5)
			local session = S.Players.Get and S.Players.Get(player)
			if session and session.Loaded then
				PetService.RenderFollowers(session)
			end
		end)
	end
	Players.PlayerAdded:Connect(hook)
	for _, p in Players:GetPlayers() do
		hook(p)
	end
	Players.PlayerRemoving:Connect(PetService.Cleanup)
end

return PetService
