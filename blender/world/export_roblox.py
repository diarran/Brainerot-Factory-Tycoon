"""Export du Monde 1 pour Roblox.

    python blender/world/export_roblox.py

Produit :
  assets/world1/InternetWorld_<Catégorie>.fbx   (1 import par fichier dans le 3D Importer de Studio)
  src/shared/World/InternetWorldLayout.json      (où placer chaque asset : hub, 6 parcelles, ciel)

Dans chaque FBX, chaque pièce est un maillage nommé  <Asset>___<Rôle>__<MatériauRoblox>_<couleurhex>
(ex. Machine_Reactor___GLOW_Core__Neon_ffb020) : le 3D Importer met toutes les pièces à plat dans un
seul Model, le nom suffit au WorldBuilder pour les regrouper par asset.
Le script WorldBuilder lit ce suffixe pour régler Color / Material / Transparency dans Roblox,
donc pas besoin de textures. Une pièce = un matériau ; découpée si > 18 000 triangles.
Coordonnées : Blender Z-haut -> Roblox Y-haut ; (x, y, z) -> (x, z, -y) ; 1 unité = 1 stud.
"""
import os
import sys
import json
import math
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
os.environ.setdefault("WORLD_LOD", "mobile")
import bpy  # noqa: E402
import bmesh  # noqa: E402
from mathutils import Vector, Matrix  # noqa: E402
from world_lib import reset_globals, hex2rgb  # noqa: E402
import internet_world as IW  # noqa: E402

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
OUT_FBX = os.path.join(ROOT, "assets", "world1")
OUT_LAYOUT = os.path.join(ROOT, "src", "shared", "World", "InternetWorldLayout.json")
MAX_TRIS = 18000
DECIMATE_RATIO = 0.6
ROLE_PREFIXES = ("GLOW_", "SCREEN_", "OUT_", "IN_")
CATEGORY = {"Machine": "Machines", "Struct": "Structures", "Prop": "Props", "Icon": "Sky", "Sky": "Sky",
            "Island": "Islands", "Plot": "Ground", "Hub": "Ground"}


def lin2hex(c):
    def f(x):
        x = max(0.0, min(1.0, x))
        return x * 12.92 if x <= 0.0031308 else 1.055 * x ** (1 / 2.4) - 0.055
    return "".join(f"{int(round(f(v) * 255)):02x}" for v in c[:3])


def mat_info(m):
    if m is None:
        return "SmoothPlastic", "a3a2a5", 0.0
    col = m.get("roblox_color", "") or ""
    col = col.lstrip("#") if col.startswith("#") and len(col) == 7 else lin2hex(m.diffuse_color)
    rm = m.get("roblox_material", "SmoothPlastic")
    if rm == "Plastic":
        rm = "SmoothPlastic"
    tr = float(m.get("roblox_transparency", 0.0))
    p = m.node_tree.nodes.get("Principled BSDF") if m.use_nodes and m.node_tree else None
    if p and p.inputs["Alpha"].default_value < 0.99 and rm != "Glass":
        tr = round(1 - p.inputs["Alpha"].default_value, 2)
    if rm == "Glass":
        tr = tr or 0.6
    return rm, col, tr


def role_of(name):
    base = name.split("|")[-1]
    for p in ROLE_PREFIXES:
        if base.startswith(p):
            return base.split(".")[0]
    return None


def gather(coll, prefix_matrix=Matrix()):
    """Maillages (évalués, en coordonnées de l'asset) + instances enfants d'une collection d'asset."""
    dg = bpy.context.evaluated_depsgraph_get()
    meshes, children = [], []
    objs = list(coll.objects)
    for ob in objs:
        if ob.type == "EMPTY" and ob.instance_type == "COLLECTION" and ob.instance_collection:
            children.append(ob)
        elif ob.type in ("MESH", "CURVE", "FONT"):
            me = bpy.data.meshes.new_from_object(ob.evaluated_get(dg))
            me.transform(prefix_matrix @ ob.matrix_world)
            meshes.append((ob, me))
    for sub in coll.children:  # (Brainrots uniquement : sous-collections)
        m2, c2 = gather(sub, prefix_matrix)
        meshes += m2
        children += c2
    return meshes, children


