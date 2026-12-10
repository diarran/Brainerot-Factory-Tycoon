--!strict
-- GameConfig : tous les réglages d'équilibrage de la boucle de base, au même endroit.
-- Changer un chiffre ici suffit : aucune autre partie du code ne contient ces valeurs.

local GameConfig = {}

-- Sauvegarde
GameConfig.DataStoreName = "BrainrotFactory_v1"
GameConfig.AutosaveSeconds = 60
-- Mode test : dans Roblox Studio uniquement, chaque partie commence avec ces BrainCoins pour tout essayer vite
-- (et rien n'est sauvegardé). Mettre 0 pour jouer « pour de vrai » dans Studio. Sans effet sur les vrais serveurs.
GameConfig.StudioTestCoins = 1000000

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
GameConfig.MaxSlots = 10 -- nombre d'emplacements modélisés dans la parcelle (Blender)
GameConfig.StorageSlots = 2 -- places en plus avec le Stockage (rang 5)

-- Fusion / mutation
GameConfig.FusionSeconds = 2.2 -- durée de l'animation dans le Fusionneur
GameConfig.MutationSeconds = 2.5 -- durée de l'animation dans la Chambre de mutation

-- Monde
GameConfig.StartingWorld = "Internet"

return GameConfig
