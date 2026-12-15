--!strict
-- Модели из кубиков в стиле конструктора: животные фермы и питомцы.
-- Каждая модель описана списком кирпичиков в «единицах» (unit) относительно точки на земле.
-- Ось X вправо, Y вверх, Z назад (морда смотрит в -Z, как LookVector).
-- На кирпичики с флагом "s" ставятся круглые шипы-«пупырышки», как у кубиков конструктора.

local BrickModels = {}

-- Кирпичик: { Имя, Цвет (ключ палитры или Color3), x, y, z, ширина, высота, глубина, флаги? }
-- Флаги: "s" — шипы сверху, "n" — светится (Neon), "f" — фольга (блестит), "p" — главная деталь.
export type Brick = { any }

local STUD_D = 0.62 -- диаметр шипа в единицах
local STUD_H = 0.32

local function newPart(model: Model, name: string, size: Vector3, cf: CFrame, color: Color3, anchored: boolean): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Size = size
	p.CFrame = cf
	p.Color = color
	p.Material = Enum.Material.SmoothPlastic
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Anchored = anchored
	p.CanCollide = false
	p.CanTouch = false
	p.CanQuery = false
	p.Massless = not anchored
	p.Parent = model
	return p
end

local function weld(a: BasePart, b: BasePart)
	local w = Instance.new("WeldConstraint")
	w.Part0 = a
	w.Part1 = b
	w.Parent = b
end

-- Строит модель. opts.Root — CFrame точки на земле под животным, opts.Unit — размер единицы в стадах.
-- opts.Anchored = false — детали привариваются к главной (для питомцев, которые ходят за игроком).
function BrickModels.Build(model: Model, bricks: { Brick }, opts: { Root: CFrame, Unit: number, Colors: { [string]: Color3 }, Anchored: boolean? }): BasePart
	local u = opts.Unit
	local anchored = opts.Anchored ~= false
	local primary: BasePart? = nil
	local parts: { BasePart } = {}
	local studOwner: { [BasePart]: BasePart } = {}
	for _, b in bricks do
		local name: string, c: any, x: number, y: number, z: number, w: number, h: number, d: number = b[1], b[2], b[3], b[4], b[5], b[6], b[7], b[8]
		local flags: string = b[9] or ""
		local color: Color3 = if typeof(c) == "Color3" then c else (opts.Colors[c] or Color3.new(1, 0, 1))
		local cf = opts.Root * CFrame.new(x * u, y * u, z * u)
		local p = newPart(model, name, Vector3.new(w, h, d) * u, cf, color, anchored)
		if string.find(flags, "n", 1, true) then
			p.Material = Enum.Material.Neon
		elseif string.find(flags, "f", 1, true) then
			p.Material = Enum.Material.Foil
		end
		if string.find(flags, "p", 1, true) then
			p.CanQuery = true
			primary = p
		end
		table.insert(parts, p)
		if string.find(flags, "s", 1, true) then
			-- шаг шипов: 1 единица у мелких деталей, 2 — у крупных, чтобы не плодить детали
			local step = if w * d > 20 then 2 else 1
			local nx = math.max(1, math.floor(w / step + 0.001))
			local nz = math.max(1, math.floor(d / step + 0.001))
			for ix = 1, nx do
				for iz = 1, nz do
					local sx = (ix - (nx + 1) / 2) * step
					local sz = (iz - (nz + 1) / 2) * step
					local scf = cf * CFrame.new(sx * u, (h / 2 + STUD_H / 2) * u, sz * u) * CFrame.Angles(0, 0, math.rad(90))
					local s = newPart(model, "Stud", Vector3.new(STUD_H, STUD_D, STUD_D) * u, scf, color, anchored)
					s.Shape = Enum.PartType.Cylinder
					s.CastShadow = false
					if p.Material == Enum.Material.Foil then
						s.Material = Enum.Material.Foil
					end
					table.insert(parts, s)
					studOwner[s] = p
				end
			end
		end
	end
	local body = primary or parts[1]
	local root = body
	if not anchored then
		root = BrickModels.Rig(model, body, parts, studOwner)
	end
	model.PrimaryPart = root
	-- точка опоры модели — на земле под животным (PivotTo ставит лапы на землю)
	root.PivotOffset = root.CFrame:ToObjectSpace(opts.Root)
	return root
end

