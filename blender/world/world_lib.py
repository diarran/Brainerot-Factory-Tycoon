"""Outils de modélisation du monde (décor + machines), au-dessus de brainrot_lib.

Convention identique aux Brainrots : Z vers le haut, 1 unité Blender = 1 stud Roblox,
l'avant d'une machine regarde vers -Y. Chaque asset (machine, décor) est construit
dans sa propre Collection à l'origine ; le niveau est composé d'instances de ces
collections, ce qui permet d'exporter chaque asset une seule fois pour Roblox.
"""
import math
import os
import sys
import random

sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), ".."))
import bpy  # noqa: E402
import bmesh  # noqa: E402
from mathutils import Vector, Matrix  # noqa: E402
import brainrot_lib as _BL  # noqa: E402
from brainrot_lib import (mat, hex2rgb, subsurf, _obj_from_bm, cartoon_eye, sneaker)  # noqa: E402,F401

# ------------------------------------------------------------------ niveau de détail
# WORLD_LOD=mobile (utilisé par export_roblox.py) : le nombre de segments des formes rondes
# s'adapte à leur taille (≈ une arête tous les 0,9 stud), les biseaux et textes sont simplifiés.
# WORLD_LOD=high (défaut, rendus) : détail maximal.
LOD = os.environ.get("WORLD_LOD", "high")
EDGE = 0.9


def _adapt(radius, given, lo=8, hi=96):
    if LOD != "mobile":
        return given
    want = int(max(lo, min(hi, round(2 * math.pi * radius / EDGE))))
    want += want % 2
    return min(given, want)


