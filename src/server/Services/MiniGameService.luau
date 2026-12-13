--!strict
-- Мини-игра «Сбежавшие цыплята»: по участку разбегаются цыплята, их нужно поймать
-- (подойти и нажать E) за отведённое время. Каждый цыплёнок — монеты, за всех — бонус.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local GameData = require(ReplicatedStorage.Shared.GameData)
local Sounds = require(ReplicatedStorage.Shared.Sounds)

local MiniGameService = {}
local S: any = nil

local HALF = 40 -- цыплята бегают в квадрате ±HALF от центра участка

local function randomSpot(plotCF: CFrame): CFrame
	return plotCF * CFrame.new(math.random(-HALF, HALF), 0, math.random(-HALF + 10, HALF))
end

local function finish(session: any, round: any)
	if session.MiniGame ~= round then
		return
	end
	session.MiniGame = nil
	for _, chick in round.Chicks do
		if chick.Model.Parent then
			chick.Model:Destroy()
		end
	end
	local caught = round.Caught
	local bonus = caught >= Config.MiniGame.Chicks and Config.MiniGame.BonusAllCaught or 0
	if bonus > 0 then
		S.Farm.AddCoins(session, bonus, "Все цыплята пойманы")
	end
	session.Data.Stats.ChicksCaught += caught
	S.Players.Fx(session.Player, "MiniGameEnd", { Caught = caught, Total = Config.MiniGame.Chicks, Coins = caught * Config.MiniGame.CoinsPerChick + bonus })
	S.Players.MarkDirty(session)
	S.Players.SaveSoon(session)
end

function MiniGameService.Start(session: any): (boolean, string?)
	if not session.Plot then
		return false, "Нет участка"
	end
	if session.MiniGame then
		return false, "Цыплята уже разбежались — ловите!"
	end
	local cooldown = GameData.Seconds("MiniGameCooldown")
	local wait = (session.MiniGameReadyAt or 0) - os.time()
	if wait > 0 then
		return false, string.format("Цыплята ещё отдыхают. Снова через %s.", GameData.FormatTime(wait))
	end
	session.MiniGameReadyAt = os.time() + Config.MiniGame.Duration + cooldown

	local round = { Chicks = {}, Caught = 0, EndsAt = os.time() + Config.MiniGame.Duration }
	session.MiniGame = round
	local plotCF = session.Plot.CFrame
	local folder = session.Plot.Model:FindFirstChild("RunawayChicks") or Instance.new("Folder")
	folder.Name = "RunawayChicks"
	folder.Parent = session.Plot.Model
	for i = 1, Config.MiniGame.Chicks do
		local cf = randomSpot(plotCF)
		local model = S.Models.BuildChicken(cf, "Chick", {})
		model.Name = "RunawayChick"
		local body = model.PrimaryPart :: BasePart
		local prompt = Instance.new("ProximityPrompt")
		prompt.Name = "CatchPrompt"
		prompt.ActionText = "Поймать цыплёнка"
		prompt.ObjectText = "Сбежавший цыплёнок"
		prompt.HoldDuration = 0
		prompt.MaxActivationDistance = 9
		prompt.RequiresLineOfSight = false
		prompt:SetAttribute("Kind", "CatchChick")
		prompt:SetAttribute("OwnerUserId", session.UserId)
		prompt.Parent = body
		model.Parent = folder
		table.insert(round.Chicks, { Model = model, Pos = cf, Target = randomSpot(plotCF), Index = i })
	end
	S.Players.Fx(session.Player, "MiniGameStart", { EndsAt = round.EndsAt, Total = Config.MiniGame.Chicks })

	-- Цыплята бегают по участку.
	task.spawn(function()
		local step = 0.2
		while session.MiniGame == round and os.time() < round.EndsAt do
			for _, chick in round.Chicks do
				if chick.Model.Parent then
					local from = chick.Pos.Position
					local to = chick.Target.Position
					local delta = Vector3.new(to.X - from.X, 0, to.Z - from.Z)
					if delta.Magnitude < 1.5 then
						chick.Target = randomSpot(plotCF)
					else
						local move = delta.Unit * math.min(delta.Magnitude, Config.MiniGame.Speed * step)
						local pos = from + move
						chick.Pos = CFrame.lookAt(pos, pos + delta.Unit)
						chick.Model:PivotTo(chick.Pos)
						chick.Model:SetAttribute("HomeCFrame", chick.Pos)
					end
				end
			end
			task.wait(step)
		end
		finish(session, round)
	end)
	return true, string.format("Цыплята разбежались! Поймайте %d за %d секунд.", Config.MiniGame.Chicks, Config.MiniGame.Duration)
end

function MiniGameService.Catch(session: any, prompt: ProximityPrompt)
	local round = session.MiniGame
	if not round or prompt:GetAttribute("OwnerUserId") ~= session.UserId then
		S.Players.Notify(session.Player, "Это цыплята другого игрока", "info")
		return
	end
	for _, chick in round.Chicks do
		if chick.Model.Parent and prompt:IsDescendantOf(chick.Model) then
			Sounds.Play("Cluck", 0.7, chick.Model.PrimaryPart, 1.4)
			chick.Model:Destroy()
			round.Caught += 1
			S.Farm.AddCoins(session, Config.MiniGame.CoinsPerChick, nil)
			S.Rewards.Track(session, "Catch", 1)
			S.Players.Fx(session.Player, "ChickCaught", { Caught = round.Caught, Total = Config.MiniGame.Chicks })
			if round.Caught >= Config.MiniGame.Chicks then
				finish(session, round)
			end
			return
		end
	end
end

function MiniGameService.Cleanup(session: any)
	local round = session.MiniGame
	if round then
		session.MiniGame = nil
		for _, chick in round.Chicks do
			chick.Model:Destroy()
		end
	end
end

function MiniGameService.Snapshot(session: any): any
	return {
		Running = session.MiniGame ~= nil,
		EndsAt = session.MiniGame and session.MiniGame.EndsAt or 0,
		ReadyAt = session.MiniGameReadyAt or 0,
	}
end

function MiniGameService.Init(services: any)
	S = services
	S.Players.RegisterAction("StartMiniGame", function(session): ...any
		return MiniGameService.Start(session)
	end)
	S.Players.RegisterPrompt("MiniGame", true, function(session)
		local ok, msg = MiniGameService.Start(session)
		if msg then
			S.Players.Notify(session.Player, msg, if ok then "gold" else "warn")
		end
	end)
	S.Players.RegisterPrompt("CatchChick", false, function(session, prompt)
		MiniGameService.Catch(session, prompt)
	end)
end

return MiniGameService
