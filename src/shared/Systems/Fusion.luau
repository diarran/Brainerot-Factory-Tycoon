-- Fusion (rang 4, Fusionneur) : 2 ou 3 Brainrots deviennent UNE nouvelle créature.
--
-- Règles (cahier des charges, sections 7 et 8) :
--   * fusion normale = 2 Brainrots, fusion avancée = 3 Brainrots
--   * la créature prend le corps d'un parent, la tête d'un autre, l'accessoire d'un troisième
--     ex : Banana + TV + Shark = « TV Banana Shark »
--   * niveau = somme des niveaux des parents (revenu x niveau) : la créature vaut à peu près ses parents réunis,
--     mais n'occupe qu'une place dans l'atelier
--   * rareté = meilleure rareté des parents, avec une chance de monter d'un cran
--   * coût en BrainCoins, qui augmente selon la rareté et le niveau des parents
--   * chaque fusion ajoute de l'Instabilité : 10 % -> 25 % -> 50 % -> 100 % ; à 100 % le Brainrot
--     peut muter dans la Chambre de mutation (voir Mutation)
--   * une mutation déjà obtenue par un parent est gardée (le meilleur niveau de mutation)
--
-- Fonctions pures : le serveur (FactoryService) les utilise pour la vraie fusion,
-- l'interface pour afficher le coût et l'Instabilité avant de fusionner.

local HttpService = game:GetService("HttpService")

local Shared = script.Parent.Parent
local Catalog = require(Shared.Brainrot.Catalog)
local Generator = require(Shared.Brainrot.BrainrotGenerator)

local Fusion = {}

Fusion.MinInputs = 2
Fusion.MaxInputs = 3
Fusion.BaseCost = 50

-- Instabilité après une fusion (cahier des charges, section 8)
Fusion.InstabilitySteps = { 10, 25, 50, 100 }

-- Chance de monter d'une rareté : 2 parents / 3 parents, et bonus si tous ont la même rareté
Fusion.UpgradeChance = { [2] = 0.2, [3] = 0.45 }
Fusion.SameRarityBonus = 0.15

function Fusion.cost(inputs: { any }): number
	local total = 0
	for _, b in inputs do
		local rank = Catalog.rarityRank(b.Rarity)
		total += Fusion.BaseCost * (3 ^ (rank - 1)) * (b.Level or 1)
	end
	return math.floor(total)
end

-- Instabilité de la créature : la marche suivante au-dessus du parent le plus instable
function Fusion.instabilityFor(inputs: { any }): number
	local worst = 0
	for _, b in inputs do
		worst = math.max(worst, b.Instability or 0)
	end
	for _, step in Fusion.InstabilitySteps do
		if step > worst then
			return step
		end
	end
	return Fusion.InstabilitySteps[#Fusion.InstabilitySteps]
end

-- Chance (0..1) que la créature monte d'une rareté
function Fusion.upgradeChance(inputs: { any }, luck: number?): number
	local best = 0
	local same = true
	for _, b in inputs do
		best = math.max(best, Catalog.rarityRank(b.Rarity))
		if b.Rarity ~= inputs[1].Rarity then
			same = false
		end
	end
	if best >= #Catalog.Rarities then
		return 0
	end
	local chance = Fusion.UpgradeChance[#inputs] or 0
	if same then
		chance += Fusion.SameRarityBonus
	end
	return math.min(0.9, chance * (luck or 1))
end

-- Vérifie une liste de parents. Renvoie (ok, raison)
function Fusion.validate(inputs: { any }): (boolean, string?)
	if #inputs < Fusion.MinInputs then
		return false, "Choisis au moins 2 Brainrots"
	end
	if #inputs > Fusion.MaxInputs then
		return false, "3 Brainrots maximum"
	end
	local seen = {}
	for _, b in inputs do
		if seen[b.Id] then
			return false, "Le même Brainrot deux fois ?"
		end
		seen[b.Id] = true
	end
	return true, nil
end

local function shuffled(list: { any }, rng: Random): { any }
	local copy = table.clone(list)
	for i = #copy, 2, -1 do
		local j = rng:NextInteger(1, i)
		copy[i], copy[j] = copy[j], copy[i]
	end
	return copy
end

-- Crée la nouvelle créature (données seulement). options : rng, luck, world
function Fusion.combine(inputs: { any }, options: { rng: Random?, luck: number?, world: string? }?): any
	local opts = options or {}
	local rng = opts.rng or Random.new()
	local order = shuffled(inputs, rng)
	local a, b = order[1], order[2]
	local c = order[3] or order[rng:NextInteger(1, 2)]

	-- rareté
	local bestRank, totalLevel, mutationLevel, mutationTag = 1, 0, 0, nil
	for _, p in inputs do
		bestRank = math.max(bestRank, Catalog.rarityRank(p.Rarity))
		totalLevel += p.Level or 1
		if (p.MutationLevel or 0) > mutationLevel then
			mutationLevel = p.MutationLevel
			mutationTag = p.Mutation
		end
	end
	local upgraded = rng:NextNumber() < Fusion.upgradeChance(inputs, opts.luck)
	local rank = math.min(#Catalog.Rarities, bestRank + (if upgraded then 1 else 0))

	-- effet : on garde de préférence un effet spécial
	local effects = {}
	for _, p in inputs do
		if p.Effect ~= "None" then
			table.insert(effects, p.Effect)
		end
	end
	local effect = if #effects > 0 then effects[rng:NextInteger(1, #effects)] else "None"

	local body = assert(Catalog.get("Body", a.Body))
	local head = assert(Catalog.get("Head", b.Head))
	local acc = assert(Catalog.get("Accessory", c.Accessory))

	local child = {
		Id = HttpService:GenerateGUID(false),
		Name = "",
		Level = totalLevel,
		Rarity = Catalog.Rarities[rank].id,
		MutationLevel = mutationLevel,
		Mutation = if mutationLevel > 0 then mutationTag else nil,
		Instability = Fusion.instabilityFor(inputs),
		BrainCoinPerSecond = 0,
		World = opts.world or a.World or "Internet",
		Body = body.id,
		Head = head.id,
		Accessory = acc.id,
		Effect = effect,
		Color = order[rng:NextInteger(1, #order)].Color,
		CodexId = Generator.codexId(body.id, head.id, acc.id),
		CreatedAt = os.time(),
	}
	child.Name = Generator.makeName(body, head, acc, child.Mutation)
	child.BrainCoinPerSecond = Generator.computeIncome(child)
	return child, upgraded
end

return Fusion