def build_parts(asset_name, meshes):
    """Regroupe les faces par (rôle, matériau) -> liste de (nom_pièce, bmesh)."""
    groups = {}
    for ob, me in meshes:
        role = role_of(ob.name)
        for idx, m in enumerate(me.materials or [None]):
            key = (role, mat_info(m))
            bm_src = bmesh.new()
            bm_src.from_mesh(me)
            kill = [f for f in bm_src.faces if f.material_index != idx]
            bmesh.ops.delete(bm_src, geom=kill, context="FACES")
            if not bm_src.faces:
                bm_src.free()
                continue
            bmesh.ops.triangulate(bm_src, faces=bm_src.faces[:])
            tmp = bpy.data.meshes.new("tmp")
            bm_src.to_mesh(tmp)
            bm_src.free()
            groups.setdefault(key, []).append(tmp)
        bpy.data.meshes.remove(me)
    parts = []
    counter = {}
    for (role, (rm, col, tr)), mlist in groups.items():
        bm = bmesh.new()
        for tmp in mlist:
            bm.from_mesh(tmp)
            bpy.data.meshes.remove(tmp)
        # découpe si trop de triangles
        bm.faces.index_update()
        faces = bm.faces[:]
        chunks = [faces[i:i + MAX_TRIS] for i in range(0, len(faces), MAX_TRIS)]
        base = role or "Part"
        for k, ch in enumerate(chunks):
            counter[base] = counter.get(base, 0) + 1
            n = counter[base]
            nm = f"{base}{'' if (role and n == 1) else n}__{rm}_{col}" + (f"_t{int(tr * 100)}" if tr else "")
            sub = bmesh.new()
            if len(chunks) == 1:
                sub.free()
                sub = bm.copy()
            else:
                tmpme = bpy.data.meshes.new("chunk")
                bm.to_mesh(tmpme)
                sub.from_mesh(tmpme)
                bpy.data.meshes.remove(tmpme)
                keep = set(f.index for f in ch)
                sub.faces.ensure_lookup_table()
                bmesh.ops.delete(sub, geom=[f for f in sub.faces if f.index not in keep], context="FACES")
            parts.append((nm, sub))
        bm.free()
    return parts


def to_rbx(v):
    return [round(v.x, 3), round(v.z, 3), round(-v.y, 3)]


