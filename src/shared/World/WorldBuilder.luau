--!strict
-- WorldBuilder : assemble le Monde 1 « Internet Dimension » à partir des modèles importés de Blender.
--
-- Les maillages viennent des fichiers assets/world1/InternetWorld_*.fbx (importés une fois avec
-- le 3D Importer de Studio). Chaque pièce s'appelle  <Rôle>__<Matériau>_<couleurhex>[_t<transparence>]
-- ex. "GLOW_Core__Neon_ffb020" : ce module règle Color / Material / Transparency d'après ce nom.
-- Le plan de placement (hub, 6 parcelles, ciel) est dans InternetWorldLayout.json, exporté par
-- blender/world/export_roblox.py.

local WorldBuilder = {}

export type BuildResult = {
	world: Model,
	plots: { Model },
	spawn: CFrame,
}

local NO_COLLIDE_CATEGORIES = { Sky = true }
local NO_COLLIDE_ROLES = { GLOW_ = true, SCREEN_ = true }

local function parseName(name: string)
	local role, rest = string.match(name, "^(.-)__(.+)$")
	if not rest then
		return nil
	end
	local parts = string.split(rest, "_")
	local materialName = parts[1]
	local hex = parts[2]
	local transparency = 0
	if parts[3] and string.sub(parts[3], 1, 1) == "t" then
		transparency = (tonumber(string.sub(parts[3], 2)) or 0) / 100
	end
	local ok, material = pcall(function()
		return (Enum.Material :: any)[materialName]
	end)
	return {
		role = role,
		material = if ok and material then material else Enum.Material.SmoothPlastic,
		color = if hex and #hex == 6 then Color3.fromHex(hex) else nil,
		transparency = transparency,
	}
end

-- Regroupe les pièces importées par asset : « Machine_Reactor___GLOW_Core__Neon_ffb020 »
local function indexAssets(sources: { Instance }): { [string]: { BasePart } }
	local index = {}
	for _, src in sources do
		for _, d in src:GetDescendants() do
			if d:IsA("BasePart") then
				local asset, rest = string.match(d.Name, "^(.-)___(.+)$")
				if asset and rest then
					d:SetAttribute("PieceName", rest)
					index[asset] = index[asset] or {}
					table.insert(index[asset], d)
				end
			end
		end
	end
	return index
end

local function boundsOf(parts: { BasePart }): Vector3
	local mn = Vector3.new(math.huge, math.huge, math.huge)
	local mx = -mn
	for _, p in parts do
		local h = p.Size / 2
		mn = mn:Min(p.Position - h)
		mx = mx:Max(p.Position + h)
	end
	return (mn + mx) / 2
end

-- Prépare une fois chaque asset : liste de (pièce, CFrame relative à l'origine de l'asset)
local function prepareAsset(parts: { BasePart }, info: any)
	if #parts == 0 then
		return nil
	end
	local center = boundsOf(parts)
	local bc = info.bboxCenter or { 0, 0, 0 }
	-- origine de l'asset dans l'espace importé
	local origin = CFrame.new(center - Vector3.new(bc[1], bc[2], bc[3]))
	local list = {}
	for _, p in parts do
		local meta = parseName(p:GetAttribute("PieceName") or p.Name)
		if meta then
			p.Material = meta.material
			if meta.color then
				p.Color = meta.color
			end
			p.Transparency = meta.transparency
			p.CastShadow = meta.material ~= Enum.Material.Neon and meta.material ~= Enum.Material.Glass
			local prefix = meta.role and string.match(meta.role, "^(%u+_)") or nil
			local small = math.max(p.Size.X, p.Size.Y, p.Size.Z) < 2.5
			-- mobile : pas de collision ni de détection de contact sur les petites pièces de décor
			p.CanCollide = not small and not (prefix and NO_COLLIDE_ROLES[prefix]) and not NO_COLLIDE_CATEGORIES[info.category]
			p.CanTouch = p.CanCollide
			p.CanQuery = p.CanCollide or prefix ~= nil
			p.Name = meta.role or "Part"
		end
		p.Anchored = true
		table.insert(list, { part = p, rel = origin:ToObjectSpace(p.CFrame) })
	end
	return list
end

local function toCFrame(entry: any, parentCF: CFrame, parentScale: number): (CFrame, number)
	local pos = Vector3.new(entry.pos[1], entry.pos[2], entry.pos[3]) * parentScale
	local cf = parentCF * CFrame.new(pos) * CFrame.Angles(0, math.rad(entry.yaw or 0), 0) * CFrame.Angles(math.rad(entry.tilt or 0), 0, 0)
	return cf, parentScale * (entry.scale or 1)
end

