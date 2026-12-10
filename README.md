# Brainrot Factory Tycoon

Tycoon Roblox de création de **Brainrots** procéduraux : génère, collectionne, fusionne, fais muter et recommence dans une nouvelle réalité.

- Plan technique : https://claude.ai/artifact/TyfCYJiHpU4PKZrr72FkUr
- Aperçu 3D des Brainrots (navigateur) : https://claude.ai/artifact/N1VV97Ki6kfY2tvvjkJoig

## Ce qui existe aujourd'hui

**La boucle de jeu de base est jouable** dans le Monde 1 « Internet Dimension » (modélisé dans Blender) :

- chaque joueur reçoit une des 6 parcelles en arrivant (« Usine de ... » au-dessus du portail) ;
- le **Générateur** (rang 1) fabrique un Brainrot toutes les 10 s ; on le récupère avec **E** ;
- les Brainrots vont travailler dans l'**atelier** (8 places) et rapportent des **BrainCoins** chaque seconde ;
- on achète les machines en marchant sur les **boutons au sol** ou dans la fenêtre **Usine** :
  rang 2 **Convoyeur** (15) = les Brainrots partent tout seuls sur le tapis et la production accélère (7 s),
  rang 3 **Deuxième générateur** (100), rang 4 **Fusionneur** (500), rang 5 **Stockage** (2K, +2 places),
  rang 6 **Chambre de mutation** (10K) ; les rangs 7 à 10 sont affichés « Bientôt » ;
- **Fusion** (E devant le Fusionneur, ou bouton 🧬) : 2 ou 3 Brainrots deviennent une nouvelle créature
  (corps, tête et accessoire pris chez les parents, niveau = somme des niveaux, chance de rareté supérieure) ;
  chaque fusion monte l'**Instabilité** : 10 → 25 → 50 → 100 % ;
- **Mutation** (E devant la Chambre, ou bouton ☢️) : à 100 %, le Brainrot mute en **ERROR**, **NULL** ou **404**
  (nom « TV ERROR Shark », revenu x2, effet 3D modélisé dans Blender au-dessus de la tête, clignotement glitch,
  fiche ☢ dans le Brainropedia) ;
- atelier plein ? on vend un Brainrot (E dessus, ou fenêtre **Brainrots**) ;
- **Brainropedia** : chaque nouvelle combinaison est enregistrée (4 000 fiches) ;
- **sauvegarde DataStore** : argent, machines, Brainrots, Codex et statistiques.

Prêts pour la suite (structure et données en place, pas encore branchés) : Rebirth « New Reality »
(`src/shared/Systems`), gamepasses (`Economy`), classements (`Stats.TotalBrainCoins`, `Rebirths`, Codex).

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
| `src/shared/Systems/` | Règles : `Economy` (revenus, achats), `Codex`, `Fusion`, `Mutation`, et la structure de `Rebirth` |
| `src/shared/Data/ProfileTemplate.luau` | Forme de la sauvegarde d'un joueur |
| `src/shared/Data/BrainrotCatalog.json` | Source unique : pièces, poids, multiplicateurs, formes 3D |
| `src/shared/Brainrot/` | Catalogue, génération (tirage, nom, revenu), construction du modèle 3D |
| `src/shared/World/` | Assemblage du Monde 1 à partir des imports Blender + plan de placement |
| `src/server/Services/` | `WorldService`, `DataService` (DataStore), `PlotService` (parcelles), `FactoryService` (boucle de jeu), `Remotes` |
| `src/client/` | Interface (`Hud`) et effets (`WorldFx` : barres des générateurs, Brainrots qui se dandinent, « +X ») |
| `preview/index.html` | Aperçu web (three.js) qui lit le même catalogue |
| `tools/build_place.py` | Construit le `.rbxlx` sans Rojo |
| `blender/` | Modélisation Blender par script : Brainrots, effets de mutation (`mutation_parts.py`), Monde 1 (`blender/world`), rendus, exports FBX |

Ajouter une pièce = ajouter une entrée dans `BrainrotCatalog.json`. Remplacer les formes simples par un vrai modèle 3D = déposer un Model nommé comme l'id (ex. `Shark`) dans `ReplicatedStorage/BrainrotAssets/Bodies` (ou `Heads`, `Accessories`).
