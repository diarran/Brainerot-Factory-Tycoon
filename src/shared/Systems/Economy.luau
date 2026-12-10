-- Economy : règles de calcul partagées par le serveur (vérité) et l'interface (affichage).
-- Fonctions pures : elles lisent un profil et renvoient un chiffre, sans rien modifier.

local Shared = script.Parent.Parent
local GameConfig = require(Shared.Config.GameConfig)
local Machines = require(Shared.Config.Machines)

local Economy = {}

-- Multiplicateur global de revenu.
-- Futur : Brain Cells (bonus permanent), gamepass x2 Revenus, Réacteur...
function Economy.incomeMultiplier(profile): number
	local mult = 1
	mult *= 1 + 0.1 * (profile.BrainCells or 0) -- +10 % par Brain Cell (Rebirth)
	if profile.GamePasses and profile.GamePasses.DoubleRevenue then
		mult *= 2
	end
	return mult
end

-- BrainCoins gagnés par seconde par tout l'atelier
function Economy.incomePerSecond(profile, incomeOf: (any) -> number): number
	local total = 0
	for _, b in profile.Brainrots do
		total += incomeOf(b)
	end
	return total * Economy.incomeMultiplier(profile)
end

function Economy.slotCount(profile): number
	local slots = GameConfig.BaseSlots
	if profile.GamePasses and profile.GamePasses.ExtraSlot then
		slots += 2
	end
	if profile.Machines and profile.Machines.Storage then
		slots += GameConfig.StorageSlots
	end
	return math.min(slots, GameConfig.MaxSlots)
end

function Economy.sellPrice(brainCoinPerSecond: number): number
	return math.max(GameConfig.MinSellPrice, math.floor(brainCoinPerSecond * GameConfig.SellMultiplier))
end

function Economy.generatorInterval(profile): number
	if profile.Machines.Conveyor then
		return GameConfig.GeneratorIntervalWithConveyor
	end
	return GameConfig.GeneratorInterval
end

-- Chance de rareté (1 = normal). Futur : gamepass Lucky (+50 %), Laboratoire, Brain Cells.
function Economy.luck(profile): number
	local luck = 1
	if profile.GamePasses and profile.GamePasses.Lucky then
		luck *= 1.5
	end
	return luck
end

-- Rang le plus haut possédé
function Economy.highestRank(profile): number
	local best = 0
	for _, m in Machines.List do
		if profile.Machines[m.id] then
			best = math.max(best, m.rank)
		end
	end
	return best
end

-- Peut-on acheter cette machine ? Renvoie (ok, raison)
function Economy.canBuy(profile, machineId: string): (boolean, string?)
	local m = Machines.get(machineId)
	if not m then
		return false, "Machine inconnue"
	end
	if profile.Machines[m.id] then
		return false, "Déjà achetée"
	end
	if not m.available then
		return false, "Bientôt disponible !"
	end
	if m.rank > Economy.highestRank(profile) + 1 then
		local previous = Machines.List[m.rank - 1]
		return false, `Achète d'abord : {previous and previous.name or "le rang précédent"}`
	end
	if profile.BrainCoins < m.cost then
		return false, "Pas assez de BrainCoins"
	end
	return true, nil
end

return Economy
