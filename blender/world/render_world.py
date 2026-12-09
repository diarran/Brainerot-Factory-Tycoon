"""Rendus du monde : python render_world.py <dossier_sortie> <vues,séparées,par,virgule> [largeur] [samples]
Vues : overview, plot, hub, line"""
import os
import sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import math  # noqa: E402
import bpy  # noqa: E402
from mathutils import Vector, Matrix  # noqa: E402
from world_lib import reset_globals, hide_assets, sky_world, setup_cycles, sun, camera  # noqa: E402
import internet_world as IW  # noqa: E402

outdir = sys.argv[1]
views = sys.argv[2].split(",")
W = int(sys.argv[3]) if len(sys.argv) > 3 else 1600
S = int(sys.argv[4]) if len(sys.argv) > 4 else 48
os.makedirs(outdir, exist_ok=True)

bpy.ops.wm.read_factory_settings(use_empty=True)
reset_globals()
setup_cycles("", W, int(W * 9 / 16), S)
sky_world(top="#3b2bc4", mid="#a05cff", horizon="#ffb0e0", strength=1.05)
sun(5.5, (48, 0, 150), "#fff0dc")
IW.build_world()
hide_assets()

# parcelle « principale » = celle à 300° ; repère local : -Y = vers le hub
ANG = 300
a = math.radians(ANG)
PC = Vector((IW.PLOT_DIST * math.cos(a), IW.PLOT_DIST * math.sin(a), 0))
ROT = Matrix.Rotation(math.radians(ANG - 90), 4, "Z")


def L(x, y, z):
    return tuple(PC + (ROT @ Vector((x, y, z))))


CAMS = {
    "overview": ((180, -400, 270), (0, -20, -15), 28),
    "hub": ((-20, -95, 34), (5, 10, 9), 24),
    "plot": (L(-58, -98, 62), L(0, -4, 0), 24),
    "line": (L(-16, -46, 16), L(-8, -10, 4), 22),
    "core": (L(22, -12, 14), L(0, 22, 7), 24),
}
for v in views:
    loc, tgt, lens = CAMS[v]
    camera(loc, tgt, lens, name="Cam_" + v)
    bpy.context.scene.render.filepath = os.path.join(outdir, f"{v}.png")
    bpy.ops.render.render(write_still=True)
    print("OK", v)