local function motor(body: BasePart, p: BasePart, hinge: CFrame, kind: string)
	local m = Instance.new("Motor6D")
	m.Name = "J_" .. kind
	m.Part0 = body
	m.Part1 = p
	m.C0 = body.CFrame:ToObjectSpace(hinge)
	m.C1 = p.CFrame:ToObjectSpace(hinge)
	local rel = body.CFrame:PointToObjectSpace(p.Position)
	m:SetAttribute("Kind", kind)
	m:SetAttribute("Side", if rel.X >= 0 then 1 else -1)
	m:SetAttribute("Front", if math.abs(rel.Z) < 0.05 then 0 elseif rel.Z < 0 then 1 else -1)
	m.Parent = p
end

-- Скелет для питомца: невидимый корень (его тянет физика) → тело на шарнире,
-- лапы, крылья и хвост на шарнирах, остальное приварено. Клиент двигает шарниры (Creatures.luau).
function BrickModels.Rig(model: Model, body: BasePart, parts: { BasePart }, studOwner: { [BasePart]: BasePart }): BasePart
	local root = newPart(model, "Root", Vector3.new(0.6, 0.6, 0.6), body.CFrame, Color3.new(1, 1, 1), false)
	root.Transparency = 1
	root.Massless = false
	local bj = Instance.new("Motor6D")
	bj.Name = "BodyJoint"
	bj.Part0 = root
	bj.Part1 = body
	bj.Parent = root
	local legs: { BasePart } = {}
	local tailHinge: CFrame? = nil
	for _, p in parts do
		if p.Name == "Leg" then
			table.insert(legs, p)
		elseif p.Name == "Tail" and not tailHinge then
			-- шарнир хвоста — у основания первого кирпичика хвоста (ближе к телу)
			local rel = body.CFrame:ToObjectSpace(p.CFrame)
			local zSide = if rel.Position.Z >= 0 then -1 else 1
			tailHinge = p.CFrame * CFrame.new(0, 0, zSide * p.Size.Z / 2)
		end
	end
	for _, p in parts do
		if p == body then
			continue
		end
		local owner = studOwner[p]
		if owner then
			weld(owner, p)
		elseif p.Name == "Leg" or p.Name == "Wing" then
			motor(body, p, p.CFrame * CFrame.new(0, p.Size.Y / 2, 0), p.Name)
		elseif p.Name == "Paw" then
			local best: BasePart? = nil
			local bestD = math.huge
			for _, l in legs do
				local dv = (l.Position - p.Position) * Vector3.new(1, 0, 1)
				if dv.Magnitude < bestD then
					bestD = dv.Magnitude
					best = l
				end
			end
			weld(best or body, p)
		elseif (p.Name == "Tail" or p.Name == "TailTip") and tailHinge then
			motor(body, p, CFrame.new((tailHinge :: CFrame).Position) * (body.CFrame - body.Position), "Tail")
		else
			weld(body, p)
		end
	end
	return root
end

local function shade(c: Color3, k: number): Color3
	if k >= 0 then
		return c:Lerp(Color3.new(1, 1, 1), k)
	end
	return c:Lerp(Color3.new(0, 0, 0), -k)
end
BrickModels.Shade = shade

local BLACK = Color3.fromRGB(28, 26, 30)
local WHITE = Color3.fromRGB(255, 255, 255)
local PINK = Color3.fromRGB(255, 150, 170)

-- Глаза-кирпичики с бликом: x — расстояние от центра, y, z — лицевая плоскость.
local function eyes(list: { Brick }, x: number, y: number, z: number, size: number)
	for _, side in { -1, 1 } do
		table.insert(list, { "Eye", BLACK, side * x, y, z - 0.1, size, size * 1.2, 0.3 })
		table.insert(list, { "EyeShine", WHITE, side * x + size * 0.2, y + size * 0.25, z - 0.28, size * 0.35, size * 0.35, 0.1, "n" })
	end
end

-- ---------------------------------------------------------------------
-- Животные фермы. Возвращают список кирпичиков, палитру и размер единицы.

