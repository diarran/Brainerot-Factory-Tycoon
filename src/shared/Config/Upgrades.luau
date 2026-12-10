--!strict
-- Upgrades : le tableau d'améliorations (modèle Blender « UpgradeBoard » dans chaque parcelle).
--
-- Deux colonnes, comme sur le tableau :
--   JOUEUR     payées en BrainCoins   : vitesse de course, super saut
--   BRAINROTS  payées en Brain Cells  : revenus, chance de rareté, vitesse de production
-- Toutes les améliorations sont DÉFINITIVES : elles restent après le Rebirth « New Reality ».
--
--   id        identifiant stable (sauvegardé dans le DataStore : ne jamais le renommer)
--   costs     prix de chaque niveau (costs[1] = prix du niveau 1, etc.) ; le nombre de prix = niveau max
--   perLevel  effet d'un niveau (voir les fonctions plus bas)

export type Upgrade = {
	id: string,
	section: "Player" | "Brainrots",
	name: string,
	icon: string,
	description: string,
	currency: "BrainCoins" | "BrainCells",
	costs: { number },
	perLevel: number,
}

local List: { Upgrade } = {
	{
		id = "WalkSpeed",
		section = "Player",
		name = "Vitesse de course",
		icon = "👟",
		description = "Cours plus vite dans ton usine et dans le monde.",
		currency = "BrainCoins",
		costs = { 500, 2500, 10000, 40000, 150000 },
		perLevel = 3, -- +3 de vitesse par niveau (16 au départ, comme tous les jeux Roblox)
	},
	{
		id = "Jump",
		section = "Player",
		name = "Super saut",
		icon = "🦘",
		description = "Saute plus haut.",
		currency = "BrainCoins",
		costs = { 300, 1500, 6000, 25000, 100000 },
		perLevel = 1.5, -- +1,5 stud de hauteur de saut par niveau (7,2 au départ)
	},
	{
		id = "Income",
		section = "Brainrots",
		name = "Revenus",
		icon = "💰",
		description = "Tous tes Brainrots rapportent plus de BrainCoins.",
		currency = "BrainCells",
		costs = { 1, 2, 3, 5, 8 },
		perLevel = 0.3, -- +30 % par niveau
	},
	{
		id = "Luck",
		section = "Brainrots",
		name = "Chance de rareté",
		icon = "🍀",
		description = "Plus de chances d'avoir des Brainrots rares (générateurs et fusions).",
		currency = "BrainCells",
		costs = { 1, 2, 4, 6, 9 },
		perLevel = 0.2, -- +20 % par niveau
	},
	{
		id = "Speed",
		section = "Brainrots",
		name = "Vitesse de production",
		icon = "⚡",
		description = "Tes générateurs fabriquent les Brainrots plus vite.",
		currency = "BrainCells",
		costs = { 2, 3, 5, 7, 10 },
		perLevel = 0.1, -- -10 % de temps d'attente par niveau
	},
}

local byId: { [string]: Upgrade } = {}
for _, u in List do
	byId[u.id] = u
end

local Upgrades = {}
Upgrades.List = List
Upgrades.BaseWalkSpeed = 16
Upgrades.BaseJumpHeight = 7.2

function Upgrades.get(id: string): Upgrade?
	return byId[id]
end

function Upgrades.level(profile: any, id: string): number
	return (profile.Upgrades and profile.Upgrades[id]) or 0
end

function Upgrades.maxLevel(u: Upgrade): number
	return #u.costs
end

-- Prix du prochain niveau, ou nil si l'amélioration est au maximum
function Upgrades.nextCost(profile: any, id: string): number?
	local u = byId[id]
	if not u then
		return nil
	end
	return u.costs[Upgrades.level(profile, id) + 1]
end

function Upgrades.wallet(profile: any, u: Upgrade): number
	return if u.currency == "BrainCells" then profile.BrainCells or 0 else profile.BrainCoins or 0
end

-- Peut-on acheter le prochain niveau ? Renvoie (ok, raison)
function Upgrades.canBuy(profile: any, id: string): (boolean, string?)
	local u = byId[id]
	if not u then
		return false, "Amélioration inconnue"
	end
	local cost = Upgrades.nextCost(profile, id)
	if not cost then
		return false, "Déjà au maximum !"
	end
	if Upgrades.wallet(profile, u) < cost then
		return false, if u.currency == "BrainCells"
			then "Pas assez de Brain Cells : fais un Rebirth au portail New Reality !"
			else "Pas assez de BrainCoins"
	end
	return true, nil
end

-- Effets (utilisés par Economy et par le serveur pour le personnage)
function Upgrades.walkSpeed(profile: any): number
	return Upgrades.BaseWalkSpeed + byId.WalkSpeed.perLevel * Upgrades.level(profile, "WalkSpeed")
end

function Upgrades.jumpHeight(profile: any): number
	return Upgrades.BaseJumpHeight + byId.Jump.perLevel * Upgrades.level(profile, "Jump")
end

function Upgrades.incomeMultiplier(profile: any): number
	return 1 + byId.Income.perLevel * Upgrades.level(profile, "Income")
end

function Upgrades.luckMultiplier(profile: any): number
	return 1 + byId.Luck.perLevel * Upgrades.level(profile, "Luck")
end

-- Multiplie le temps d'attente des générateurs (0,5 = deux fois plus rapide)
function Upgrades.intervalMultiplier(profile: any): number
	return math.max(0.3, 1 - byId.Speed.perLevel * Upgrades.level(profile, "Speed"))
end

-- Texte de l'effet à un niveau donné (affiché dans le tableau)
function Upgrades.effectText(u: Upgrade, level: number): string
	if u.id == "WalkSpeed" then
		return `Vitesse {Upgrades.BaseWalkSpeed + u.perLevel * level}`
	elseif u.id == "Jump" then
		return `Saut {string.format("%.1f", Upgrades.BaseJumpHeight + u.perLevel * level)}`
	elseif u.id == "Speed" then
		return `-{math.floor(u.perLevel * level * 100 + 0.5)} % d'attente`
	end
	return `+{math.floor(u.perLevel * level * 100 + 0.5)} %`
end

return Upgrades