def sphere(name, material, loc=(0, 0, 0), scale=(1, 1, 1), rot=(0, 0, 0), segs=32, rings=16, coll=None, fn=None, lod=True):
    if lod:
        r = max(abs(x) for x in scale)
        segs = _adapt(r, segs)
        rings = max(6, min(rings, _adapt(r, rings * 2) // 2)) if LOD == "mobile" else rings
    return _BL.sphere(name, material, loc, scale, rot, segs, rings, coll, fn)


def cylinder(name, material, loc=(0, 0, 0), r=0.5, depth=1, rot=(0, 0, 0), segs=32, r2=None, coll=None, bevel=0.0, fn=None):
    segs = _adapt(max(r, r2 or 0), segs, lo=min(segs, 8))
    return _BL.cylinder(name, material, loc, r, depth, rot, segs, r2, coll, bevel, fn)


def box(name, material, loc=(0, 0, 0), size=(1, 1, 1), rot=(0, 0, 0), bevel=0.15, coll=None, fn=None, segments=3):
    if LOD == "mobile":
        segments = min(segments, 1 if bevel < 0.1 else 2)
    return _BL.box(name, material, loc, size, rot, bevel, coll, fn, segments)


def torus(name, material, loc=(0, 0, 0), R=1, r=0.1, rot=(0, 0, 0), coll=None, segs=48, arc=1.0):
    segs = _adapt(R, segs, lo=12)
    ring = 12 if LOD != "mobile" else (6 if r < 0.12 else 8)
    bm = bmesh.new()
    rings = []
    n = max(6, int(segs * arc))
    for i in range(n + (0 if arc >= 1 else 1)):
        a = 2 * math.pi * arc * i / n
        rings.append([bm.verts.new(Vector(((R + r * math.cos(b)) * math.cos(a), (R + r * math.cos(b)) * math.sin(a), r * math.sin(b))))
                      for b in (2 * math.pi * j / ring for j in range(ring))])
    pairs = list(zip(rings, rings[1:])) + ([(rings[-1], rings[0])] if arc >= 1 else [])
    for ra, rb in pairs:
        for j in range(ring):
            bm.faces.new((ra[j], ra[(j + 1) % ring], rb[(j + 1) % ring], rb[j]))
    ob = _obj_from_bm(name, bm, material, coll)
    ob.location, ob.rotation_euler = loc, rot
    return ob


def tube(name, material, points, radii, coll=None, segs=16):
    if LOD == "mobile":
        segs = min(segs, 8 if max(radii) < 0.5 else 12)
    return _BL.tube(name, material, points, radii, coll, segs)

FONT_PATHS = [
    "/usr/share/fonts/opentype/inter/InterDisplay-Black.otf",
    "/usr/share/fonts/opentype/inter/Inter-Black.otf",
    "/usr/share/fonts/truetype/freefont/FreeSansBold.ttf",
]

# ------------------------------------------------------------------ palette
PAL = {
    "purple": "#6c3cf0", "purple_dk": "#3a1d8f", "violet": "#9b5cff",
    "pink": "#ff3fb4", "pink_lt": "#ff8fd6", "cyan": "#22e4ff", "cyan_dk": "#0aa3c9",
    "lime": "#7dff4a", "green": "#2fd47a", "yellow": "#ffd23f", "orange": "#ff8a2a",
    "red": "#ff3d4f", "white": "#f6f4ff", "steel": "#8d93b8", "steel_dk": "#4b4f72",
    "navy": "#1c1a4a", "ink": "#121027", "teal": "#19c9b0", "blue": "#3d7bff",
}


def M(color, **kw):
    """Matériau 'plastique jouet' (léger vernis), nommé d'après la couleur."""
    kw.setdefault("rough", 0.38)
    kw.setdefault("coat", 0.35)
    c = PAL.get(color, color)
    tag = "Neon" if kw.get("emit") else ("Metal" if kw.get("metal", 0) > 0.5 else "Plastic")
    return mat(f"{tag}_{c.lstrip('#')}", c, **kw)


def NEON(color, strength=5.0):
    return M(color, emit=strength, rough=0.3, coat=0.0)


def METAL(color="steel", rough=0.28):
    return M(color, metal=0.85, rough=rough, coat=0.0)


def GLASS(color="#bff6ff", alpha=0.25):
    c = PAL.get(color, color)
    m = mat(f"Glass_{c.lstrip('#')}", c, rough=0.05, alpha=alpha, coat=1.0)
    m["roblox_material"] = "Glass"
    m["roblox_transparency"] = 0.55
    return m


# ------------------------------------------------------------------ écrans procéduraux (rendu)
def screen_mat(name, kind="code", base="#0b1640", glow="#22e4ff", strength=3.5, scale=1.0):
    """Écran émissif avec motif. Dans Roblox ce sera une surface Neon + Decal/SurfaceGui."""
    key = f"Screen_{name}"
    if key in bpy.data.materials:
        return bpy.data.materials[key]
    m = bpy.data.materials.new(key)
    m.use_nodes = True
    nt = m.node_tree
    N, L = nt.nodes, nt.links
    for n in list(N):
        N.remove(n)
    out = N.new("ShaderNodeOutputMaterial")
    em = N.new("ShaderNodeEmission")
    em.inputs["Strength"].default_value = strength
    tc = N.new("ShaderNodeTexCoord")
    mix = N.new("ShaderNodeMix")
    mix.data_type = "RGBA"
    mix.inputs[6].default_value = (*hex2rgb(base), 1)
    mix.inputs[7].default_value = (*hex2rgb(glow), 1)
    if kind == "code":
        t = N.new("ShaderNodeTexBrick")
        t.inputs["Scale"].default_value = 6 * scale
        t.inputs["Mortar Size"].default_value = 0.06
        t.inputs["Brick Width"].default_value = 0.9
        t.inputs["Row Height"].default_value = 0.18
        t.offset = 0.0
        t.squash = 1.0
        t.inputs["Color1"].default_value = (1, 1, 1, 1)
        t.inputs["Color2"].default_value = (0.15, 0.15, 0.15, 1)
        t.inputs["Mortar"].default_value = (0, 0, 0, 1)
        L.new(tc.outputs["UV"], t.inputs["Vector"])
        L.new(t.outputs["Color"], mix.inputs[0])
    elif kind == "grid":
        t = N.new("ShaderNodeTexBrick")
        t.inputs["Scale"].default_value = 8 * scale
        t.inputs["Mortar Size"].default_value = 0.04
        t.inputs["Brick Width"].default_value = 1.0
        t.inputs["Row Height"].default_value = 1.0
        t.offset = 0.0
        t.inputs["Mortar"].default_value = (1, 1, 1, 1)
        t.inputs["Color1"].default_value = (0, 0, 0, 1)
        t.inputs["Color2"].default_value = (0, 0, 0, 1)
        L.new(tc.outputs["UV"], t.inputs["Vector"])
        L.new(t.outputs["Color"], mix.inputs[0])
    elif kind == "wave":
        t = N.new("ShaderNodeTexWave")
        t.inputs["Scale"].default_value = 3 * scale
        t.inputs["Distortion"].default_value = 4
        L.new(tc.outputs["UV"], t.inputs["Vector"])
        L.new(t.outputs["Fac"], mix.inputs[0])
    else:  # "glitch"
        t = N.new("ShaderNodeTexNoise")
        t.inputs["Scale"].default_value = 9 * scale
        t.inputs["Detail"].default_value = 0
        r = N.new("ShaderNodeValToRGB")
        r.color_ramp.interpolation = "CONSTANT"
        r.color_ramp.elements[1].position = 0.55
        L.new(tc.outputs["UV"], t.inputs["Vector"])
        L.new(t.outputs["Fac"], r.inputs["Fac"])
        L.new(r.outputs["Color"], mix.inputs[0])
    L.new(mix.outputs[2], em.inputs["Color"])
    L.new(em.outputs[0], out.inputs["Surface"])
    m.diffuse_color = (*hex2rgb(glow), 1)
    m["roblox_color"] = glow
    m["roblox_material"] = "Neon"
    return m


def grid_floor_mat(name="DataSea", base="#1a0f4d", line="#22e4ff", scale=0.04, strength=2.0):
    if name in bpy.data.materials:
        return bpy.data.materials[name]
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    nt = m.node_tree
    N, L = nt.nodes, nt.links
    p = N["Principled BSDF"]
    p.inputs["Base Color"].default_value = (*hex2rgb(base), 1)
    p.inputs["Roughness"].default_value = 0.25
    tc = N.new("ShaderNodeTexCoord")
    t = N.new("ShaderNodeTexBrick")
    t.inputs["Scale"].default_value = scale
    t.inputs["Mortar Size"].default_value = 0.008
    t.inputs["Brick Width"].default_value = 1.0
    t.inputs["Row Height"].default_value = 1.0
    t.offset = 0.0
    t.inputs["Mortar"].default_value = (1, 1, 1, 1)
    t.inputs["Color1"].default_value = (0, 0, 0, 1)
    t.inputs["Color2"].default_value = (0, 0, 0, 1)
    L.new(tc.outputs["Object"], t.inputs["Vector"])
    L.new(t.outputs["Color"], p.inputs["Emission Strength"])
    p.inputs["Emission Color"].default_value = (*hex2rgb(line), 1)
    # l'intensité réelle = valeur brique (0/1) ; on la multiplie via un Math
    mul = N.new("ShaderNodeMath")
    mul.operation = "MULTIPLY"
    mul.inputs[1].default_value = strength
    L.new(t.outputs["Fac"], mul.inputs[0])
    L.new(mul.outputs[0], p.inputs["Emission Strength"])
    m["roblox_color"] = base
    m["roblox_material"] = "Glass"
    return m


# ------------------------------------------------------------------ formes supplémentaires
def prism(name, material, pts, depth, loc=(0, 0, 0), rot=(0, 0, 0), bevel=0.0, coll=None, segments=3, axis="Y"):
    """Extrude un polygone 2D (x, z) sur `depth` (le long de Y par défaut, face vers -Y)."""
    bm = bmesh.new()
    if axis == "Y":
        vs = [bm.verts.new((x, -depth / 2, z)) for x, z in pts]
    else:  # polygone dans le plan XY extrudé en Z
        vs = [bm.verts.new((x, z, 0)) for x, z in pts]
    f = bm.faces.new(vs)
    bmesh.ops.recalc_face_normals(bm, faces=[f])
    ext = bmesh.ops.extrude_face_region(bm, geom=[f])
    nv = [g for g in ext["geom"] if isinstance(g, bmesh.types.BMVert)]
    d = Vector((0, depth, 0)) if axis == "Y" else Vector((0, 0, depth))
    bmesh.ops.translate(bm, vec=d, verts=nv)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    if bevel:
        bmesh.ops.bevel(bm, geom=list(bm.edges), offset=bevel, segments=min(segments, 2) if LOD == "mobile" else segments,
                        profile=0.5, affect="EDGES", clamp_overlap=True)
    bmesh.ops.triangulate(bm, faces=[f for f in bm.faces if len(f.verts) > 4])
    ob = _obj_from_bm(name, bm, material, coll)
    ob.location, ob.rotation_euler = loc, rot
    for p in ob.data.polygons:
        p.use_smooth = False
    return ob


def rounded_rect_pts(w, h, r, n=6):
    pts = []
    for cx, cz, a0 in ((w / 2 - r, h / 2 - r, 0), (-w / 2 + r, h / 2 - r, 90), (-w / 2 + r, -h / 2 + r, 180), (w / 2 - r, -h / 2 + r, 270)):
        for i in range(n + 1):
            a = math.radians(a0 + 90 * i / n)
            pts.append((cx + r * math.cos(a), cz + r * math.sin(a)))
    return pts


def heart_pts(s=1.0, n=40):
    pts = []
    for i in range(n):
        t = 2 * math.pi * i / n
        x = 16 * math.sin(t) ** 3
        z = 13 * math.cos(t) - 5 * math.cos(2 * t) - 2 * math.cos(3 * t) - math.cos(4 * t)
        pts.append((x * s / 16, z * s / 16))
    return pts


def star_pts(r1=1.0, r2=0.45, n=5):
    return [((r1 if i % 2 == 0 else r2) * math.sin(math.pi * i / n), (r1 if i % 2 == 0 else r2) * math.cos(math.pi * i / n)) for i in range(2 * n)]


def text3d(name, body, material, loc=(0, 0, 0), size=2.0, extrude=0.3, bevel=0.06, rot=(math.radians(90), 0, 0), coll=None,
           outline=None, outline_w=0.12, spacing=1.0):
    """Texte 3D converti en maillage (centré), avec contour optionnel (style titre Roblox)."""
    font = None
    for p in FONT_PATHS:
        if os.path.exists(p):
            font = bpy.data.fonts.load(p, check_existing=True)
            break
    objs = []
    layers = [(material, 0.0, extrude, 0)]
    if outline:
        layers.append((outline, outline_w, extrude * 0.6, -extrude * 0.9))
    for i, (m, off, ext, push) in enumerate(layers):
        cu = bpy.data.curves.new(f"{name}_curve{i}", "FONT")
        cu.body = body
        if font:
            cu.font = font
        cu.size = size
        cu.extrude = ext
        cu.bevel_depth = bevel + off
        cu.bevel_resolution = 1 if LOD == "mobile" else 2
        cu.offset = off
        cu.align_x = "CENTER"
        cu.align_y = "CENTER"
        cu.space_character = spacing
        cu.resolution_u = 2 if LOD == "mobile" else 4
        tmp = bpy.data.objects.new(f"{name}_tmp{i}", cu)
        bpy.context.scene.collection.objects.link(tmp)
        dg = bpy.context.evaluated_depsgraph_get()
        me = bpy.data.meshes.new_from_object(tmp.evaluated_get(dg))
        bpy.data.objects.remove(tmp)
        me.materials.clear()
        me.materials.append(m)
        ob = bpy.data.objects.new(name + ("" if i == 0 else "_outline"), me)
        (coll or bpy.context.scene.collection).objects.link(ob)
        ob.location = Vector(loc)
        ob.rotation_euler = rot
        if push:
            # recule le contour derrière le texte (dans l'axe local Z du texte)
            ob.location = Vector(loc) + ob.rotation_euler.to_matrix() @ Vector((0, 0, push))
        objs.append(ob)
    return objs


def chevrons(prefix, material, loc, n=3, size=0.6, gap=0.8, coll=None, axis="X", z_thick=0.06):
    """Flèches '>' plates, posées à plat (pour tapis, ponts)."""
    out = []
    pts = [(-0.5, 0.5), (0, 0.5), (0.5, 0), (0, -0.5), (-0.5, -0.5), (0, 0)]
    for i in range(n):
        d = (i - (n - 1) / 2) * gap
        p = Vector(loc) + (Vector((d, 0, 0)) if axis == "X" else Vector((0, d, 0)))
        rz = 0 if axis == "X" else math.radians(90)
        ob = prism(f"{prefix}_chev{i}", material, [(x * size, y * size) for x, y in pts], z_thick, loc=p, rot=(0, 0, rz), coll=coll, axis="Z")
        out.append(ob)
    return out


def rivets(prefix, material, center, w, h, coll, axis="Y", r=0.09, inset=0.25):
    c = Vector(center)
    out = []
    for sx in (-1, 1):
        for sz in (-1, 1):
            off = Vector((sx * (w / 2 - inset), 0, sz * (h / 2 - inset))) if axis == "Y" else Vector((0, sx * (w / 2 - inset), sz * (h / 2 - inset)))
            out.append(sphere(f"{prefix}_rivet{sx}{sz}", material, c + off, (r, r, r), segs=10, rings=6, coll=coll))
    return out


def hazard_band(prefix, loc, r, h, coll, n=16, colors=("yellow", "ink")):
    """Anneau de bandes de danger jaune/noir autour d'un cylindre."""
    out = []
    for i in range(n):
        a = 2 * math.pi * i / n
        m = M(colors[i % 2], rough=0.5)
        ob = box(f"{prefix}_hz{i}", m, (loc[0] + r * math.cos(a), loc[1] + r * math.sin(a), loc[2]),
                 (2 * math.pi * r / n * 1.02, 0.08, h), rot=(0, 0, a + math.pi / 2), bevel=0.0, coll=coll)
        out.append(ob)
    return out


def pipe(name, material, pts, r=0.2, coll=None, segs=14):
    """Tuyau à coudes arrondis le long de points."""
    P = [Vector(p) for p in pts]
    smooth = [P[0]]
    for i in range(1, len(P) - 1):
        a, b, c = P[i - 1], P[i], P[i + 1]
        k = min((b - a).length, (c - b).length) * 0.35
        p0 = b + (a - b).normalized() * k
        p1 = b + (c - b).normalized() * k
        for t in [j / 6 for j in range(7)]:
            smooth.append((1 - t) ** 2 * p0 + 2 * (1 - t) * t * b + t ** 2 * p1)
    smooth.append(P[-1])
    return tube(name, material, smooth, [r] * len(smooth), coll=coll, segs=segs)


def cable(name, material, a, b, sag=1.0, r=0.08, coll=None, n=14):
    a, b = Vector(a), Vector(b)
    pts = [a.lerp(b, t) - Vector((0, 0, sag * 4 * t * (1 - t))) for t in (i / n for i in range(n + 1))]
    return tube(name, material, pts, [r] * len(pts), coll=coll, segs=8)


# ------------------------------------------------------------------ assets / instances
_ASSET_ROOT = None


def asset_root():
    global _ASSET_ROOT
    if _ASSET_ROOT is None or _ASSET_ROOT.name not in bpy.data.collections:
        _ASSET_ROOT = bpy.data.collections.new("ASSETS")
        bpy.context.scene.collection.children.link(_ASSET_ROOT)
    return _ASSET_ROOT


def new_asset(kind, name):
    coll = bpy.data.collections.new(f"{kind}_{name}")
    asset_root().children.link(coll)
    coll["kind"] = kind
    coll["asset"] = name
    return coll


def hide_assets():
    lc = bpy.context.view_layer.layer_collection.children.get("ASSETS")
    if lc:
        lc.exclude = True


_INST_N = [0]


def place(coll, loc=(0, 0, 0), rz=0.0, s=1.0, parent_coll=None):
    _INST_N[0] += 1
    e = bpy.data.objects.new(f"{coll.name}_inst{_INST_N[0]}", None)
    e.instance_type = "COLLECTION"
    e.instance_collection = coll
    e.location = loc
    e.rotation_euler = (0, 0, math.radians(rz))
    e.scale = (s, s, s)
    (parent_coll or level_coll()).objects.link(e)
    return e


_LEVEL = None


def level_coll():
    global _LEVEL
    if _LEVEL is None or _LEVEL.name not in bpy.data.collections:
        _LEVEL = bpy.data.collections.new("LEVEL")
        bpy.context.scene.collection.children.link(_LEVEL)
    return _LEVEL


def reset_globals():
    global _ASSET_ROOT, _LEVEL
    _ASSET_ROOT = None
    _LEVEL = None
    from brainrot_lib import _MATS
    _MATS.clear()


# ------------------------------------------------------------------ rendu
def sky_world(top="#4a2bd1", mid="#b35cff", horizon="#ffb3e6", strength=1.0):
    sc = bpy.context.scene
    w = bpy.data.worlds.new("Sky")
    sc.world = w
    w.use_nodes = True
    N, L = w.node_tree.nodes, w.node_tree.links
    bg = N["Background"]
    tc = N.new("ShaderNodeTexCoord")
    sep = N.new("ShaderNodeSeparateXYZ")
    ramp = N.new("ShaderNodeValToRGB")
    cr = ramp.color_ramp
    cr.elements[0].position = 0.0
    cr.elements[0].color = (*hex2rgb(horizon), 1)
    cr.elements[1].position = 0.55
    cr.elements[1].color = (*hex2rgb(top), 1)
    e = cr.elements.new(0.16)
    e.color = (*hex2rgb(mid), 1)
    L.new(tc.outputs["Generated"], sep.inputs[0])
    L.new(sep.outputs["Z"], ramp.inputs["Fac"])
    L.new(ramp.outputs["Color"], bg.inputs["Color"])
    bg.inputs["Strength"].default_value = strength
    return w


def setup_cycles(path, w=1600, h=900, samples=64):
    sc = bpy.context.scene
    sc.render.engine = "CYCLES"
    sc.cycles.device = "CPU"
    sc.cycles.samples = samples
    sc.cycles.use_denoising = True
    sc.cycles.max_bounces = 6
    sc.cycles.transparent_max_bounces = 8
    sc.render.resolution_x = w
    sc.render.resolution_y = h
    sc.render.resolution_percentage = 100
    sc.render.filepath = path
    sc.view_settings.view_transform = "AgX"
    sc.view_settings.look = "AgX - Punchy"
    sc.render.threads_mode = "AUTO"


def sun(energy=4.0, rot=(50, 0, 35), color="#fff1dc", angle=3.0):
    ld = bpy.data.lights.new("Sun", "SUN")
    ld.energy = energy
    ld.color = hex2rgb(color)
    ld.angle = math.radians(angle)
    ob = bpy.data.objects.new("Sun", ld)
    ob.rotation_euler = tuple(math.radians(a) for a in rot)
    bpy.context.scene.collection.objects.link(ob)
    return ob


def camera(loc, target, lens=35, name="Cam"):
    cd = bpy.data.cameras.new(name)
    cd.lens = lens
    cd.clip_end = 3000
    cam = bpy.data.objects.new(name, cd)
    bpy.context.scene.collection.objects.link(cam)
    cam.location = loc
    cam.rotation_euler = (Vector(target) - Vector(loc)).to_track_quat("-Z", "Y").to_euler()
    bpy.context.scene.camera = cam
    return cam


def rng(seed):
    return random.Random(seed)
