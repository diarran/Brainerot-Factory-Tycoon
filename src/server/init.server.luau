-- Brainrot Showroom (prototype) : une salle d'exposition pour juger le rendu des Brainrots.
-- Lance "Play" dans Roblox Studio :
--   * rangée du fond : un Brainrot de chaque rareté (Commun -> Impossible)
--   * 18 Brainrots aléatoires devant
--   * approche-toi de la console "GÉNÉRER" et appuie sur E (ou clique) pour tout regénérer
-- Ce script sera remplacé par la vraie usine (FactoryService) dans l'étape suivante.

local Players = game:GetService("Players")
local Lighting = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Catalog = require(Shared.Brainrot.Catalog)
local Generator = require(Shared.Brainrot.BrainrotGenerator)
local Builder = require(Shared.Brainrot.BrainrotBuilder)

local COLUMNS = 6
local RANDOM_ROWS = 3
local SPACING = 13

---------------------------------------------------------------------------
-- Ambiance "Internet Dimension" : nuit, néons
---------------------------------------------------------------------------
Lighting.ClockTime = 0
Lighting.Brightness = 2
Lighting.Ambient = Color3.fromRGB(70, 60, 110)
Lighting.OutdoorAmbient = Color3.fromRGB(90, 80, 140)
Lighting.FogColor = Color3.fromRGB(20, 10, 40)
Lighting.FogEnd = 400
local bloom = Instance.new("BloomEffect")
bloom.Intensity = 0.6
bloom.Size = 30
bloom.Threshold = 0.9
bloom.Parent = Lighting

local world = Instance.new("Folder")
world.Name = "Showroom"
world.Parent = workspace

local function part(props)
	local p = Instance.new("Part")
	p.Anchored = true
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	for k, v in props do
		p[k] = v
	end
	p.Parent = props.Parent or world
	return p
end

-- Sol + grille néon
local width = COLUMNS * SPACING + 30
local depth = (RANDOM_ROWS + 1) * SPACING + 50
part({ Name = "Floor", Size = Vector3.new(width, 1, depth), CFrame = CFrame.new(0, -0.5, 0), Color = Color3.fromRGB(22, 18, 38), Material = Enum.Material.SmoothPlastic })
for i = -math.floor(width / 20), math.floor(width / 20) do
	part({ Name = "GridX", Size = Vector3.new(0.15, 0.05, depth), CFrame = CFrame.new(i * 10, 0.01, 0), Color = Color3.fromRGB(255, 43, 214), Material = Enum.Material.Neon, CanCollide = false, Transparency = 0.5 })
end
for i = -math.floor(depth / 20), math.floor(depth / 20) do
	part({ Name = "GridZ", Size = Vector3.new(width, 0.05, 0.15), CFrame = CFrame.new(0, 0.01, i * 10), Color = Color3.fromRGB(34, 230, 255), Material = Enum.Material.Neon, CanCollide = false, Transparency = 0.5 })
end

local spawnZ = -depth / 2 + 8
local spawn = Instance.new("SpawnLocation")
spawn.Anchored = true
spawn.Size = Vector3.new(8, 1, 8)
spawn.CFrame = CFrame.new(0, 0.5, spawnZ) * CFrame.Angles(0, math.rad(180), 0) -- le joueur regarde vers la vitrine
spawn.Color = Color3.fromRGB(255, 43, 214)
spawn.Material = Enum.Material.Neon
spawn.Duration = 0
spawn.Parent = world

---------------------------------------------------------------------------
-- Socles
---------------------------------------------------------------------------
local pedestals = {}

local function makePedestal(x: number, z: number)
	local base = part({
		Name = "Pedestal",
		Shape = Enum.PartType.Cylinder,
		Size = Vector3.new(1.2, 8, 8),
		CFrame = CFrame.new(x, 0.6, z) * CFrame.Angles(0, 0, math.rad(90)),
		Color = Color3.fromRGB(40, 36, 60),
		Material = Enum.Material.SmoothPlastic,
	})
	local ring = part({
		Name = "Ring",
		Shape = Enum.PartType.Cylinder,
		Size = Vector3.new(0.25, 8.6, 8.6),
		CFrame = CFrame.new(x, 0.5, z) * CFrame.Angles(0, 0, math.rad(90)),
		Color = Color3.fromRGB(150, 150, 150),
		Material = Enum.Material.Neon,
		CanCollide = false,
	})
	return { base = base, ring = ring, top = CFrame.new(x, 1.2, z), model = nil }
end

local startX = -(COLUMNS - 1) * SPACING / 2
local backZ = depth / 2 - 18
for row = 0, RANDOM_ROWS do
	for col = 0, COLUMNS - 1 do
		local p = makePedestal(startX + col * SPACING, backZ - row * SPACING)
		p.isShowcase = row == 0
		table.insert(pedestals, p)
	end
end

