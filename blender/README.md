# Modélisation Blender des Brainrots

Les pièces (corps, têtes, accessoires) sont modélisées par script Python dans Blender.

```
pip install bpy            # Blender en module Python (ou utiliser blender --background --python)
python blender/render_test.py Banana TV Crown out.png 720 48
```

- `brainrot_lib.py` : outils (formes, matériaux, yeux cartoon, baskets, rendu)
- `brainrot_parts.py` : les pièces (v1 : 4 corps, 4 têtes, 4 accessoires) et l'assemblage
- `render_test.py` : rend un Brainrot (corps, tête, accessoire) en PNG

Prochaine étape après validation : toutes les pièces + export FBX pour Roblox.

## Monde 1 « Internet Dimension » (`world/`)

- `world_lib.py` : outils du décor (matériaux néon/verre/métal, écrans procéduraux, textes 3D, instances)
- `machines.py` : les 9 machines de l'usine + bouton d'achat
- `props.py` : arbres câblés, icônes d'internet, fenêtres de navigateur, lampadaires wifi, serveurs, etc.
- `internet_world.py` : composition du niveau (hub, 6 parcelles, usine héritée, ciel)
- `render_world.py`, `render_machines.py` : rendus PNG ; `export_roblox.py` : export FBX + plan de placement
- Mode d'emploi Roblox : `assets/world1/README.md`