function BrickModels.Chicken(stage: string, bodyColor: Color3): ({ Brick }, { [string]: Color3 }, number)
	local colors = {
		main = bodyColor,
		dark = shade(bodyColor, -0.14),
		light = shade(bodyColor, 0.5),
		beak = Color3.fromRGB(255, 160, 30),
		red = Color3.fromRGB(225, 35, 45),
	}
	local b: { Brick } = {
		-- лапы и ступни
		{ "Leg", "beak", -1, 1, 0, 0.6, 2, 0.6 },
		{ "Leg", "beak", 1, 1, 0, 0.6, 2, 0.6 },
		{ "Foot", "beak", -1, 0.2, -0.4, 1.4, 0.4, 1.8 },
		{ "Foot", "beak", 1, 0.2, -0.4, 1.4, 0.4, 1.8 },
		-- тело
		{ "Body", "main", 0, 3.5, 0.4, 4, 3, 5, "ps" },
		{ "Belly", "light", 0, 2.6, -1.3, 3, 1.4, 1.8 },
		{ "Wing", "dark", -2.25, 3.7, 0.7, 0.5, 2, 3.4 },
		{ "Wing", "dark", 2.25, 3.7, 0.7, 0.5, 2, 3.4 },
		-- голова
		{ "Head", "main", 0, 6.4, -1.6, 3, 2.8, 3, "s" },
		{ "Beak", "beak", 0, 6.2, -3.6, 1.4, 0.8, 1.2 },
	}
	eyes(b, 0.85, 6.9, -3.1, 0.6)
	if stage == "Chick" then
		table.insert(b, { "Tuft", "dark", 0, 8.1, -1.6, 0.8, 0.6, 0.8 })
	else
		table.insert(b, { "Comb", "red", 0, 8.2, -1.7, 1, 1, 2, "s" })
		table.insert(b, { "Wattle", "red", 0, 5.3, -3.3, 0.8, 1, 0.6 })
		table.insert(b, { "Tail", "dark", 0, 5.6, 3, 3, 2.2, 1, "s" })
		table.insert(b, { "Tail", "main", 0, 7.2, 3.2, 1.8, 1, 0.8 })
	end
	if stage == "Royal" then
		colors.gold = Color3.fromRGB(255, 200, 40)
		colors.gem = Color3.fromRGB(255, 60, 100)
		table.insert(b, { "Crown", "gold", 0, 9.3, -1.6, 2.4, 0.8, 2.4, "fs" })
		table.insert(b, { "CrownGem", "gem", 0, 9.4, -2.85, 0.5, 0.5, 0.2, "n" })
	end
	return b, colors, 0.36
end

function BrickModels.Cow(): ({ Brick }, { [string]: Color3 }, number)
	local colors = {
		main = Color3.fromRGB(236, 230, 218),
		spot = Color3.fromRGB(52, 46, 48),
		pink = PINK,
		horn = Color3.fromRGB(245, 230, 190),
		hoof = Color3.fromRGB(70, 60, 60),
		bell = Color3.fromRGB(255, 205, 50),
		collar = Color3.fromRGB(210, 50, 50),
	}
	local b: { Brick } = {}
	for _, x in { -1.6, 1.6 } do
		for _, z in { -2.8, 2.8 } do
			table.insert(b, { "Leg", "main", x, 2.3, z, 1.4, 3.4, 1.4 })
			table.insert(b, { "Hoof", "hoof", x, 0.35, z, 1.5, 0.7, 1.5 })
		end
	end
	local rest: { Brick } = {
		{ "Body", "main", 0, 5.9, 0.4, 5, 3.8, 8.6, "ps" },
		-- пятна — тонкие пластинки на боках и спине
		{ "Spot", "spot", 2.55, 6.6, 2, 0.12, 2, 2.8 },
		{ "Spot", "spot", 2.55, 5.1, -1.6, 0.12, 1.4, 1.8 },
		{ "Spot", "spot", -2.55, 6.2, -0.6, 0.12, 2.2, 2.4 },
		{ "Spot", "spot", -2.55, 5, 3, 0.12, 1.2, 1.4 },
		{ "Spot", "spot", 1, 7.86, 1.2, 2, 0.12, 2.4 },
		{ "Spot", "spot", -1.2, 7.86, -2.4, 1.4, 0.12, 1.4 },
		{ "Udder", "pink", 0, 3.5, 2.4, 2, 1, 2 },
		{ "Tail", "main", 0, 5.6, 4.9, 0.5, 3, 0.5 },
		{ "TailTip", "spot", 0, 3.9, 4.9, 0.9, 0.9, 0.9 },
		-- голова
		{ "Head", "main", 0, 8.3, -4.6, 3.4, 3.2, 3, "s" },
		{ "Spot", "spot", 1.76, 8.8, -4.6, 0.12, 1.4, 1.6 },
		{ "Snout", "pink", 0, 7.3, -6.5, 3.6, 1.6, 1.2 },
		{ "Nostril", "spot", -0.8, 7.5, -7.15, 0.5, 0.5, 0.15 },
		{ "Nostril", "spot", 0.8, 7.5, -7.15, 0.5, 0.5, 0.15 },
		{ "Horn", "horn", -1.2, 10.4, -4.4, 0.6, 1, 0.6, "s" },
		{ "Horn", "horn", 1.2, 10.4, -4.4, 0.6, 1, 0.6, "s" },
		{ "Ear", "main", -2.3, 9, -4.4, 1.4, 0.6, 0.8 },
		{ "Ear", "main", 2.3, 9, -4.4, 1.4, 0.6, 0.8 },
		{ "EarInner", "pink", -2.4, 9, -4.85, 1, 0.35, 0.1 },
		{ "EarInner", "pink", 2.4, 9, -4.85, 1, 0.35, 0.1 },
		{ "Collar", "collar", 0, 6.5, -4.4, 3.2, 0.5, 2.6 },
		{ "Bell", "bell", 0, 5.9, -5.8, 0.9, 0.9, 0.9, "f" },
	}
	for _, r in rest do
		table.insert(b, r)
	end
	eyes(b, 1, 9, -6.1, 0.7)
	return b, colors, 0.5
