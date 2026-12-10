-- Brainrot Factory Tycoon : démarrage du serveur.
--
-- Ordre :
--   1. WorldService   construit le Monde 1 (modèles Blender importés)
--   2. DataService    sauvegarde DataStore (chargement, sauvegarde auto, arrêt du serveur)
--   3. FactoryService boucle de jeu : parcelles, générateurs, Brainrots, BrainCoins, achats, Brainropedia
--   4. LeaderboardService classements du hub (panneaux RICHESSE / REBIRTHS / CODEX)
--   5. MonetizationService gamepasses (achats Robux, Config/GamePasses)

local Services = script:WaitForChild("Services")

local WorldService = require(Services.WorldService)
local DataService = require(Services.DataService)
local FactoryService = require(Services.FactoryService)
local LeaderboardService = require(Services.LeaderboardService)
local MonetizationService = require(Services.MonetizationService)

WorldService.start()
DataService.start()
FactoryService.start()
LeaderboardService.start()
MonetizationService.start()

print("[Brainrot Factory] serveur prêt")
