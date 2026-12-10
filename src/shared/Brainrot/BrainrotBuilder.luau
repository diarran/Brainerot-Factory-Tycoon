-- BrainrotBuilder : transforme les données d'un Brainrot en Model 3D Roblox.
-- Deux modes :
--  1. Modèles Blender (prioritaire) : si le fichier BrainrotAssets.fbx a été importé dans Studio
--     (modèle "BrainrotAssets" dans ReplicatedStorage ou Workspace), chaque morceau est cloné et placé
--     grâce à BrainrotMeshes.json (positions, tailles, couleurs, sockets), généré par blender/export_roblox.py.
--  2. Formes simples (secours) : décrites dans BrainrotCatalog.json, si les modèles ne sont pas importés.
-- Un Brainrot muté (ERROR / NULL / 404) reçoit en plus son effet de mutation modélisé dans Blender
-- (pièces Mutation_* du même fichier BrainrotAssets.fbx), qui flotte au-dessus de sa tête.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Catalog = require(script.Parent.Catalog)
local Meshes = require(script.Parent.Parent.Data.BrainrotMeshes)

local Builder = {}

local GLITCH_TAG = "BrainrotGlitch"
Builder.GlitchTag = GLITCH_TAG

-- Couleur de chaque mutation (lumière, contour, particules)
local MUTATION_COLORS = {
	ERROR = Color3.fromHex("#ff2b3d"),
	NULL = Color3.fromHex("#9b3bff"),
	["404"] = Color3.fromHex("#22e6ff"),
}
Builder.MutationColors = MUTATION_COLORS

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

-- Index des morceaux importés depuis Blender : nom -> MeshPart modèle
local meshIndex: { [string]: MeshPart }? = nil

local function getAssetsRoot(): Instance?
	local root = ReplicatedStorage:FindFirstChild("BrainrotAssets")
	if not root then
		-- Importé dans Workspace par erreur ? On le range nous-mêmes.
		local inWorkspace = workspace:FindFirstChild("BrainrotAssets")
		if inWorkspace then
			inWorkspace.Parent = ReplicatedStorage
			root = inWorkspace
		end
	end
	return root
end

local function getMeshIndex(): { [string]: MeshPart }
	if meshIndex and next(meshIndex) then
		return meshIndex
	end
	local index = {}
	local root = getAssetsRoot()
	if root then
		for _, d in root:GetDescendants() do
			if d:IsA("MeshPart") then
				index[d.Name] = d
			end
		end
	end
	meshIndex = index
	return index
end

function Builder.hasMeshes(): boolean
	return next(getMeshIndex()) ~= nil
end

local function hasAllPieces(entry): boolean
	local index = getMeshIndex()
	if not entry then
		return false
	end
	for _, piece in entry.pieces do
		if not index[piece.name] then
			return false
		end
	end
	return true
end

local MESH_FIX = CFrame.Angles(0, math.rad(Meshes.meshRotationY or 0), 0)

local function placePieces(entry, parent: Instance, origin: CFrame, scale: number, primaryColor: Color3?, primaryMaterial: Enum.Material?)
	local index = getMeshIndex()
	local first
	for _, piece in entry.pieces do
		local part = index[piece.name]:Clone()
		for _, child in part:GetChildren() do
			if child:IsA("SurfaceAppearance") then
				child:Destroy()
			end
		end
		part.TextureID = ""
		part.Anchored = true
		part.CanCollide = false
		part.CanQuery = false
		part.Size = Vector3.new(piece.size[1], piece.size[2], piece.size[3]) * scale
		part.CFrame = origin * CFrame.new(v3(piece.offset) * scale) * MESH_FIX
		local mat = Enum.Material[piece.material] or Enum.Material.SmoothPlastic
		part.Material = mat
		part.Color = Color3.fromHex(piece.color)
		if piece.material == "Glass" then
			part.Transparency = 0.25
		end
		if piece.primary and primaryColor then
			part.Color = primaryColor
			if primaryMaterial then
				part.Material = primaryMaterial
			end
		end
		part.Parent = parent
		first = first or (if piece.primary then part else nil)
	end
	return first or parent:FindFirstChildWhichIsA("BasePart")
end

local function socketCF(base: CFrame, sockets, name: string, scale: number): CFrame
	local s = sockets and sockets[name]
	if not s then
		return base
	end
	return base * CFrame.new(v3(s) * scale)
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

