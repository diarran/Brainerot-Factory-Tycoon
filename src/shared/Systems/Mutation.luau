-- Mutation (rang 6, Chambre de mutation).
--
-- Cahier des charges : à 100 % d'Instabilité, le Brainrot peut muter.
--   Exemples : « TV ERROR Shark », « NULL Banana », « 404 Toilet ».
--   * le mot de la mutation entre dans le nom (Generator.makeName)
--   * MutationLevel +1 : revenu x2 à chaque mutation (Generator.computeIncome)
--   * nouveaux visuels : effet modélisé dans Blender au-dessus de la tête (blender/mutation_parts.py)
--     + clignotement « glitch » (client/WorldFx)
--   * fiche spéciale « mutée » dans le Brainropedia (CodexEntry.Mutated)
--   * l'Instabilité retombe à 0 : on peut refusionner pour muter encore

local Shared = script.Parent.Parent
local Catalog = require(Shared.Brainrot.Catalog)
local Generator = require(Shared.Brainrot.BrainrotGenerator)

local Mutation = {}

Mutation.Threshold = 100
Mutation.Tags = { "ERROR", "NULL", "404" }

-- Texte et couleur de chaque mutation (interface)
Mutation.Info = {
	ERROR = { color = "#ff2b3d", text = "ERROR" },
	NULL = { color = "#b06bff", text = "NULL" },
	["404"] = { color = "#22e6ff", text = "404" },
}

function Mutation.isReady(brainrot): boolean
	return (brainrot.Instability or 0) >= Mutation.Threshold
end

-- Fait muter le Brainrot (modifie la table et la renvoie)
function Mutation.mutate(brainrot, rng: Random?): any
	local r = rng or Random.new()
	brainrot.Mutation = Mutation.Tags[r:NextInteger(1, #Mutation.Tags)]
	brainrot.MutationLevel = (brainrot.MutationLevel or 0) + 1
	brainrot.Instability = 0
	local body = assert(Catalog.get("Body", brainrot.Body))
	local head = assert(Catalog.get("Head", brainrot.Head))
	local acc = assert(Catalog.get("Accessory", brainrot.Accessory))
	brainrot.Name = Generator.makeName(body, head, acc, brainrot.Mutation)
	brainrot.BrainCoinPerSecond = Generator.computeIncome(brainrot)
	return brainrot
end

return Mutation
