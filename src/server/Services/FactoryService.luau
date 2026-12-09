-- FactoryService : la boucle de jeu de base.
--
--   1. le joueur arrive -> il reçoit une parcelle et son usine (sauvegarde) est reconstruite
--   2. ses générateurs fabriquent des Brainrots (un toutes les quelques secondes)
--      - sans Convoyeur : le Brainrot attend à la sortie du générateur, le joueur appuie sur E pour le récupérer
--      - avec Convoyeur : il part tout seul sur le tapis jusqu'à l'atelier
--   3. dans l'atelier, chaque Brainrot rapporte des BrainCoins chaque seconde
--   4. les BrainCoins achètent les machines des rangs suivants (boutons au sol ou boutique)
--   5. atelier plein ? on vend un Brainrot (E dessus, ou depuis « Mes Brainrots »)
--
-- Toutes les règles de calcul sont dans Shared/Systems/Economy et Shared/Config.

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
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
}

local states: { [Player]: PlayerState } = {}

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
		Generated = p.Stats.Generated,
	}
end

local function pushState(state: PlayerState)
	Remotes.State:FireClient(state.player, snapshot(state))
	local ls = state.leaderstats
	;(ls:FindFirstChild("BrainCoins") :: NumberValue).Value = math.floor(state.profile.BrainCoins)
	;(ls:FindFirstChild("Codex") :: IntValue).Value = Codex.count(state.profile)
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

	local target = state.plot.slots[slot]
	local start = model:GetPivot()
	model:ScaleTo(1)
	local points = { start }
	if gen.id == "Generator" and state.profile.Machines.Conveyor then
		-- le long du tapis, puis saut vers l'atelier
		local beltEnd = plotCF(state, CONVEYOR_END_X, 2.6, 16)
		table.insert(points, CFrame.new(beltEnd.Position) * start.Rotation)
	end
	table.insert(points, target)
	travel(model, points, true, function()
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
-- Actions du joueur
---------------------------------------------------------------------------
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
	ls.Parent = player
	return ls
end

local function sendHome(state: PlayerState)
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
	}
	states[player] = state

	-- revenus recalculés (permet de rééquilibrer sans toucher aux sauvegardes)
	for _, b in profile.Brainrots do
		b.BrainCoinPerSecond = Generator.computeIncome(b)
	end

	-- machines achetées
	for _, m in Machines.List do
		if profile.Machines[m.id] then
			PlotService.setMachineVisible(plot, m.id, true)
		end
	end
	for _, id in Machines.GeneratorIds do
		if profile.Machines[id] then
			setupGenerator(state, id)
		end
	end
	setupPads(state)

	-- Brainrots de l'atelier
	for i, b in profile.Brainrots do
		if i <= #plot.slots then
			placeInSlot(state, b, i)
		end
	end

	table.insert(state.connections, player.CharacterAdded:Connect(function()
		task.wait(0.1)
		sendHome(state)
	end))
	if player.Character then
		sendHome(state)
	end

	pushState(state)
	if message then
		notify(player, message, "error")
	end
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
		table.insert(list, { Id = codexId, Rarity = entry.Rarity, At = entry.At, Mutated = entry.Mutated })
	end
	return list
end

function FactoryService.start()
	PlotService.setup(WorldService.plots)
	Remotes.Request.OnServerInvoke = onRequest
	Remotes.GetCodex.OnServerInvoke = onGetCodex
	Players.PlayerAdded:Connect(onPlayerAdded)
	Players.PlayerRemoving:Connect(onPlayerRemoving)
	for _, player in Players:GetPlayers() do
		task.spawn(onPlayerAdded, player)
	end
	task.spawn(generatorLoop)
	task.spawn(incomeLoop)
end

return FactoryService
