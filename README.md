# Brainrot Factory Tycoon

Tycoon Roblox de création de **Brainrots** procéduraux : génère, collectionne, fusionne, fais muter et recommence dans une nouvelle réalité.

- Plan technique : https://claude.ai/artifact/TyfCYJiHpU4PKZrr72FkUr
- Aperçu 3D des Brainrots (navigateur) : https://claude.ai/artifact/N1VV97Ki6kfY2tvvjkJoig

## Ce qui existe aujourd'hui

Le **système de création des Brainrots** et une **salle d'exposition** pour juger le rendu :

- 20 corps, 20 têtes, 10 accessoires, 5 effets, 10 couleurs, 6 raretés
- 4 000 fiches de Brainropedia possibles (corps × tête × accessoire)
- Rareté Impossible = 1 chance sur 1 000

Le **Monde 1 « Internet Dimension »** est modélisé dans Blender (hub, 6 parcelles, usine héritée, 9 machines) : voir `assets/world1/README.md` pour l'importer dans Studio.

La logique de l'usine, des machines, la fusion, la mutation, le rebirth, le Codex et les classements arrivent ensuite (voir le plan).

## Tester dans Roblox Studio (sans rien installer d'autre)

1. Télécharge `BrainrotFactory.rbxlx` et `BrainrotAssets.fbx` (joints dans le fil du projet, ou fabrique-les : `python3 tools/build_place.py` et `python blender/export_roblox.py`, ils apparaissent dans `build/`).
2. Double-clique sur `BrainrotFactory.rbxlx` : Roblox Studio l'ouvre.
3. Importe les modèles Blender : onglet **Accueil** (ou Fichier) > **Importer 3D**, choisis `BrainrotAssets.fbx`, puis **Importer**. Un modèle `BrainrotAssets` apparaît dans Workspace ; le jeu le range tout seul dans ReplicatedStorage. Sans cette étape, le jeu affiche les anciennes formes simples.
4. Clique sur **Play** (ou F5).
4. Tu apparais devant la vitrine :
   - rangée du fond : un Brainrot de chaque rareté, de Commun à Impossible ;
   - 18 Brainrots tirés au hasard devant ;
   - approche-toi de la console rose et appuie sur **E** (ou clique dessus) pour tout regénérer.
5. Le panneau au-dessus de la console compte les tirages, les fiches découvertes et ta meilleure rareté.

## Pour les développeurs

Projet compatible [Rojo](https://rojo.space) (`default.project.json`) :

```
rojo serve            # synchronise avec Studio
rojo build -o BrainrotFactory.rbxlx
```

| Dossier | Contenu |
|---|---|
| `src/shared/Data/BrainrotCatalog.json` | Source unique : pièces, poids, multiplicateurs, formes 3D |
| `src/shared/Brainrot/Catalog.luau` | Accès au catalogue |
| `src/shared/Brainrot/BrainrotGenerator.luau` | Tirage, nom, revenu par seconde |
| `src/shared/Brainrot/BrainrotBuilder.luau` | Construction du modèle 3D Roblox |
| `src/server/init.server.luau` | Salle d'exposition (temporaire) |
| `preview/index.html` | Aperçu web (three.js) qui lit le même catalogue |
| `tools/build_place.py` | Construit le `.rbxlx` sans Rojo |
| `blender/` | Modélisation Blender par script : pièces, rendus, export FBX + `BrainrotMeshes.json` |

Ajouter une pièce = ajouter une entrée dans `BrainrotCatalog.json`. Remplacer les formes simples par un vrai modèle 3D = déposer un Model nommé comme l'id (ex. `Shark`) dans `ReplicatedStorage/BrainrotAssets/Bodies` (ou `Heads`, `Accessories`).
