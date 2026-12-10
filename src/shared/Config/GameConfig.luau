--!strict
-- GameConfig : tous les réglages d'équilibrage de la boucle de base, au même endroit.
-- Changer un chiffre ici suffit : aucune autre partie du code ne contient ces valeurs.

local GameConfig = {}

-- Sauvegarde
GameConfig.DataStoreName = "BrainrotFactory_v1"
GameConfig.AutosaveSeconds = 60
-- Mode test : dans Roblox Studio uniquement, chaque partie commence avec ces BrainCoins pour tout essayer vite
-- (et rien n'est sauvegardé). Mettre 0 pour jouer « pour de vrai » dans Studio. Sans effet sur les vrais serveurs.
GameConfig.StudioTestCoins = 10000000 -- 10 millions : assez pour tout acheter, jusqu'au Reality Core (5M)
-- Mode test : fiches Brainropedia offertes au départ (dont quelques mutées) pour voir tout de suite les cartes 3D,
-- les silhouettes et les récompenses de palier. Mettre 0 pour partir d'une Brainropedia vide. Studio uniquement.
GameConfig.StudioTestCodexFiches = 120

-- Économie
GameConfig.StartingBrainCoins = 0
GameConfig.SellMultiplier = 10 -- prix de revente = BrainCoins/s du Brainrot x 10
GameConfig.MinSellPrice = 5

-- Générateur : un Brainrot toutes les N secondes
GameConfig.GeneratorInterval = 10
GameConfig.GeneratorIntervalWithConveyor = 7 -- le Convoyeur accélère la production
GameConfig.FirstBrainrotInstant = true -- le tout premier Brainrot d'un nouveau joueur est prêt tout de suite

-- Atelier : nombre de Brainrots qui travaillent en même temps
GameConfig.BaseSlots = 8
GameConfig.MaxSlots = 12 -- nombre d'emplacements de l'atelier dans la parcelle (8 + Stockage 2 + gamepass 2)
GameConfig.StorageSlots = 2 -- places en plus avec le Stockage (rang 5)

-- Fusion / mutation
GameConfig.FusionSeconds = 2.2 -- durée de l'animation dans le Fusionneur
GameConfig.MutationSeconds = 2.5 -- durée de l'animation dans la Chambre de mutation

-- Machines avancées (rangs 7 à 10)
GameConfig.ReactorIncomeMult = 1.5 -- Réacteur : revenus de toute l'usine x1,5
GameConfig.LaboratoryLuckMult = 1.5 -- Laboratoire : chance de rareté x1,5 (générateurs et fusions)
GameConfig.QuantumIntervalMult = 0.5 -- Générateur quantique : production 2 fois plus rapide
GameConfig.RealityCoreIncomeMult = 2 -- Reality Core : revenus x2 (et ouvre le portail New Reality)

-- Rebirth « New Reality »
GameConfig.RebirthSeconds = 3 -- durée de l'animation au portail
-- Brain Cells gagnées = racine carrée (BrainCoins gagnés pendant cette réalité / RebirthCellUnit), au moins 1.
-- Ex. : 4 M -> 2, 9 M -> 3, 25 M -> 5, 100 M -> 10
GameConfig.RebirthCellUnit = 1000000
GameConfig.RebirthMinCells = 1

-- Classements du hub (OrderedDataStore)
GameConfig.LeaderboardSaveSeconds = 120 -- envoi des scores des joueurs présents
GameConfig.LeaderboardRefreshSeconds = 60 -- lecture du top de tous les serveurs

-- Gamepasses (Config/GamePasses : numéros Roblox, prix, textes de la boutique)
GameConfig.PassDoubleRevenueMult = 2 -- x2 Revenus
GameConfig.PassVipIncomeMult = 1.2 -- VIP : +20 % de revenus
GameConfig.PassLuckyMult = 1.5 -- Lucky : chance de rareté x1,5
GameConfig.PassExtraSlots = 2 -- +2 Places
GameConfig.AutoFusionCheckSeconds = 2 -- Auto Fusion : regarde toutes les 2 s si l'atelier est plein
GameConfig.PassRecheckSeconds = 300 -- revérifie chez Roblox les gamepasses des joueurs (essais gratuits qui finissent)

-- Monde
GameConfig.StartingWorld = "Internet"

return GameConfig