-- Panneaux
local function sign(text: string, cf: CFrame, size: Vector2)
	local board = part({ Name = "Sign", Size = Vector3.new(size.X, size.Y, 0.4), CFrame = cf, Color = Color3.fromRGB(15, 12, 28), Material = Enum.Material.SmoothPlastic })
	local gui = Instance.new("SurfaceGui")
	gui.Face = Enum.NormalId.Front
	gui.PixelsPerStud = 40
	gui.Parent = board
	local label = Instance.new("TextLabel")
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundTransparency = 1
	label.Font = Enum.Font.FredokaOne
	label.TextScaled = true
	label.TextColor3 = Color3.new(1, 1, 1)
	label.Text = text
	label.Parent = gui
	return label
end

-- La face "Front" d'un Part regarde vers -Z, donc vers le joueur qui arrive par -Z
sign("BRAINROT FACTORY — Vitrine des raretés", CFrame.new(0, 12, backZ + 8), Vector2.new(60, 5))

---------------------------------------------------------------------------
-- Génération
---------------------------------------------------------------------------
local stats = { rolls = 0, discovered = {}, discoveredCount = 0, best = 1 }
local statsLabel

local function place(pedestal, brainrot)
	if pedestal.model then
		pedestal.model:Destroy()
	end
	local model = Builder.build(brainrot, pedestal.top) -- les Brainrots regardent vers -Z, donc vers le joueur
	model.Parent = world
	pedestal.model = model
	local rarity = Catalog.get("Rarity", brainrot.Rarity)
	pedestal.ring.Color = Color3.fromHex(rarity.color)
end

local function record(brainrot)
	stats.rolls += 1
	if not stats.discovered[brainrot.CodexId] then
		stats.discovered[brainrot.CodexId] = true
		stats.discoveredCount += 1
	end
	stats.best = math.max(stats.best, Catalog.rarityRank(brainrot.Rarity))
end

local function refreshStats()
	if statsLabel then
		local best = Catalog.Rarities[stats.best]
		statsLabel.Text = `Tirages : {stats.rolls}   ·   Brainropedia : {stats.discoveredCount} / {Catalog.codexSize()}   ·   Meilleure rareté : {best.name}`
	end
end

local function generateAll()
	local showcaseIndex = 0
	for _, pedestal in pedestals do
		local brainrot
		if pedestal.isShowcase then
			showcaseIndex += 1
			local rarity = Catalog.Rarities[showcaseIndex]
			if rarity then
				brainrot = Generator.generate({ forceRarity = rarity.id })
			end
		else
			brainrot = Generator.generate()
			record(brainrot)
		end
		if brainrot then
			place(pedestal, brainrot)
		end
	end
	refreshStats()
end

-- Console GÉNÉRER
local consoleZ = spawnZ + 10
local console = part({ Name = "GenerateConsole", Size = Vector3.new(6, 3, 3), CFrame = CFrame.new(0, 1.5, consoleZ), Color = Color3.fromRGB(255, 43, 214), Material = Enum.Material.Neon })
local prompt = Instance.new("ProximityPrompt")
prompt.ActionText = "Générer des Brainrots"
prompt.ObjectText = "Générateur"
prompt.HoldDuration = 0
prompt.MaxActivationDistance = 14
prompt.Parent = console
local click = Instance.new("ClickDetector")
click.MaxActivationDistance = 40
click.Parent = console

statsLabel = sign("", CFrame.new(0, 7, consoleZ + 2), Vector2.new(40, 3))
sign("GÉNÉRER  (touche E)", CFrame.new(0, 4.2, consoleZ + 1.6), Vector2.new(10, 1.6))

local busy = false
local function onGenerate()
	if busy then
		return
	end
	busy = true
	generateAll()
	task.wait(0.5)
	busy = false
end
prompt.Triggered:Connect(onGenerate)
click.MouseClick:Connect(onGenerate)

generateAll()

---------------------------------------------------------------------------
-- Effet Glitch (Impossible + effet Glitch) : tremblements et clignotements
---------------------------------------------------------------------------
local accumulator = 0
RunService.Heartbeat:Connect(function(dt)
	accumulator += dt
	if accumulator < 0.12 then
		return
	end
	accumulator = 0
	for _, pedestal in pedestals do
		local model = pedestal.model
		if model and model.Parent and model:GetAttribute(Builder.GlitchTag) then
			local jitter = if math.random() < 0.25
				then Vector3.new((math.random() - 0.5) * 0.8, 0, (math.random() - 0.5) * 0.8)
				else Vector3.zero
			model:PivotTo(pedestal.top * CFrame.new(jitter))
			local label = model.PrimaryPart and model.PrimaryPart:FindFirstChild("Label")
			local rarityText = label and label:FindFirstChild("Rarity")
			if rarityText and model:GetAttribute("Rarity") == "Impossible" then
				rarityText.TextColor3 = if math.random() < 0.5 then Color3.fromHex("#ff1744") else Color3.fromHex("#22e6ff")
			end
		end
	end
end)

Players.PlayerAdded:Connect(function(player)
	print(`[Showroom] Bienvenue {player.Name} ! Appuie sur E devant la console rose pour générer.`)
end)

print(`[Showroom] {#Catalog.Bodies} corps, {#Catalog.Heads} têtes, {#Catalog.Accessories} accessoires -> {Catalog.codexSize()} fiches de Brainropedia`)
