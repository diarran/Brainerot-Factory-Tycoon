--!strict
-- CodexRewards : les récompenses de palier de la Brainropedia.
--
-- Deux sortes de paliers :
--   « Fiches »         nombre de fiches découvertes (une fiche = un corps + une tête + un accessoire, 4 000 au total)
--   « Fiches mutées »  nombre de fiches obtenues au moins une fois en version mutée (ERROR / NULL / 404)
--
-- Chaque palier se RÉCLAME dans la fenêtre Brainropedia (onglet 🎁) et donne :
--   cells   des Brain Cells (dépensées au tableau d'améliorations)
--   income  un bonus de revenus DÉFINITIF (+0,05 = +5 %), qui s'additionne et reste après le Rebirth
--
--   id      identifiant stable (sauvegardé dans le DataStore : ne jamais le renommer)

export type Tier = {
	id: string,
	kind: "Fiches" | "Mutees",
	goal: number,
	cells: number,
	income: number,
	title: string?, -- petit titre affiché pour les grands paliers
}

local List: { Tier } = {
	{ id = "F10", kind = "Fiches", goal = 10, cells = 1, income = 0.05 },
	{ id = "F25", kind = "Fiches", goal = 25, cells = 1, income = 0.05 },
	{ id = "F50", kind = "Fiches", goal = 50, cells = 2, income = 0.10 },
	{ id = "F100", kind = "Fiches", goal = 100, cells = 2, income = 0.10, title = "Collectionneur" },
	{ id = "F250", kind = "Fiches", goal = 250, cells = 3, income = 0.15 },
	{ id = "F500", kind = "Fiches", goal = 500, cells = 5, income = 0.20, title = "Savant fou" },
	{ id = "F1000", kind = "Fiches", goal = 1000, cells = 8, income = 0.25 },
	{ id = "F2000", kind = "Fiches", goal = 2000, cells = 12, income = 0.40, title = "Professeur Brainrot" },
	{ id = "F4000", kind = "Fiches", goal = 4000, cells = 25, income = 1.00, title = "Maître de la Brainropedia" },
	{ id = "M1", kind = "Mutees", goal = 1, cells = 1, income = 0.05 },
	{ id = "M5", kind = "Mutees", goal = 5, cells = 2, income = 0.10 },
	{ id = "M25", kind = "Mutees", goal = 25, cells = 5, income = 0.20, title = "Chasseur de glitchs" },
}

local byId: { [string]: Tier } = {}
for _, t in List do
	byId[t.id] = t
end

local CodexRewards = {}
CodexRewards.List = List

function CodexRewards.get(id: string): Tier?
	return byId[id]
end

return CodexRewards
