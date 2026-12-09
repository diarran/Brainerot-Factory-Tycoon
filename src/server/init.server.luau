-- Brainrot Factory Tycoon : démarrage du serveur.
--
-- Ordre :
--   1. WorldService   construit le Monde 1 (modèles Blender importés)
--   2. DataService    sauvegarde DataStore (chargement, sauvegarde auto, arrêt du serveur)
--   3. FactoryService boucle de jeu : parcelles, générateurs, Brainrots, BrainCoins, achats
--
-- Prévu ensuite (la structure est prête dans Shared/Systems) : Fusion, Mutation, Rebirth, classements.

local Services = script:WaitForChild("Services")

local WorldService = require(Services.WorldService)
local DataService = require(Services.DataService)
local FactoryService = require(Services.FactoryService)

WorldService.start()
DataService.start()
FactoryService.start()

print("[Brainrot Factory] serveur prêt")
