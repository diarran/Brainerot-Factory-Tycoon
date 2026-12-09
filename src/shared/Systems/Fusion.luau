-- Fusion (rang 4, Fusionneur) — STRUCTURE PRÊTE, pas encore branchée au jeu.
--
-- Cahier des charges :
--   * fusion normale = 2 Brainrots, fusion avancée = 3 Brainrots
--   * exemple : Banana + Shark = « Banana Shark » ; Banana + TV + Shark = « TV Banana Shark »
--   * coût en BrainCoins, qui augmente selon la rareté et le niveau
--   * chaque fusion ajoute de l'Instabilité : 10 % -> 25 % -> 50 % -> 100 % (voir Mutation)
--
-- Branchement prévu : FactoryService reçoit l'action « Fuse » (ids des Brainrots), vérifie le coût
-- avec Fusion.cost, retire les Brainrots du profil, ajoute le résultat de Fusion.combine, puis
-- appelle Mutation.applyInstability.

local Shared = script.Parent.Parent
local Catalog = require(Shared.Brainrot.Catalog)

local Fusion = {}

Fusion.MinInputs = 2
Fusion.MaxInputs = 3
Fusion.BaseCost = 50

-- Instabilité totale après la Nième fusion d'un Brainrot (cahier des charges, section 8)
Fusion.InstabilitySteps = { 10, 25, 50, 100 }

function Fusion.cost(inputs: { any }): number
	local total = 0
	for _, b in inputs do
		local rank = Catalog.rarityRank(b.Rarity)
		total += Fusion.BaseCost * (3 ^ (rank - 1)) * (b.Level or 1)
	end
	return math.floor(total)
end

function Fusion.instabilityAfter(fusionCount: number): number
	return Fusion.InstabilitySteps[math.clamp(fusionCount, 1, #Fusion.InstabilitySteps)]
end

-- À écrire avec le Fusionneur : choisit corps / tête / accessoire parmi les parents,
-- monte le niveau, compose le nom (« TV Banana Shark ») et recalcule le revenu.
function Fusion.combine(_inputs: { any }, _rng: Random?): any
	error("Fusion.combine : arrive avec le Fusionneur (rang 4)")
end

return Fusion
