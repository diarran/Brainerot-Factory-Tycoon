-- WorldLoader : construit le Monde 1 « Internet Dimension » (modélisé dans Blender) au lancement.
--
-- Étape unique dans Roblox Studio (voir assets/world1/README.md) :
--   importer les 6 fichiers assets/world1/InternetWorld_*.fbx avec « Import 3D ».
-- Les modèles importés peuvent rester dans Workspace ou être rangés dans ServerStorage/WorldAssets :
-- ce script les trouve, les range, puis assemble le hub, les 6 parcelles et le ciel.
-- Sans imports, il ne fait rien (la vitrine des Brainrots reste seule).

local ServerStorage = game:GetService("ServerStorage")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local WorldFolder = Shared:WaitForChild("World")
local WorldBuilder = require(WorldFolder:WaitForChild("WorldBuilder"))
local layout = require(WorldFolder:WaitForChild("InternetWorldLayout"))

-- Le monde est posé à côté de la vitrine pour ne pas la recouvrir.
local WORLD_ORIGIN = CFrame.new(0, 0, 900)

local store = ServerStorage:FindFirstChild("WorldAssets")
if not store then
	store = Instance.new("Folder")
	store.Name = "WorldAssets"
	store.Parent = ServerStorage
end
for _, inst in workspace:GetChildren() do
	if string.match(inst.Name, "^InternetWorld_") then
		inst.Parent = store
	end
end

local sources = store:GetChildren()
if #sources == 0 then
	print("[WorldLoader] Monde 1 non importé : voir assets/world1/README.md")
	return
end

local result = WorldBuilder.build(layout, sources, WORLD_ORIGIN, workspace)
WorldBuilder.applyAtmosphere()

-- Les joueurs apparaissent au pied du Cerveau Mère (les autres points d'apparition sont désactivés)
for _, d in workspace:GetDescendants() do
	if d:IsA("SpawnLocation") then
		d.Enabled = false
	end
end
local spawn = Instance.new("SpawnLocation")
spawn.Name = "HubSpawn"
spawn.Anchored = true
spawn.Size = Vector3.new(8, 1, 8)
spawn.Transparency = 1
spawn.CanCollide = false
spawn.CFrame = result.spawn
spawn.Neutral = true
spawn.Parent = result.world

for i, plot in result.plots do
	plot.Name = "Plot" .. i
	plot:SetAttribute("PlotIndex", i)
end
print(("[WorldLoader] Monde 1 construit : %d parcelles"):format(#result.plots))
