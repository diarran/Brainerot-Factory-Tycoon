-- WorldFx : effets côté joueur (rien n'est envoyé au serveur).
--   * au-dessus de chaque générateur du joueur : barre de progression + état (prêt, atelier plein...)
--   * les Brainrots de l'atelier se dandinent en travaillant
--   * des « +X » s'envolent au-dessus des Brainrots du joueur quand ils rapportent des BrainCoins
--   * Brainrots mutés : l'effet de mutation tourne au-dessus de la tête et le Brainrot « bugue » de temps en temps
--   * Brainrots instables à 100 % : ils tremblent (prêts pour la Chambre de mutation)

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Format = require(Shared.Util.Format)

local player = Players.LocalPlayer
local camera = workspace.CurrentCamera

local WorldFx = {}

local BOB_DISTANCE = 120
local POP_EVERY = 3 -- secondes entre deux « +X »

---------------------------------------------------------------------------
-- Générateurs
---------------------------------------------------------------------------
type GenUi = { model: Model, gui: BillboardGui, bar: Frame, text: TextLabel }
local gens: { [Model]: GenUi } = {}

local function anchorOf(model: Model): BasePart?
	local best, bestVolume = nil, -1
	for _, d in model:GetDescendants() do
		if d:IsA("BasePart") then
			local v = d.Size.X * d.Size.Y * d.Size.Z
			if v > bestVolume then
				best, bestVolume = d, v
			end
		end
	end
	return best
end

local function addGenerator(model: Instance)
	if not model:IsA("Model") or gens[model] then
		return
	end
	if model:GetAttribute("OwnerUserId") ~= player.UserId then
		return
	end
	local anchor = anchorOf(model)
	if not anchor then
		return
	end
	local gui = Instance.new("BillboardGui")
	gui.Name = "GeneratorStatus"
	gui.Size = UDim2.fromScale(9, 2.4)
	gui.StudsOffsetWorldSpace = Vector3.new(0, 12, 0) + (model.WorldPivot.Position - anchor.Position) * Vector3.new(1, 0, 1)
	gui.LightInfluence = 0
	gui.MaxDistance = 120
	gui.Adornee = anchor
	gui.Parent = anchor
	local text = Instance.new("TextLabel")
	text.Size = UDim2.fromScale(1, 0.55)
	text.BackgroundTransparency = 1
	text.Font = Enum.Font.FredokaOne
	text.TextScaled = true
	text.TextColor3 = Color3.new(1, 1, 1)
	text.TextStrokeTransparency = 0
	text.Parent = gui
	local back = Instance.new("Frame")
	back.Position = UDim2.fromScale(0.05, 0.62)
	back.Size = UDim2.fromScale(0.9, 0.3)
	back.BackgroundColor3 = Color3.fromRGB(29, 18, 64)
	back.Parent = gui
	Instance.new("UICorner", back).CornerRadius = UDim.new(1, 0)
	local stroke = Instance.new("UIStroke", back)
	stroke.Color = Color3.new(1, 1, 1)
	stroke.Thickness = 2
	local bar = Instance.new("Frame")
	bar.Size = UDim2.fromScale(0, 1)
	bar.BackgroundColor3 = Color3.fromRGB(34, 228, 255)
	bar.Parent = back
	Instance.new("UICorner", bar).CornerRadius = UDim.new(1, 0)
	gens[model] = { model = model, gui = gui, bar = bar, text = text }
end

local function removeGenerator(model: Instance)
	local ui = gens[model :: Model]
	if ui then
		ui.gui:Destroy()
		gens[model :: Model] = nil
	end
end

local function updateGenerators()
	local t = workspace:GetServerTimeNow()
	for model, ui in gens do
		local status = model:GetAttribute("Status")
		if status == "ready" then
			ui.bar.Size = UDim2.fromScale(1, 1)
			ui.bar.BackgroundColor3 = Color3.fromRGB(80, 220, 110)
			ui.text.Text = "Brainrot prêt ! (E)"
		elseif status == "full" then
			ui.bar.Size = UDim2.fromScale(1, 1)
			ui.bar.BackgroundColor3 = Color3.fromRGB(255, 80, 100)
			ui.text.Text = "Atelier plein !"
		else
			local length = model:GetAttribute("CycleLength") or 10
			local remaining = math.max(0, (model:GetAttribute("CycleEnd") or t) - t)
			ui.bar.Size = UDim2.fromScale(math.clamp(1 - remaining / length, 0, 1), 1)
			ui.bar.BackgroundColor3 = Color3.fromRGB(34, 228, 255)
			ui.text.Text = `Fabrication... {math.ceil(remaining)} s`
		end
	end
end

---------------------------------------------------------------------------
-- Brainrots au travail
---------------------------------------------------------------------------
type Worker = {
	model: Model,
	home: CFrame,
	phase: number,
	nextPop: number,
	mine: boolean,
	mutation: Model?, -- effet de mutation (modèle Blender) qui tourne
	mutationOffset: CFrame?,
	glitchy: boolean,
	unstable: boolean,
	glitchUntil: number,
	nextGlitch: number,
}
local workers: { [Model]: Worker } = {}

local function addWorker(model: Instance)
	if not model:IsA("Model") then
		return
	end
	local home = model:GetAttribute("HomeCFrame")
	if typeof(home) ~= "CFrame" then
		return
	end
	local mutation = model:FindFirstChild("Mutation")
	local mutationModel = if mutation and mutation:IsA("Model") then mutation else nil
	workers[model] = {
		model = model,
		home = home,
		phase = math.random() * math.pi * 2,
		nextPop = os.clock() + math.random() * POP_EVERY,
		mine = model:GetAttribute("OwnerUserId") == player.UserId,
		mutation = mutationModel,
		mutationOffset = if mutationModel then model:GetPivot():ToObjectSpace(mutationModel:GetPivot()) else nil,
		glitchy = model:GetAttribute("Mutation") ~= nil,
		unstable = (model:GetAttribute("Instability") or 0) >= 100,
		glitchUntil = 0,
		nextGlitch = os.clock() + 1 + math.random() * 3,
	}
end

local function popCoins(w: Worker)
	local income = w.model:GetAttribute("Income") or 0
	if income <= 0 then
		return
	end
	local holder = Instance.new("Part")
	holder.Anchored = true
	holder.CanCollide = false
	holder.CanQuery = false
	holder.CanTouch = false
	holder.Transparency = 1
	holder.Size = Vector3.new(0.2, 0.2, 0.2)
	holder.CFrame = w.home * CFrame.new(0, 5, 0)
	holder.Parent = workspace
	local gui = Instance.new("BillboardGui")
	gui.Size = UDim2.fromScale(4, 1.2)
	gui.LightInfluence = 0
	gui.MaxDistance = 70
	gui.Parent = holder
	local text = Instance.new("TextLabel")
	text.Size = UDim2.fromScale(1, 1)
	text.BackgroundTransparency = 1
	text.Font = Enum.Font.FredokaOne
	text.TextScaled = true
	text.TextColor3 = Color3.fromRGB(255, 225, 77)
	text.TextStrokeTransparency = 0
	text.Text = "+" .. Format.short(income * POP_EVERY)
	text.Parent = gui
	TweenService:Create(holder, TweenInfo.new(1.2, Enum.EasingStyle.Quad), { CFrame = holder.CFrame * CFrame.new(0, 3, 0) }):Play()
	TweenService:Create(text, TweenInfo.new(1.2), { TextTransparency = 1, TextStrokeTransparency = 1 }):Play()
	task.delay(1.3, function()
		holder:Destroy()
	end)
end

local accumulator = 0
local function updateWorkers(dt: number)
	accumulator += dt
	if accumulator < 1 / 30 then
		return
	end
	accumulator = 0
	local t = os.clock()
	local camPos = camera.CFrame.Position
	for model, w in workers do
		if not model.Parent then
			workers[model] = nil
			continue
		end
		if (w.home.Position - camPos).Magnitude < BOB_DISTANCE then
			local s = t * 4 + w.phase
			local bob = math.abs(math.sin(s)) * 0.45
			local sway = math.sin(s * 0.5) * math.rad(6)
			local cf = w.home * CFrame.new(0, bob, 0) * CFrame.Angles(0, sway, 0)
			if w.unstable then
				-- tremblement : trop d'Instabilité !
				cf *= CFrame.new((math.random() - 0.5) * 0.25, 0, (math.random() - 0.5) * 0.25)
			end
			if w.glitchy then
				-- « bug » : un petit saut de côté de temps en temps, comme une image qui saute
				if t >= w.nextGlitch then
					w.glitchUntil = t + 0.12 + math.random() * 0.12
					w.nextGlitch = t + 1.2 + math.random() * 2.5
				end
				if t < w.glitchUntil then
					cf *= CFrame.new((math.random() - 0.5) * 0.9, (math.random() - 0.3) * 0.4, 0) * CFrame.Angles(0, (math.random() - 0.5) * 0.5, 0)
				end
			end
			model:PivotTo(cf)
			if w.mutation and w.mutationOffset and w.mutation.Parent then
				w.mutation:PivotTo(cf * w.mutationOffset * CFrame.Angles(0, t * 1.4, 0) * CFrame.new(0, math.sin(t * 2) * 0.15, 0))
			end
			if w.mine and t >= w.nextPop then
				w.nextPop = t + POP_EVERY
				popCoins(w)
			end
		end
	end
end

---------------------------------------------------------------------------
function WorldFx.start()
	CollectionService:GetInstanceAddedSignal("BrainrotGenerator"):Connect(function(m)
		task.wait() -- laisse arriver les attributs
		addGenerator(m)
	end)
	CollectionService:GetInstanceRemovedSignal("BrainrotGenerator"):Connect(removeGenerator)
	for _, m in CollectionService:GetTagged("BrainrotGenerator") do
		addGenerator(m)
	end

	CollectionService:GetInstanceAddedSignal("WorkingBrainrot"):Connect(function(m)
		task.wait()
		addWorker(m)
	end)
	CollectionService:GetInstanceRemovedSignal("WorkingBrainrot"):Connect(function(m)
		workers[m :: Model] = nil
	end)
	for _, m in CollectionService:GetTagged("WorkingBrainrot") do
		addWorker(m)
	end

	RunService.Heartbeat:Connect(function(dt)
		updateGenerators()
		updateWorkers(dt)
	end)
end

return WorldFx
