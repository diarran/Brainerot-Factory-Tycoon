"""Exporte toutes les pièces pour Roblox.

Pièces : corps, têtes, accessoires (brainrot_parts.py) et effets de mutation (mutation_parts.py).

Sortie :
  build/BrainrotAssets.fbx                 -> à importer dans Roblox Studio (Fichier > Importer 3D)
  src/shared/Data/BrainrotMeshes.json      -> positions, tailles, couleurs et sockets de chaque morceau

Chaque morceau = une pièce + un matériau, nommé  <Type>_<Id>__<Matériau>  (ex : Body_Shark__SharkSkin_5f86a6).
Repère Roblox (M) : x_r = -x_b, y_r = z_b, z_r = y_b  (avant = -Z, haut = +Y).
"""
import json
import os
import sys
import re

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import bpy
import bmesh
from mathutils import Vector
from brainrot_lib import reset
import brainrot_lib
brainrot_lib.DETAIL = 0.6
import brainrot_parts as P
import mutation_parts as MP

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))


def M(v):
    return [round(-v[0], 4), round(v[2], 4), round(v[1], 4)]


def clean(name):
    return re.sub(r"[^A-Za-z0-9]", "", name)


def process(kind, pid, coll, primary_hex, export_coll):
    dg = bpy.context.evaluated_depsgraph_get()
    groups = {}
    for ob in list(coll.objects):
        if ob.type != "MESH":
            continue
        ev = ob.evaluated_get(dg)
        me = ev.to_mesh()
        mw = ob.matrix_world
        mats = [s.material for s in ob.material_slots]
        for poly in me.polygons:
            m = mats[poly.material_index] if mats else None
            key = m.name if m else "Default"
            g = groups.setdefault(key, {"mat": m, "verts": [], "faces": []})
            base = len(g["verts"])
            g["verts"].extend([mw @ me.vertices[i].co for i in poly.vertices])
            g["faces"].append(list(range(base, base + len(poly.vertices))))
        ev.to_mesh_clear()
    pieces = []
    for key, g in groups.items():
        vs = g["verts"]
        lo = Vector((min(v.x for v in vs), min(v.y for v in vs), min(v.z for v in vs)))
        hi = Vector((max(v.x for v in vs), max(v.y for v in vs), max(v.z for v in vs)))
        ctr = (lo + hi) / 2
        size = hi - lo
        name = f"{kind}_{pid}__{clean(key)}"[:90]
        bm = bmesh.new()
        bverts = [bm.verts.new(v - ctr) for v in vs]
        for f in g["faces"]:
            try:
                bm.faces.new([bverts[i] for i in f])
            except ValueError:
                pass
        bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=1e-5)
        me = bpy.data.meshes.new(name)
        bm.to_mesh(me)
        bm.free()
        for p in me.polygons:
            p.use_smooth = True
        if g["mat"]:
            me.materials.append(g["mat"])
        o = bpy.data.objects.new(name, me)
        o.location = ctr
        export_coll.objects.link(o)
        m = g["mat"]
        color = (m.get("roblox_color") if m else None) or "#cccccc"
        pieces.append({
            "name": name,
            "color": color,
            "material": (m.get("roblox_material") if m else None) or "SmoothPlastic",
            "primary": bool(primary_hex and color.lower() == primary_hex.lower()),
            "offset": M(ctr),
            "size": [round(max(size.x, 0.05), 4), round(max(size.z, 0.05), 4), round(max(size.y, 0.05), 4)],
            "tris": sum(len(f) - 2 for f in g["faces"]),
        })
    sockets = {ob.name[len("SOCKET_"):]: M(ob.location) for ob in coll.objects if ob.name.startswith("SOCKET_")}
    for ob in list(coll.objects):
        bpy.data.objects.remove(ob)
    bpy.data.collections.remove(coll)
    return pieces, sockets


KINDS = ("Bodies", "Heads", "Accessories", "Mutations")


def main():
    reset()
    export_coll = bpy.data.collections.new("EXPORT")
    bpy.context.scene.collection.children.link(export_coll)
    import inspect
    manifest = {"version": 1, "meshRotationY": 180, "Bodies": {}, "Heads": {}, "Accessories": {}, "Mutations": {}}
    for kind, table, key in (("Body", P.BODIES, "Bodies"), ("Head", P.HEADS, "Heads")):
        for pid, fn in table.items():
            main_hex = inspect.signature(fn).parameters["main"].default
            coll = fn()
            head_scale = coll.get("head_scale", 1.0)
            pieces, sockets = process(kind, pid, coll, main_hex if kind == "Body" else None, export_coll)
            entry = {"pieces": pieces, "sockets": sockets}
            if kind == "Body":
                entry["headScale"] = head_scale
            manifest[key][pid] = entry
    for pid, (anchor, fn) in P.ACCESSORIES.items():
        coll = fn()
        pieces, sockets = process("Accessory", pid, coll, None, export_coll)
        manifest["Accessories"][pid] = {"anchor": anchor, "pieces": pieces}
    # effets de mutation (ERROR / NULL / 404) : flottent au-dessus de la tête (comme un accessoire « top »)
    for tag, fn in MP.MUTATIONS.items():
        coll = fn()
        pieces, sockets = process("Mutation", clean(tag) or tag, coll, None, export_coll)
        manifest["Mutations"][tag] = {"anchor": "top", "pieces": pieces}
    total = sum(p["tris"] for k in KINDS for e in manifest[k].values() for p in e["pieces"])
    biggest = max((p["tris"], p["name"]) for k in KINDS for e in manifest[k].values() for p in e["pieces"])
    print("pieces:", sum(len(e["pieces"]) for k in KINDS for e in manifest[k].values()), "tris:", total, "max:", biggest)
    os.makedirs(os.path.join(ROOT, "build"), exist_ok=True)
    for ob in bpy.context.scene.objects:
        ob.select_set(ob.users_collection[0] == export_coll)
    bpy.ops.export_scene.fbx(filepath=os.path.join(ROOT, "build", "BrainrotAssets.fbx"), use_selection=True,
                             axis_forward="-Z", axis_up="Y", apply_unit_scale=True, apply_scale_options="FBX_SCALE_ALL",
                             mesh_smooth_type="FACE", object_types={"MESH"}, path_mode="STRIP")
    for k in KINDS:
        for e in manifest[k].values():
            for p in e["pieces"]:
                p.pop("tris")
    with open(os.path.join(ROOT, "src", "shared", "Data", "BrainrotMeshes.json"), "w", encoding="utf-8") as f:
        json.dump(manifest, f, ensure_ascii=False, separators=(",", ":"))
    print("OK")


main()
