# Rend une planche : chaque corps avec la tête de base, ou chaque tête sur un corps de base
import sys
sys.path.insert(0, "/home/user/Brainerot-Factory-Tycoon/blender")
from brainrot_lib import *
import brainrot_parts as P
kind, name, out = sys.argv[1], sys.argv[2], sys.argv[3]
reset(); setup_render(out, res=360, samples=12)
stage()
if kind == "body":
    P.assemble(name, "Egg" if name != "Egg" else "TV", None)
elif kind == "head":
    P.assemble("Human", name, None)
else:
    P.assemble("Human", "Egg", name)
lights_and_camera(target_h=4.6, dist=13, yaw=-32, pitch=12, lens=50)
bpy.ops.render.render(write_still=True)
