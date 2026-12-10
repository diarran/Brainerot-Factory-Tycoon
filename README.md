# Brainrot Factory Tycoon

Tycoon Roblox de création de **Brainrots** procéduraux : génère, collectionne, fusionne, fais muter et recommence dans une nouvelle réalité.

- Plan technique : https://claude.ai/artifact/TyfCYJiHpU4PKZrr72FkUr
- Aperçu 3D des Brainrots (navigateur) : https://claude.ai/artifact/N1VV97Ki6kfY2tvvjkJoig

## Ce qui existe aujourd'hui : le MVP complet du Monde 1

Tout se passe dans le Monde 1 « Internet Dimension » (décor, machines et Brainrots modélisés dans Blender) :

- chaque joueur reçoit une des 6 parcelles en arrivant (« Usine de ... » au-dessus du portail) ;
- le **Générateur** fabrique un Brainrot toutes les 10 s ; on le récupère avec **E** ;
- les Brainrots travaillent dans l'**atelier** (8 places, 10 avec le Stockage) et rapportent des **BrainCoins** chaque seconde ;
- les **10 rangs de l'usine** s'achètent sur les boutons au sol ou dans la fenêtre **Usine** :
  Convoyeur (15), 2e générateur (100), Fusionneur (500), Stockage (2K), Chambre de mutation (10K),
  Réacteur (50K, revenus x1,5), Laboratoire (250K, chance x1,5), Générateur quantique (1M, 2x plus vite),
  Reality Core (5M, revenus x2 + portail New Reality) ;
- **Fusion** : 2 ou 3 Brainrots deviennent une nouvelle créature (niveau = somme, chance de rareté supérieure),
  chaque fusion monte l'**Instabilité** : 10 → 25 → 50 → 100 % ;
- **Mutation** : à 100 %, le Brainrot mute en **ERROR**, **NULL** ou **404** (revenu x2, effet 3D Blender) ;
- **Rebirth « New Reality »** au portail du hub : usine remise à zéro, **Brain Cells** gagnées ;
- **tableau d'améliorations** dans chaque parcelle : Joueur (BrainCoins) et Brainrots (Brain Cells), définitives ;
- **Brainropedia** (bouton 📖 ou livre géant du hub) : 4 000 fiches (corps x tête x accessoire) en cartes 3D,
  silhouettes noires pour les fiches jamais vues, % de complétion, fiches mutées, et **12 paliers à réclamer**
  (Brain Cells + bonus de revenus définitif, `Config/CodexRewards`) ;
- **classements** sur les 3 panneaux du hub : RICHESSE (BrainCoins gagnés depuis le début), REBIRTHS, CODEX (%),
  top 5 de tous les serveurs (OrderedDataStore) ;
- **sauvegarde DataStore** de tout le reste ;
- **🛒 Boutique des gamepasses** (bouton à gauche ou stand BOUTIQUE du hub) : x2 Revenus, Auto Fusion, Lucky, VIP,
  +2 Places. Numéros Roblox et prix dans `Config/GamePasses` (id = 0 : gratuit à tester dans Studio).

Pas encore fait (hors MVP) : autres mondes.

## Tester dans Roblox Studio (sans rien installer d'autre)

1. Récupère `BrainrotFactory.rbxlx` (joint dans le fil du projet, ou `python3 tools/build_place.py` -> `build/`),
   les 6 fichiers `assets/world1/InternetWorld_*.fbx` et `BrainrotAssets.fbx` (`python blender/export_roblox.py`).
2. Double-clique sur `BrainrotFactory.rbxlx` : Roblox Studio l'ouvre.
3. Onglet **Accueil** > **Importer 3D** : importe les 6 fichiers `InternetWorld_*.fbx` puis `BrainrotAssets.fbx`
   (réglages par défaut). Enregistre (Ctrl+S) : plus besoin de recommencer pour ce fichier.
4. **Play** (F5) : tu arrives dans ton usine.
5. Pour que la sauvegarde marche dans Studio : publie le jeu (Fichier > Publier sur Roblox), puis
   **Paramètres du jeu > Sécurité > Autoriser l'accès de Studio aux services API**. Sans ça on joue, mais rien n'est enregistré.
6. Conseillé : **Paramètres du jeu > Places > 6 joueurs maximum** (une parcelle par joueur).

## Pour les développeurs

Projet compatible [Rojo](https://rojo.space) (`default.project.json`) :

```
rojo serve            # synchronise avec Studio
rojo build -o BrainrotFactory.rbxlx
```

| Dossier | Contenu |
|---|---|
| `src/shared/Config/GameConfig.luau` | Réglages d'équilibrage (vitesse du générateur, places, prix de revente...) |
| `src/shared/Config/Machines.luau` | Les 10 rangs de l'usine : prix, bouton d'achat, modèles Blender à faire apparaître |
| `src/shared/Config/CodexRewards.luau` | Les paliers de la Brainropedia et leurs récompenses |
| `src/shared/Config/GamePasses.luau` | Les 5 gamepasses : numéro Roblox (à coller après création sur le Creator Hub), prix conseillé, textes |
| `src/shared/Systems/` | Règles : `Economy` (revenus, achats), `Codex` (fiches, paliers), `Fusion`, `Mutation`, `Rebirth` |
| `src/shared/Data/ProfileTemplate.luau` | Forme de la sauvegarde d'un joueur |
| `src/shared/Data/BrainrotCatalog.json` | Source unique : pièces, poids, multiplicateurs, formes 3D |
| `src/shared/Brainrot/` | Catalogue, génération (tirage, nom, revenu), construction du modèle 3D |
| `src/shared/World/` | Assemblage du Monde 1 à partir des imports Blender + plan de placement |
| `src/server/Services/` | `WorldService`, `DataService` (DataStore), `PlotService` (parcelles), `FactoryService` (boucle de jeu), `LeaderboardService` (classements du hub), `MonetizationService` (gamepasses), `Remotes` |
| `src/client/` | Interface (`Hud`, `CodexView` = fenêtre Brainropedia, `PassShop` = boutique des gamepasses) et effets (`WorldFx` : barres des générateurs, Brainrots qui se dandinent, « +X ») |
| `preview/index.html` | Aperçu web (three.js) qui lit le même catalogue |
| `tools/build_place.py` | Construit le `.rbxlx` sans Rojo |
| `blender/` | Modélisation Blender par script : Brainrots, effets de mutation (`mutation_parts.py`), Monde 1 (`blender/world`), rendus, exports FBX |

Ajouter une pièce = ajouter une entrée dans `BrainrotCatalog.json`. Remplacer les formes simples par un vrai modèle 3D = déposer un Model nommé comme l'id (ex. `Shark`) dans `ReplicatedStorage/BrainrotAssets/Bodies` (ou `Heads`, `Accessories`).
