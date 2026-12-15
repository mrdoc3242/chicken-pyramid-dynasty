--!strict
-- Стенд расписных яиц у входа: клиент хозяина фермы накладывает пиксели своих рисунков
-- прямо на поверхность яиц (кусочки-плитки по форме яйца). Эти детали создаются только
-- у автора, поэтому другие игроки видят на стенде обычные пастельные яйца.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Config = require(ReplicatedStorage.Shared.Config)

local EggGallery = {}

local player = Players.LocalPlayer
local CREAM = Color3.fromRGB(250, 244, 228)

local overlay: Folder? = nil
local lastKey = ""
local painted: { any } = {}

local function myPlot(): Model?
	local map = Workspace:FindFirstChild(Config.Map.ExistingMapName)
	local plots = map and map:FindFirstChild("Plots")
	if not plots then
		return nil
	end
	for _, plot in plots:GetChildren() do
		if plot:IsA("Model") and plot:GetAttribute("OwnerUserId") == player.UserId then
			return plot
		end
	end
	return nil
end

local function paintEgg(folder: Folder, egg: BasePart, drawing: string)
	local W, H = Config.Egg.DrawWidth, Config.Egg.DrawHeight
	local a, b, c = egg.Size.X / 2, egg.Size.Y / 2, egg.Size.Z / 2
	local cw, ch = egg.Size.X / W, egg.Size.Y / H
	egg.Color = CREAM -- локально: фон рисунка такой же, как в окне росписи
	for y = 0, H - 1 do
		for x = 0, W - 1 do
			local d = string.byte(drawing, y * W + x + 1) - 48
			if d <= 0 then
				continue
			end
			local u = (x + 0.5) / W * 2 - 1
			local v = 1 - (y + 0.5) / H * 2
			local r2 = u * u + v * v
			if r2 > 0.97 then
				continue
			end
			local pos = Vector3.new(u * a, v * b, -c * math.sqrt(1 - r2))
			local normal = Vector3.new(pos.X / (a * a), pos.Y / (b * b), pos.Z / (c * c)).Unit
			local p = Instance.new("Part")
			p.Name = "Pixel"
			p.Anchored = true
			p.CanCollide = false
			p.CanQuery = false
			p.CanTouch = false
			p.CastShadow = false
			p.Material = Enum.Material.SmoothPlastic
			p.Color = Config.Egg.Palette[d] or Color3.new(0, 0, 0)
			-- плитка тем больше, чем круче поверхность, чтобы не было щелей
			local stretch = 1 / math.max(0.45, -normal.Z)
			p.Size = Vector3.new(cw * 1.08 * math.min(stretch, 1.8), ch * 1.08 * math.min(stretch, 1.8), 0.05)
			p.CFrame = egg.CFrame * CFrame.lookAt(pos + normal * 0.02, pos + normal * 1.02)
			p.Parent = folder
		end
	end
end

local function rebuild()
	if overlay then
		overlay:Destroy()
		overlay = nil
	end
	local plot = myPlot()
	local stand = plot and plot:FindFirstChild("GalleryStand")
	local eggs = stand and stand:FindFirstChild("Eggs")
	if not eggs then
		return
	end
	local folder = Instance.new("Folder")
	folder.Name = "MyEggArt"
	for i, p in painted do
		local egg = eggs:FindFirstChild("Egg_" .. i) :: BasePart?
		if egg and type(p.Drawing) == "string" and #p.Drawing == Config.Egg.DrawWidth * Config.Egg.DrawHeight then
			paintEgg(folder, egg, p.Drawing)
		end
	end
	folder.Parent = Workspace
	overlay = folder
end

local pending = false
local function schedule()
	if pending then
		return
	end
	pending = true
	task.delay(0.3, function()
		pending = false
		rebuild()
	end)
end

local watched: { [Instance]: boolean } = {}
local function watchPlot()
	local plot = myPlot()
	local stand = plot and plot:FindFirstChild("GalleryStand")
	if not stand or watched[stand] then
		return
	end
	watched[stand] = true
	-- сервер пересоздаёт папку Eggs при каждом изменении галереи
	stand.ChildAdded:Connect(function(child)
		if child.Name == "Eggs" then
			schedule()
		end
	end)
	schedule()
end

function EggGallery.Init(app: any)
	app.OnState(function(state)
		local list = state.Painted or {}
		local parts = {}
		for _, p in list do
			table.insert(parts, tostring(p.Id))
		end
		local key = table.concat(parts, ",")
		watchPlot()
		if key ~= lastKey then
			lastKey = key
			painted = list
			schedule()
		end
	end)
end

return EggGallery
