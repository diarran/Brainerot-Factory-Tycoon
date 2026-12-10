-- Codex (Brainropedia) : les découvertes d'un joueur et les récompenses de palier.
-- Une fiche = une combinaison corps + tête + accessoire (CodexId « Shark:TV:Crown »), 4 000 fiches dans le Monde 1.
-- Une fiche peut aussi être obtenue en version mutée (ERROR / NULL / 404) : elle devient une « fiche mutée ».
-- La Brainropedia est gardée au Rebirth, ses récompenses (Config/CodexRewards) aussi.
--
-- Fonctions pures (sauf record et claim qui modifient le profil) : utilisées par le serveur ET l'interface.

local Shared = script.Parent.Parent
local Catalog = require(Shared.Brainrot.Catalog)
local CodexRewards = require(Shared.Config.CodexRewards)

local Codex = {}

-- Enregistre un Brainrot. Renvoie true si c'est une nouvelle fiche.
-- Deuxième résultat : true si c'est la première fois que cette fiche est obtenue mutée.
function Codex.record(profile, brainrot): (boolean, boolean)
	local mutation = brainrot.Mutation
	local mutated = (brainrot.MutationLevel or 0) > 0
	local entry = profile.Codex[brainrot.CodexId]
	if entry then
		if Catalog.rarityRank(brainrot.Rarity) > Catalog.rarityRank(entry.Rarity) then
			entry.Rarity = brainrot.Rarity
		end
		local newMutated = false
		if mutated then
			newMutated = not entry.Mutated
			entry.Mutated = true
			if mutation then
				entry.Tags = entry.Tags or {}
				entry.Tags[mutation] = true
			end
		end
		return false, newMutated
	end
	profile.Codex[brainrot.CodexId] = {
		At = os.time(),
		Rarity = brainrot.Rarity,
		Mutated = if mutated then true else nil,
		Tags = if mutated and mutation then { [mutation] = true } else nil,
	}
	return true, mutated
end

function Codex.count(profile): number
	local n = 0
	for _ in profile.Codex do
		n += 1
	end
	return n
end

-- Nombre de fiches mutées
function Codex.mutatedCount(profile): number
	local n = 0
	for _, entry in profile.Codex do
		if entry.Mutated then
			n += 1
		end
	end
	return n
end

function Codex.total(): number
	return Catalog.codexSize()
end

function Codex.percent(profile): number
	return Codex.count(profile) / Codex.total() * 100
end

-- Texte « 12,5 % » (virgule française, 1 décimale, 2 sous 1 %)
function Codex.percentText(count: number): string
	local pct = count / Codex.total() * 100
	local text = if pct > 0 and pct < 1 then string.format("%.2f", pct) else string.format("%.1f", pct)
	text = string.gsub(text, "%.0+$", "")
	return (string.gsub(text, "%.", ",")) .. " %"
end

---------------------------------------------------------------------------
-- Récompenses de palier
---------------------------------------------------------------------------
function Codex.progress(profile, tier: CodexRewards.Tier, counts: { Fiches: number, Mutees: number }?): number
	if counts then
		return counts[tier.kind]
	end
	return if tier.kind == "Mutees" then Codex.mutatedCount(profile) else Codex.count(profile)
end

function Codex.isClaimed(profile, tierId: string): boolean
	return profile.CodexRewards ~= nil and profile.CodexRewards[tierId] == true
end

-- Paliers atteints mais pas encore réclamés
function Codex.claimable(profile): { CodexRewards.Tier }
	local counts = { Fiches = Codex.count(profile), Mutees = Codex.mutatedCount(profile) }
	local list = {}
	for _, tier in CodexRewards.List do
		if not Codex.isClaimed(profile, tier.id) and counts[tier.kind] >= tier.goal then
			table.insert(list, tier)
		end
	end
	return list
end

-- Bonus de revenus définitif des paliers réclamés (1 = aucun bonus, 1,25 = +25 %)
function Codex.incomeMultiplier(profile): number
	local bonus = 0
	if profile.CodexRewards then
		for id, claimed in profile.CodexRewards do
			local tier = CodexRewards.get(id)
			if claimed and tier then
				bonus += tier.income
			end
		end
	end
	return 1 + bonus
end

-- Réclame un palier (serveur). Renvoie (ok, palier ou raison)
function Codex.claim(profile, tierId: string): (boolean, any)
	local tier = CodexRewards.get(tierId)
	if not tier then
		return false, "Récompense inconnue"
	end
	if Codex.isClaimed(profile, tierId) then
		return false, "Déjà réclamée"
	end
	if Codex.progress(profile, tier) < tier.goal then
		return false, "Pas encore assez de fiches !"
	end
	profile.CodexRewards = profile.CodexRewards or {}
	profile.CodexRewards[tierId] = true
	profile.BrainCells += tier.cells
	return true, tier
end

return Codex
