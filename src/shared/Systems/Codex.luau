-- Codex (Brainropedia) : enregistre les découvertes d'un joueur.
-- Une fiche = une combinaison corps + tête + accessoire (CodexId), 4 000 fiches dans le Monde 1.

local Shared = script.Parent.Parent
local Catalog = require(Shared.Brainrot.Catalog)

local Codex = {}

-- Enregistre un Brainrot. Renvoie true si c'est une nouvelle fiche.
function Codex.record(profile, brainrot): boolean
	local entry = profile.Codex[brainrot.CodexId]
	if entry then
		if Catalog.rarityRank(brainrot.Rarity) > Catalog.rarityRank(entry.Rarity) then
			entry.Rarity = brainrot.Rarity
		end
		if (brainrot.MutationLevel or 0) > 0 then
			entry.Mutated = true
		end
		return false
	end
	profile.Codex[brainrot.CodexId] = {
		At = os.time(),
		Rarity = brainrot.Rarity,
		Mutated = if (brainrot.MutationLevel or 0) > 0 then true else nil,
	}
	return true
end

function Codex.count(profile): number
	local n = 0
	for _ in profile.Codex do
		n += 1
	end
	return n
end

function Codex.total(): number
	return Catalog.codexSize()
end

function Codex.percent(profile): number
	return Codex.count(profile) / Codex.total() * 100
end

return Codex
