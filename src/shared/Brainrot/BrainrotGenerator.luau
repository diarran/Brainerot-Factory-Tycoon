--!strict
-- BrainrotGenerator : crée un Brainrot procédural (données uniquement, aucun visuel).
-- Utilisable côté serveur (génération officielle) et dans les tests.
-- Le visuel est fait par BrainrotBuilder à partir de ces données.

local HttpService = game:GetService("HttpService")

local Catalog = require(script.Parent.Catalog)

export type Brainrot = {
	Id: string,
	Name: string,
	Level: number,
	Rarity: string,
	MutationLevel: number, -- 0 = normal, +1 à chaque passage dans la Chambre de mutation (revenu x2 à chaque fois)
	Mutation: string?, -- « ERROR », « NULL » ou « 404 » (nil = pas muté)
	Instability: number, -- 0..100. Augmente à chaque fusion (10 / 25 / 50 / 100).
	BrainCoinPerSecond: number,
	World: string,
	Body: string,
	Head: string,
	Accessory: string,
	Effect: string,
	Color: string,
	CodexId: string,
	CreatedAt: number,
}

export type Options = {
	rng: Random?, -- pour des tirages reproductibles (tests)
	luck: number?, -- 1 = normal, 1.5 = gamepass Lucky (+50 % de chance rare)
	level: number?,
	world: string?,
	forceRarity: string?, -- vitrine / debug
}

local BASE_INCOME = 1 -- BrainCoins / seconde pour un Commun "moyen"
local LEVEL_BONUS = 1 -- +100 % de revenu par niveau au-dessus de 1 (niveau 3 = x3) ; les niveaux viennent des fusions

local Generator = {}

-- Tirage pondéré dans une liste { weight = n }.
-- weightFn permet de modifier les poids (ex : chance).
local function pickWeighted(list: { Catalog.Entry }, rng: Random, weightFn: ((Catalog.Entry, number) -> number)?)
	local total = 0
	local weights = table.create(#list)
	for i, entry in list do
		local w = if weightFn then weightFn(entry, i) else entry.weight
		weights[i] = w
		total += w
	end
	local roll = rng:NextNumber() * total
	for i, entry in list do
		roll -= weights[i]
		if roll <= 0 then
			return entry
		end
	end
	return list[#list]
end

-- La chance multiplie le poids de toutes les raretés au-dessus de Commun.
function Generator.rollRarity(rng: Random, luck: number?): Catalog.Entry
	local l = luck or 1
	return pickWeighted(Catalog.Rarities, rng, function(entry, index)
		return if index == 1 then entry.weight else entry.weight * l
	end)
end

function Generator.makeName(body: Catalog.Entry, head: Catalog.Entry, accessory: Catalog.Entry, mutation: string?): string
	-- Exemple du cahier des charges : tête TV + corps Banana + Rocket = "TV Banana Rocket"
	-- Muté : le mot de la mutation se glisse avant le corps = "TV ERROR Banana Rocket"
	local bodyName = if mutation then `{mutation} {body.name}` else body.name
	if head.id == body.id then
		return `Giga {bodyName} {accessory.name}`
	end
	return `{head.name} {bodyName} {accessory.name}`
end

function Generator.codexId(bodyId: string, headId: string, accessoryId: string): string
	return `{bodyId}:{headId}:{accessoryId}`
end

-- Revenu par seconde, recalculé à partir des pièces (permet de rééquilibrer sans toucher aux sauvegardes).
function Generator.computeIncome(b: {
	Rarity: string,
	Body: string,
	Head: string,
	Accessory: string,
	Effect: string,
	Color: string,
	Level: number,
	MutationLevel: number?,
}): number
	local rarity = Catalog.get("Rarity", b.Rarity)
	local body = Catalog.get("Body", b.Body)
	local head = Catalog.get("Head", b.Head)
	local acc = Catalog.get("Accessory", b.Accessory)
	local effect = Catalog.get("Effect", b.Effect)
	local color = Catalog.get("Color", b.Color)
	assert(rarity and body and head and acc and effect and color, "Brainrot invalide")

	local income = BASE_INCOME * rarity.mult * body.mult * head.mult * acc.mult * effect.mult * color.mult
	income *= 1 + LEVEL_BONUS * (b.Level - 1)
	-- Mutation : x2 par niveau de mutation
	if b.MutationLevel and b.MutationLevel > 0 then
		income *= 2 ^ b.MutationLevel
	end
	return math.floor(income * 10 + 0.5) / 10
end

function Generator.generate(options: Options?): Brainrot
	local opts: Options = options or {}
	local rng = opts.rng or Random.new()

	local rarity = if opts.forceRarity
		then assert(Catalog.get("Rarity", opts.forceRarity), "Rareté inconnue")
		else Generator.rollRarity(rng, opts.luck)
	local body = pickWeighted(Catalog.Bodies, rng)
	local head = pickWeighted(Catalog.Heads, rng)
	local accessory = pickWeighted(Catalog.Accessories, rng)
	local effect = pickWeighted(Catalog.Effects, rng)
	local color = pickWeighted(Catalog.Colors, rng)

	local brainrot: Brainrot = {
		Id = HttpService:GenerateGUID(false),
		Name = Generator.makeName(body, head, accessory),
		Level = opts.level or 1,
		Rarity = rarity.id,
		MutationLevel = 0,
		Instability = 0,
		BrainCoinPerSecond = 0,
		World = opts.world or "Internet",
		Body = body.id,
		Head = head.id,
		Accessory = accessory.id,
		Effect = effect.id,
		Color = color.id,
		CodexId = Generator.codexId(body.id, head.id, accessory.id),
		CreatedAt = os.time(),
	}
	brainrot.BrainCoinPerSecond = Generator.computeIncome(brainrot)
	return brainrot
end

return Generator
