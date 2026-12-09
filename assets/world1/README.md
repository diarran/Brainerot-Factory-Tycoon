# Monde 1 « Internet Dimension » — fichiers 3D pour Roblox

Tout le décor et toutes les machines sont modélisés dans Blender par script (`blender/world/`).
Ces 6 fichiers sont l'export pour Roblox :

| Fichier | Contenu |
|---|---|
| `InternetWorld_Machines.fbx` | Générateur, Convoyeur, Fusionneur, Stockage, Chambre de mutation, Réacteur, Laboratoire, Générateur quantique, Reality Core, boutons d'achat |
| `InternetWorld_Structures.fbx` | Usine héritée, portail de parcelle, Cerveau Mère, titre du jeu, classements, Brainropedia, portail New Reality, boutique, écran géant, passerelle |
| `InternetWorld_Props.fbx` | Arbres, buissons, lampadaires wifi, barrières, serveurs, écrans cathodiques, caisses, barils, BrainCoin |
| `InternetWorld_Ground.fbx` | Sol des îles (hub + parcelle) |
| `InternetWorld_Islands.fbx` | Dessous rocheux des îles, cascades de données, mini-îles |
| `InternetWorld_Sky.fbx` | Nuages de pixels, fenêtres de navigateur, icônes flottantes |

## Mettre le monde dans le jeu (une seule fois, ~5 minutes)

1. Ouvre `BrainrotFactory.rbxlx` dans Roblox Studio.
2. Onglet **Accueil** (Home) → **Importer en 3D** (Import 3D).
3. Choisis `InternetWorld_Machines.fbx`. Dans la fenêtre de réglages, laisse tout par défaut
   (unité : **Studs**, « Import Only As Model » coché, « Merge Meshes » décoché), puis **Importer**.
4. Recommence pour les 5 autres fichiers `.fbx`.
5. Clique sur **Play** : le serveur (`src/server/Services/WorldService.luau`) range les imports dans `ServerStorage/WorldAssets`,
   applique les couleurs et matériaux (néons, verre, métal) et construit le hub, les 6 parcelles et le ciel.
6. Enregistre le jeu (Ctrl+S) : les imports sont gardés, pas besoin de recommencer.

## Comment ça marche

- Chaque pièce porte un nom du type `Machine_Reactor___GLOW_Core__Neon_ffb020`
  (asset ___ rôle __ matériau _ couleur). Le 3D Importer met toutes les pièces à plat ;
  `src/shared/World/WorldBuilder.luau` les regroupe par asset grâce à ce nom et règle couleur/matériau.
- Le plan de placement (où va chaque machine, arbre, île…) est `src/shared/World/InternetWorldLayout.json`.
- Rôles utiles au gameplay : `GLOW_` (pièce lumineuse animable), `SCREEN_` (écran où afficher une
  SurfaceGui), `OUT_` / `IN_` (sortie / entrée des machines). Les points où poser des Brainrots sont dans
  chaque parcelle, dossier `BrainrotSpots`.

## Regénérer après une modification dans Blender

```
pip install bpy
python3 blender/world/render_world.py /tmp/rendus overview,plot,line,hub 1600 48   # images
python3 blender/world/render_machines.py /tmp/machines.png 1600 48                  # planche des machines
python3 blender/world/export_roblox.py                                              # FBX + plan de placement
```

## Poids (version mobile)

L'export utilise `WORLD_LOD=mobile` : les formes rondes et les textes ont un nombre de segments adapté à
leur taille, les surfaces plates sont fusionnées et les grosses pièces sont un peu simplifiées.
Résultat : environ 230 000 triangles par parcelle, 180 000 pour le hub, 1,8 million pour tout le monde
(contre 520 000 / 390 000 / 4 millions avant), pour un rendu quasi identique.
Les petites pièces de décor n'ont pas de collision. Conseillé dans Studio : `Workspace.StreamingEnabled = true`
(propriété de Workspace, à cocher à la main) pour que les téléphones ne chargent que les îles proches.
