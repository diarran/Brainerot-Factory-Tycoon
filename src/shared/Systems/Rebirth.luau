-- Rebirth « New Reality » — STRUCTURE PRÊTE, pas encore branchée au jeu.
--
-- Cahier des charges :
--   remis à zéro : usine (Machines), argent (BrainCoins), Brainrots
--   gardé        : Brain Cells, Codex, statistiques
--   gain         : 1 Brain Cell + bonus selon la progression
-- Le bonus des Brain Cells est déjà appliqué aux revenus (Economy.incomeMultiplier : +10 % chacune).

local Rebirth = {}

-- Condition prévue : posséder le Reality Core (rang 10)
Rebirth.RequiredMachine = "RealityCore"

function Rebirth.canRebirth(profile): boolean
	return profile.Machines[Rebirth.RequiredMachine] == true
end

-- 1 Brain Cell + 1 par tranche de x10 BrainCoins gagnés au-delà de 1 million pendant cette réalité
function Rebirth.brainCellsFor(earnedThisReality: number): number
	local bonus = if earnedThisReality > 1e6 then math.floor(math.log10(earnedThisReality / 1e6)) else 0
	return 1 + bonus
end

-- Applique le Rebirth au profil (à appeler côté serveur seulement)
function Rebirth.apply(profile, earnedThisReality: number, template): number
	local gained = Rebirth.brainCellsFor(earnedThisReality)
	local fresh = template()
	profile.BrainCells += gained
	profile.Rebirths += 1
	profile.BrainCoins = fresh.BrainCoins
	profile.Machines = fresh.Machines
	profile.Brainrots = fresh.Brainrots
	-- Codex, Stats, GamePasses : gardés
	return gained
end

return Rebirth
