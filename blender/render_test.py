import sys
sys.path.insert(0, "/home/user/Brainerot-Factory-Tycoon/blender")
from brainrot_lib import *
import brainrot_parts as P
body, head, acc, out = sys.argv[1], sys.argv[2], (sys.argv[3] if sys.argv[3] != "-" else None), sys.argv[4]
res = int(sys.argv[5]) if len(sys.argv) > 5 else 600
samples = int(sys.argv[6]) if len(sys.argv) > 6 else 24
reset()
setup_render(out, res=res, samples=samples)
stage()
P.assemble(body, head, acc)
lights_and_camera(target_h=4.4, dist=12.5, yaw=-32, pitch=12, lens=50)
bpy.ops.render.render(write_still=True)
