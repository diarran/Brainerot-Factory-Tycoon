-- Rebirth « New Reality » : on passe le portail du hub pour recommencer dans une nouvelle réalité.
--
--   remis à zéro : usine (Machines), argent (BrainCoins), Brainrots de l'atelier
--   gardé        : Brain Cells, améliorations, Codex, statistiques, nombre de Rebirths
--   gain         : des Brain Cells (monnaie définitive), selon les BrainCoins gagnés pendant cette réalité
-- Les Brain Cells se dépensent au tableau d'améliorations (Config/Upgrades, colonne BRAINROTS).
-- MVP : un seul monde, on renaît dans le Monde Internet.

local Shared = script.Parent.Parent
local GameConfig = require(Shared.Config.GameConfig)

local Rebirth = {}

-- Condition : posséder le Reality Core (rang 10)
Rebirth.RequiredMachine = "RealityCore"

function Rebirth.canRebirth(profile): (boolean, string?)
	if not (profile.Machines and profile.Machines[Rebirth.RequiredMachine]) then
		return false, "Construis d'abord le Reality Core (rang 10) pour ouvrir le portail !"
	end
	return true, nil
end

-- Brain Cells gagnées : racine carrée des BrainCoins gagnés / RebirthCellUnit (4M -> 2, 9M -> 3, 25M -> 5), au moins 1
function Rebirth.brainCellsFor(earnedThisReality: number): number
	local cells = math.floor(math.sqrt(math.max(0, earnedThisReality) / GameConfig.RebirthCellUnit))
	return math.max(GameConfig.RebirthMinCells, cells)
end

function Rebirth.preview(profile): number
	return Rebirth.brainCellsFor(profile.Stats and profile.Stats.RealityCoins or 0)
end

-- Applique le Rebirth au profil (serveur seulement). template = Data/ProfileTemplate. Renvoie les Brain Cells gagnées.
function Rebirth.apply(profile, template): number
	local gained = Rebirth.preview(profile)
	local fresh = template()
	profile.BrainCells += gained
	profile.Rebirths += 1
	profile.BrainCoins = fresh.BrainCoins
	profile.Machines = fresh.Machines
	profile.Brainrots = fresh.Brainrots
	profile.Stats.RealityCoins = 0
	profile.Stats.BrainCellsEarned = (profile.Stats.BrainCellsEarned or 0) + gained
	-- Codex, Upgrades, Stats (sauf RealityCoins), GamePasses, Settings : gardés
	return gained
end

return Rebirth
