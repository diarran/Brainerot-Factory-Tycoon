-- FactoryService : la boucle de jeu de base.
--
--   1. le joueur arrive -> il reçoit une parcelle et son usine (sauvegarde) est reconstruite
--   2. ses générateurs fabriquent des Brainrots (un toutes les quelques secondes)
--      - sans Convoyeur : le Brainrot attend à la sortie du générateur, le joueur appuie sur E pour le récupérer
--      - avec Convoyeur : il part tout seul sur le tapis, traverse le Fusionneur et le Stockage s'ils sont achetés,
--        puis descend et marche jusqu'à sa place dans l'atelier
--   3. dans l'atelier, chaque Brainrot rapporte des BrainCoins chaque seconde
--   4. les BrainCoins achètent les machines des rangs suivants (boutons au sol ou boutique)
--   5. atelier plein ? on vend un Brainrot (E dessus, ou depuis « Mes Brainrots »)
--   6. Fusionneur (rang 4) : 2 ou 3 Brainrots deviennent une nouvelle créature (+ Instabilité)
--   7. Chambre de mutation (rang 6) : un Brainrot instable à 100 % mute (ERROR / NULL / 404, revenu x2)
--   8. rangs 7 à 10 : Réacteur (revenus), Laboratoire (chance), Générateur quantique (vitesse), Reality Core
--   9. Rebirth « New Reality » au portail du hub (Reality Core requis) : usine remise à zéro, Brain Cells gagnées
--  10. tableau d'améliorations de la parcelle : Joueur (BrainCoins) et Brainrots (Brain Cells), définitives
--  11. Brainropedia : chaque nouvelle combinaison = une fiche ; les paliers se réclament (Brain Cells + revenus définitifs)
--  12. gamepasses (MonetizationService) : x2 Revenus, VIP, Lucky, +2 Places (Economy) et Auto Fusion (ici)
--
-- Toutes les règles de calcul sont dans Shared/Systems/Economy et Shared/Config.

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Catalog = require(Shared.Brainrot.Catalog)
local Generator = require(Shared.Brainrot.BrainrotGenerator)
local Builder = require(Shared.Brainrot.BrainrotBuilder)
local Machines = require(Shared.Config.Machines)
local GameConfig = require(Shared.Config.GameConfig)
local Economy = require(Shared.Systems.Economy)
local Codex = require(Shared.Systems.Codex)
local Fusion = require(Shared.Systems.Fusion)
local Mutation = require(Shared.Systems.Mutation)
local Rebirth = require(Shared.Systems.Rebirth)
local Upgrades = require(Shared.Config.Upgrades)
local template = require(Shared.Data.ProfileTemplate)
local Format = require(Shared.Util.Format)

local Services = script.Parent
local DataService = require(Services.DataService)
local PlotService = require(Services.PlotService)
local WorldService = require(Services.WorldService)
local Remotes = require(Services.Remotes)

local FactoryService = {}

local GENERATOR_TAG = "BrainrotGenerator"
local WORKER_TAG = "WorkingBrainrot"
local TRAVEL_SPEED = 14 -- studs / seconde
local CONVEYOR_END_X = -11.5 -- bout du 2e convoyeur (coordonnée locale de la parcelle)

type GenState = {
	id: string,
	model: Model,
	prompt: ProximityPrompt?,
	cycleEnd: number,
	waiting: any?, -- Brainrot prêt, pas encore parti à l'atelier
	readyAt: number,
	waitingModel: Model?,
}

type PlayerState = {
	player: Player,
	profile: any,
	plot: PlotService.PlotInfo,
	gens: { [string]: GenState },
	models: { [string]: Model }, -- id de Brainrot -> modèle dans l'atelier
	slotOf: { [string]: number },
	slotUsed: { [number]: string },
	leaderstats: Folder,
	connections: { RBXScriptConnection },
	lastRequest: number,
	busy: boolean, -- une fusion / mutation est en cours (animation)
	machinePrompts: { [string]: ProximityPrompt },
	announcedRewards: { [string]: boolean }, -- paliers Brainropedia déjà annoncés (pour ne pas répéter le message)
	autoFusionWarned: boolean?, -- Auto Fusion : message « pas assez de BrainCoins » déjà montré
}