end

function BrickModels.Pig(): ({ Brick }, { [string]: Color3 }, number)
	local colors = {
		main = Color3.fromRGB(255, 182, 192),
		dark = Color3.fromRGB(238, 128, 150),
		hoof = Color3.fromRGB(130, 85, 75),
		dirt = Color3.fromRGB(110, 80, 50),
		cheek = Color3.fromRGB(255, 140, 160),
	}
	local b: { Brick } = {}
	for _, x in { -1.4, 1.4 } do
		for _, z in { -2.1, 2.1 } do
			table.insert(b, { "Leg", "main", x, 1.25, z, 1.2, 1.6, 1.2 })
			table.insert(b, { "Hoof", "hoof", x, 0.25, z, 1.3, 0.5, 1.3 })
		end
	end
	local rest: { Brick } = {
		{ "Body", "main", 0, 3.9, 0.3, 4.6, 3.8, 6.2, "ps" },
		{ "Head", "main", 0, 4.7, -4.3, 3.8, 3.4, 3, "s" },
		{ "Snout", "dark", 0, 4.1, -6.2, 2, 1.4, 0.8 },
		{ "Nostril", Color3.fromRGB(150, 60, 80), -0.45, 4.1, -6.65, 0.4, 0.55, 0.12 },
		{ "Nostril", Color3.fromRGB(150, 60, 80), 0.45, 4.1, -6.65, 0.4, 0.55, 0.12 },
		{ "Cheek", "cheek", -1.45, 4.1, -5.85, 0.6, 0.4, 0.1 },
		{ "Cheek", "cheek", 1.45, 4.1, -5.85, 0.6, 0.4, 0.1 },
		{ "Ear", "dark", -1.3, 6.65, -4.6, 1.2, 0.5, 1.2 },
		{ "Ear", "dark", 1.3, 6.65, -4.6, 1.2, 0.5, 1.2 },
		{ "EarTip", "dark", -1.3, 6.6, -5.45, 1, 0.4, 0.5 },
		{ "EarTip", "dark", 1.3, 6.6, -5.45, 1, 0.4, 0.5 },
		{ "Tail", "dark", 0, 5, 3.7, 0.4, 0.4, 0.8 },
		{ "Tail", "dark", 0, 5.5, 4.05, 0.4, 0.8, 0.4 },
		{ "Dirt", "dirt", 0.5, 3.35, -6.3, 0.8, 0.3, 0.6 },
	}
	for _, r in rest do
		table.insert(b, r)
	end
	eyes(b, 1, 5.4, -5.8, 0.55)
	return b, colors, 0.42
end

local RAINBOW = { Color3.fromRGB(255, 90, 90), Color3.fromRGB(255, 190, 60), Color3.fromRGB(110, 220, 110), Color3.fromRGB(90, 160, 255), Color3.fromRGB(190, 110, 255) }

