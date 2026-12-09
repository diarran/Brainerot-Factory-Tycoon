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