--[[
	layout  : table issue de InternetWorldLayout.json
	sources : les modèles importés (InternetWorld_Machines, ...), n'importe où
	origin  : CFrame où poser le centre du hub
]]
function WorldBuilder.build(layout: any, sources: { Instance }, origin: CFrame, parent: Instance): BuildResult
	local index = indexAssets(sources)
	local prepared: { [string]: any } = {}
	local missing: { [string]: boolean } = {}
	local world = Instance.new("Model")
	world.Name = "InternetDimension"
	local plots = {}

	local function spawnAsset(name: string, cf: CFrame, scale: number, into: Instance, depth: number): Model?
		local info = layout.assets[name]
		if not info then
			return nil
		end
		local model = Instance.new("Model")
		model.Name = string.gsub(name, "^%a+_", "")
		if prepared[name] == nil then
			local src = index[name]
			prepared[name] = if src then (prepareAsset(src, info) or false) else false
			if not src and info.parts then
				missing[name] = true
			end
		end
		local list = prepared[name]
		if list then
			for _, item in list do
				local p = item.part:Clone()
				p.CFrame = cf * CFrame.new(item.rel.Position * scale) * item.rel.Rotation
				if scale ~= 1 then
					p.Size *= scale
				end
				p.Parent = model
			end
		end
		for _, child in info.children do
			local ccf, cs = toCFrame(child, cf, scale)
			spawnAsset(child.asset, ccf, cs, model, depth + 1)
		end
		if info.brainrotSpots then
			local spots = Instance.new("Folder")
			spots.Name = "BrainrotSpots"
			for i, s in info.brainrotSpots do
				local v = Instance.new("CFrameValue")
				v.Name = "Spot" .. i
				local scf = toCFrame(s, CFrame.identity, scale)
				v.Value = cf * scf
				v:SetAttribute("Scale", s.scale)
				v.Parent = spots
			end
			spots.Parent = model
		end
		model.WorldPivot = cf
		model.Parent = into
		if name == "Plot_PlayerPlot" then
			table.insert(plots, model)
		end
		return model
	end

	for _, entry in layout.root do
		local cf, s = toCFrame(entry, origin, 1)
		spawnAsset(entry.asset, cf, s, world, 0)
	end

	-- mer de données (grille néon) loin sous les îles
	local sea = layout.dataSea
	if sea then
		local seaFolder = Instance.new("Folder")
		seaFolder.Name = "DataSea"
		local size = 2048
		local base = Instance.new("Part")
		base.Name = "Sea"
		base.Anchored = true
		base.CanCollide = false
		base.Size = Vector3.new(size, 1, size)
		base.CFrame = origin * CFrame.new(0, sea.y, 0)
		base.Color = Color3.fromHex(sea.color)
		base.Material = Enum.Material.SmoothPlastic
		base.Parent = seaFolder
		for i = -16, 16 do
			for axis = 1, 2 do
				local line = Instance.new("Part")
				line.Anchored = true
				line.CanCollide = false
				line.CastShadow = false
				line.Material = Enum.Material.Neon
				line.Color = Color3.fromHex(sea.grid)
				line.Size = if axis == 1 then Vector3.new(0.6, 0.2, size) else Vector3.new(size, 0.2, 0.6)
				line.CFrame = origin * CFrame.new(if axis == 1 then i * 64 else 0, sea.y + 0.6, if axis == 2 then i * 64 else 0)
				line.Parent = seaFolder
			end
		end
		seaFolder.Parent = world
	end

	for name in missing do
		warn("[WorldBuilder] asset introuvable dans les imports :", name)
	end
	world.WorldPivot = origin
	world.Parent = parent
	return { world = world, plots = plots, spawn = origin * CFrame.new(0, 1.5, 14) }
end

-- Ambiance du Monde 1 (ciel violet-rose, soleil chaud, néons qui ressortent)
function WorldBuilder.applyAtmosphere()
	local Lighting = game:GetService("Lighting")
	Lighting.ClockTime = 16.5
	Lighting.Brightness = 2.5
	Lighting.Ambient = Color3.fromRGB(95, 80, 150)
	Lighting.OutdoorAmbient = Color3.fromRGB(150, 130, 210)
	Lighting.EnvironmentDiffuseScale = 0.6
	Lighting.EnvironmentSpecularScale = 0.6
	Lighting.FogEnd = 100000
	local atmo = Lighting:FindFirstChildOfClass("Atmosphere") or Instance.new("Atmosphere")
	atmo.Density = 0.32
	atmo.Offset = 0.15
	atmo.Color = Color3.fromRGB(255, 176, 224)
	atmo.Decay = Color3.fromRGB(91, 61, 210)
	atmo.Glare = 0.3
	atmo.Haze = 1.6
	atmo.Parent = Lighting
	local bloom = Lighting:FindFirstChildOfClass("BloomEffect") or Instance.new("BloomEffect")
	bloom.Intensity = 0.8
	bloom.Size = 28
	bloom.Threshold = 1.6
	bloom.Parent = Lighting
end

return WorldBuilder
