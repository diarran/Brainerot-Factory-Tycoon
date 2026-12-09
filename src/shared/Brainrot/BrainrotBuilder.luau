-- BrainrotBuilder : transforme les données d'un Brainrot en Model 3D Roblox.
-- Les formes viennent de BrainrotCatalog.json (pièces simples : Block, Ball, Cylinder, Wedge).
-- Plus tard, un artiste pourra remplacer une pièce par un vrai modèle :
-- il suffit de placer un Model dans ReplicatedStorage.BrainrotAssets.Bodies/Heads/Accessories
-- avec le même nom que l'id (ex : "Shark"). Le builder l'utilisera à la place des formes.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Catalog = require(script.Parent.Catalog)

local Builder = {}

local GLITCH_TAG = "BrainrotGlitch"
Builder.GlitchTag = GLITCH_TAG

local function v3(t)
	return Vector3.new(t[1], t[2], t[3])
end

local function resolveColor(token: string, primary: Color3): Color3
	if token == "P" then
		return primary
	end
	return Color3.fromHex(token)
end

local function makePrimitive(spec, primary: Color3, primaryMaterial: Enum.Material?, origin: CFrame, scale: number, xScale: number)
	local part: BasePart
	if spec.shape == "Wedge" then
		part = Instance.new("WedgePart")
	else
		local basic = Instance.new("Part")
		part = basic
		if spec.shape == "Cylinder" then
			basic.Shape = Enum.PartType.Cylinder
		elseif spec.shape == "Ball" then
			-- Une sphère étirable (ellipsoïde) : Part en bloc + SpecialMesh Sphere
			local mesh = Instance.new("SpecialMesh")
			mesh.MeshType = Enum.MeshType.Sphere
			mesh.Parent = part
		end
	end

	local sx = if spec.scaleX then xScale else 1
	part.Size = Vector3.new(spec.size[1] * sx, spec.size[2], spec.size[3]) * scale
	local pos = Vector3.new(spec.pos[1] * sx, spec.pos[2], spec.pos[3]) * scale
	local rot = spec.rot or { 0, 0, 0 }
	part.CFrame = origin * CFrame.new(pos) * CFrame.Angles(math.rad(rot[1]), math.rad(rot[2]), math.rad(rot[3]))

	part.Color = resolveColor(spec.color, primary)
	if spec.material then
		part.Material = Enum.Material[spec.material]
	elseif spec.color == "P" and primaryMaterial then
		part.Material = primaryMaterial
	else
		part.Material = Enum.Material.SmoothPlastic
	end
	if spec.material == "Glass" then
		part.Transparency = 0.2
	end
	part.TopSurface = Enum.SurfaceType.Smooth
	part.BottomSurface = Enum.SurfaceType.Smooth
	part.Anchored = true
	part.CanCollide = false
	part.CastShadow = true
	return part
end

-- Construit une liste de primitives dans `parent`. Retourne la première pièce (pièce principale).
local function buildParts(parts, parent: Instance, primary: Color3, primaryMaterial: Enum.Material?, origin: CFrame, scale: number, xScale: number?)
	local first
	for i, spec in parts do
		local p = makePrimitive(spec, primary, primaryMaterial, origin, scale, xScale or 1)
		p.Name = `Piece{i}`
		p.Parent = parent
		first = first or p
	end
	return first
end

local function tryCustomAsset(folderName: string, id: string, parent: Instance, origin: CFrame, scale: number): boolean
	local assets = ReplicatedStorage:FindFirstChild("BrainrotAssets")
	local folder = assets and assets:FindFirstChild(folderName)
	local template = folder and folder:FindFirstChild(id)
	if template and template:IsA("Model") then
		local clone = template:Clone()
		clone:ScaleTo(scale)
		clone:PivotTo(origin)
		clone.Parent = parent
		return true
	end
	return false
end

local function buildLegs(legs, parent: Instance, primary: Color3, origin: CFrame, scale: number)
	if not legs then
		return
	end
	local h = legs.height
	local positions = {}
	if legs.count == 4 then
		local z = legs.zspread or 0.8
		positions = { { legs.spread, z }, { -legs.spread, z }, { legs.spread, -z }, { -legs.spread, -z } }
	else
		positions = { { legs.spread, 0 }, { -legs.spread, 0 } }
	end
	for i, xz in positions do
		local spec = { shape = "Block", size = { 0.45, h, 0.45 }, pos = { xz[1], h / 2, xz[2] }, color = legs.color }
		local p = makePrimitive(spec, primary, nil, origin, scale, 1)
		p.Name = `Leg{i}`
		p.Parent = parent
	end
end

