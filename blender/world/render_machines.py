"""Planche de présentation des machines : python render_machines.py out.png [largeur] [samples]"""
import os
import sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import math  # noqa: E402
import bpy  # noqa: E402
from world_lib import (reset_globals, hide_assets, place, sky_world, setup_cycles, sun, camera, M, NEON,  # noqa: E402
                       cylinder, torus, box, text3d, level_coll)
import machines as MC  # noqa: E402

out = sys.argv[1]
W = int(sys.argv[2]) if len(sys.argv) > 2 else 1800
S = int(sys.argv[3]) if len(sys.argv) > 3 else 48
only = sys.argv[4].split(",") if len(sys.argv) > 4 else None

bpy.ops.wm.read_factory_settings(use_empty=True)
reset_globals()
setup_cycles(out, W, int(W * (0.8 if not only or len(only) > 3 else 0.62)), S)
sky_world(strength=1.2)
sun(5.5, (45, 0, 25))

names = ["Générateur", "Convoyeur", "Fusionneur", "Stockage", "Chambre de mutation", "Réacteur", "Laboratoire",
         "Générateur quantique", "Reality Core"]
builders = MC.ALL
idx = [i for i, f in enumerate(builders) if not only or f.__name__ in only]
L = level_coll()
cylinder("Ground", M("#5b46c9", rough=0.6, coat=0.0), (0, 0, -0.3), r=200, depth=0.6, coll=L, segs=64)
cols = 3 if len(idx) > 3 else len(idx)
sp = 17
for n, i in enumerate(idx):
    a = builders[i]()
    r, k = divmod(n, cols)
    x = (k - (cols - 1) / 2) * sp
    y = r * 24
    cylinder(f"Disc{n}", M("#7a66e0", rough=0.4), (x, y, 0.05), r=7.0, depth=0.1, coll=L, segs=64)
    torus(f"DiscGlow{n}", NEON("pink", 4), (x, y, 0.1), R=7.0, r=0.08, coll=L, segs=64)
    place(a, (x, y, 0.1), 0)
    text3d(f"Label{n}", names[i], M("white"), loc=(x, y - 7.6, 0.6), size=1.8, extrude=0.2, bevel=0.02, coll=L,
           outline=M("ink"), outline_w=0.05)
hide_assets()
rows = (len(idx) - 1) // cols + 1
cy = (rows - 1) * 12
camera((0, cy - 66, 52), (0, cy + 1, 1), lens=36 if len(idx) > 3 else 40)
bpy.ops.render.render(write_still=True)
print("OK", out)
