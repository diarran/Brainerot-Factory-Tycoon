--!strict
-- ProfileTemplate : forme des données sauvegardées d'un joueur (DataStore).
--
-- Règles :
--  * ajouter un champ = l'ajouter ici avec sa valeur par défaut : les anciennes sauvegardes le reçoivent
--    automatiquement au chargement (DataService.reconcile) ;
--  * ne jamais renommer un champ existant (les sauvegardes des joueurs seraient perdues) ;
--  * monter Version si un champ change de sens, et ajouter la conversion dans DataService.migrate.
--
-- Ce qui est PERDU au Rebirth « New Reality » : BrainCoins, Machines, Brainrots.
-- Ce qui est GARDÉ : BrainCells, Upgrades, Codex (et ses récompenses), Stats, Rebirths (voir Systems/Rebirth).

local GameConfig = require(script.Parent.Parent.Config.GameConfig)

export type SavedBrainrot = {
	Id: string,
	Name: string,
	Level: number,
	Rarity: string,
	MutationLevel: number,
	Mutation: string?, -- « ERROR » / « NULL » / « 404 » après la Chambre de mutation (absent = pas muté)
	Instability: number, -- 0..100, monte à chaque fusion
	World: string,
	Body: string,
	Head: string,
	Accessory: string,
	Effect: string,
	Color: string,
	CodexId: string,
	CreatedAt: number,
	-- BrainCoinPerSecond n'est pas sauvegardé : recalculé au chargement (rééquilibrage possible)
}

export type CodexEntry = {
	At: number, -- date de découverte (os.time)
	Rarity: string, -- meilleure rareté obtenue pour cette fiche
	Mutated: boolean?, -- fiche spéciale « mutée » obtenue
	Tags: { [string]: boolean }?, -- mutations obtenues pour cette fiche (« ERROR », « NULL », « 404 »)
}

export type Profile = {
	Version: number,
	BrainCoins: number,
	BrainCells: number,
	Rebirths: number,
	World: string,
	Machines: { [string]: boolean }, -- id de machine -> achetée
	Brainrots: { SavedBrainrot }, -- Brainrots qui travaillent dans l'atelier
	Codex: { [string]: CodexEntry }, -- Brainropedia : CodexId -> découverte
	CodexRewards: { [string]: boolean }, -- paliers de la Brainropedia réclamés (Config/CodexRewards), gardés au Rebirth
	Upgrades: { [string]: number }, -- tableau d'améliorations : id -> niveau (Config/Upgrades), gardé au Rebirth
	Stats: {
		TotalBrainCoins: number, -- classement « Plus riche »
		RealityCoins: number, -- BrainCoins gagnés depuis le dernier Rebirth (calcule les Brain Cells gagnées)
		BrainCellsEarned: number,
		Generated: number,
		Sold: number,
		Fusions: number,
		Mutations: number,
		PlaySeconds: number,
		FirstJoin: number,
		LastSave: number,
	},
	GamePasses: { [string]: boolean }, -- gamepasses possédées (Config/GamePasses), revérifiées chez Roblox à chaque arrivée
	Settings: {
		AutoFusion: boolean, -- gamepass Auto Fusion allumée (le joueur peut l'arrêter dans la boutique)
	},
}

local function template(): Profile
	return {
		Version = 1,
		BrainCoins = GameConfig.StartingBrainCoins,
		BrainCells = 0,
		Rebirths = 0,
		World = GameConfig.StartingWorld,
		Machines = { Generator = true },
		Brainrots = {},
		Codex = {},
		CodexRewards = {},
		Upgrades = { WalkSpeed = 0, Jump = 0, Income = 0, Luck = 0, Speed = 0 },
		Stats = {
			TotalBrainCoins = 0,
			RealityCoins = 0,
			BrainCellsEarned = 0,
			Generated = 0,
			Sold = 0,
			Fusions = 0,
			Mutations = 0,
			PlaySeconds = 0,
			FirstJoin = 0,
			LastSave = 0,
		},
		GamePasses = {},
		Settings = { AutoFusion = true },
	}
end

return template
