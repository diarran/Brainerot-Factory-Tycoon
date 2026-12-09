"""Bibliothèque de modélisation des Brainrots (Blender / bpy).

Convention : Z vers le haut, l'avant de la créature regarde vers -Y.
Unités : 1 unité Blender = 1 stud Roblox.
Chaque pièce est construite dans une Collection ; ses "sockets" (cou, dos, main)
sont des Empties nommés SOCKET_xxx.
"""
import math
import bpy
import bmesh
from mathutils import Vector, Matrix, Euler

# ---------------------------------------------------------------- scène
def reset():
    bpy.ops.wm.read_factory_settings(use_empty=True)


_MATS = {}
DETAIL = 1.0  # 1 = rendu, ~0.6 = export Roblox (moins de triangles)


def mat(name, color, rough=0.45, metal=0.0, coat=0.0, emit=0.0, alpha=1.0, sss=0.0):
    key = (name, tuple(color), rough, metal, coat, emit, alpha)
    if key in _MATS and _MATS[key].name in bpy.data.materials:
        return _MATS[key]
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    p = m.node_tree.nodes.get("Principled BSDF")
    c = hex2rgb(color) if isinstance(color, str) else color
    p.inputs["Base Color"].default_value = (*c, 1)
    p.inputs["Roughness"].default_value = rough
    p.inputs["Metallic"].default_value = metal
    p.inputs["Coat Weight"].default_value = coat
    if sss:
        p.inputs["Subsurface Weight"].default_value = sss
    if emit:
        p.inputs["Emission Color"].default_value = (*c, 1)
        p.inputs["Emission Strength"].default_value = emit
    if alpha < 1:
        p.inputs["Alpha"].default_value = alpha
    m.diffuse_color = (*c, 1)
    m["roblox_color"] = color if isinstance(color, str) else ""
    m["roblox_material"] = "Neon" if emit else ("Metal" if metal > 0.5 else ("Glass" if alpha < 1 else "SmoothPlastic"))
    _MATS[key] = m
    return m


def hex2rgb(h):
    h = h.lstrip("#")
    srgb = [int(h[i:i + 2], 16) / 255 for i in (0, 2, 4)]
    return tuple(c / 12.92 if c <= 0.04045 else ((c + 0.055) / 1.055) ** 2.4 for c in srgb)


# ---------------------------------------------------------------- objets
def _obj_from_bm(name, bm, material, coll):
    me = bpy.data.meshes.new(name)
    bm.to_mesh(me)
    bm.free()
    ob = bpy.data.objects.new(name, me)
    (coll or bpy.context.scene.collection).objects.link(ob)
    if material:
        me.materials.append(material)
    for p in me.polygons:
        p.use_smooth = True
    return ob


def sphere(name, material, loc=(0, 0, 0), scale=(1, 1, 1), rot=(0, 0, 0), segs=32, rings=16, coll=None, fn=None):
    bm = bmesh.new()
    segs, rings = max(8, int(segs * DETAIL)), max(6, int(rings * DETAIL))
    bmesh.ops.create_uvsphere(bm, u_segments=segs, v_segments=rings, radius=1.0)
    if fn:
        for v in bm.verts:
            v.co = fn(v.co.copy())
    ob = _obj_from_bm(name, bm, material, coll)
    ob.location, ob.scale, ob.rotation_euler = loc, scale, rot
    return ob


def box(name, material, loc=(0, 0, 0), size=(1, 1, 1), rot=(0, 0, 0), bevel=0.15, coll=None, fn=None, segments=3):
    bm = bmesh.new()
    bmesh.ops.create_cube(bm, size=1.0)
    for v in bm.verts:
        v.co = Vector((v.co.x * size[0], v.co.y * size[1], v.co.z * size[2]))
    if bevel:
        bmesh.ops.bevel(bm, geom=list(bm.edges), offset=bevel, segments=segments, profile=0.5, affect="EDGES")
    if fn:
        for v in bm.verts:
            v.co = fn(v.co.copy())
    ob = _obj_from_bm(name, bm, material, coll)
    ob.location, ob.rotation_euler = loc, rot
    return ob