local states: { [Player]: PlayerState } = {}
local portalModel: Model? = nil -- portail « New Reality » du hub (modèle Blender Struct_RebirthPortal)
local setupMachinePrompts: (PlayerState) -> () -- défini plus bas (Fusionneur, Chambre de mutation)
local machineBurst: (PlayerState, string, Color3, number) -> () -- défini plus bas (éclair sur une machine)
local buildFactory: (PlayerState) -> () -- défini plus bas (arrivée du joueur et Rebirth)
local sendHome: (PlayerState) -> () -- défini plus bas (téléporte le joueur à l'entrée de sa parcelle)

---------------------------------------------------------------------------
-- Outils
---------------------------------------------------------------------------
local function now(): number
	return workspace:GetServerTimeNow()
end

local function notify(player: Player, text: string, kind: string?)
	Remotes.Notify:FireClient(player, text, kind or "info")
end

local function incomeOf(b): number
	return b.BrainCoinPerSecond or 0
end

local function plotCF(state: PlayerState, x: number, y: number, z: number): CFrame
	return state.plot.model.WorldPivot * CFrame.new(x, y, z)
end

local function snapshot(state: PlayerState)
	local p = state.profile
	local list = table.create(#p.Brainrots)
	for _, b in p.Brainrots do
		table.insert(list, {
			Id = b.Id,
			Name = b.Name,
			Rarity = b.Rarity,
			Level = b.Level,
			MutationLevel = b.MutationLevel,
			Mutation = b.Mutation,
			Instability = b.Instability,
			BrainCoinPerSecond = b.BrainCoinPerSecond,
			SellPrice = Economy.sellPrice(b.BrainCoinPerSecond),
		})
	end
	return {
		BrainCoins = p.BrainCoins,
		Income = Economy.incomePerSecond(p, incomeOf),
		BrainCells = p.BrainCells,
		Rebirths = p.Rebirths,
		Machines = p.Machines,
		Brainrots = list,
		Slots = Economy.slotCount(p),
		CodexCount = Codex.count(p),
		CodexTotal = Codex.total(),
		CodexMutated = Codex.mutatedCount(p),
		CodexRewards = p.CodexRewards,
		CodexClaimable = #Codex.claimable(p),
		CodexBonus = Codex.incomeMultiplier(p),
		Generated = p.Stats.Generated,
		Fusions = p.Stats.Fusions,
		Mutations = p.Stats.Mutations,
		Busy = state.busy,
		Upgrades = p.Upgrades,
		RealityCoins = p.Stats.RealityCoins,
		RebirthPreview = Rebirth.preview(p),
		CanRebirth = (Rebirth.canRebirth(p)),
		Interval = Economy.generatorInterval(p),
		GamePasses = p.GamePasses,
		AutoFusionOn = p.Settings.AutoFusion,
	}
end

local function pushState(state: PlayerState)
	Remotes.State:FireClient(state.player, snapshot(state))
	local ls = state.leaderstats
	;(ls:FindFirstChild("BrainCoins") :: NumberValue).Value = math.floor(state.profile.BrainCoins)
	;(ls:FindFirstChild("Codex") :: IntValue).Value = Codex.count(state.profile)
	;(ls:FindFirstChild("Rebirths") :: IntValue).Value = state.profile.Rebirths
end

-- Vitesse de course et saut du personnage (améliorations « Joueur »)
local function applyCharacterStats(state: PlayerState)
	local character = state.player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if humanoid then
		humanoid.WalkSpeed = Upgrades.walkSpeed(state.profile)
		humanoid.UseJumpPower = false
		humanoid.JumpHeight = Upgrades.jumpHeight(state.profile)
	end
end

-- Nouveau palier de la Brainropedia atteint ? On le dit une seule fois (il se réclame dans la fenêtre Codex)
local function announceCodexRewards(state: PlayerState)
	for _, tier in Codex.claimable(state.profile) do
		if not state.announcedRewards[tier.id] then
			state.announcedRewards[tier.id] = true
			local what = if tier.kind == "Mutees" then "fiches mutées" else "fiches"
			notify(state.player, `🎁 Brainropedia : {tier.goal} {what} ! Réclame ta récompense dans 📖 Codex`, "codex")
		end
	end
end

-- Animation d'apparition « pop » d'un modèle
local function popIn(model: Model, target: number?)
	local scale = Instance.new("NumberValue")
	scale.Value = 0.05
	model:ScaleTo(0.05)
	scale.Changed:Connect(function(v)
		if model.Parent then
			model:ScaleTo(math.max(v, 0.01))
		end
	end)
	local tween = TweenService:Create(scale, TweenInfo.new(0.45, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Value = target or 1 })
	tween.Completed:Connect(function()
		scale:Destroy()
	end)
	tween:Play()
end

-- Déplace un modèle le long d'une liste de points (petits sauts), puis appelle done
local function travel(model: Model, points: { CFrame }, hop: boolean, done: () -> ())
	local lengths, total = {}, 0
	for i = 2, #points do
		local d = (points[i].Position - points[i - 1].Position).Magnitude
		lengths[i] = d
		total += d
	end
	if total < 0.1 then
		model:PivotTo(points[#points])
		done()
		return
	end
	local alpha = Instance.new("NumberValue")
	alpha.Changed:Connect(function(a)
		if not model.Parent then
			return
		end
		local dist = a * total
		for i = 2, #points do
			if dist <= lengths[i] or i == #points then
				local t = math.clamp(dist / lengths[i], 0, 1)
				local cf = points[i - 1]:Lerp(points[i], t)
				if hop and i == #points then
					cf += Vector3.new(0, math.sin(t * math.pi) * 3, 0)
				end
				model:PivotTo(cf)
				return
			end
			dist -= lengths[i]
		end
	end)
	local tween = TweenService:Create(alpha, TweenInfo.new(total / TRAVEL_SPEED, Enum.EasingStyle.Linear), { Value = 1 })
	tween.Completed:Connect(function()
		alpha:Destroy()
		if model.Parent then
			model:PivotTo(points[#points])
		end
		done()
	end)
	tween:Play()
end

---------------------------------------------------------------------------
-- Trajets dans la parcelle : le tapis traverse les machines achetées, puis le Brainrot
-- descend et marche jusqu'à sa place en contournant les machines et les boutons d'achat.
-- Toutes les positions sont en coordonnées locales de la parcelle (comme InternetWorldLayout.json).
---------------------------------------------------------------------------
local BELT_Y = 2.6 -- dessus du tapis
local GROUND_Y = 0.4 -- sol de la parcelle
local LINE_Z = 16 -- ligne de production : Générateur -> tapis -> Fusionneur -> tapis -> Stockage
local LANE_Z = 22.5 -- allée devant la ligne de production
local WORKSHOP_LANE_Z = 32.4 -- allée devant l'atelier
local HOP_X = -19.5 -- endroit où l'on saute par-dessus le tapis (Brainrots qui sortent de la Chambre de mutation)
local CROSS_X = { -25, -14, -2, 10, 22, 34 } -- passages entre les boutons d'achat (z = 27)
local BELT_SPEED = 9 -- studs / seconde sur le tapis
local WALK_SPEED = 8 -- studs / seconde à pied

type Step = {
	cf: CFrame, -- où aller
	speed: number?,
	hop: number?, -- hauteur d'un saut pendant ce trajet
	waddle: boolean?, -- petits pas qui se dandinent
	-- à l'arrivée : action qui met le trajet en pause ; resume(nouveauDépart?) le relance
	after: ((resume: (CFrame?) -> ()) -> ())?,
}

-- Fait suivre au modèle une suite d'étapes, image par image, puis appelle done
local function move(model: Model, steps: { Step }, done: () -> ())
	if #steps == 0 then
		done()
		return
	end
	local index = 1
	local from = model:GetPivot()
	local progress = 0
	local paused = false
	local conn: RBXScriptConnection
	conn = RunService.Heartbeat:Connect(function(dt)
		if not model.Parent then
			conn:Disconnect()
			return
		end
		if paused then
			return
		end
		local step = steps[index]
		local dist = (step.cf.Position - from.Position).Magnitude
		local duration = math.max(dist / (step.speed or WALK_SPEED), 0.12)
		progress = math.min(progress + dt / duration, 1)
		local t = progress
		local pos = from.Position:Lerp(step.cf.Position, t)
		local rot = from.Rotation:Lerp(step.cf.Rotation, math.min(1, t * 5))
		if step.hop then
			pos += Vector3.new(0, math.sin(t * math.pi) * step.hop, 0)
		end
		if step.waddle then
			local walked = t * dist
			pos += Vector3.new(0, math.abs(math.sin(walked * 1.7)) * 0.4, 0)
			rot *= CFrame.Angles(0, 0, math.sin(walked * 1.7) * 0.12)
		end
		model:PivotTo(CFrame.new(pos) * rot)
		if progress >= 1 then
			model:PivotTo(step.cf)
			from = step.cf
			progress = 0
			index += 1
			local finished = index > #steps
			if step.after then
				paused = true
				step.after(function(newFrom: CFrame?)
					if newFrom then
						from = newFrom
						if model.Parent then
							model:PivotTo(newFrom)
						end
					end
					paused = false
					if finished then
						conn:Disconnect()
						done()
					end
				end)
			elseif finished then
				conn:Disconnect()
				done()
			end
		end
	end)
end

local function tweenScale(model: Model, from: number, to: number, seconds: number, done: (() -> ())?)
	local scale = Instance.new("NumberValue")
	scale.Value = from
	scale.Changed:Connect(function(v)
		if model.Parent then
			model:ScaleTo(math.max(v, 0.01))
		end
	end)
	local style = if to < from then Enum.EasingDirection.In else Enum.EasingDirection.Out
	local tween = TweenService:Create(scale, TweenInfo.new(seconds, Enum.EasingStyle.Back, style), { Value = to })
	tween.Completed:Connect(function()
		scale:Destroy()
		if done then
			done()
		end
	end)
	tween:Play()
end

local function toLocal(state: PlayerState, pos: Vector3): Vector3
	return state.plot.model.WorldPivot:PointToObjectSpace(pos)
end

-- Orientation d'un Brainrot qui regarde vers la direction (dx, dz) de la parcelle.
-- Les places de l'atelier regardent vers l'entrée (+Z) : elles servent de référence.
local function facing(state: PlayerState, dx: number, dz: number): CFrame
	local plotRot = state.plot.model.WorldPivot.Rotation
	local ref = state.plot.slots[1]
	local fix = if ref then plotRot:Inverse() * ref.Rotation else CFrame.Angles(0, math.pi, 0)
	if math.abs(dx) + math.abs(dz) < 1e-3 then
		dx, dz = 0, 1
	end
	return plotRot * CFrame.Angles(0, math.atan2(dx, dz), 0) * fix
end

-- Position locale (x, y, z) -> CFrame monde, tourné vers la direction donnée
local function spot(state: PlayerState, x: number, y: number, z: number, dx: number, dz: number): CFrame
	return CFrame.new(plotCF(state, x, y, z).Position) * facing(state, dx, dz)
end

-- Étapes à pied depuis une position locale jusqu'à une place de l'atelier
local function walkSteps(state: PlayerState, fromL: Vector3, slot: number): { Step }
	local target = state.plot.slots[slot]
	local steps: { Step } = {}
	if not target then
		return steps
	end
	local tL = toLocal(state, target.Position)
	local cx, cz = fromL.X, fromL.Z
	local function go(x: number, z: number)
		local dx, dz = x - cx, z - cz
		if math.abs(dx) + math.abs(dz) < 0.3 then
			return
		end
		table.insert(steps, { cf = spot(state, x, GROUND_Y, z, dx, dz), waddle = true })
		cx, cz = x, z
	end
	if cz < LINE_Z - 4 then
		-- derrière la ligne de production : on va jusqu'au tapis et on saute par-dessus
		go(HOP_X, cz)
		go(HOP_X, LINE_Z - 5)
		table.insert(steps, { cf = spot(state, HOP_X, GROUND_Y, LANE_Z, 0, 1), hop = 5, speed = 11 })
		cz = LANE_Z
	elseif cz < WORKSHOP_LANE_Z - 7 then
		go(cx, LANE_Z)
	end
	if cz < WORKSHOP_LANE_Z - 7 then
		-- passe entre les boutons d'achat, par le passage le plus proche de sa place
		local best = CROSS_X[1]
		for _, x in CROSS_X do
			if math.abs(x - tL.X) < math.abs(best - tL.X) then
				best = x
			end
		end
		go(best, LANE_Z)
		go(best, WORKSHOP_LANE_Z)
	else
		go(cx, WORKSHOP_LANE_Z)
	end
	go(tL.X, WORKSHOP_LANE_Z)
	table.insert(steps, { cf = target, waddle = true })
	return steps
end

-- Avale le Brainrot dans une machine du tapis et le fait ressortir de l'autre côté
local function passThrough(model: Model, exitCF: CFrame, glow: (() -> ())?): (resume: (CFrame?) -> ()) -> ()
	return function(resume)
		local size = 1
		tweenScale(model, size, 0.05, 0.25, function()
			if glow then
				glow()
			end
			task.delay(0.55, function()
				if not model.Parent then
					return
				end
				model:PivotTo(exitCF)
				tweenScale(model, 0.05, size, 0.3, function()
					resume(exitCF)
				end)
			end)
		end)
	end
end

---------------------------------------------------------------------------
-- Atelier
---------------------------------------------------------------------------
local function freeSlot(state: PlayerState): number?
	local count = math.min(Economy.slotCount(state.profile), #state.plot.slots)
	for i = 1, count do
		if not state.slotUsed[i] then
			return i
		end
	end
	return nil
end

local function attachSellPrompt(state: PlayerState, b, model: Model)
	local root = model.PrimaryPart
	if not root then
		return
	end
	local prompt = Instance.new("ProximityPrompt")
	prompt.Name = "SellPrompt"
	prompt.ActionText = "Vendre"
	prompt.ObjectText = `+{Format.short(Economy.sellPrice(b.BrainCoinPerSecond))} BrainCoins`
	prompt.HoldDuration = 0.6
	prompt.MaxActivationDistance = 8
	prompt.RequiresLineOfSight = false
	prompt.UIOffset = Vector2.new(0, 40)
	prompt.Parent = root
	prompt.Triggered:Connect(function(who)
		if who == state.player then
			FactoryService.sell(state, b.Id)
		end
	end)
end

local function markWorking(state: PlayerState, b, model: Model)
	model:SetAttribute("OwnerUserId", state.player.UserId)
	model:SetAttribute("Income", b.BrainCoinPerSecond)
	model:SetAttribute("HomeCFrame", model:GetPivot())
	CollectionService:AddTag(model, WORKER_TAG)
	attachSellPrompt(state, b, model)
end

-- Pose un Brainrot directement dans un emplacement (chargement de la sauvegarde)
local function placeInSlot(state: PlayerState, b, slot: number)
	local model = Builder.build(b, state.plot.slots[slot])
	model.Name = "Brainrot_" .. b.Id
	model.Parent = state.plot.model
	state.models[b.Id] = model
	state.slotOf[b.Id] = slot
	state.slotUsed[slot] = b.Id
	markWorking(state, b, model)
end

---------------------------------------------------------------------------
-- Générateurs
---------------------------------------------------------------------------
local function genStatus(state: PlayerState, gen: GenState)
	local status
	if gen.waiting then
		status = if freeSlot(state) then "ready" else "full"
	else
		status = "working"
	end
	gen.model:SetAttribute("Status", status)
	gen.model:SetAttribute("CycleEnd", gen.cycleEnd)
	gen.model:SetAttribute("CycleLength", Economy.generatorInterval(state.profile))
	if gen.prompt then
		gen.prompt.Enabled = status == "ready" and not state.profile.Machines.Conveyor
	end
end

-- Où attend le Brainrot fabriqué : à la sortie (côté +X) du générateur, sur le tapis s'il existe
local function waitingCF(state: PlayerState, gen: GenState): CFrame
	local onBelt = gen.id == "Generator" and state.profile.Machines.Conveyor
	-- tourné vers l'entrée de la parcelle (les Brainrots regardent vers -Z, d'où le demi-tour)
	return gen.model.WorldPivot * CFrame.new(6.5, if onBelt then 2.2 else 0, 0) * CFrame.Angles(0, math.pi, 0)
end

local function produce(state: PlayerState, gen: GenState)
	local p = state.profile
	local b = Generator.generate({ luck = Economy.luck(p), world = p.World })
	p.Stats.Generated += 1
	gen.waiting = b
	local model = Builder.build(b, waitingCF(state, gen))
	model.Name = "Waiting_" .. b.Id
	model.Parent = state.plot.model
	gen.waitingModel = model
	gen.readyAt = now()
	popIn(model, 0.75)

	local isNew = Codex.record(p, b)
	local rarity = Catalog.get("Rarity", b.Rarity)
	local rank = Catalog.rarityRank(b.Rarity)
	if rank >= 4 then
		notify(state.player, `WOW ! Brainrot {rarity and rarity.name or b.Rarity} : {b.Name} !`, "rare")
	elseif isNew and Codex.count(p) > 1 then
		notify(state.player, `Nouvelle fiche Brainropedia : {b.Name}`, "codex")
	end
	if isNew then
		announceCodexRewards(state)
	end
	if p.Stats.Generated == 1 then
		notify(state.player, "Ton premier Brainrot est prêt ! Va au générateur et appuie sur E pour le récupérer.", "tip")
	end
end

-- Envoie le Brainrot en attente vers un emplacement libre de l'atelier
local function deliver(state: PlayerState, gen: GenState): boolean
	local b = gen.waiting
	local model = gen.waitingModel
	if not b or not model then
		return false
	end
	local slot = freeSlot(state)
	if not slot then
		return false
	end
	gen.waiting = nil
	gen.waitingModel = nil
	state.slotUsed[slot] = b.Id
	state.slotOf[b.Id] = slot
	table.insert(state.profile.Brainrots, b)
	state.models[b.Id] = model
	model.Name = "Brainrot_" .. b.Id
	gen.cycleEnd = now() + Economy.generatorInterval(state.profile)

	model:ScaleTo(1)
	local m = state.profile.Machines
	local steps: { Step } = {}
	local exitL: Vector3
	if gen.id == "Generator" and m.Conveyor then
		-- le tapis : il traverse chaque machine achetée de la ligne de production
		local function belt(x: number)
			table.insert(steps, { cf = spot(state, x, BELT_Y, LINE_Z, 1, 0), speed = BELT_SPEED })
		end
		if m.Fuser then
			belt(-11)
			steps[#steps].after = passThrough(model, spot(state, -2.5, BELT_Y, LINE_Z, 1, 0), function()
				machineBurst(state, "Fuser", Color3.fromHex("#ff3fb4"), 0.8)
			end)
			if m.Storage then
				belt(14.5)
				local out = spot(state, 21.5, GROUND_Y, LANE_Z, 0, 1)
				steps[#steps].after = passThrough(model, out, function()
					machineBurst(state, "Storage", Color3.fromHex("#ffd23f"), 0.8)
				end)
				exitL = Vector3.new(21.5, GROUND_Y, LANE_Z)
			else
				belt(4.5)
				table.insert(steps, { cf = spot(state, 4.5, GROUND_Y, LANE_Z, 0, 1), hop = 2.5, speed = WALK_SPEED })
				exitL = Vector3.new(4.5, GROUND_Y, LANE_Z)
			end
		else
			belt(CONVEYOR_END_X - 1)
			table.insert(steps, { cf = spot(state, CONVEYOR_END_X - 1, GROUND_Y, LANE_Z, 0, 1), hop = 2.5, speed = WALK_SPEED })
			exitL = Vector3.new(CONVEYOR_END_X - 1, GROUND_Y, LANE_Z)
		end
	else
		exitL = toLocal(state, model:GetPivot().Position)
	end
	for _, step in walkSteps(state, exitL, slot) do
		table.insert(steps, step)
	end
	move(model, steps, function()
		if states[state.player] == state and state.models[b.Id] == model then
			markWorking(state, b, model)
		end
	end)

	if state.profile.Stats.Generated == 1 then
		notify(state.player, "Bravo ! Ton Brainrot travaille et te rapporte des BrainCoins. Achète le Convoyeur sur le bouton vert !", "tip")
	end
	pushState(state)
	genStatus(state, gen)
	return true
end

local function setupGenerator(state: PlayerState, id: string)
	if state.gens[id] then
		return
	end
	local model = (state.plot.machines[id] or {})[1]
	if not model then
		return
	end
	local gen: GenState = {
		id = id,
		model = model,
		prompt = nil,
		cycleEnd = now() + Economy.generatorInterval(state.profile),
		waiting = nil,
		waitingModel = nil,
		readyAt = 0,
	}
	if id == "Generator" and GameConfig.FirstBrainrotInstant and state.profile.Stats.Generated == 0 then
		gen.cycleEnd = now()
	end
	local anchor = PlotService.mainPart(model)
	if anchor then
		local prompt = Instance.new("ProximityPrompt")
		prompt.Name = "CollectPrompt"
		prompt.ActionText = "Récupérer le Brainrot"
		prompt.ObjectText = "Générateur"
		prompt.HoldDuration = 0
		prompt.MaxActivationDistance = 14
		prompt.RequiresLineOfSight = false
		prompt.Enabled = false
		prompt.Parent = anchor
		prompt.Triggered:Connect(function(who)
			if who == state.player then
				FactoryService.collect(state, id)
			end
		end)
		gen.prompt = prompt
	end
	model:SetAttribute("OwnerUserId", state.player.UserId)
	CollectionService:AddTag(model, GENERATOR_TAG)
	state.gens[id] = gen
	genStatus(state, gen)
end

local function teardownGenerator(gen: GenState)
	if gen.prompt then
		gen.prompt:Destroy()
	end
	if gen.waitingModel then
		gen.waitingModel:Destroy()
	end
	CollectionService:RemoveTag(gen.model, GENERATOR_TAG)
	for _, attr in { "OwnerUserId", "Status", "CycleEnd", "CycleLength" } do
		gen.model:SetAttribute(attr, nil)
	end
end

---------------------------------------------------------------------------
-- Boutons d'achat (modèles Blender BuyPad_*)
---------------------------------------------------------------------------
local function padLabel(pad: Model): TextLabel
	local existing = pad:FindFirstChild("PadLabel", true)
	if existing then
		return existing :: TextLabel
	end
	local anchor = PlotService.mainPart(pad)
	local holder = Instance.new("Attachment")
	holder.Name = "PadLabelHolder"
	holder.WorldCFrame = pad.WorldPivot * CFrame.new(0, 6.2, 0)
	holder.Parent = anchor
	local gui = Instance.new("BillboardGui")
	gui.Size = UDim2.fromScale(7, 2.2)
	gui.LightInfluence = 0
	gui.MaxDistance = 80
	gui.Adornee = holder
	gui.Parent = holder
	local label = Instance.new("TextLabel")
	label.Name = "PadLabel"
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundTransparency = 1
	label.Font = Enum.Font.FredokaOne
	label.TextScaled = true
	label.TextColor3 = Color3.new(1, 1, 1)
	label.TextStrokeTransparency = 0
	label.RichText = true
	label.Parent = gui
	return label
end

local function refreshPads(state: PlayerState)
	local p = state.profile
	local nextRank = Economy.highestRank(p) + 1
	for _, m in Machines.List do
		local pad = state.plot.pads[m.id]
		if pad then
			local visible = not p.Machines[m.id] and m.rank <= nextRank
			PlotService.setPadVisible(state.plot, m.id, visible)
			if visible then
				local label = padLabel(pad)
				if m.available then
					label.Text = `{m.name}\n<font color="#ffe14d">{Format.short(m.cost)} BrainCoins</font>`
				else
					label.Text = `{m.name}\n<font color="#ff8fd6">Bientôt !</font>`
				end
			end
		end
	end
end

local function setupPads(state: PlayerState)
	for id, pad in state.plot.pads do
		local glow = pad:FindFirstChild("GLOW_Pad", true) :: BasePart?
		local touchPart = glow or PlotService.mainPart(pad)
		if touchPart then
			touchPart.CanTouch = true
			local debounce = false
			table.insert(state.connections, touchPart.Touched:Connect(function(hit)
				if debounce or pad.Parent ~= state.plot.model then
					return
				end
				local character = state.player.Character
				if not character or not hit:IsDescendantOf(character) then
					return
				end
				debounce = true
				FactoryService.buy(state, id)
				task.delay(2, function()
					debounce = false
				end)
			end))
		end
	end
	refreshPads(state)
end

---------------------------------------------------------------------------
-- Fusionneur et Chambre de mutation : appuyer sur E ouvre la fenêtre correspondante
---------------------------------------------------------------------------
local MACHINE_MENUS = {
	Fuser = { menu = "Fusion", action = "Fusionner", object = "Fusionneur" },
	MutationChamber = { menu = "Mutation", action = "Faire muter", object = "Chambre de mutation" },
}

local function machineModel(state: PlayerState, id: string): Model?
	local list = state.plot.machines[id]
	return list and list[1] or nil
end

setupMachinePrompts = function(state: PlayerState)
	for id, info in MACHINE_MENUS do
		if state.profile.Machines[id] and not state.machinePrompts[id] then
			local model = machineModel(state, id)
			local anchor = model and PlotService.mainPart(model)
			if anchor then
				local prompt = Instance.new("ProximityPrompt")
				prompt.Name = "MenuPrompt"
				prompt.ActionText = info.action
				prompt.ObjectText = info.object
				prompt.HoldDuration = 0
				prompt.MaxActivationDistance = 16
				prompt.RequiresLineOfSight = false
				prompt.Parent = anchor
				prompt.Triggered:Connect(function(who)
					if who == state.player then
						Remotes.OpenMenu:FireClient(state.player, info.menu)
					end
				end)
				state.machinePrompts[id] = prompt
			end
		end
	end
end

-- Point d'entrée au-dessus d'une machine (là où les Brainrots plongent / ressortent)
local function machineTop(state: PlayerState, id: string, height: number): CFrame
	local model = machineModel(state, id)
	local base = if model then model.WorldPivot else plotCF(state, 0, 0, 0)
	return CFrame.new(base.Position + Vector3.new(0, height, 0)) * base.Rotation * CFrame.Angles(0, math.pi, 0)
end

-- Éclair de lumière + particules sur une machine pendant une fusion / mutation
machineBurst = function(state: PlayerState, id: string, color: Color3, seconds: number)
	local model = machineModel(state, id)
	local anchor = model and PlotService.mainPart(model)
	if not anchor then
		return
	end
	local light = Instance.new("PointLight")
	light.Color = color
	light.Range = 22
	light.Brightness = 0
	light.Parent = anchor
	local emitter = Instance.new("ParticleEmitter")
	emitter.Color = ColorSequence.new(color, Color3.new(1, 1, 1))
	emitter.LightEmission = 1
	emitter.Rate = 60
	emitter.Lifetime = NumberRange.new(0.4, 0.9)
	emitter.Speed = NumberRange.new(6, 14)
	emitter.SpreadAngle = Vector2.new(180, 180)
	emitter.Size = NumberSequence.new(0.6, 0)
	emitter.Parent = anchor
	TweenService:Create(light, TweenInfo.new(seconds / 2, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, 0, true), { Brightness = 8 }):Play()
	task.delay(seconds, function()
		emitter.Enabled = false
		task.wait(1)
		light:Destroy()
		emitter:Destroy()
	end)
end

-- Retire un Brainrot de l'atelier (données + place), et renvoie son modèle
local function takeOut(state: PlayerState, brainrotId: string): (any, Model?)
	local p = state.profile
	for i, b in p.Brainrots do
		if b.Id == brainrotId then
			table.remove(p.Brainrots, i)
			local slot = state.slotOf[b.Id]
			if slot then
				state.slotUsed[slot] = nil
			end
			state.slotOf[b.Id] = nil
			local model = state.models[b.Id]
			state.models[b.Id] = nil
			return b, model
		end
	end
	return nil, nil
end

-- Le modèle arrête de travailler (plus de dandinement ni de bouton Vendre) avant de partir en machine
local function stopWorking(model: Model)
	CollectionService:RemoveTag(model, WORKER_TAG)
	local prompt = model:FindFirstChild("SellPrompt", true)
	if prompt then
		prompt:Destroy()
	end
end

-- Plonge dans la machine en rétrécissant, puis disparaît
local function dive(model: Model, target: CFrame)
	stopWorking(model)
	local start = model:GetPivot()
	local mid = CFrame.new(start.Position:Lerp(target.Position, 0.5) + Vector3.new(0, 6, 0)) * start.Rotation
	travel(model, { start, mid, target }, false, function()
		local scale = Instance.new("NumberValue")
		scale.Value = 1
		scale.Changed:Connect(function(v)
			if model.Parent then
				model:ScaleTo(math.max(v, 0.01))
			end
		end)
		local tween = TweenService:Create(scale, TweenInfo.new(0.35, Enum.EasingStyle.Back, Enum.EasingDirection.In), { Value = 0.05 })
		tween.Completed:Connect(function()
			scale:Destroy()
			model:Destroy()
		end)
		tween:Play()
	end)
end

-- Fait apparaître le Brainrot au-dessus de la machine puis le fait sauter jusqu'à sa place
local function emerge(state: PlayerState, b, from: CFrame)
	local slot = state.slotOf[b.Id]
	if not slot or states[state.player] ~= state then
		return
	end
	local model = Builder.build(b, from)
	model.Name = "Brainrot_" .. b.Id
	model.Parent = state.plot.model
	state.models[b.Id] = model
	popIn(model)
	task.delay(0.6, function()
		if not model.Parent then
			return
		end
		-- saute devant la machine, puis marche jusqu'à sa place
		local fromL = toLocal(state, from.Position)
		local frontL = Vector3.new(fromL.X, GROUND_Y, fromL.Z + 7)
		local steps: { Step } = {
			{ cf = spot(state, frontL.X, frontL.Y, frontL.Z, 0, 1), hop = 3, speed = 12 },
		}
		for _, step in walkSteps(state, frontL, slot) do
			table.insert(steps, step)
		end
		move(model, steps, function()
			if states[state.player] == state and state.models[b.Id] == model then
				markWorking(state, b, model)
			end
		end)
	end)
end

local function reveal(state: PlayerState, kind: string, b, extra: { [string]: any }?)
	local info = {
		kind = kind,
		name = b.Name,
		rarity = b.Rarity,
		level = b.Level,
		mutation = b.Mutation,
		instability = b.Instability,
		income = b.BrainCoinPerSecond,
	}
	if extra then
		for k, v in extra do
			info[k] = v
		end
	end
	Remotes.Reveal:FireClient(state.player, info)
end

---------------------------------------------------------------------------
-- Actions du joueur
---------------------------------------------------------------------------
function FactoryService.fuse(state: PlayerState, ids: { any }): (boolean, string?)
	local p = state.profile
	if not p.Machines.Fuser then
		return false, "Achète d'abord le Fusionneur (rang 4)"
	end
	if state.busy then
		return false, "Une machine est déjà en marche, patiente !"
	end
	if #ids > Fusion.MaxInputs then
		return false, "3 Brainrots maximum"
	end
	local inputs = {}
	for _, id in ids do
		if type(id) ~= "string" then
			return false, "Choix invalide"
		end
		local found
		for _, b in p.Brainrots do
			if b.Id == id then
				found = b
			end
		end
		if not found then
			return false, "Brainrot introuvable"
		end
		table.insert(inputs, found)
	end
	local valid, why = Fusion.validate(inputs)
	if not valid then
		return false, why
	end
	local cost = Fusion.cost(inputs)
	if p.BrainCoins < cost then
		return false, `Il faut {Format.short(cost)} BrainCoins pour cette fusion`
	end

	-- 1. on paie, les parents quittent l'atelier et plongent dans le Fusionneur
	p.BrainCoins -= cost
	state.busy = true
	local top = machineTop(state, "Fuser", 9)
	for _, b in inputs do
		local _, model = takeOut(state, b.Id)
		if model then
			dive(model, top)
		end
	end

	-- 2. la nouvelle créature existe tout de suite dans la sauvegarde (rien n'est perdu si on quitte)
	local child, upgraded = Fusion.combine(inputs, { luck = Economy.luck(p), world = p.World })
	table.insert(p.Brainrots, child)
	local slot = freeSlot(state)
	if slot then
		state.slotUsed[slot] = child.Id
		state.slotOf[child.Id] = slot
	end
	p.Stats.Fusions += 1
	local isNew = Codex.record(p, child)
	announceCodexRewards(state)
	machineBurst(state, "Fuser", Color3.fromHex("#ff3fb4"), GameConfig.FusionSeconds)
	pushState(state)

	-- 3. elle sort du Fusionneur après l'animation
	task.delay(GameConfig.FusionSeconds, function()
		if states[state.player] ~= state then
			return
		end
		state.busy = false
		emerge(state, child, top)
		reveal(state, "fusion", child, { upgraded = upgraded, isNew = isNew, ready = Mutation.isReady(child) })
		if Mutation.isReady(child) then
			if p.Machines.MutationChamber then
				notify(state.player, `{child.Name} est instable à 100 % : amène-le dans la Chambre de mutation !`, "rare")
			else
				notify(state.player, `{child.Name} est instable à 100 % ! Débloque la Chambre de mutation pour le faire muter.`, "tip")
			end
		end
		for _, gen in state.gens do
			genStatus(state, gen)
		end
		pushState(state)
	end)
	return true, nil
end

function FactoryService.mutate(state: PlayerState, brainrotId: string): (boolean, string?)
	local p = state.profile
	if not p.Machines.MutationChamber then
		return false, "Achète d'abord la Chambre de mutation (rang 6)"
	end
	if state.busy then
		return false, "Une machine est déjà en marche, patiente !"
	end
	local b
	for _, x in p.Brainrots do
		if x.Id == brainrotId then
			b = x
		end
	end
	if not b then
		return false, "Brainrot introuvable"
	end
	if not Mutation.isReady(b) then
		return false, `Pas assez instable ({b.Instability or 0} %) : fusionne-le encore !`
	end

	state.busy = true
	local oldName = b.Name
	Mutation.mutate(b)
	p.Stats.Mutations += 1
	local _, newMutated = Codex.record(p, b)
	announceCodexRewards(state)
	local tagColor = Color3.fromHex((Mutation.Info[b.Mutation] or { color = "#ff3fb4" }).color)
	local top = machineTop(state, "MutationChamber", 5)
	local model = state.models[b.Id]
	state.models[b.Id] = nil
	if model then
		dive(model, top)
	end
	machineBurst(state, "MutationChamber", tagColor, GameConfig.MutationSeconds)
	pushState(state)

	task.delay(GameConfig.MutationSeconds, function()
		if states[state.player] ~= state then
			return
		end
		state.busy = false
		emerge(state, b, top)
		reveal(state, "mutation", b, { oldName = oldName, isNewMutated = newMutated })
		pushState(state)
	end)
	return true, nil
end

function FactoryService.buy(state: PlayerState, machineId: string): (boolean, string?)
	local p = state.profile
	local ok, reason = Economy.canBuy(p, machineId)
	if not ok then
		notify(state.player, reason or "Impossible", "error")
		return false, reason
	end
	local m = assert(Machines.get(machineId))
	p.BrainCoins -= m.cost
	p.Machines[m.id] = true
	PlotService.setMachineVisible(state.plot, m.id, true)
	local shown: { Model } = state.plot.machines[m.id] or {}
	for _, model in shown do
		popIn(model)
	end
	if table.find(Machines.GeneratorIds, m.id) then
		setupGenerator(state, m.id)
	end
	setupMachinePrompts(state)
	if m.id == "Fuser" then
		notify(state.player, "Va au Fusionneur et appuie sur E : choisis 2 ou 3 Brainrots à fusionner !", "tip")
	elseif m.id == "MutationChamber" then
		notify(state.player, "Un Brainrot instable à 100 % ? Amène-le dans la Chambre de mutation (E) !", "tip")
	elseif m.id == "Storage" then
		notify(state.player, `Stockage : ton atelier a maintenant {Economy.slotCount(p)} places !`, "tip")
	elseif m.id == "Reactor" then
		notify(state.player, `Réacteur allumé : toute ton usine rapporte x{GameConfig.ReactorIncomeMult} !`, "tip")
	elseif m.id == "Laboratory" then
		notify(state.player, "Laboratoire : tes Brainrots rares arrivent plus souvent !", "tip")
	elseif m.id == "QuantumGenerator" then
		notify(state.player, "Générateur quantique : tes générateurs vont 2 fois plus vite !", "tip")
	elseif m.id == "RealityCore" then
		notify(state.player, "REALITY CORE ! Revenus x2... et le portail New Reality du hub est ouvert pour toi !", "rare")
	end
	-- le Convoyeur change la vitesse et l'emplacement d'attente : on met les générateurs à jour
	for _, gen in state.gens do
		if gen.waitingModel then
			gen.waitingModel:PivotTo(waitingCF(state, gen))
		end
		genStatus(state, gen)
	end
	refreshPads(state)
	notify(state.player, `{m.name} acheté !`, "success")
	pushState(state)
	return true, nil
end

function FactoryService.sell(state: PlayerState, brainrotId: string): (boolean, string?)
	local p = state.profile
	for i, b in p.Brainrots do
		if b.Id == brainrotId then
			local price = Economy.sellPrice(b.BrainCoinPerSecond)
			table.remove(p.Brainrots, i)
			p.BrainCoins += price
			p.Stats.RealityCoins += price
			p.Stats.Sold += 1
			local slot = state.slotOf[b.Id]
			if slot then
				state.slotUsed[slot] = nil
			end
			state.slotOf[b.Id] = nil
			local model = state.models[b.Id]
			state.models[b.Id] = nil
			if model then
				model:Destroy()
			end
			notify(state.player, `{b.Name} vendu : +{Format.short(price)} BrainCoins`, "success")
			for _, gen in state.gens do
				genStatus(state, gen)
			end
			pushState(state)
			return true, nil
		end
	end
	return false, "Brainrot introuvable"
end

function FactoryService.collect(state: PlayerState, genId: string): (boolean, string?)
	local gen = state.gens[genId]
	if not gen or not gen.waiting then
		return false, "Rien à récupérer"
	end
	if not freeSlot(state) then
		notify(state.player, "Atelier plein ! Vends un Brainrot pour faire de la place.", "error")
		return false, "Atelier plein"
	end
	deliver(state, gen)
	return true, nil
end

---------------------------------------------------------------------------
-- Construire / vider l'usine d'un joueur (arrivée et Rebirth)
---------------------------------------------------------------------------
-- Montre les machines achetées, branche les générateurs et pose les Brainrots de l'atelier
buildFactory = function(state: PlayerState)
	local profile = state.profile
	for _, m in Machines.List do
		if profile.Machines[m.id] then
			PlotService.setMachineVisible(state.plot, m.id, true)
		end
	end
	for _, id in Machines.GeneratorIds do
		if profile.Machines[id] then
			setupGenerator(state, id)
		end
	end
	refreshPads(state)
	setupMachinePrompts(state)
	for i, b in profile.Brainrots do
		if i <= #state.plot.slots then
			placeInSlot(state, b, i)
		end
	end
end

-- Range toutes les machines et retire tous les Brainrots de la parcelle (avant un Rebirth)
local function clearFactory(state: PlayerState)
	for _, gen in state.gens do
		teardownGenerator(gen)
	end
	table.clear(state.gens)
	for _, prompt in state.machinePrompts do
		prompt:Destroy()
	end
	table.clear(state.machinePrompts)
	for _, model in state.models do
		model:Destroy()
	end
	table.clear(state.models)
	table.clear(state.slotOf)
	table.clear(state.slotUsed)
	for _, m in Machines.List do
		PlotService.setMachineVisible(state.plot, m.id, false)
	end
end

---------------------------------------------------------------------------
-- Rebirth « New Reality » (portail du hub)
---------------------------------------------------------------------------
-- Où se placer devant le portail (le portail regarde le centre du hub)
local function portalStand(): CFrame?
	if not portalModel then
		return nil
	end
	local pivot = portalModel.WorldPivot.Position
	local toCenter = Vector3.new(-pivot.X, 0, -pivot.Z)
	local dir = if toCenter.Magnitude > 1 then toCenter.Unit else Vector3.new(0, 0, 1)
	local pos = pivot + dir * 14 + Vector3.new(0, 4, 0)
	return CFrame.lookAt(pos, Vector3.new(pivot.X, pos.Y, pivot.Z))
end

local function portalBurst(seconds: number)
	local anchor = portalModel and PlotService.mainPart(portalModel)
	if not anchor then
		return
	end
	local light = Instance.new("PointLight")
	light.Color = Color3.fromHex("#7dff4a")
	light.Range = 40
	light.Brightness = 0
	light.Parent = anchor
	local emitter = Instance.new("ParticleEmitter")
	emitter.Color = ColorSequence.new(Color3.fromHex("#7dff4a"), Color3.fromHex("#ff3fb4"))
	emitter.LightEmission = 1
	emitter.Rate = 120
	emitter.Lifetime = NumberRange.new(0.6, 1.4)
	emitter.Speed = NumberRange.new(8, 20)
	emitter.SpreadAngle = Vector2.new(180, 180)
	emitter.Size = NumberSequence.new(1, 0)
	emitter.Parent = anchor
	TweenService:Create(light, TweenInfo.new(seconds / 2, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, 0, true), { Brightness = 10 }):Play()
	task.delay(seconds, function()
		emitter.Enabled = false
		task.wait(1.5)
		light:Destroy()
		emitter:Destroy()
	end)
end

function FactoryService.rebirth(state: PlayerState): (boolean, string?)
	local p = state.profile
	local ok, why = Rebirth.canRebirth(p)
	if not ok then
		return false, why
	end
	if state.busy then
		return false, "Une machine est en marche, patiente !"
	end
	state.busy = true
	pushState(state)

	-- 1. le joueur est aspiré devant le portail, qui s'illumine
	local character = state.player.Character
	local stand = portalStand()
	if character and stand then
		character:PivotTo(stand)
	end
	portalBurst(GameConfig.RebirthSeconds)
	Remotes.Reveal:FireClient(state.player, { kind = "rebirthStart", cells = Rebirth.preview(p) })

	-- 2. après l'animation : nouvelle réalité
	task.delay(GameConfig.RebirthSeconds, function()
		if states[state.player] ~= state then
			return -- parti pendant l'animation : rien n'a changé, il pourra recommencer
		end
		clearFactory(state)
		local gained = Rebirth.apply(p, template)
		if DataService.isTestMode(state.player) then
			p.BrainCoins = math.max(p.BrainCoins, GameConfig.StudioTestCoins)
		end
		state.busy = false
		buildFactory(state)
		sendHome(state)
		reveal(state, "rebirth", { Name = "New Reality", Rarity = "Impossible", Level = 1, BrainCoinPerSecond = 0 }, {
			cells = gained,
			totalCells = p.BrainCells,
			rebirths = p.Rebirths,
		})
		notify(state.player, `Nouvelle réalité n°{p.Rebirths} : +{gained} Brain Cells ! Dépense-les au tableau d'améliorations.`, "rare")
		pushState(state)
		task.spawn(DataService.save, state.player) -- on enregistre tout de suite un moment aussi important
	end)
	return true, nil
end

---------------------------------------------------------------------------
-- Tableau d'améliorations
---------------------------------------------------------------------------
function FactoryService.upgrade(state: PlayerState, upgradeId: string): (boolean, string?)
	local p = state.profile
	local ok, why = Upgrades.canBuy(p, upgradeId)
	if not ok then
		return false, why
	end
	local u = assert(Upgrades.get(upgradeId))
	local cost = assert(Upgrades.nextCost(p, upgradeId))
	if u.currency == "BrainCells" then
		p.BrainCells -= cost
	else
		p.BrainCoins -= cost
	end
	p.Upgrades[u.id] = Upgrades.level(p, u.id) + 1
	applyCharacterStats(state)
	for _, gen in state.gens do
		genStatus(state, gen) -- la vitesse de production a peut-être changé
	end
	notify(state.player, `{u.icon} {u.name} niveau {p.Upgrades[u.id]} : {Upgrades.effectText(u, p.Upgrades[u.id])} !`, "success")
	pushState(state)
	return true, nil
end

-- Récompense de palier de la Brainropedia
function FactoryService.claimCodex(state: PlayerState, tierId: string): (boolean, string?)
	local ok, result = Codex.claim(state.profile, tierId)
	if not ok then
		return false, result
	end
	local tier = result
	local bonus = math.floor(tier.income * 100 + 0.5)
	notify(state.player, `🎁 Récompense : +{tier.cells} Brain Cells et +{bonus} % de revenus pour toujours !`, "success")
	Remotes.Reveal:FireClient(state.player, {
		kind = "codexReward",
		goal = tier.goal,
		tierKind = tier.kind,
		cells = tier.cells,
		income = bonus,
		title = tier.title,
		totalBonus = math.floor((Codex.incomeMultiplier(state.profile) - 1) * 100 + 0.5),
	})
	pushState(state)
	return true, nil
end

---------------------------------------------------------------------------
-- Gamepasses (utilisé par MonetizationService)
---------------------------------------------------------------------------
local passHandler: ((Player, any) -> (boolean, string?))? = nil

function FactoryService.getState(player: Player): PlayerState?
	return states[player]
end

function FactoryService.notify(player: Player, text: string, kind: string?)
	notify(player, text, kind)
end

function FactoryService.reveal(player: Player, info: { [string]: any })
	Remotes.Reveal:FireClient(player, info)
end

-- Donne / retire une gamepass. Renvoie true si ça a changé quelque chose.
function FactoryService.setPass(player: Player, key: string, owned: boolean): boolean
	local state = states[player]
	if not state then
		return false
	end
	local passes = state.profile.GamePasses
	if (passes[key] == true) == owned then
		return false
	end
	passes[key] = if owned then true else nil
	-- +2 Places : les générateurs bloqués « atelier plein » repartent tout de suite
	for _, gen in state.gens do
		genStatus(state, gen)
	end
	pushState(state)
	return true
end

function FactoryService.setPassHandler(handler: (Player, any) -> (boolean, string?))
	passHandler = handler
end

-- Auto Fusion : atelier plein + un Brainrot qui attend au générateur -> fusionne les 2 plus faibles.
-- Jamais les Brainrots instables à 100 % (prêts à muter) ; on préfère deux Brainrots de même rareté.
local function autoFusionPick(p): { string }?
	local candidates = {}
	for _, b in p.Brainrots do
		if not Mutation.isReady(b) then
			table.insert(candidates, b)
		end
	end
	if #candidates < 2 then
		return nil
	end
	table.sort(candidates, function(a, b)
		return incomeOf(a) < incomeOf(b)
	end)
	local first = candidates[1]
	local second = candidates[2]
	for i = 2, #candidates do
		if candidates[i].Rarity == first.Rarity then
			second = candidates[i]
			break
		end
	end
	return { first.Id, second.Id }
end

local function autoFusionTick(state: PlayerState)
	local p = state.profile
	if not (p.GamePasses.AutoFusion and p.Settings.AutoFusion and p.Machines.Fuser) or state.busy then
		return
	end
	if freeSlot(state) then
		return
	end
	local someoneWaiting = false
	for _, gen in state.gens do
		if gen.waiting then
			someoneWaiting = true
		end
	end
	if not someoneWaiting then
		return
	end
	local ids = autoFusionPick(p)
	if not ids then
		return
	end
	local inputs = {}
	for _, b in p.Brainrots do
		if b.Id == ids[1] or b.Id == ids[2] then
			table.insert(inputs, b)
		end
	end
	local cost = Fusion.cost(inputs)
	if p.BrainCoins < cost then
		if not state.autoFusionWarned then
			state.autoFusionWarned = true
			notify(state.player, `🧬 Auto Fusion : il faut {Format.short(cost)} BrainCoins pour faire de la place.`, "info")
		end
		return
	end
	state.autoFusionWarned = false
	local names = `{inputs[1].Name} + {inputs[2].Name}`
	local ok = FactoryService.fuse(state, ids)
	if ok then
		notify(state.player, `🧬 Auto Fusion : {names}`, "tip")
	end
end

local function autoFusionLoop()
	while true do
		task.wait(GameConfig.AutoFusionCheckSeconds)
		for _, state in states do
			local ok, err = pcall(autoFusionTick, state)
			if not ok then
				warn(`[FactoryService] Auto Fusion : {err}`)
			end
		end
	end
end

---------------------------------------------------------------------------
-- Arrivée / départ
---------------------------------------------------------------------------
local function makeLeaderstats(player: Player): Folder
	local ls = Instance.new("Folder")
	ls.Name = "leaderstats"
	local coins = Instance.new("NumberValue")
	coins.Name = "BrainCoins"
	coins.Parent = ls
	local codex = Instance.new("IntValue")
	codex.Name = "Codex"
	codex.Parent = ls
	local rebirths = Instance.new("IntValue")
	rebirths.Name = "Rebirths"
	rebirths.Parent = ls
	ls.Parent = player
	return ls
end

sendHome = function(state: PlayerState)
	local character = state.player.Character
	if character and character.Parent then
		character:PivotTo(PlotService.entryCFrame(state.plot))
	end
end

local function onPlayerAdded(player: Player)
	local profile, isNew, message = DataService.load(player)
	if not player.Parent then
		DataService.release(player)
		return
	end
	local plot = PlotService.claim(player)
	if not plot then
		if not WorldService.ready then
			notify(player, "Le Monde 1 n'est pas importé dans Studio : importe les fichiers InternetWorld_*.fbx (voir le README).", "error")
			return
		end
		notify(player, "Toutes les usines de ce serveur sont prises. Rejoins un autre serveur !", "error")
		return
	end

	local state: PlayerState = {
		player = player,
		profile = profile,
		plot = plot,
		gens = {},
		models = {},
		slotOf = {},
		slotUsed = {},
		leaderstats = makeLeaderstats(player),
		connections = {},
		lastRequest = 0,
		busy = false,
		machinePrompts = {},
		announcedRewards = {},
	}
	states[player] = state

	-- revenus recalculés (permet de rééquilibrer sans toucher aux sauvegardes)
	for _, b in profile.Brainrots do
		b.BrainCoinPerSecond = Generator.computeIncome(b)
	end

	setupPads(state)
	buildFactory(state)

	table.insert(state.connections, player.CharacterAdded:Connect(function()
		task.wait(0.1)
		sendHome(state)
		applyCharacterStats(state)
	end))
	if player.Character then
		sendHome(state)
		applyCharacterStats(state)
	end

	pushState(state)
	if message then
		notify(player, message, "error")
	end
	task.delay(6, function()
		if states[player] == state then
			announceCodexRewards(state) -- paliers atteints mais pas réclamés la dernière fois
		end
	end)
	if isNew then
		notify(player, "Bienvenue dans ta Brainrot Factory ! Ton générateur fabrique ton premier Brainrot...", "tip")
	else
		notify(player, `Bon retour ! Ton usine t'attendait ({#profile.Brainrots} Brainrots au travail).`, "tip")
	end
end

local function onPlayerRemoving(player: Player)
	local state = states[player]
	states[player] = nil
	if state then
		for _, c in state.connections do
			c:Disconnect()
		end
		for _, gen in state.gens do
			teardownGenerator(gen)
		end
		for _, prompt in state.machinePrompts do
			prompt:Destroy()
		end
		for _, model in state.models do
			model:Destroy()
		end
		for _, pad in state.plot.pads do
			local label = pad:FindFirstChild("PadLabelHolder", true)
			if label then
				label:Destroy()
			end
		end
		PlotService.release(player)
	end
	DataService.release(player)
end

---------------------------------------------------------------------------
-- Boucles
---------------------------------------------------------------------------
local function generatorLoop()
	while true do
		task.wait(0.25)
		local t = now()
		for _, state in states do
			for _, gen in state.gens do
				if gen.waiting then
					-- avec le Convoyeur, le Brainrot part tout seul dès qu'il y a de la place
					if state.profile.Machines.Conveyor and freeSlot(state) and t - gen.readyAt > 0.7 then
						deliver(state, gen)
					else
						local before = gen.model:GetAttribute("Status")
						genStatus(state, gen)
						if before ~= "full" and gen.model:GetAttribute("Status") == "full" then
							notify(state.player, "Atelier plein ! Vends un Brainrot pour faire de la place.", "error")
						end
					end
				elseif t >= gen.cycleEnd then
					produce(state, gen)
					genStatus(state, gen)
				end
			end
		end
	end
end

local function incomeLoop()
	while true do
		task.wait(1)
		for _, state in states do
			local p = state.profile
			local income = Economy.incomePerSecond(p, incomeOf)
			if income > 0 then
				p.BrainCoins += income
				p.Stats.TotalBrainCoins += income
				p.Stats.RealityCoins += income
			end
			Remotes.Coins:FireClient(state.player, p.BrainCoins, income)
			;(state.leaderstats:FindFirstChild("BrainCoins") :: NumberValue).Value = math.floor(p.BrainCoins)
		end
	end
end

local function onRequest(player: Player, action: any, arg: any)
	local state = states[player]
	if not state or type(action) ~= "string" then
		return { ok = false, message = "Pas prêt" }
	end
	if action == "GetState" then
		return { ok = true, state = snapshot(state) }
	end
	local t = os.clock()
	if t - state.lastRequest < 0.15 then
		return { ok = false, message = "Doucement !" }
	end
	state.lastRequest = t
	local ok, message
	if action == "Buy" and type(arg) == "string" then
		ok, message = FactoryService.buy(state, arg)
	elseif action == "Sell" and type(arg) == "string" then
		ok, message = FactoryService.sell(state, arg)
	elseif action == "Collect" and type(arg) == "string" then
		ok, message = FactoryService.collect(state, arg)
	elseif action == "Fuse" and type(arg) == "table" then
		ok, message = FactoryService.fuse(state, arg)
	elseif action == "Mutate" and type(arg) == "string" then
		ok, message = FactoryService.mutate(state, arg)
	elseif action == "Rebirth" then
		ok, message = FactoryService.rebirth(state)
	elseif action == "Upgrade" and type(arg) == "string" then
		ok, message = FactoryService.upgrade(state, arg)
	elseif action == "ClaimCodex" and type(arg) == "string" then
		ok, message = FactoryService.claimCodex(state, arg)
	elseif action == "TestPass" then
		if passHandler then
			ok, message = passHandler(player, arg)
		else
			ok, message = false, "Boutique pas prête"
		end
	elseif action == "AutoFusion" and type(arg) == "boolean" then
		if not state.profile.GamePasses.AutoFusion then
			ok, message = false, "Il faut la gamepass Auto Fusion"
		else
			state.profile.Settings.AutoFusion = arg
			notify(player, if arg then "🧬 Auto Fusion allumée" else "🧬 Auto Fusion arrêtée", "info")
			pushState(state)
			ok = true
		end
	elseif action == "Home" then
		sendHome(state)
		ok = true
	else
		ok, message = false, "Action inconnue"
	end
	return { ok = ok, message = message }
end

local function onGetCodex(player: Player)
	local state = states[player]
	if not state then
		return {}
	end
	local list = {}
	for codexId, entry in state.profile.Codex do
		local tags = nil
		if entry.Tags then
			tags = {}
			for tag in entry.Tags do
				table.insert(tags, tag)
			end
		end
		table.insert(list, { Id = codexId, Rarity = entry.Rarity, At = entry.At, Mutated = entry.Mutated, Tags = tags })
	end
	return list
end

-- Un bouton E sur un modèle Blender : ouvre une fenêtre de l'interface pour celui qui appuie
local function menuPrompt(model: Model, action: string, object: string, menu: string, distance: number)
	local anchor = PlotService.mainPart(model)
	if not anchor then
		return
	end
	local prompt = Instance.new("ProximityPrompt")
	prompt.Name = "MenuPrompt"
	prompt.ActionText = action
	prompt.ObjectText = object
	prompt.HoldDuration = 0
	prompt.MaxActivationDistance = distance
	prompt.RequiresLineOfSight = false
	prompt.Parent = anchor
	prompt.Triggered:Connect(function(who)
		if states[who] then
			Remotes.OpenMenu:FireClient(who, menu)
		end
	end)
end

local function setupWorldPrompts()
	-- portail New Reality (hub)
	for _, d in workspace:GetDescendants() do
		if d:IsA("Model") and d.Name == "RebirthPortal" then
			portalModel = d
			break
		end
	end
	if portalModel then
		menuPrompt(portalModel, "Nouvelle réalité", "Portail New Reality", "Rebirth", 22)
	else
		warn("[FactoryService] portail RebirthPortal introuvable dans le hub")
	end
	-- livre géant de la Brainropedia (hub)
	local book
	for _, d in workspace:GetDescendants() do
		if d:IsA("Model") and d.Name == "Brainropedia" then
			book = d
			break
		end
	end
	if book then
		menuPrompt(book, "Ouvrir", "Brainropedia", "Codex", 18)
	else
		warn("[FactoryService] livre Brainropedia introuvable dans le hub")
	end
	-- tableau d'améliorations (un par parcelle : chacun ouvre SES améliorations)
	for _, plot in WorldService.plots do
		local board = plot:FindFirstChild("UpgradeBoard")
		if board and board:IsA("Model") then
			menuPrompt(board, "Améliorer", "Tableau d'améliorations", "Upgrades", 16)
		else
			warn(`[FactoryService] {plot.Name} : tableau UpgradeBoard introuvable (réimporte InternetWorld_Structures.fbx)`)
		end
	end
	-- boutique des gamepasses (hub)
	local shop
	for _, d in workspace:GetDescendants() do
		if d:IsA("Model") and d.Name == "ShopStand" then
			shop = d
			break
		end
	end
	if shop then
		menuPrompt(shop, "Voir la boutique", "Boutique", "Passes", 18)
	else
		warn("[FactoryService] boutique ShopStand introuvable dans le hub")
	end
end

function FactoryService.start()
	PlotService.setup(WorldService.plots)
	setupWorldPrompts()
	Remotes.Request.OnServerInvoke = onRequest
	Remotes.GetCodex.OnServerInvoke = onGetCodex
	Players.PlayerAdded:Connect(onPlayerAdded)
	Players.PlayerRemoving:Connect(onPlayerRemoving)
	for _, player in Players:GetPlayers() do
		task.spawn(onPlayerAdded, player)
	end
	task.spawn(generatorLoop)
	task.spawn(incomeLoop)
	task.spawn(autoFusionLoop)
end

return FactoryService
