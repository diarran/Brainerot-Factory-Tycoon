"""Rend un Brainrot muté : python blender/render_mutations.py <corps> <tête> <accessoire|-> <ERROR|NULL|404> <sortie.png> [res]"""
import os
import sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from brainrot_lib import *
import brainrot_parts as P
import mutation_parts as MP

body, head, acc, tag, out = sys.argv[1:6]
res = int(sys.argv[6]) if len(sys.argv) > 6 else 600
reset()
setup_render(out, res=res, samples=24)
stage(ring="#ff2b3d" if tag == "ERROR" else "#9b3bff" if tag == "NULL" else "#22e6ff")
bc, hc = P.assemble(body, head, None if acc == "-" else acc)
top = hc.objects["SOCKET_top"]
k = top.scale.x if top.scale.x else 1.0
mc = MP.MUTATIONS[tag]()
for ob in mc.objects:
    ob.location = ob.location * k + top.location
    ob.scale = ob.scale * k
lights_and_camera(target_h=5.2, dist=14.5, yaw=-32, pitch=12, lens=50)
bpy.ops.render.render(write_still=True)