local function buildEyes(eyes, parent: Instance, origin: CFrame, scale: number)
	local s = eyes.size
	for i, side in { 1, -1 } do
		local x = side * eyes.spacing / 2
		local white = makePrimitive(
			{ shape = "Ball", size = { s, s, s * 0.6 }, pos = { x, eyes.y, eyes.z }, color = "#ffffff" },
			Color3.new(),
			nil,
			origin,
			scale,
			1
		)
		white.Name = `Eye{i}`
		white.Parent = parent
		-- Pupilles légèrement louches : c'est le style "brainrot"
		local pupil = makePrimitive(
			{ shape = "Ball", size = { s * 0.5, s * 0.5, s * 0.3 }, pos = { x - side * s * 0.12, eyes.y - s * 0.05, eyes.z - s * 0.25 }, color = "#111111" },
			Color3.new(),
			nil,
			origin,
			scale,
			1
		)
		pupil.Name = `Pupil{i}`
		pupil.Parent = parent
	end
end

local function addEffect(effectId: string, target: BasePart, effectColor: Color3?)
	if effectId == "Fire" then
		local fire = Instance.new("Fire")
		fire.Size = 6
		fire.Heat = 6
		fire.Parent = target
	elseif effectId == "Ice" then
		local sparkles = Instance.new("Sparkles")
		sparkles.SparkleColor = Color3.fromHex("#bff3ff")
		sparkles.Parent = target
		local light = Instance.new("PointLight")
		light.Color = Color3.fromHex("#8fe3ff")
		light.Brightness = 2
		light.Range = 10
		light.Parent = target
	elseif effectId == "Electric" then
		local emitter = Instance.new("ParticleEmitter")
		emitter.Color = ColorSequence.new(Color3.fromHex("#ffe14a"), Color3.fromHex("#fffbe0"))
		emitter.LightEmission = 1
		emitter.Rate = 25
		emitter.Lifetime = NumberRange.new(0.1, 0.25)
		emitter.Speed = NumberRange.new(8, 14)
		emitter.SpreadAngle = Vector2.new(180, 180)
		emitter.Size = NumberSequence.new(0.35, 0)
		emitter.Parent = target
		local light = Instance.new("PointLight")
		light.Color = Color3.fromHex("#ffe14a")
		light.Brightness = 3
		light.Range = 10
		light.Parent = target
	elseif effectId == "Glitch" then
		local emitter = Instance.new("ParticleEmitter")
		emitter.Color = ColorSequence.new(Color3.fromHex("#ff2bd6"), Color3.fromHex("#22e6ff"))
		emitter.LightEmission = 0.8
		emitter.Rate = 15
		emitter.Lifetime = NumberRange.new(0.2, 0.5)
		emitter.Speed = NumberRange.new(2, 5)
		emitter.SpreadAngle = Vector2.new(180, 180)
		emitter.Size = NumberSequence.new(0.5)
		emitter.Shape = Enum.ParticleEmitterShape.Box
		emitter.Parent = target
	end
end

local function addLabel(model: Model, brainrot, rarity, height: number)
	local gui = Instance.new("BillboardGui")
	gui.Name = "Label"
	gui.Size = UDim2.fromOffset(220, 70)
	gui.StudsOffsetWorldSpace = Vector3.new(0, height + 1.6, 0)
	gui.AlwaysOnTop = false
	gui.MaxDistance = 60

	local name = Instance.new("TextLabel")
	name.Size = UDim2.new(1, 0, 0.42, 0)
	name.BackgroundTransparency = 1
	name.Font = Enum.Font.FredokaOne
	name.TextScaled = true
	name.TextColor3 = Color3.new(1, 1, 1)
	name.TextStrokeTransparency = 0.2
	name.Text = brainrot.Name
	name.Parent = gui

	local rar = Instance.new("TextLabel")
	rar.Name = "Rarity"
	rar.Position = UDim2.new(0, 0, 0.42, 0)
	rar.Size = UDim2.new(1, 0, 0.3, 0)
	rar.BackgroundTransparency = 1
	rar.Font = Enum.Font.FredokaOne
	rar.TextScaled = true
	rar.TextColor3 = Color3.fromHex(rarity.color)
	rar.TextStrokeTransparency = 0.3
	rar.Text = rarity.name
	rar.Parent = gui

	local income = Instance.new("TextLabel")
	income.Position = UDim2.new(0, 0, 0.72, 0)
	income.Size = UDim2.new(1, 0, 0.28, 0)
	income.BackgroundTransparency = 1
	income.Font = Enum.Font.GothamBold
	income.TextScaled = true
	income.TextColor3 = Color3.fromHex("#7dff7a")
	income.TextStrokeTransparency = 0.4
	income.Text = `+{brainrot.BrainCoinPerSecond} BrainCoins/s`
	income.Parent = gui

	gui.Parent = model.PrimaryPart