function BrickModels.Sheep(rainbow: boolean): ({ Brick }, { [string]: Color3 }, number)
	local colors = {
		wool = Color3.fromRGB(240, 238, 232),
		face = Color3.fromRGB(70, 60, 62),
		r1 = RAINBOW[1],
		r2 = RAINBOW[2],
		r3 = RAINBOW[3],
		r4 = RAINBOW[4],
		r5 = RAINBOW[5],
	}
	local function w(i: number): string
		return if rainbow then "r" .. tostring((i - 1) % 5 + 1) else "wool"
	end
	local b: { Brick } = {}
	for _, x in { -1.4, 1.4 } do
		for _, z in { -2, 2 } do
			table.insert(b, { "Leg", "face", x, 1.2, z, 1, 2.4, 1 })
		end
	end
	local rest: { Brick } = {
		{ "Body", "wool", 0, 4.4, 0.3, 5, 4, 6.4, "p" },
		{ "Puff", w(1), 0, 4.6, -2.2, 5.8, 2.8, 1.6 },
		{ "Puff", w(2), 0, 4.2, 0.5, 5.8, 2.8, 1.6 },
		{ "Puff", w(3), 0, 4.6, 3, 5.8, 2.8, 1.6 },
		{ "Puff", w(4), 0, 6.9, 0.3, 4, 1, 5.4, "s" },
		{ "Puff", w(5), 0, 3.6, 3.65, 3.4, 2, 0.4 },
		{ "Head", "face", 0, 5.4, -4.3, 2.8, 3, 2.4 },
		{ "HeadWool", w(3), 0, 7.3, -4.2, 3.2, 1.2, 2.6, "s" },
		{ "Ear", "face", -1.95, 5.9, -4.1, 1.2, 0.5, 0.8 },
		{ "Ear", "face", 1.95, 5.9, -4.1, 1.2, 0.5, 0.8 },
	}
	for _, r in rest do
		table.insert(b, r)
	end
	for _, side in { -1, 1 } do
		table.insert(b, { "EyeWhite", WHITE, side * 0.7, 5.8, -5.55, 0.8, 0.8, 0.15 })
		table.insert(b, { "Eye", BLACK, side * 0.7, 5.7, -5.68, 0.4, 0.5, 0.1 })
	end
	table.insert(b, { "Nose", Color3.fromRGB(240, 150, 160), 0, 4.6, -5.55, 0.8, 0.4, 0.15 })
	return b, colors, 0.45
end

-- ---------------------------------------------------------------------
-- Питомцы. Точка (0,0,0) — земля под питомцем. Возвращают ещё высоту центра главной детали в единицах.

local PET_UNIT = 0.3

local function quadruped(b: { Brick }, legH: number, legX: number, legZ: number, legW: number, paw: string)
	for _, x in { -legX, legX } do
		for _, z in { -legZ, legZ } do
			table.insert(b, { "Leg", "main", x, legH / 2 + 0.5, z, legW, legH - 1, legW })
			table.insert(b, { "Paw", paw, x, 0.3, z - 0.1, legW + 0.15, 0.6, legW + 0.3 })
		end
	end
end

