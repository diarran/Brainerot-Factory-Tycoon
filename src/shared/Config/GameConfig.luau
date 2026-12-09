--!strict
-- GameConfig : tous les réglages d'équilibrage de la boucle de base, au même endroit.
-- Changer un chiffre ici suffit : aucune autre partie du code ne contient ces valeurs.

local GameConfig = {}

-- Sauvegarde
GameConfig.DataStoreName = "BrainrotFactory_v1"
GameConfig.AutosaveSeconds = 60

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

-- Monde
GameConfig.StartingWorld = "Internet"

return GameConfig