def cylinder(name, material, loc=(0, 0, 0), r=0.5, depth=1, rot=(0, 0, 0), segs=32, r2=None, coll=None, bevel=0.0, fn=None):
    bm = bmesh.new()
    segs = max(4, int(segs * DETAIL)) if segs > 8 else segs
    bmesh.ops.create_cone(bm, cap_ends=True, cap_tris=False, segments=segs, radius1=r, radius2=r if r2 is None else r2, depth=depth)
    if bevel:
        edges = [e for e in bm.edges if len(e.link_faces) == 2 and abs(e.calc_face_angle()) > 0.6]
        bmesh.ops.bevel(bm, geom=edges, offset=bevel, segments=3, profile=0.5, affect="EDGES")
    if fn:
        for v in bm.verts:
            v.co = fn(v.co.copy())
    ob = _obj_from_bm(name, bm, material, coll)
    ob.location, ob.rotation_euler = loc, rot
    return ob


def torus(name, material, loc=(0, 0, 0), R=1, r=0.1, rot=(0, 0, 0), coll=None, segs=48, arc=1.0):
    bm = bmesh.new()
    rings = []
    n = max(6, int(segs * arc))
    for i in range(n + (0 if arc >= 1 else 1)):
        a = 2 * math.pi * arc * i / (n if arc < 1 else n)
        ring = []
        for j in range(12):
            b = 2 * math.pi * j / 12
            p = Vector(((R + r * math.cos(b)) * math.cos(a), (R + r * math.cos(b)) * math.sin(a), r * math.sin(b)))
            ring.append(bm.verts.new(p))
        rings.append(ring)
    pairs = list(zip(rings, rings[1:])) + ([(rings[-1], rings[0])] if arc >= 1 else [])
    for ra, rb in pairs:
        for j in range(12):
            bm.faces.new((ra[j], ra[(j + 1) % 12], rb[(j + 1) % 12], rb[j]))
    ob = _obj_from_bm(name, bm, material, coll)
    ob.location, ob.rotation_euler = loc, rot
    return ob


def tube(name, material, points, radii, coll=None, segs=16):
    """Tube lisse le long d'une polyligne (jambes, bras, queues)."""
    bm = bmesh.new()
    pts = [Vector(p) for p in points]
    rings = []
    for i, p in enumerate(pts):
        d = (pts[min(i + 1, len(pts) - 1)] - pts[max(i - 1, 0)]).normalized()
        up = Vector((0, 0, 1)) if abs(d.z) < 0.9 else Vector((1, 0, 0))
        a = d.cross(up).normalized()
        b = d.cross(a).normalized()
        ring = [bm.verts.new(p + radii[i] * (math.cos(t) * a + math.sin(t) * b))
                for t in (2 * math.pi * j / segs for j in range(segs))]
        rings.append(ring)
    for ra, rb in zip(rings, rings[1:]):
        for j in range(segs):
            bm.faces.new((ra[j], ra[(j + 1) % segs], rb[(j + 1) % segs], rb[j]))
    for ring, end in ((rings[0], pts[0]), (rings[-1], pts[-1])):
        c = bm.verts.new(end)
        for j in range(segs):
            bm.faces.new((ring[j], ring[(j + 1) % segs], c) if ring is rings[-1] else (ring[(j + 1) % segs], ring[j], c))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    return _obj_from_bm(name, bm, material, coll)


def subsurf(ob, lvl=2):
    m = ob.modifiers.new("Subsurf", "SUBSURF")
    m.levels = lvl
    m.render_levels = lvl
    return ob


def paint_faces(ob, material, cond):
    """Assigne `material` aux faces dont le centre (coordonnées locales) et la normale valident cond(center, normal)."""
    me = ob.data
    if material.name not in [m.name for m in me.materials if m]:
        me.materials.append(material)
    idx = [m.name for m in me.materials].index(material.name)
    for p in me.polygons:
        if cond(p.center, p.normal):
            p.material_index = idx


def socket(name, loc, coll, rot=(0, 0, 0)):
    e = bpy.data.objects.new("SOCKET_" + name, None)
    e.location = loc
    e.rotation_euler = rot
    e.empty_display_size = 0.3
    coll.objects.link(e)
    return e


def new_part(kind, name):
    coll = bpy.data.collections.new(f"{kind}_{name}")
    bpy.context.scene.collection.children.link(coll)
    coll["kind"] = kind
    coll["part"] = name
    return coll


def place_collection(coll, matrix):
    for ob in coll.objects:
        if ob.parent is None:
            ob.matrix_world = matrix @ ob.matrix_world


