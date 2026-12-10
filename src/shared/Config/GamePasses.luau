--!strict
-- GamePasses : les 5 gamepasses du jeu (achats en Robux, une seule fois, pour toujours).
--
-- ▶ À FAIRE PAR TOI (une fois) : créer les gamepasses sur le Creator Hub, puis coller ici leur numéro (« Asset ID »)
--   à la place du 0 de chaque ligne « id = 0 ». Le pas-à-pas est dans LISEZMOI.md (section « Créer les gamepasses »).
--
--   * id = 0  -> gamepass pas encore créée : dans Roblox Studio, le bouton de la boutique l'active GRATUITEMENT
--               pour tester (rien n'est acheté, rien n'est sauvegardé) ; sur les vrais serveurs, elle est marquée
--               « Bientôt ».
--   * price   -> prix conseillé, affiché seulement si Roblox ne répond pas. Le VRAI prix est celui que tu mets sur
--               le Creator Hub : le jeu le lit chez Roblox et l'affiche tout seul.
--
-- Les effets sont réglés dans GameConfig (section « Gamepasses ») et appliqués par Systems/Economy
-- (x2 Revenus, VIP, Lucky, Slots) et FactoryService (Auto Fusion).

export type Pass = {
	key: string, -- nom interne (profil.GamePasses[key]) : ne jamais le changer
	id: number, -- numéro de la gamepass sur Roblox (Creator Hub > Monétisation > Passes > ⋯ > Copier l'ID)
	price: number, -- prix conseillé en Robux (cahier des charges)
	name: string,
	icon: string,
	color: string,
	short: string, -- une ligne sur la carte de la boutique
	details: { string }, -- ce que la gamepass fait, en détail (fenêtre de la boutique)
}

local GamePasses = {}

GamePasses.List = {
	{
		key = "DoubleRevenue",
		id = 0,
		price = 399,
		name = "x2 Revenus",
		icon = "💰",
		color = "#ffd23f",
		short = "Tous tes BrainCoins comptent double, pour toujours.",
		details = {
			"Revenus de toute l'usine x2.",
			"S'ajoute aux autres bonus (Réacteur, Reality Core, améliorations, Brainropedia).",
			"Gardé après chaque Rebirth.",
		},
	},
	{
		key = "AutoFusion",
		id = 0,
		price = 499,
		name = "Auto Fusion",
		icon = "🧬",
		color = "#ff3fb4",
		short = "Atelier plein ? Le Fusionneur fait de la place tout seul.",
		details = {
			"Quand ton atelier est plein et qu'un Brainrot attend au générateur, le Fusionneur fusionne tout seul tes 2 Brainrots les plus faibles.",
			"La fusion coûte les BrainCoins habituels. Les Brainrots instables à 100 % (prêts à muter) ne sont jamais pris.",
			"Il faut avoir acheté le Fusionneur (rang 4). Tu peux l'arrêter et le remettre quand tu veux.",
		},
	},
	{
		key = "Lucky",
		id = 0,
		price = 599,
		name = "Lucky",
		icon = "🍀",
		color = "#50dc6e",
		short = "Plus de chances d'avoir des Brainrots rares.",
		details = {
			"Chance de rareté x1,5 au générateur et dans les fusions.",
			"Les vraies chances, avec et sans Lucky, sont affichées juste en dessous.",
		},
	},
	{
		key = "VIP",
		id = 0,
		price = 299,
		name = "VIP",
		icon = "⭐",
		color = "#22e4ff",
		short = "Badge VIP, nom doré dans le chat et +20 % de revenus.",
		details = {
			"Badge ⭐ VIP au-dessus de ton personnage, visible par tout le monde.",
			"Ton nom en doré dans le chat, avec [VIP] devant.",
			"+20 % de revenus pour toujours.",
		},
	},
	{
		key = "ExtraSlot",
		id = 0,
		price = 199,
		name = "+2 Places",
		icon = "📦",
		color = "#c7a2ff",
		short = "2 places de plus dans ton atelier.",
		details = {
			"Ton atelier accueille 2 Brainrots de plus (10 au lieu de 8, et 12 avec le Stockage).",
			"Les 2 nouvelles places sont au fond de l'atelier, de chaque côté de l'entrée.",
		},
	},
} :: { Pass }

local byKey: { [string]: Pass } = {}
local byId: { [number]: Pass } = {}
for _, pass in GamePasses.List do
	byKey[pass.key] = pass
	if pass.id > 0 then
		byId[pass.id] = pass
	end
end

function GamePasses.get(key: string): Pass?
	return byKey[key]
end

function GamePasses.fromId(id: number): Pass?
	return byId[id]
end

function GamePasses.isConfigured(pass: Pass): boolean
	return pass.id > 0
end

return GamePasses
