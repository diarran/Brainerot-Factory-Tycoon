-- Economy : règles de calcul partagées par le serveur (vérité) et l'interface (affichage).
-- Fonctions pures : elles lisent un profil et renvoient un chiffre, sans rien modifier.

local Shared = script.Parent.Parent
local GameConfig = require(Shared.Config.GameConfig)
local Machines = require(Shared.Config.Machines)
local Upgrades = require(Shared.Config.Upgrades)
local Codex = require(Shared.Systems.Codex)

local Economy = {}

-- Multiplicateur global de revenu : amélioration « Revenus » (Brain Cells), paliers de la Brainropedia,
-- Réacteur, Reality Core, gamepasses x2 Revenus et VIP.
-- Les Brain Cells ne donnent plus de bonus toutes seules : on les dépense au tableau d'améliorations.
function Economy.incomeMultiplier(profile): number
	local mult = Upgrades.incomeMultiplier(profile) * Codex.incomeMultiplier(profile)
	local owned = profile.Machines or {}
	if owned.Reactor then
		mult *= GameConfig.ReactorIncomeMult
	end
	if owned.RealityCore then
		mult *= GameConfig.RealityCoreIncomeMult
	end
	local passes = profile.GamePasses or {}
	if passes.DoubleRevenue then
		mult *= GameConfig.PassDoubleRevenueMult
	end
	if passes.VIP then
		mult *= GameConfig.PassVipIncomeMult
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
		slots += GameConfig.PassExtraSlots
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
	local interval = if profile.Machines.Conveyor then GameConfig.GeneratorIntervalWithConveyor else GameConfig.GeneratorInterval
	if profile.Machines.QuantumGenerator then
		interval *= GameConfig.QuantumIntervalMult
	end
	interval *= Upgrades.intervalMultiplier(profile)
	return math.max(1, math.floor(interval * 10 + 0.5) / 10)
end

-- Chance de rareté (1 = normal) : gamepass Lucky (+50 %), Laboratoire, amélioration « Chance » (Brain Cells).
function Economy.luck(profile): number
	local luck = Upgrades.luckMultiplier(profile)
	if profile.Machines and profile.Machines.Laboratory then
		luck *= GameConfig.LaboratoryLuckMult
	end
	if profile.GamePasses and profile.GamePasses.Lucky then
		luck *= GameConfig.PassLuckyMult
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