def socket_matrix(coll, name):
    ob = coll.objects.get("SOCKET_" + name)
    if ob is None:
        return None
    ob.matrix_world  # noqa
    return Matrix.Translation(ob.location) @ ob.rotation_euler.to_matrix().to_4x4()


# ---------------------------------------------------------------- éléments communs
def cartoon_eye(prefix, loc, size, coll, look=(0, -1, 0), iris="#3a2a1a", lid=None, squash=1.0):
    """Gros œil brillant : blanc + iris + pupille + reflet."""
    white = mat("EyeWhite", "#ffffff", rough=0.12, coat=1.0)
    ir = mat("Iris_" + iris, iris, rough=0.2, coat=1.0)
    blk = mat("Pupil", "#050505", rough=0.1, coat=1.0)
    shine = mat("Shine", "#ffffff", emit=4.0)
    L = Vector(loc)
    d = Vector(look).normalized()
    objs = [sphere(prefix + "_white", white, L, (size, size * 0.8, size * squash), coll=coll)]
    objs.append(sphere(prefix + "_iris", ir, L + d * size * 0.62, (size * 0.6, size * 0.35, size * 0.6 * squash), coll=coll))
    objs.append(sphere(prefix + "_pupil", blk, L + d * size * 0.78, (size * 0.33, size * 0.25, size * 0.33 * squash), coll=coll))
    objs.append(sphere(prefix + "_shine", shine, L + d * size * 0.9 + Vector((size * 0.18, 0, size * 0.22)), (size * 0.12,) * 3, segs=12, rings=8, coll=coll))
    if lid:
        objs.append(sphere(prefix + "_lid", mat("Lid_" + lid, lid, rough=0.5), L + Vector((0, 0, size * 0.12)), (size * 1.06, size * 0.86, size * 0.75),
                           coll=coll, fn=lambda v: v if v.z > 0.25 else Vector((v.x, v.y, 0.25)), rot=(math.radians(-12), 0, 0)))
    return objs


def sneaker(prefix, loc, coll, color="#ffffff", accent="#ff2bd6", sole="#f2f2f2", scale=1.0, mirror=False):
    """Basket stylisée (le grand classique des Brainrots)."""
    s = scale
    X, Y, Z = loc
    up = mat("Shoe_" + color, color, rough=0.5)
    ac = mat("ShoeAccent_" + accent, accent, rough=0.4)
    so = mat("Sole_" + sole, sole, rough=0.6)
    lace = mat("Lace", "#fafafa", rough=0.7)
    objs = []
    # semelle épaisse
    objs.append(box(prefix + "_sole", so, (X, Y - 0.12 * s, Z + 0.09 * s), (0.5 * s, 1.0 * s, 0.18 * s), bevel=0.08 * s, coll=coll,
                    fn=lambda v: Vector((v.x * (1 - 0.15 * max(0, -v.y / (0.5 * s))), v.y, v.z + (0.05 * s if v.y < -0.35 * s and v.z > 0 else 0)))))
    objs.append(box(prefix + "_soleline", ac, (X, Y - 0.12 * s, Z + 0.17 * s), (0.52 * s, 1.02 * s, 0.035 * s), bevel=0.015 * s, coll=coll))
    # dessus (forme de chaussure)
    def shape(v):
        # avant plus bas, arrière plus haut
        t = (v.y + 1) / 2  # 0 = avant
        h = 0.55 + 0.45 * t
        return Vector((v.x * (0.88 - 0.12 * (1 - t)), v.y, max(v.z, -0.2) * h))
    objs.append(sphere(prefix + "_upper", up, (X, Y - 0.08 * s, Z + 0.2 * s), (0.24 * s, 0.48 * s, 0.34 * s), coll=coll, fn=shape))
    # bande décorative sur le côté (générique)
    for side in (-1, 1):
        objs.append(sphere(prefix + f"_stripe{side}", ac, (X + side * 0.205 * s, Y - 0.02 * s, Z + 0.28 * s), (0.04 * s, 0.26 * s, 0.07 * s),
                           rot=(math.radians(-25), 0, 0), coll=coll))
    # languette + lacets
    objs.append(box(prefix + "_tongue", up, (X, Y + 0.05 * s, Z + 0.46 * s), (0.22 * s, 0.18 * s, 0.14 * s), rot=(math.radians(20), 0, 0), bevel=0.05 * s, coll=coll))
    for i in range(3):
        objs.append(box(prefix + f"_lace{i}", lace, (X, Y - 0.12 * s + i * 0.1 * s, Z + 0.38 * s + i * 0.035 * s), (0.24 * s, 0.035 * s, 0.03 * s), bevel=0.01 * s, coll=coll))
    return objs