function BrickModels.Pet(kind: string, main: Color3, rarityColor: Color3, rarityIndex: number): ({ Brick }, { [string]: Color3 }, number, number)
	local colors = {
		main = main,
		dark = shade(main, -0.3),
		light = shade(main, 0.6),
		white = Color3.fromRGB(252, 250, 245),
		pink = PINK,
		nose = Color3.fromRGB(40, 30, 32),
		rarity = rarityColor,
		gold = Color3.fromRGB(255, 205, 50),
		beak = Color3.fromRGB(250, 170, 40),
		green = Color3.fromRGB(120, 210, 90),
	}
	local b: { Brick } = {}
	local center = 4.6 -- высота центра тела
	if kind == "Owl" then
		center = 4.5
		local rest: { Brick } = {
			{ "Body", "main", 0, 4.5, 0, 4, 5, 3.6, "p" },
			{ "Belly", "light", 0, 4.2, -1.85, 2.8, 3.4, 0.2 },
			{ "Head", "main", 0, 8.6, 0, 4.6, 3.4, 3.8, "s" },
			{ "Face", "light", 0, 8.5, -1.95, 3.8, 2.6, 0.15 },
			{ "EyeWhite", "white", -0.95, 8.7, -2.05, 1.6, 1.6, 0.15 },
			{ "EyeWhite", "white", 0.95, 8.7, -2.05, 1.6, 1.6, 0.15 },
			{ "Eye", BLACK, -0.95, 8.6, -2.15, 0.8, 0.9, 0.1 },
			{ "Eye", BLACK, 0.95, 8.6, -2.15, 0.8, 0.9, 0.1 },
			{ "EyeShine", WHITE, -0.75, 8.85, -2.22, 0.3, 0.3, 0.05, "n" },
			{ "EyeShine", WHITE, 1.15, 8.85, -2.22, 0.3, 0.3, 0.05, "n" },
			{ "Beak", "beak", 0, 7.7, -2.2, 0.7, 0.9, 0.5 },
			{ "Tuft", "dark", -1.6, 10.8, 0, 0.9, 1, 0.9, "s" },
			{ "Tuft", "dark", 1.6, 10.8, 0, 0.9, 1, 0.9, "s" },
			{ "Wing", "dark", -2.35, 4.8, 0.2, 0.7, 3.6, 3 },
			{ "Wing", "dark", 2.35, 4.8, 0.2, 0.7, 3.6, 3 },
			{ "Leg", "beak", -0.9, 1.2, 0, 0.6, 1.4, 0.6 },
			{ "Leg", "beak", 0.9, 1.2, 0, 0.6, 1.4, 0.6 },
			{ "Paw", "beak", -0.9, 0.3, -0.3, 1, 0.6, 1.4 },
			{ "Paw", "beak", 0.9, 0.3, -0.3, 1, 0.6, 1.4 },
			{ "Tail", "dark", 0, 2.6, 2.1, 2.4, 1.4, 0.6 },
		}
		for _, r in rest do
			table.insert(b, r)
		end
		if rarityIndex >= 2 then
			table.insert(b, { "Collar", "rarity", 0, 6.9, 0, 4.2, 0.5, 3.8, "n" })
		end
		if rarityIndex >= 4 then
			table.insert(b, { "Crown", "gold", 0, 10.7, 0, 1.8, 0.7, 1.8, "fs" })
		end
		return b, colors, PET_UNIT, center
	end

	local isBear = kind == "Bear"
	local bodyW, bodyH, bodyD = 4, 3.6, 6.2
	local headW, headH, headD = 4.4, 4, 3.6
	if isBear then
		bodyW, bodyH, bodyD = 5, 4.2, 6.2
		headW, headH, headD = 5, 4.4, 3.8
		center = 4.9
	end
	local pawKey = if kind == "Fox" then "nose" elseif kind == "Cat" then "white" else "dark"
	quadruped(b, center - bodyH / 2 + 0.6, bodyW / 2 - 0.8, bodyD / 2 - 1, 1.3, pawKey)
	local headY = center + bodyH / 2 + 0.6
	local headZ = -bodyD / 2 - 0.2
	local front = headZ - headD / 2
	table.insert(b, { "Body", "main", 0, center, 0, bodyW, bodyH, bodyD, "ps" })
	table.insert(b, { "Head", "main", 0, headY, headZ, headW, headH, headD, "s" })
	-- мордочка
	local muzzleKey = if kind == "Dog" or kind == "Bear" then "light" else "white"
	if kind == "Cat" then
		muzzleKey = "light"
	end
	table.insert(b, { "Muzzle", muzzleKey, 0, headY - 1, front - 0.5, 2.4, 1.6, 1 })
	table.insert(b, { "Nose", if kind == "Cat" then "pink" else "nose", 0, headY - 0.45, front - 1.05, 0.9, 0.6, 0.2 })
	eyes(b, 1.1, headY + 0.6, front, 0.75)
	-- уши
	if kind == "Cat" or kind == "Fox" then
		local earKey = if kind == "Fox" then "main" else "main"
		for _, side in { -1, 1 } do
			table.insert(b, { "Ear", earKey, side * 1.4, headY + headH / 2 + 0.45, headZ + 0.3, 1.5, 0.9, 0.7 })
			table.insert(b, { "EarTip", if kind == "Fox" then "nose" else "main", side * 1.4, headY + headH / 2 + 1.25, headZ + 0.3, 0.75, 0.7, 0.7 })
			table.insert(b, { "EarInner", "pink", side * 1.4, headY + headH / 2 + 0.45, headZ - 0.08, 0.7, 0.5, 0.1 })
		end
	elseif kind == "Dog" then
		for _, side in { -1, 1 } do
			table.insert(b, { "Ear", "dark", side * (headW / 2 + 0.4), headY - 0.2, headZ + 0.2, 0.8, 3, 1.6 })
		end
		table.insert(b, { "Tongue", "pink", 0, headY - 1.95, front - 0.75, 0.8, 0.6, 0.3 })
	else -- Bear
		for _, side in { -1, 1 } do
			table.insert(b, { "Ear", "main", side * 1.8, headY + headH / 2 + 0.5, headZ + 0.4, 1.3, 1, 0.8, "s" })
			table.insert(b, { "EarInner", "light", side * 1.8, headY + headH / 2 + 0.45, headZ - 0.05, 0.7, 0.6, 0.1 })
		end
		table.insert(b, { "Belly", "light", 0, center - 0.4, -bodyD / 2 - 0.1, 3, 2.6, 0.2 })
	end
	-- полоски у котика
	if kind == "Cat" then
		table.insert(b, { "Stripe", "dark", 0, center + 0.2, 0.2, bodyW + 0.1, bodyH - 0.6, 0.6 })
		table.insert(b, { "Stripe", "dark", 0, center + 0.2, 1.8, bodyW + 0.1, bodyH - 0.6, 0.6 })
		table.insert(b, { "Stripe", "dark", 0, headY + headH / 2 + 0.01, headZ, 0.6, 0.05, headD - 0.4 })
	end
	-- грудка лисички
	if kind == "Fox" then
		table.insert(b, { "Chest", "white", 0, center - 0.3, -bodyD / 2 - 0.05, 2.6, 2.6, 0.2 })
	end
	-- хвост
	local tailZ = bodyD / 2
	if kind == "Fox" then
		table.insert(b, { "Tail", "main", 0, center + 0.8, tailZ + 1.6, 2.2, 2.2, 3.2, "s" })
		table.insert(b, { "TailTip", "white", 0, center + 0.8, tailZ + 3.7, 2.3, 2.3, 1 })
	elseif kind == "Cat" then
		table.insert(b, { "Tail", "main", 0, center + 0.6, tailZ + 0.8, 0.8, 0.8, 1.6 })
		table.insert(b, { "Tail", "main", 0, center + 2.2, tailZ + 1.2, 0.8, 2.6, 0.8 })
		table.insert(b, { "TailTip", "dark", 0, center + 3.9, tailZ + 1.2, 0.85, 0.9, 0.85 })
	elseif kind == "Dog" then
		table.insert(b, { "Tail", "main", 0, center + 1.8, tailZ + 0.7, 0.8, 2.4, 0.8 })
	else
		table.insert(b, { "Tail", "main", 0, center + 0.6, tailZ + 0.4, 1.2, 1.2, 0.8 })
	end
	-- украшение по редкости: ошейник (редкий+), медалька (эпический+), корона (легендарный)
	if rarityIndex >= 2 then
		table.insert(b, { "Collar", "rarity", 0, headY - headH / 2 + 0.1, headZ + 0.6, headW - 0.6, 0.6, headD - 0.6, "n" })
	end
	if rarityIndex >= 3 then
		table.insert(b, { "Medal", "gold", 0, headY - headH / 2 - 0.4, front + 0.35, 0.8, 0.8, 0.25, "f" })
	end
	if rarityIndex >= 4 then
		table.insert(b, { "Crown", "gold", 0, headY + headH / 2 + 0.4, headZ + 0.3, 2, 0.8, 2, "fs" })
	end
	return b, colors, PET_UNIT, center
