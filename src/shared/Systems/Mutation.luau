-- Mutation (rang 6, Chambre de mutation) — STRUCTURE PRÊTE, pas encore branchée au jeu.
--
-- Cahier des charges : à 100 % d'Instabilité, le Brainrot mute.
--   Exemples : « TV ERROR Shark », « NULL Banana », « 404 Toilet ».
--   Une mutation donne plus d'argent (Generator.computeIncome : x2 par niveau de mutation),
--   de nouveaux visuels et une fiche spéciale dans le Codex (CodexEntry.Mutated).
-- Les champs Instability et MutationLevel existent déjà dans chaque Brainrot sauvegardé.

local Mutation = {}

Mutation.Threshold = 100
Mutation.Tags = { "ERROR", "NULL", "404" }

function Mutation.isReady(brainrot): boolean
	return (brainrot.Instability or 0) >= Mutation.Threshold
end

-- À écrire avec la Chambre de mutation : ajoute un tag au nom, monte MutationLevel,
-- remet l'Instabilité à 0 et recalcule le revenu.
function Mutation.mutate(_brainrot, _rng: Random?): any
	error("Mutation.mutate : arrive avec la Chambre de mutation (rang 6)")
end

return Mutation