def legs_with_sneakers(coll, hip_z, spread=0.45, y=0.0, skin="#e9b48f", thickness=0.13, shoe="#ffffff", accent="#ff2bd6", knee_out=0.06, shoe_scale=1.35):
    skin_m = mat("Skin_" + skin, skin, rough=0.55, sss=0.15)
    for side in (-1, 1):
        x = side * spread
        pts = [(x, y, hip_z + 0.15), (x + side * knee_out, y - 0.08, hip_z * 0.55), (x, y + 0.02, 0.5 * shoe_scale)]
        tube(f"leg{side}", skin_m, pts, [thickness * 1.25, thickness, thickness * 0.85], coll=coll)
        # chaussette
        cylinder(f"sock{side}", mat("Sock", "#ffffff", rough=0.8), (x, y + 0.02, 0.48 * shoe_scale), r=thickness * 1.05, depth=0.22 * shoe_scale, coll=coll, bevel=0.03)
        sneaker(f"shoe{side}", (x, y + 0.1, 0.0), coll, color=shoe, accent=accent, scale=shoe_scale)


# ---------------------------------------------------------------- rendu
def setup_render(path, res=900, samples=64, bg_top="#2a1263", bg_bottom="#120726"):
    sc = bpy.context.scene
    sc.render.engine = "CYCLES"
    sc.cycles.device = "CPU"
    sc.cycles.samples = samples
    sc.cycles.use_denoising = True
    sc.render.resolution_x = res
    sc.render.resolution_y = res
    sc.render.filepath = path
    sc.render.film_transparent = False
    sc.view_settings.view_transform = "AgX"
    sc.view_settings.look = "AgX - Punchy"
    # fond dégradé néon
    w = bpy.data.worlds.new("World")
    sc.world = w
    w.use_nodes = True
    nt = w.node_tree
    bg = nt.nodes["Background"]
    bg.inputs["Strength"].default_value = 1.1
    bg.inputs["Color"].default_value = (*hex2rgb("#6b4fd8"), 1)


def stage(coll=None, ring="#ff2bd6"):
    c = coll or bpy.context.scene.collection
    floor = cylinder("Floor", mat("Floor", "#1b1036", rough=0.35), (0, 0, -0.5), r=40, depth=0.4, segs=64)
    ped = cylinder("Pedestal", mat("Pedestal", "#5a4a9a", rough=0.3, coat=0.5), (0, 0, -0.16), r=3.2, depth=0.3, segs=96)
    torus("Ring", mat("Ring_" + ring, ring, emit=6.0), (0, 0, -0.05), R=3.25, r=0.05, segs=96)
    return floor


def lights_and_camera(target_h=3.0, dist=11.0, yaw=-35, pitch=14, lens=55):
    sc = bpy.context.scene
    def light(name, kind, loc, energy, color="#ffffff", size=3.0):
        ld = bpy.data.lights.new(name, kind)
        ld.energy = energy
        ld.color = hex2rgb(color)
        if kind == "AREA":
            ld.size = size
        ob = bpy.data.objects.new(name, ld)
        ob.location = loc
        sc.collection.objects.link(ob)
        d = Vector((0, 0, target_h * 0.5)) - Vector(loc)
        ob.rotation_euler = d.to_track_quat("-Z", "Y").to_euler()
        return ob
    light("Key", "AREA", (-6, -7, 9), 2600, "#fff4e8", 6)
    light("Fill", "AREA", (7, -6, 4), 1100, "#9fd9ff", 6)
    light("Rim", "AREA", (2, 8, 7), 1100, "#ff6bdc", 4)
    cam_d = bpy.data.cameras.new("Cam")
    cam_d.lens = lens
    cam = bpy.data.objects.new("Cam", cam_d)
    sc.collection.objects.link(cam)
    y, p = math.radians(yaw), math.radians(pitch)
    tgt = Vector((0, 0, target_h * 0.48))
    cam.location = tgt + Vector((math.sin(y) * math.cos(p), -math.cos(y) * math.cos(p), math.sin(p))) * dist
    cam.rotation_euler = (tgt - cam.location).to_track_quat("-Z", "Y").to_euler()
    sc.camera = cam
    return cam
