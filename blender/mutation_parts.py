"""Effets de mutation des Brainrots (Chambre de mutation, rang 6), modélisés par script.

Chaque mutation est une petite « couronne glitch » qui flotte au-dessus de la tête :
  ERROR : panneau triangle rouge arrondi avec un gros « ! », et des éclats de pixels rouges / roses
  NULL  : orbe noir brillant entouré d'un anneau violet cassé (le vide), et des bulles sombres
  404   : le nombre « 404 » en néon cyan, arrondi, avec des pixels perdus

Convention identique aux accessoires « top » : z = 0 = sommet de la tête (SOCKET_top), avant vers -Y.
Dans le jeu, WorldFx fait tourner doucement l'effet et clignoter le Brainrot (aspect glitch).
"""
import math
import bpy
import bmesh
from mathutils import Vector
from brainrot_lib import mat, sphere, box, cylinder, torus, new_part, _obj_from_bm

R = math.radians


def text_mesh(name, text, material, loc, size, coll, extrude=0.08, bevel=0.035, rot=(R(90), 0, 0)):
    """Texte 3D arrondi (police de Blender) converti en maillage."""
    cu = bpy.data.curves.new(name + "_curve", "FONT")
    cu.body = text
    cu.align_x = "CENTER"
    cu.align_y = "CENTER"
    cu.size = size
    cu.extrude = extrude
    cu.bevel_depth = bevel
    cu.bevel_resolution = 3
    cu.resolution_u = 6
    tmp = bpy.data.objects.new(name + "_tmp", cu)
    bpy.context.scene.collection.objects.link(tmp)
    dg = bpy.context.evaluated_depsgraph_get()
    me = bpy.data.meshes.new_from_object(tmp.evaluated_get(dg))
    bpy.data.objects.remove(tmp)
    bpy.data.curves.remove(cu)
    me.materials.clear()
    me.materials.append(material)
    for p in me.polygons:
        p.use_smooth = True
    ob = bpy.data.objects.new(name, me)
    coll.objects.link(ob)
    ob.location, ob.rotation_euler = loc, rot
    return ob


def rounded_triangle(name, material, loc, radius, depth, coll, corner=0.12):
    """Panneau triangle « attention » aux coins bien ronds (contour lissé + biseau)."""
    bm = bmesh.new()
    pts = []
    for k in range(3):
        a = R(90 + k * 120)
        c = Vector((math.cos(a), math.sin(a))) * (radius - corner * 2)
        for j in range(8):  # arrondi de chaque coin
            b = a - R(60) + R(120) * j / 7
            pts.append(c + Vector((math.cos(b), math.sin(b))) * corner * 2)
    front = [bm.verts.new((p.x, -depth / 2, p.y)) for p in pts]
    back = [bm.verts.new((p.x, depth / 2, p.y)) for p in pts]
    bm.faces.new(front[::-1])
    bm.faces.new(back)
    n = len(pts)
    for i in range(n):
        bm.faces.new((front[i], front[(i + 1) % n], back[(i + 1) % n], back[i]))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    edges = [e for e in bm.edges if len(e.link_faces) == 2 and abs(e.calc_face_angle()) > 0.8]
    bmesh.ops.bevel(bm, geom=edges, offset=depth * 0.3, segments=3, profile=0.5, affect="EDGES")
    ob = _obj_from_bm(name, bm, material, coll)
    ob.location = loc
    return ob


def pixel(name, material, loc, s, coll, rot=(0, 0, 0)):
    return box(name, material, loc, (s, s, s), rot=rot, bevel=s * 0.28, coll=coll)


def mut_error():
    c = new_part("Mutation", "ERROR")
    red = mat("ErrorRed", "#e8122a", emit=1.2)
    white = mat("ErrorWhite", "#ffffff", emit=2.0)
    rim = mat("ErrorRim", "#2a0a12", rough=0.25, coat=1.0)
    pink = mat("ErrorPink", "#ff2bd6", emit=4.0)
    z = 0.95
    rounded_triangle("sign", red, (0, 0, z), 0.8, 0.18, c, corner=0.14)
    rounded_triangle("signRim", rim, (0, 0.06, z - 0.01), 0.95, 0.12, c, corner=0.17)
    # le « ! »
    cylinder("bang", white, (0, -0.12, z + 0.07), r=0.095, r2=0.065, depth=0.48, segs=16, coll=c, bevel=0.03)
    sphere("bangDot", white, (0, -0.12, z - 0.3), (0.095,) * 3, coll=c)
    # éclats de pixels autour
    for i, (a, h, s) in enumerate(((20, 0.55, 0.16), (140, 0.85, 0.12), (250, 0.4, 0.14), (320, 1.2, 0.1), (200, 1.3, 0.09))):
        pixel(f"shard{i}", pink if i % 2 else red, (math.cos(R(a)) * 0.95, math.sin(R(a)) * 0.95, h), s, c, rot=(R(a), R(a * 0.7), 0))
    return c


def mut_null():
    c = new_part("Mutation", "NULL")
    void = mat("NullVoid", "#07040f", rough=0.08, coat=1.0)
    ring = mat("NullRing", "#9b3bff", emit=5.0)
    eye = mat("NullEye", "#e9d9ff", emit=4.0)
    bubble = mat("NullBubble", "#2a1250", rough=0.15, coat=1.0)
    z = 0.95
    sphere("orb", void, (0, 0, z), (0.5,) * 3, coll=c)
    # un petit œil brillant au centre du vide (gros yeux = style du jeu)
    sphere("orbEye", eye, (0, -0.43, z + 0.05), (0.17, 0.09, 0.2), coll=c)
    # anneau cassé incliné, et un second plus fin
    torus("ring", ring, (0, 0, z), R=0.82, r=0.07, arc=0.78, rot=(R(72), R(10), R(30)), coll=c)
    torus("ring2", ring, (0, 0, z), R=1.05, r=0.035, arc=0.55, rot=(R(100), R(-20), R(200)), coll=c)
    for i, (a, h, s) in enumerate(((45, 0.35, 0.13), (165, 0.6, 0.1), (290, 0.3, 0.15), (230, 1.45, 0.08))):
        sphere(f"bubble{i}", bubble, (math.cos(R(a)) * 0.95, math.sin(R(a)) * 0.95, h), (s,) * 3, coll=c)
    return c


def mut_404():
    c = new_part("Mutation", "404")
    neon = mat("Glitch404", "#22e6ff", emit=4.0)
    back = mat("Glitch404Back", "#14123a", rough=0.25, coat=1.0)
    pinkpx = mat("Glitch404Pink", "#ff2bd6", emit=4.0)
    z = 0.95
    text_mesh("digits", "404", neon, (0, -0.08, z), 0.9, c, extrude=0.08, bevel=0.035)
    # plaque arrondie derrière les chiffres
    box("plate", back, (0, 0.08, z), (2.0, 0.14, 0.88), bevel=0.12, coll=c, segments=4)
    for i, (x, h, s, m) in enumerate(((-0.95, 0.55, 0.14, neon), (0.9, 1.35, 0.12, pinkpx), (0.85, 0.45, 0.1, neon),
                                      (-0.7, 1.4, 0.1, pinkpx), (0.0, 1.55, 0.08, neon))):
        pixel(f"px{i}", m, (x, 0.1 * (i - 2), h), s, c, rot=(0, 0, R(15 * i)))
    return c


MUTATIONS = {"ERROR": mut_error, "NULL": mut_null, "404": mut_404}