end

-- Construit le Model 3D d'un Brainrot. `cframe` = position des pieds.
function Builder.build(brainrot, cframe: CFrame?): Model
	local rarity = assert(Catalog.get("Rarity", brainrot.Rarity), "Rareté inconnue")
	local body = assert(Catalog.get("Body", brainrot.Body), "Corps inconnu")
	local head = assert(Catalog.get("Head", brainrot.Head), "Tête inconnue")
	local acc = assert(Catalog.get("Accessory", brainrot.Accessory), "Accessoire inconnu")
	local color = assert(Catalog.get("Color", brainrot.Color), "Couleur inconnue")
	local effect = Catalog.get("Effect", brainrot.Effect)

	local origin = cframe or CFrame.new()
	local scale = rarity.scale

	local model = Instance.new("Model")
	model.Name = brainrot.Name

	-- Racine invisible = point de pivot (pieds)
	local root = Instance.new("Part")
	root.Name = "Root"
	root.Size = Vector3.new(1, 1, 1)
	root.Transparency = 1
	root.Anchored = true
	root.CanCollide = false
	root.CFrame = origin
	root.Parent = model
	model.PrimaryPart = root

	-- Couleur principale du corps : "Naturel" garde la couleur de base
	local bodyColor = if color.hex then Color3.fromHex(color.hex) else Color3.fromHex(body.base)
	local bodyMaterial = if color.material then Enum.Material[color.material] else nil

	-- Corps
	local bodyFolder = Instance.new("Model")
	bodyFolder.Name = "Body"
	bodyFolder.Parent = model
	local mainPart
	if not tryCustomAsset("Bodies", body.id, bodyFolder, origin, scale) then
		mainPart = buildParts(body.parts, bodyFolder, bodyColor, bodyMaterial, origin, scale)
		buildLegs(body.legs, bodyFolder, bodyColor, origin, scale)
	end

	-- Tête (posée sur le cou du corps)
	local neck = origin * CFrame.new(v3(body.neck) * scale)
	local headFolder = Instance.new("Model")
	headFolder.Name = "Head"
	headFolder.Parent = model
	if not tryCustomAsset("Heads", head.id, headFolder, neck, scale) then
		buildParts(head.parts, headFolder, Color3.fromHex(head.base), nil, neck, scale)
		if head.eyes then
			buildEyes(head.eyes, headFolder, neck, scale)
		end
	end

	-- Accessoire (sur la tête, le visage, le dos ou la main)
	local anchorCF
	local xScale = 1
	if acc.anchor == "top" then
		anchorCF = neck * CFrame.new(0, head.top * scale, 0)
	elseif acc.anchor == "face" then
		local face = head.eyes or head.face
		anchorCF = neck * CFrame.new(0, face.y * scale, face.z * scale)
		if head.eyes then
			xScale = head.eyes.spacing / 1.0
		end
	elseif acc.anchor == "back" then
		anchorCF = origin * CFrame.new(v3(body.back) * scale)
	else -- "hand"
		anchorCF = origin * CFrame.new(v3(body.hand) * scale)
	end
	local accFolder = Instance.new("Model")
	accFolder.Name = "Accessory"
	accFolder.Parent = model
	if not tryCustomAsset("Accessories", acc.id, accFolder, anchorCF, scale) then
		buildParts(acc.parts, accFolder, Color3.new(1, 1, 1), nil, anchorCF, scale, xScale)
	end

	-- Effet
	if effect and mainPart then
		addEffect(effect.id, mainPart)
	end
	if brainrot.Effect == "Glitch" or brainrot.Rarity == "Impossible" then
		model:SetAttribute(GLITCH_TAG, true)
	end

	-- Contour lumineux pour les hautes raretés
	if Catalog.rarityRank(rarity.id) >= 4 then
		local highlight = Instance.new("Highlight")
		highlight.FillTransparency = 1
		highlight.OutlineColor = Color3.fromHex(rarity.color)
		highlight.OutlineTransparency = if rarity.id == "Epic" then 0.4 else 0
		highlight.Parent = model
	end

	local totalHeight = (body.neck[2] + head.top) * scale
	addLabel(model, brainrot, rarity, totalHeight)

	-- Données lisibles par les autres scripts
	model:SetAttribute("BrainrotId", brainrot.Id)
	model:SetAttribute("Rarity", brainrot.Rarity)
	model:SetAttribute("CodexId", brainrot.CodexId)

	return model
end

return Builder