end

-- Транспорт (единица 0.4 стада). Персонаж стоит/сидит в точке (0, 0) — HumanoidRootPart над ней.
-- Детали "Wheel" и "Hub" становятся цилиндрами (ось X), колёса крутит клиент.
function BrickModels.Vehicle(id: string): ({ Brick }, { [string]: Color3 }, number)
	local b: { Brick } = {}
	local colors: { [string]: Color3 }
	if id == "Skateboard" then
		colors = {
			deck = Color3.fromRGB(40, 120, 220),
			trim = Color3.fromRGB(255, 150, 40),
			metal = Color3.fromRGB(170, 175, 185),
			wheel = Color3.fromRGB(240, 220, 90),
		}
		table.insert(b, { "Deck", "deck", 0, 1.15, 0, 4, 0.5, 10, "sp" })
		table.insert(b, { "Kick", "trim", 0, 1.35, -5.6, 4, 0.5, 1.2 })
		table.insert(b, { "Kick", "trim", 0, 1.35, 5.6, 4, 0.5, 1.2 })
		for _, x in { 2.1, -2.1 } do
			table.insert(b, { "Trim", "trim", x, 1.15, 0, 0.2, 0.5, 10 })
		end
		for _, z in { -3.6, 3.6 } do
			table.insert(b, { "Truck", "metal", 0, 0.75, z, 3.4, 0.3, 0.8 })
			for _, x in { 1.9, -1.9 } do
				table.insert(b, { "Wheel", "wheel", x, 0.6, z, 0.8, 1.2, 1.2 })
			end
		end
	elseif id == "Scooter" then
		colors = {
			deck = Color3.fromRGB(60, 60, 70),
			accent = Color3.fromRGB(110, 210, 120),
			metal = Color3.fromRGB(180, 185, 195),
			grip = Color3.fromRGB(40, 40, 45),
			wheel = Color3.fromRGB(235, 90, 160),
			light = Color3.fromRGB(255, 240, 170),
		}
		table.insert(b, { "Deck", "deck", 0, 1.2, 0.6, 3, 0.6, 8, "sp" })
		table.insert(b, { "Trim", "accent", 0, 1.2, 4.8, 3, 0.6, 0.6 })
		table.insert(b, { "Fender", "accent", 0, 1.55, 5.4, 1.2, 0.3, 1.8 })
		table.insert(b, { "Neck", "accent", 0, 1.5, -3.8, 1.2, 1, 1.2 })
		table.insert(b, { "Stem", "accent", 0, 4.8, -4.2, 0.7, 6.4, 0.7 })
		table.insert(b, { "Fork", "metal", 0, 1.1, -4.9, 0.9, 1.0, 0.5 })
		table.insert(b, { "Bar", "metal", 0, 8.1, -4.2, 5, 0.5, 0.5 })
		for _, x in { 2.7, -2.7 } do
			table.insert(b, { "Grip", "grip", x, 8.1, -4.2, 1, 0.7, 0.7 })
		end
		table.insert(b, { "Lamp", "light", 0, 6.6, -4.65, 0.8, 0.8, 0.3, "n" })
		table.insert(b, { "Wheel", "wheel", 0, 0.75, -5.3, 0.8, 1.5, 1.5 })
		table.insert(b, { "Wheel", "wheel", 0, 0.75, 5.0, 0.8, 1.5, 1.5 })
	else
		colors = {
			red = Color3.fromRGB(215, 50, 45),
			dark = Color3.fromRGB(50, 50, 58),
			metal = Color3.fromRGB(170, 175, 185),
			yellow = Color3.fromRGB(250, 200, 50),
			tyre = Color3.fromRGB(35, 35, 40),
			light = Color3.fromRGB(255, 240, 170),
		}
		table.insert(b, { "Body", "red", 0, 2.6, -2.5, 6, 1.6, 15, "p" })
		table.insert(b, { "Hood", "red", 0, 4.4, -7.2, 5, 2, 5.6, "s" })
		table.insert(b, { "Grille", "dark", 0, 4.2, -10.1, 4, 1.6, 0.3 })
		for _, x in { 1.6, -1.6 } do
			table.insert(b, { "Lamp", "light", x, 4.7, -10.3, 0.9, 0.9, 0.2, "n" })
		end
		table.insert(b, { "Pipe", "metal", 1.5, 6.6, -6.2, 0.6, 2.4, 0.6 })
		table.insert(b, { "PipeTop", "dark", 1.5, 7.9, -6.2, 0.8, 0.3, 0.8 })
		table.insert(b, { "Column", "dark", 0, 5.6, -4.6, 0.5, 2.6, 0.5 })
		table.insert(b, { "Steer", "dark", 0, 7.0, -4.2, 2.6, 0.3, 2.0 })
		table.insert(b, { "Seat", "dark", 0, 4.1, 1.4, 4, 1.4, 3 })
		table.insert(b, { "SeatBack", "dark", 0, 6.0, 3.3, 4, 2.6, 0.8 })
		table.insert(b, { "Hitch", "metal", 0, 2.2, 5.6, 1.2, 0.6, 1.6 })
		for _, x in { 3.9, -3.9 } do
			local hx = if x > 0 then 4.85 else -4.85
			table.insert(b, { "Wheel", "tyre", x, 2.6, 2.6, 1.6, 5.2, 5.2 })
			table.insert(b, { "Hub", "yellow", hx, 2.6, 2.6, 0.3, 2.2, 2.2 })
			table.insert(b, { "Fender", "red", x, 5.45, 2.6, 1.8, 0.4, 5.6, "s" })
			local fx = if x > 0 then 3.5 else -3.5
			local fhx = if x > 0 then 4.25 else -4.25
			table.insert(b, { "Wheel", "tyre", fx, 1.4, -8, 1.2, 2.8, 2.8 })
			table.insert(b, { "Hub", "yellow", fhx, 1.4, -8, 0.3, 1.3, 1.3 })
		end
	end
	return b, colors, 0.4
end

return BrickModels
