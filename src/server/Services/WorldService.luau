-- WorldService : construit le Monde 1 « Internet Dimension » (modélisé dans Blender) au lancement.
--
-- Étape unique dans Roblox Studio (voir assets/world1/README.md) :
--   importer les 6 fichiers assets/world1/InternetWorld_*.fbx avec « Importer 3D ».
-- Les modèles importés peuvent rester dans Workspace ou être rangés dans ServerStorage/WorldAssets :
-- ce module les trouve, les range, puis assemble le hub, les 6 parcelles et le ciel.

local ServerStorage = game:GetService("ServerStorage")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local WorldFolder = Shared:WaitForChild("World")
local WorldBuilder = require(WorldFolder:WaitForChild("WorldBuilder"))
local layout = require(WorldFolder:WaitForChild("InternetWorldLayout"))

local WORLD_ORIGIN = CFrame.new(0, 0, 0)

local WorldService = {}
WorldService.plots = {} :: { Model }
WorldService.spawn = WORLD_ORIGIN * CFrame.new(0, 3, 14)
WorldService.ready = false

function WorldService.start()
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

	if #store:GetChildren() == 0 then
		warn("[WorldService] Monde 1 non importé : importe les 6 fichiers InternetWorld_*.fbx (voir assets/world1/README.md)")
		return false
	end

	local result = WorldBuilder.build(layout, store:GetChildren(), WORLD_ORIGIN, workspace)
	WorldBuilder.applyAtmosphere()

	-- Un seul point d'apparition : au pied du Cerveau Mère (le jeu téléporte ensuite chaque joueur à son usine)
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
	spawn.Duration = 0
	spawn.Parent = result.world

	for i, plot in result.plots do
		plot.Name = "Plot" .. i
		plot:SetAttribute("PlotIndex", i)
	end
	WorldService.plots = result.plots
	WorldService.spawn = result.spawn
	WorldService.ready = true
	print(("[WorldService] Monde 1 construit : %d parcelles"):format(#result.plots))
	return true
end

return WorldService