-- Particules et lumière d'un Brainrot muté (l'effet 3D, lui, vient de Blender)
local function addMutationFx(tag: string, target: BasePart)
	local color = MUTATION_COLORS[tag] or Color3.new(1, 0, 1)
	local emitter = Instance.new("ParticleEmitter")
	emitter.Name = "MutationGlitch"
	emitter.Color = ColorSequence.new(color, Color3.new(1, 1, 1))
	emitter.LightEmission = 0.9
	emitter.Rate = 10
	emitter.Lifetime = NumberRange.new(0.15, 0.4)
	emitter.Speed = NumberRange.new(1, 4)
	emitter.SpreadAngle = Vector2.new(180, 180)
	emitter.Size = NumberSequence.new(0.35, 0)
	emitter.Shape = Enum.ParticleEmitterShape.Box
	emitter.Parent = target
	local light = Instance.new("PointLight")
	light.Name = "MutationLight"
	light.Color = color
	light.Brightness = 2
	light.Range = 12
	light.Parent = target
end

local function addLabel(model: Model, brainrot, rarity, height: number)
	local instability = brainrot.Instability or 0
	local gui = Instance.new("BillboardGui")
	gui.Name = "Label"
	gui.Size = UDim2.fromOffset(220, if instability > 0 then 88 else 70)
	gui.StudsOffsetWorldSpace = Vector3.new(0, height + 1.6, 0)
	gui.AlwaysOnTop = false
	gui.MaxDistance = 60

	local rowScale = if instability > 0 then 70 / 88 else 1
	local name = Instance.new("TextLabel")
	name.Size = UDim2.new(1, 0, 0.42 * rowScale, 0)
	name.BackgroundTransparency = 1
	name.Font = Enum.Font.FredokaOne
	name.TextScaled = true
	name.TextColor3 = if brainrot.Mutation then MUTATION_COLORS[brainrot.Mutation] or Color3.new(1, 1, 1) else Color3.new(1, 1, 1)
	name.TextStrokeTransparency = 0.2
	name.Text = brainrot.Name
	name.Parent = gui

	local rar = Instance.new("TextLabel")
	rar.Name = "Rarity"
	rar.Position = UDim2.new(0, 0, 0.42 * rowScale, 0)
	rar.Size = UDim2.new(1, 0, 0.3 * rowScale, 0)
	rar.BackgroundTransparency = 1
	rar.Font = Enum.Font.FredokaOne
	rar.TextScaled = true
	rar.TextColor3 = Color3.fromHex(rarity.color)
	rar.TextStrokeTransparency = 0.3
	rar.Text = if (brainrot.Level or 1) > 1 then `{rarity.name} · Niv. {brainrot.Level}` else rarity.name
	rar.Parent = gui

	local income = Instance.new("TextLabel")
	income.Position = UDim2.new(0, 0, 0.72 * rowScale, 0)
	income.Size = UDim2.new(1, 0, 0.28 * rowScale, 0)
	income.BackgroundTransparency = 1
	income.Font = Enum.Font.GothamBold
	income.TextScaled = true
	income.TextColor3 = Color3.fromHex("#7dff7a")
	income.TextStrokeTransparency = 0.4
	income.Text = `+{brainrot.BrainCoinPerSecond} BrainCoins/s`
	income.Parent = gui

	if instability > 0 then
		-- jauge d'Instabilité : à 100 %, direction la Chambre de mutation
		local unstable = Instance.new("TextLabel")
		unstable.Name = "Instability"
		unstable.Position = UDim2.new(0, 0, 1 - 18 / 88, 0)
		unstable.Size = UDim2.new(1, 0, 18 / 88, 0)
		unstable.BackgroundTransparency = 1
		unstable.Font = Enum.Font.GothamBold
		unstable.TextScaled = true
		unstable.TextColor3 = if instability >= 100 then Color3.fromHex("#ff3fb4") else Color3.fromHex("#ffb347")
		unstable.TextStrokeTransparency = 0.4
		unstable.Text = if instability >= 100 then "☢ Instable 100 % : prêt à muter !" else `☢ Instabilité {instability} %`
		unstable.Parent = gui
	end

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

	local bodyMesh = Meshes.Bodies[body.id]
	local headMesh = Meshes.Heads[head.id]
	local accMesh = Meshes.Accessories[acc.id]
	local useMeshes = hasAllPieces(bodyMesh) and hasAllPieces(headMesh) and hasAllPieces(accMesh)

	local bodyFolder = Instance.new("Model")
	bodyFolder.Name = "Body"
	bodyFolder.Parent = model
	local headFolder = Instance.new("Model")
	headFolder.Name = "Head"
	headFolder.Parent = model
	local accFolder = Instance.new("Model")
	accFolder.Name = "Accessory"
	accFolder.Parent = model

	local mainPart
	local totalHeight
	if useMeshes then
		-- Modèles Blender
		local variantColor = if color.hex then Color3.fromHex(color.hex) else nil
		mainPart = placePieces(bodyMesh, bodyFolder, origin, scale, variantColor, bodyMaterial)
		local hs = scale * (bodyMesh.headScale or 1)
		local neck = socketCF(origin, bodyMesh.sockets, "neck", scale)
		placePieces(headMesh, headFolder, neck, hs)
		local anchorCF
		if accMesh.anchor == "top" or accMesh.anchor == "face" then
			anchorCF = socketCF(neck, headMesh.sockets, accMesh.anchor, hs)
			placePieces(accMesh, accFolder, anchorCF, hs)
		else
			anchorCF = socketCF(origin, bodyMesh.sockets, accMesh.anchor, scale)
			placePieces(accMesh, accFolder, anchorCF, scale)
		end
		local neckY = bodyMesh.sockets.neck and bodyMesh.sockets.neck[2] or 4
		local topY = headMesh.sockets.top and headMesh.sockets.top[2] or 1
		totalHeight = neckY * scale + topY * hs
		-- effet de mutation modélisé dans Blender, au-dessus de la tête
		local mutMesh = brainrot.Mutation and Meshes.Mutations and Meshes.Mutations[brainrot.Mutation]
		if mutMesh and hasAllPieces(mutMesh) then
			local mutFolder = Instance.new("Model")
			mutFolder.Name = "Mutation"
			mutFolder.Parent = model
			local topCF = socketCF(neck, headMesh.sockets, "top", hs)
			placePieces(mutMesh, mutFolder, topCF, hs)
			mutFolder.WorldPivot = topCF -- WorldFx le fait tourner autour de ce point
			totalHeight += 1.9 * hs
		end
	else
		-- Formes simples (secours)
		mainPart = buildParts(body.parts, bodyFolder, bodyColor, bodyMaterial, origin, scale)
		buildLegs(body.legs, bodyFolder, bodyColor, origin, scale)

		local neck = origin * CFrame.new(v3(body.neck) * scale)
		buildParts(head.parts, headFolder, Color3.fromHex(head.base), nil, neck, scale)
		if head.eyes then
			buildEyes(head.eyes, headFolder, neck, scale)
		end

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
		buildParts(acc.parts, accFolder, Color3.new(1, 1, 1), nil, anchorCF, scale, xScale)
		totalHeight = (body.neck[2] + head.top) * scale
	end

	-- Effet
	if effect and mainPart then
		addEffect(effect.id, mainPart)
	end
	if brainrot.Effect == "Glitch" or brainrot.Rarity == "Impossible" or brainrot.Mutation then
		model:SetAttribute(GLITCH_TAG, true)
	end
	if brainrot.Mutation and mainPart then
		addMutationFx(brainrot.Mutation, mainPart)
	end

	-- Contour lumineux : couleur de la mutation, sinon hautes raretés
	if brainrot.Mutation then
		local highlight = Instance.new("Highlight")
		highlight.FillTransparency = 1
		highlight.OutlineColor = MUTATION_COLORS[brainrot.Mutation] or Color3.new(1, 0, 1)
		highlight.Parent = model
	elseif Catalog.rarityRank(rarity.id) >= 4 then
		local highlight = Instance.new("Highlight")
		highlight.FillTransparency = 1
		highlight.OutlineColor = Color3.fromHex(rarity.color)
		highlight.OutlineTransparency = if rarity.id == "Epic" then 0.4 else 0
		highlight.Parent = model
	end

	addLabel(model, brainrot, rarity, totalHeight)

	-- Données lisibles par les autres scripts
	model:SetAttribute("BrainrotId", brainrot.Id)
	model:SetAttribute("Rarity", brainrot.Rarity)
	model:SetAttribute("CodexId", brainrot.CodexId)
	model:SetAttribute("Height", totalHeight)
	model:SetAttribute("UsesBlenderMeshes", useMeshes)
	model:SetAttribute("Mutation", brainrot.Mutation)
	model:SetAttribute("Instability", brainrot.Instability or 0)

	return model
end

return Builder