def main():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    reset_globals()
    IW.build_world()
    assets_root = bpy.data.collections["ASSETS"]
    layout = {"version": 1, "units": "studs", "assets": {}, "root": []}
    main_scene = bpy.context.scene
    export_root = bpy.data.collections.new("EXPORT")
    main_scene.collection.children.link(export_root)
    cat_colls = {}

    def cat_coll(cat):
        if cat not in cat_colls:
            cc = bpy.data.collections.new("EXPORT_" + cat)
            export_root.children.link(cc)
            cat_colls[cat] = cc
        return cat_colls[cat]
    per_cat = {}
    stats = []
    for coll in list(assets_root.children):
        kind = coll.get("kind", "")
        if kind == "Brainrot":
            continue
        name = coll.name
        meshes, children = gather(coll)
        parts = build_parts(name, meshes)
        info = {"category": CATEGORY.get(kind, "Props"), "children": []}
        tris = 0
        if parts:
            mn = Vector((1e9, 1e9, 1e9))
            mx = -mn
            cat = per_cat.setdefault(info["category"], [])
            group = bpy.data.objects.new(name, None)
            cat_coll(info["category"]).objects.link(group)
            for pn, bm in parts:
                for v in bm.verts:
                    mn = Vector(map(min, mn, v.co))
                    mx = Vector(map(max, mx, v.co))
                pn = f"{name}___{pn}"  # le 3D Importer aplatit la hiérarchie FBX : l'asset est dans le nom
                me = bpy.data.meshes.new(pn)
                bm.to_mesh(me)
                bm.free()
                ob = bpy.data.objects.new(pn, me)
                cat_coll(info["category"]).objects.link(ob)
                ob.parent = group
                # allègement pour Roblox (mobile) : faces plates fusionnées, puis réduction douce
                d1 = ob.modifiers.new("Planar", "DECIMATE")
                d1.decimate_type = "DISSOLVE"
                d1.angle_limit = math.radians(1.0)
                if len(me.polygons) > 3000:
                    d2 = ob.modifiers.new("Reduce", "DECIMATE")
                    d2.ratio = DECIMATE_RATIO
                tri = ob.modifiers.new("Tri", "TRIANGULATE")
                ev = ob.evaluated_get(bpy.context.evaluated_depsgraph_get())
                tris += len(ev.data.polygons)
            cat.append(group)
            info["bboxCenter"] = to_rbx((mn + mx) / 2)
            info["bboxSize"] = [round(abs(x), 3) for x in to_rbx(mx - mn)]
            info["triangles"] = tris
            info["parts"] = len(parts)
        for ch in children:
            cn = ch.instance_collection
            if cn.get("kind") == "Brainrot":
                info.setdefault("brainrotSpots", []).append({"pos": to_rbx(ch.location), "yaw": round(math.degrees(ch.rotation_euler.z), 2),
                                                             "scale": round(ch.scale.x, 3)})
                continue
            info["children"].append({"asset": cn.name, "pos": to_rbx(ch.location), "yaw": round(math.degrees(ch.rotation_euler.z), 2),
                                     "tilt": round(math.degrees(ch.rotation_euler.x), 2), "scale": round(ch.scale.x, 3)})
        layout["assets"][name] = info
        stats.append((name, tris, len(parts)))
    # niveau (instances de premier niveau + maillages directs du niveau, ex. mer de données)
    level = bpy.data.collections["LEVEL"]
    lm, lch = gather(level)
    for ob, me in lm:
        bpy.data.meshes.remove(me)
    for ch in lch:
        layout["root"].append({"asset": ch.instance_collection.name, "pos": to_rbx(ch.location), "yaw": round(math.degrees(ch.rotation_euler.z), 2),
                               "tilt": round(math.degrees(ch.rotation_euler.x), 2), "scale": round(ch.scale.x, 3)})
    layout["dataSea"] = {"y": -170, "radius": 3000, "color": "1a0f4d", "grid": "22e4ff"}
    # export FBX par catégorie (assets rangés côte à côte : la position n'a pas d'importance)
    os.makedirs(OUT_FBX, exist_ok=True)
    for cat, groups in per_cat.items():
        x = 0.0
        for g in groups:
            g.location = (x, 0, 0)
            x += 200
        path = os.path.join(OUT_FBX, f"InternetWorld_{cat}.fbx")
        vl = bpy.context.view_layer
        vl.active_layer_collection = vl.layer_collection.children["EXPORT"].children["EXPORT_" + cat]
        bpy.ops.export_scene.fbx(filepath=path, use_active_collection=True, object_types={"EMPTY", "MESH"}, apply_unit_scale=True,
                                 apply_scale_options="FBX_SCALE_ALL", axis_forward="-Z", axis_up="Y", mesh_smooth_type="FACE",
                                 use_mesh_modifiers=True, add_leaf_bones=False, bake_anim=False, use_custom_props=False)
        for g in groups:
            g.location = (0, 0, 0)
        print("FBX", path, os.path.getsize(path) // 1024, "Ko")
    os.makedirs(os.path.dirname(OUT_LAYOUT), exist_ok=True)
    with open(OUT_LAYOUT, "w") as f:
        json.dump(layout, f, ensure_ascii=False, indent=1)
    for n, t, p in sorted(stats, key=lambda s: -s[1]):
        print(f"{n:32s} {t:7d} tris  {p:3d} pièces")
    tot = {n: t for n, t, p in stats}

    def total(asset, seen=0):
        a = layout["assets"][asset]
        return tot.get(asset, 0) + sum(total(ch["asset"]) for ch in a["children"])
    print("TOTAL parcelle:", total("Plot_PlayerPlot"), " hub:", total("Hub_HubIsland"),
          " monde:", sum(total(r["asset"]) for r in layout["root"]))
    print("LAYOUT", OUT_LAYOUT)


if __name__ == "__main__":
    main()
