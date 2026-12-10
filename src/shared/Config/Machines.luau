--!strict
-- Machines : les 10 rangs de l'usine (cahier des charges, section 9).
--
--   id        identifiant stable (sauvegardé dans le DataStore : ne jamais le renommer)
--   rank      ordre de déblocage : on ne peut acheter le rang N qu'après le rang N-1
--   cost      prix en BrainCoins (les boutons d'achat modélisés dans Blender affichent 15 / 100 / 500 / 2K / 10K / 50K / 250K / 1M / 5M)
--   pad       bouton d'achat physique de la parcelle (modèle Blender « BuyPad_<couleur> »), ou nil
--             (rangs 7 à 10 : boutons sur l'allée centrale, devant chaque machine)
--   models    pièces de la parcelle (modèles Blender) qui apparaissent quand la machine est achetée :
--             nom du modèle + position locale dans la parcelle (x, z), comme dans InternetWorldLayout.json
--   available false = machine visible dans la boutique mais pas encore programmée (« Bientôt »)

export type ModelRef = { name: string, x: number, z: number }

export type Machine = {
	id: string,
	rank: number,
	name: string,
	description: string,
	cost: number,
	pad: string?,
	models: { ModelRef },
	available: boolean,
}

local Machines: { Machine } = {
	{
		id = "Generator",
		rank = 1,
		name = "Générateur",
		description = "Fabrique un nouveau Brainrot toutes les quelques secondes.",
		cost = 0,
		models = { { name = "Generator", x = -32, z = 16 } },
		available = true,
	},
	{
		id = "Conveyor",
		rank = 2,
		name = "Convoyeur",
		description = "Les Brainrots vont tout seuls à l'atelier, et la production va plus vite.",
		cost = 15,
		pad = "BuyPad_lime",
		models = { { name = "Conveyor", x = -23.5, z = 16 }, { name = "Conveyor", x = -15.5, z = 16 } },
		available = true,
	},
	{
		id = "Generator2",
		rank = 3,
		name = "Deuxième générateur",
		description = "Un générateur de plus : deux fois plus de Brainrots !",
		cost = 100,
		pad = "BuyPad_cyan",
		models = { { name = "Generator", x = -32, z = 27 } },
		available = true,
	},
	{
		id = "Fuser",
		rank = 4,
		name = "Fusionneur",
		description = "Fusionne 2 ou 3 Brainrots en une nouvelle créature plus forte.",
		cost = 500,
		pad = "BuyPad_yellow",
		models = { { name = "Fuser", x = -7, z = 16 }, { name = "Conveyor", x = 1.5, z = 16 } },
		available = true,
	},
	{
		id = "Storage",
		rank = 5,
		name = "Stockage",
		description = "+2 places dans l'atelier pour tes Brainrots.",
		cost = 2000,
		pad = "BuyPad_orange",
		models = { { name = "Storage", x = 21.5, z = 16 }, { name = "Conveyor", x = 9.5, z = 16 } },
		available = true,
	},
	{
		id = "MutationChamber",
		rank = 6,
		name = "Chambre de mutation",
		description = "Fait muter les Brainrots instables à 100 % (ERROR, NULL, 404) : revenu x2 !",
		cost = 10000,
		pad = "BuyPad_pink",
		models = { { name = "MutationChamber", x = -29, z = -5 }, { name = "Conveyor", x = 21.5, z = 6.5 } },
		available = true,
	},
	{
		id = "Reactor",
		rank = 7,
		name = "Réacteur",
		description = "Revenus de toute l'usine x1,5 !",
		cost = 50000,
		pad = "BuyPad_violet",
		models = { { name = "Reactor", x = -11, z = -5 } },
		available = true,
	},
	{
		id = "Laboratory",
		rank = 8,
		name = "Laboratoire",
		description = "Chance de Brainrots rares x1,5 (générateurs et fusions).",
		cost = 250000,
		pad = "BuyPad_red",
		models = { { name = "Laboratory", x = 9, z = -5 } },
		available = true,
	},
	{
		id = "QuantumGenerator",
		rank = 9,
		name = "Générateur quantique",
		description = "Tes générateurs vont 2 fois plus vite !",
		cost = 1000000,
		pad = "BuyPad_blue",
		models = { { name = "QuantumGenerator", x = 29, z = -5 } },
		available = true,
	},
	{
		id = "RealityCore",
		rank = 10,
		name = "Reality Core",
		description = "Revenus x2 et ouvre le portail New Reality (Rebirth) !",
		cost = 5000000,
		pad = "BuyPad_white",
		models = { { name = "RealityCore", x = 0, z = -22 } },
		available = true,
	},
}

local byId: { [string]: Machine } = {}
for _, m in Machines do
	byId[m.id] = m
end

local M = {}
M.List = Machines

function M.get(id: string): Machine?
	return byId[id]
end

-- Les générateurs (chacun fabrique des Brainrots de son côté)
M.GeneratorIds = { "Generator", "Generator2" }

return M
