"""Pièces des Brainrots (Monde 1 - Internet Dimension), modélisées par script.
Chaque fonction construit une pièce dans sa propre collection et renvoie la collection.
Têtes : construites autour de leur centre (0,0,0), avant vers -Y, rayon ~1.1.
Corps : posés au sol (z=0). SOCKET_neck = où va le centre de la tête.
"""
import math
import bmesh
from mathutils import Vector
from brainrot_lib import *
from brainrot_lib import _obj_from_bm

R = math.radians

# =============================================================== CORPS
def body_shark(main="#5f86a6"):
    c = new_part("Body", "Shark")
    skin = mat("SharkSkin_" + main, main, rough=0.35, coat=0.6)
    belly = mat("SharkBelly", "#f3f1ea", rough=0.45, coat=0.4)
    k = 2.1
    def torpedo(v):
        t = (v.y + 1) / 2
        f = k * (max(t, 1e-3) ** 0.35) * ((1 - t) ** 0.9) if t < 1 else 0
        f = max(f, 0.12)
        return Vector((v.x * 0.95 * f, v.y * 2.0, v.z * 0.9 * f - 0.12 * (1 - t) ** 3))
    b = sphere("torso", skin, (0, 0.5, 2.35), coll=c, fn=torpedo, segs=40, rings=24)
    paint_faces(b, belly, lambda ctr, n: n.z < -0.25 or ctr.z < -0.35)
    # aileron dorsal
    cylinder("dorsal", skin, (0, 0.35, 3.25), r=0.5, r2=0.02, depth=1.2, rot=(R(32), 0, 0), segs=24, coll=c,
             fn=lambda v: Vector((v.x * 0.22, v.y, v.z)))
    # queue
    cylinder("tailUp", skin, (0, 2.55, 2.95), r=0.38, r2=0.02, depth=1.3, rot=(R(-40), 0, 0), segs=24, coll=c, fn=lambda v: Vector((v.x * 0.2, v.y, v.z)))
    cylinder("tailDown", skin, (0, 2.45, 1.95), r=0.3, r2=0.02, depth=0.9, rot=(R(-140), 0, 0), segs=24, coll=c, fn=lambda v: Vector((v.x * 0.2, v.y, v.z)))
    # nageoires latérales
    for s in (-1, 1):
        cylinder(f"pec{s}", skin, (s * 0.95, -0.2, 1.85), r=0.35, r2=0.02, depth=1.0, rot=(R(-30), R(s * 60), 0), segs=24, coll=c,
                 fn=lambda v: Vector((v.x, v.y * 0.25, v.z)))
    legs_with_sneakers(c, hip_z=1.75, spread=0.42, y=0.4, skin=main, thickness=0.14, accent="#22a8ff")
    socket("neck", (0, -1.5, 2.55), c)
    c["head_scale"] = 0.95
    socket("back", (0, 0.6, 3.0), c)
    socket("hand", (0.95, -0.2, 1.85), c)
    return c


def body_banana(main="#f6d33a"):
    c = new_part("Body", "Banana")
    peel = mat("Banana_" + main, main, rough=0.4, coat=0.3)
    tip = mat("BananaTip", "#4a3416", rough=0.6)
    def bend(v):
        # banane courbée : section un peu carrée, arquée vers l'avant
        z = v.z
        r = 1 - 0.55 * abs(z) ** 2.2
        sq = 1.0 + 0.12 * (abs(v.x) + abs(v.y))
        x, y = v.x * 0.55 * r * sq, v.y * 0.55 * r * sq
        x += 0.75 * (1 - z * z) - 0.35  # arc sur le côté (on voit la courbe de face)
        return Vector((x, y + 0.45, z * 1.65))
    b = sphere("peel", peel, (0, 0, 2.45), coll=c, fn=bend, segs=8, rings=24)
    subsurf(b, 2)
    cylinder("stem", tip, (0, 0.5, 3.95), r=0.12, r2=0.09, depth=0.35, coll=c, bevel=0.03)
    sphere("bottom", tip, (0, 0.45, 1.02), (0.12, 0.12, 0.08), coll=c)
    # petits bras
    sk = mat("Banana_" + main, main)
    for s in (-1, 1):
        tube(f"arm{s}", sk, [(s * 0.45, 0.0, 2.7), (s * 0.95, -0.2, 2.25), (s * 1.0, -0.45, 1.95)], [0.11, 0.09, 0.08], coll=c)
        sphere(f"glove{s}", mat("Glove", "#ffffff", rough=0.4), (s * 1.0, -0.5, 1.88), (0.17, 0.17, 0.17), coll=c)
    legs_with_sneakers(c, hip_z=1.3, spread=0.28, y=0.4, skin="#3b2a14", thickness=0.09, accent="#ffb300")
    socket("neck", (0, 0.05, 4.55), c)
    socket("back", (0, 0.95, 2.6), c)
    socket("hand", (1.0, -0.5, 1.88), c)
    return c


def body_toilet(main="#f4f4f4"):
    c = new_part("Body", "Toilet")
    por = mat("Porcelain_" + main, main, rough=0.12, coat=1.0)
    water = mat("Water", "#3fb4ff", rough=0.05, coat=1.0)
    chrome = mat("Chrome", "#d8dde3", rough=0.15, metal=1.0)
    def bowl(v):
        t = (v.z + 1) / 2
        r = 0.55 + 0.45 * math.sin(t * math.pi * 0.75)
        return Vector((v.x * r * 1.0, v.y * r * 1.2 - 0.15, v.z))
    sphere("bowl", por, (0, -0.15, 2.1), (1.0, 1.0, 0.75), coll=c, fn=bowl, segs=40, rings=20)
    torus("seat", por, (0, -0.3, 2.82), R=0.9, r=0.13, coll=c)
    c.objects["seat"].scale = (1, 1.25, 1)
    cylinder("water", water, (0, -0.3, 2.78), r=0.8, depth=0.04, coll=c)
    c.objects["water"].scale = (1, 1.25, 1)
    box("tank", por, (0, 1.05, 3.2), (1.7, 0.65, 1.5), bevel=0.15, coll=c)
    box("lid", por, (0, 1.05, 4.0), (1.85, 0.8, 0.14), bevel=0.06, coll=c)
    cylinder("flush", chrome, (0.65, 0.68, 3.65), r=0.09, depth=0.12, rot=(R(90), 0, 0), coll=c, bevel=0.02)
    box("flushArm", chrome, (0.5, 0.62, 3.65), (0.32, 0.06, 0.06), bevel=0.02, coll=c)
    cylinder("base", por, (0, -0.1, 1.2), r=0.5, r2=0.62, depth=0.55, coll=c, bevel=0.05)
    legs_with_sneakers(c, hip_z=1.15, spread=0.42, y=-0.05, skin="#e9b48f", thickness=0.13, accent="#00c853")
    socket("neck", (0, 1.0, 4.8), c)
    socket("back", (0, 1.45, 3.1), c)
    socket("hand", (1.05, -0.2, 2.6), c)
    return c


def body_crocodile(main="#4a8f3c"):
    c = new_part("Body", "Crocodile")
    sk = mat("Croc_" + main, main, rough=0.55, coat=0.2)
    belly = mat("CrocBelly", "#d9e8a4", rough=0.6)
    dark = mat("CrocDark", "#2f6328", rough=0.6)
    def trunk(v):
        t = (v.y + 1) / 2
        f = 1.0 - 0.65 * max(t, 0.0) ** 1.6
        return Vector((v.x * 0.9 * f, v.y * 1.9, v.z * 0.7 * f))
    b = sphere("trunk", sk, (0, 0.6, 2.1), coll=c, fn=trunk, segs=40, rings=24)
    paint_faces(b, belly, lambda ctr, n: n.z < -0.3)
    # queue
    tube("tail", sk, [(0, 2.2, 2.05), (0, 3.1, 1.6), (0, 3.8, 0.9), (0.25, 4.2, 0.35)], [0.45, 0.32, 0.18, 0.05], coll=c)
    # écailles dorsales
    for i in range(7):
        y = -0.6 + i * 0.42
        cylinder(f"scale{i}", dark, (0, y, 2.62 - 0.07 * i * i * 0.15), r=0.13, r2=0.01, depth=0.3, segs=4, coll=c)
    for s in (-1, 1):
        tube(f"arm{s}", sk, [(s * 0.6, -0.6, 2.0), (s * 1.05, -0.9, 1.6), (s * 1.0, -1.25, 1.35)], [0.16, 0.13, 0.11], coll=c)
    legs_with_sneakers(c, hip_z=1.5, spread=0.45, y=0.6, skin=main, thickness=0.15, accent="#ff3d00")
    socket("neck", (0, -1.9, 2.75), c)
    c["head_scale"] = 0.85
    socket("back", (0, 0.7, 2.75), c)
    socket("hand", (1.0, -1.25, 1.35), c)
    return c


# =============================================================== TÊTES
def head_shark(main="#5f86a6"):
    c = new_part("Head", "Shark")
    skin = mat("SharkSkin_" + main, main, rough=0.35, coat=0.6)
    belly = mat("SharkBelly", "#f3f1ea", rough=0.45, coat=0.4)
    mouthm = mat("Mouth", "#5a0f1e", rough=0.6)
    tooth = mat("Tooth", "#ffffff", rough=0.2, coat=1.0)
    def snout(v):
        t = (-v.y + 1) / 2  # 1 = bout du museau
        f = 1 - 0.35 * t ** 2
        return Vector((v.x * 1.0 * f, v.y * 1.35, v.z * 0.85 * f + 0.15 * t ** 2))
    h = sphere("head", skin, (0, 0, 0), coll=c, fn=snout, segs=40, rings=24)
    paint_faces(h, belly, lambda ctr, n: n.z < -0.3)
    # grande bouche souriante pleine de dents
    sphere("mouth", mouthm, (0, -0.85, -0.32), (0.62, 0.35, 0.16), coll=c, rot=(R(-8), 0, 0))
    for i in range(9):
        a = R(-70 + i * 17.5)
        x, y = math.sin(a) * 0.55, -0.85 - math.cos(a) * 0.3 + 0.05
        cylinder(f"tooth{i}", tooth, (x, y, -0.2), r=0.065, r2=0.005, depth=0.18, rot=(R(180), 0, 0), segs=8, coll=c)
    for s in (-1, 1):
        cartoon_eye(f"eye{s}", (s * 0.52, -0.82, 0.38), 0.27, c, look=(s * 0.15, -1, 0.05), iris="#2e6bff", lid=main)
    socket("top", (0, 0, 0.95), c)
    socket("face", (0, -1.05, 0.38), c)
    return c


def head_tv(main="#3a2f2a"):
    c = new_part("Head", "TV")
    wood = mat("TVBody_" + main, main, rough=0.4, coat=0.4)
    screen = mat("TVScreen", "#38e0ff", emit=2.2)
    face = mat("TVFace", "#06283a", emit=0.6)
    metal = mat("Antenna", "#c9ced6", rough=0.25, metal=1.0)
    knob = mat("Knob", "#d9a441", rough=0.3, metal=0.8)
    box("case", wood, (0, 0, 0), (2.3, 1.6, 1.8), bevel=0.28, coll=c)
    box("bezel", mat("Bezel", "#1a1a1a", rough=0.3), (-0.2, -0.78, 0.0), (1.55, 0.1, 1.3), bevel=0.18, coll=c)
    box("screen", screen, (-0.2, -0.84, 0.0), (1.38, 0.06, 1.12), bevel=0.16, coll=c,
        fn=lambda v: Vector((v.x, v.y - 0.05 * (1 - (v.x / 0.7) ** 2) * (1 - (v.z / 0.56) ** 2), v.z)))
    # visage dessiné sur l'écran
    for s in (-1, 1):
        sphere(f"pix_eye{s}", face, (-0.2 + s * 0.32, -0.9, 0.18), (0.13, 0.03, 0.17), coll=c)
    torus("pix_smile", face, (-0.2, -0.9, 0.0), R=0.32, r=0.045, rot=(R(-90), 0, 0), arc=0.5, coll=c)
    for i in range(2):
        cylinder(f"knob{i}", knob, (0.85, -0.82, 0.3 - i * 0.45), r=0.12, depth=0.12, rot=(R(90), 0, 0), coll=c, bevel=0.02)
    for s in (-1, 1):
        cylinder(f"ant{s}", metal, (s * 0.35, 0.1, 1.35), r=0.035, depth=1.2, rot=(0, R(s * 28), 0), coll=c)
        sphere(f"antTip{s}", metal, (s * 0.63, 0.1, 1.88), (0.08,) * 3, coll=c)
    for s in (-1, 1):
        cylinder(f"foot{s}", wood, (s * 0.8, 0, -0.95), r=0.12, r2=0.06, depth=0.2, coll=c)
    socket("top", (0, 0, 0.9), c)
    socket("face", (-0.2, -0.95, 0.18), c)
    return c


def head_banana(main="#f6d33a"):
    c = new_part("Head", "Banana")
    peel = mat("Banana_" + main, main, rough=0.4, coat=0.3)
    tip = mat("BananaTip", "#4a3416", rough=0.6)
    def b(v):
        r = 1 - 0.5 * max(0, v.z) ** 2
        return Vector((v.x * 0.75 * r, v.y * 0.75 * r - 0.25 * (1 - v.z * v.z), v.z * 1.3))
    h = sphere("head", peel, (0, 0.1, 0.1), coll=c, fn=b, segs=8, rings=20)
    subsurf(h, 2)
    cylinder("stem", tip, (0, 0.1, 1.5), r=0.11, r2=0.08, depth=0.3, coll=c, bevel=0.03)
    # pelure ouverte au sommet
    for i, a in enumerate((0, 120, 240)):
        ar = R(a)
        sphere(f"peelflap{i}", peel, (math.sin(ar) * 0.35, 0.1 + math.cos(ar) * 0.35, 1.15), (0.18, 0.4, 0.06),
               rot=(R(-40) * math.cos(ar), R(40) * math.sin(ar), -ar), coll=c)
    for s in (-1, 1):
        cartoon_eye(f"eye{s}", (s * 0.28, -0.52, 0.35), 0.24, c, iris="#5b3a1a")
    torus("smile", mat("Mouth", "#5a0f1e", rough=0.6), (0, -0.64, 0.02), R=0.22, r=0.05, rot=(R(-90), 0, 0), arc=0.5, coll=c)
    socket("top", (0, 0.1, 1.55), c)
    socket("face", (0, -0.7, 0.35), c)
    return c


def head_crocodile(main="#4a8f3c"):
    c = new_part("Head", "Crocodile")
    sk = mat("Croc_" + main, main, rough=0.55, coat=0.2)
    belly = mat("CrocBelly", "#d9e8a4", rough=0.6)
    tooth = mat("Tooth", "#ffffff", rough=0.2, coat=1.0)
    mouthm = mat("Mouth", "#5a0f1e", rough=0.6)
    sphere("skull", sk, (0, 0.25, 0.1), (0.85, 0.8, 0.65), coll=c)
    # mâchoire supérieure (longue)
    up = box("jawUp", sk, (0, -0.95, 0.05), (1.1, 1.9, 0.38), bevel=0.17, coll=c,
             fn=lambda v: Vector((v.x * (1 - 0.25 * max(0, -v.y)), v.y, v.z)))
    lo = box("jawLow", belly, (0, -0.85, -0.38), (1.0, 1.7, 0.28), bevel=0.12, coll=c, rot=(R(10), 0, 0))
    box("tongue", mouthm, (0, -0.75, -0.2), (0.8, 1.4, 0.12), bevel=0.05, coll=c, rot=(R(5), 0, 0))
    for s in (-1, 1):
        for i in range(6):
            cylinder(f"tooth{s}_{i}", tooth, (s * 0.46, -1.7 + i * 0.26, -0.2), r=0.055, r2=0.005, depth=0.18, rot=(R(180), 0, 0), segs=8, coll=c)
        sphere(f"nostril{s}", mat("Nostril", "#1d3a18"), (s * 0.18, -1.82, 0.25), (0.07, 0.07, 0.05), coll=c)
        sphere(f"brow{s}", sk, (s * 0.38, -0.25, 0.62), (0.33, 0.3, 0.28), coll=c)
        cartoon_eye(f"eye{s}", (s * 0.38, -0.38, 0.72), 0.24, c, iris="#e0b300", lid=main)
    socket("top", (0, 0.2, 0.75), c)
    socket("face", (0, -0.55, 0.72), c)
    return c


# =============================================================== ACCESSOIRES
def acc_crown():
    c = new_part("Accessory", "Crown")
    gold = mat("Gold", "#f2bd2c", rough=0.18, metal=1.0)
    gem = mat("Ruby", "#e0124e", rough=0.05, coat=1.0)
    gem2 = mat("Sapphire", "#1f6bff", rough=0.05, coat=1.0)
    cylinder("band", gold, (0, 0, 0.18), r=0.62, depth=0.36, segs=48, coll=c, bevel=0.03,
             fn=lambda v: Vector((v.x, v.y, v.z)) if abs(v.x) + abs(v.y) > 0.3 else v)
    for i in range(6):
        a = R(i * 60)
        cylinder(f"spike{i}", gold, (math.sin(a) * 0.55, math.cos(a) * 0.55, 0.55), r=0.16, r2=0.01, depth=0.45, segs=4, coll=c, rot=(0, 0, a))
        sphere(f"ball{i}", gold, (math.sin(a) * 0.55, math.cos(a) * 0.55, 0.8), (0.07,) * 3, coll=c)
    sphere("gemF", gem, (0, -0.63, 0.18), (0.13, 0.06, 0.13), coll=c)
    for s in (-1, 1):
        sphere(f"gem{s}", gem2, (s * 0.45, -0.44, 0.18), (0.08, 0.05, 0.08), rot=(0, 0, R(s * 45)), coll=c)
    return c


def acc_sunglasses():
    c = new_part("Accessory", "Sunglasses")
    frame = mat("GlassesFrame", "#111111", rough=0.25, coat=1.0)
    lens = mat("GlassesLens", "#1b1b2e", rough=0.02, metal=0.3, coat=1.0)
    for s in (-1, 1):
        box(f"lens{s}", lens, (s * 0.33, -0.08, 0), (0.55, 0.06, 0.32), bevel=0.1, coll=c,
            fn=lambda v: Vector((v.x, v.y, v.z - 0.06 * (v.x * s / 0.27 + 1))))
        box(f"rim{s}", frame, (s * 0.33, -0.05, 0.03), (0.6, 0.06, 0.38), bevel=0.11, coll=c)
    box("bridge", frame, (0, -0.06, 0.08), (0.18, 0.05, 0.06), bevel=0.02, coll=c)
    return c


def acc_wings():
    c = new_part("Accessory", "Wings")
    feather = mat("Feather", "#ffffff", rough=0.6, sss=0.2)
    tipm = mat("FeatherTip", "#c9e8ff", rough=0.6)
    for s in (-1, 1):
        for i in range(5):
            L = 2.1 - i * 0.25
            ang = R(s * (25 + i * 14))
            sphere(f"f{s}_{i}", feather if i < 3 else tipm,
                   (s * (0.35 + 0.42 * math.cos(math.radians(25 + i * 14)) * L), 0.1 + i * 0.02, 0.35 + 0.6 * math.sin(math.radians(35 - i * 12))),
                   (L * 0.5, 0.06, 0.2), rot=(0, -ang + s * R(0), 0), coll=c)
    return c


def acc_rocket():
    c = new_part("Accessory", "Rocket")
    body = mat("RocketBody", "#e8ecf2", rough=0.25, metal=0.6)
    red = mat("RocketRed", "#e3262e", rough=0.3, coat=0.8)
    flame = mat("Flame", "#ff8a1f", emit=8.0)
    flame2 = mat("FlameCore", "#ffe680", emit=12.0)
    box("strap", mat("Strap", "#2b2b2b", rough=0.7), (0, 0.05, 0), (1.1, 0.12, 0.25), bevel=0.05, coll=c)
    for s in (-1, 1):
        cylinder(f"tank{s}", body, (s * 0.38, 0.3, 0), r=0.26, depth=1.1, coll=c, bevel=0.05)
        cylinder(f"nose{s}", red, (s * 0.38, 0.3, 0.75), r=0.26, r2=0.02, depth=0.45, coll=c)
        cylinder(f"nozzle{s}", mat("Nozzle", "#555b66", rough=0.3, metal=1.0), (s * 0.38, 0.3, -0.65), r=0.15, r2=0.22, depth=0.22, coll=c)
        cylinder(f"flame{s}", flame, (s * 0.38, 0.3, -1.05), r=0.2, r2=0.01, depth=0.6, rot=(R(180), 0, 0), coll=c)
        cylinder(f"core{s}", flame2, (s * 0.38, 0.3, -0.9), r=0.1, r2=0.01, depth=0.35, rot=(R(180), 0, 0), coll=c)
    return c



# =============================================================== OUTILS COMMUNS (corps "haricot" + visage)
def smile(c, loc, w=0.25, mouth="#5a0f1e", open_mouth=False, rot_y=0.0):
    m = mat("Mouth", mouth, rough=0.6)
    if open_mouth:
        sphere("mouthOpen", m, loc, (w, 0.12, w * 0.55), coll=c, fn=lambda v: v if v.z < 0.2 else Vector((v.x, v.y, 0.2)))
        box("teethTop", mat("Tooth", "#ffffff", rough=0.2, coat=1.0), (loc[0], loc[1] - 0.04, loc[2] + 0.02), (w * 1.4, 0.06, 0.07), bevel=0.02, coll=c)
    else:
        torus("smile", m, loc, R=w, r=0.045, rot=(R(-90), 0, 0), arc=0.5, coll=c)


def face(c, y, z, spacing=0.36, size=0.24, iris="#3a2a1a", lid=None, mouth_dz=-0.38, open_mouth=False, mouth_w=0.22):
    for s in (-1, 1):
        cartoon_eye(f"eye{s}", (s * spacing, y, z), size, c, look=(s * 0.12, -1, 0.0), iris=iris, lid=lid)
    smile(c, (0, y - 0.02, z + mouth_dz), w=mouth_w, open_mouth=open_mouth)


def bean_body(c, material, height=2.2, width=0.95, depth=0.85, z0=1.25, pinch=0.12):
    def bean(v):
        t = (v.z + 1) / 2
        f = 1 - pinch * math.sin(t * math.pi) * 0 + 0.08 * (1 - t)
        return Vector((v.x * width * f, v.y * depth * f, v.z * height / 2))
    return sphere("torso", material, (0, 0, z0 + height / 2), coll=c, fn=bean, segs=36, rings=20)


def arms(c, material, shoulder_z, x=0.85, y=0.0, length=0.9, hand=None, r=0.11):
    for s in (-1, 1):
        tube(f"arm{s}", material, [(s * x, y, shoulder_z), (s * (x + 0.35), y - 0.15, shoulder_z - length * 0.55), (s * (x + 0.4), y - 0.35, shoulder_z - length)],
             [r, r * 0.85, r * 0.75], coll=c)
        if hand:
            sphere(f"hand{s}", hand, (s * (x + 0.4), y - 0.4, shoulder_z - length - 0.05), (r * 1.5,) * 3, coll=c)


# =============================================================== CORPS (suite)
def body_human(main="#2f6fe0"):
    c = new_part("Body", "Human")
    hoodie = mat("Hoodie_" + main, main, rough=0.75)
    pants = mat("Jeans", "#2b3a55", rough=0.8)
    skin = mat("Skin_#e9b48f", "#e9b48f", rough=0.55, sss=0.15)
    box("torso", hoodie, (0, 0, 2.45), (1.5, 0.85, 1.5), bevel=0.3, coll=c)
    box("pocket", mat("HoodieDark", "#1f4fb0", rough=0.8), (0, -0.43, 2.15), (0.9, 0.06, 0.4), bevel=0.08, coll=c)
    box("hips", pants, (0, 0, 1.6), (1.3, 0.75, 0.45), bevel=0.18, coll=c)
    arms(c, hoodie, 3.05, x=0.78, length=1.15, hand=skin, r=0.17)
    legs_with_sneakers(c, hip_z=1.5, spread=0.33, skin="#2b3a55", thickness=0.17, accent="#ff2bd6")
    socket("neck", (0, 0, 4.05), c); socket("back", (0, 0.5, 2.6), c); socket("hand", (1.18, -0.4, 1.85), c)
    return c


def body_cat(main="#e8964a"):
    c = new_part("Body", "Cat")
    fur = mat("Fur_" + main, main, rough=0.8)
    belly = mat("FurBelly", "#fff1e0", rough=0.8)
    b = bean_body(c, fur, height=2.0, width=0.95, depth=0.85, z0=1.3)
    sphere("belly", belly, (0, -0.42, 2.25), (0.62, 0.45, 0.8), coll=c)
    for i in range(3):
        box(f"stripe{i}", mat("FurStripe", "#b8662a", rough=0.8), (0, 0.55, 2.0 + i * 0.45), (1.3, 0.3, 0.12), bevel=0.05, coll=c,
            fn=lambda v: Vector((v.x, v.y + 0.25 * (abs(v.x) / 0.65) ** 2, v.z)))
    tube("tail", fur, [(0, 0.75, 1.7), (0.2, 1.4, 2.0), (0.1, 1.6, 2.8), (-0.2, 1.45, 3.3)], [0.16, 0.14, 0.13, 0.1], coll=c)
    arms(c, fur, 2.9, x=0.75, length=0.95, hand=belly, r=0.13)
    legs_with_sneakers(c, hip_z=1.35, spread=0.36, skin=main, thickness=0.13, accent="#ffb300")
    socket("neck", (0, 0, 4.15), c); socket("back", (0, 0.75, 2.5), c); socket("hand", (1.15, -0.4, 1.9), c)
    return c


def body_frog(main="#59b947"):
    c = new_part("Body", "Frog")
    sk = mat("Frog_" + main, main, rough=0.3, coat=0.8)
    belly = mat("FrogBelly", "#e6f2a8", rough=0.4)
    b = bean_body(c, sk, height=1.8, width=1.15, depth=0.95, z0=1.1)
    sphere("belly", belly, (0, -0.48, 1.85), (0.8, 0.5, 0.65), coll=c)
    for i, (x, z) in enumerate(((0.6, 2.6), (-0.5, 2.0), (0.75, 1.7))):
        sphere(f"spot{i}", mat("FrogSpot", "#3e8a30", rough=0.3, coat=0.8), (x, 0.55, z), (0.22, 0.12, 0.2), coll=c)
    arms(c, sk, 2.5, x=0.95, length=0.8, hand=sk, r=0.12)
    legs_with_sneakers(c, hip_z=1.2, spread=0.45, skin=main, thickness=0.15, accent="#ff3d00", knee_out=0.25)
    socket("neck", (0, 0, 3.75), c); socket("back", (0, 0.85, 2.0), c); socket("hand", (1.35, -0.4, 1.6), c)
    return c


def body_capybara(main="#a87a4f"):
    c = new_part("Body", "Capybara")
    fur = mat("Capy_" + main, main, rough=0.85)
    def barrel(v):
        return Vector((v.x * 1.15, v.y * 1.75, v.z * 1.0))
    sphere("torso", fur, (0, 0.35, 2.35), coll=c, fn=barrel, segs=36, rings=20)
    sphere("rump", fur, (0, 1.4, 2.4), (1.05, 0.7, 0.95), coll=c)
    for s in (-1, 1):
        tube(f"frontLeg{s}", fur, [(s * 0.55, -0.9, 1.9), (s * 0.6, -1.1, 1.3), (s * 0.6, -1.15, 0.9)], [0.2, 0.17, 0.15], coll=c)
    legs_with_sneakers(c, hip_z=1.55, spread=0.5, y=0.9, skin=main, thickness=0.18, accent="#00c853")
    for s in (-1, 1):
        sneaker(f"shoeF{s}", (s * 0.6, -1.05, 0.0), c, accent="#00c853", scale=1.2)
        cylinder(f"sockF{s}", mat("Sock", "#ffffff", rough=0.8), (s * 0.6, -1.15, 0.65), r=0.18, depth=0.25, coll=c)
    socket("neck", (0, -1.55, 3.05), c); c["head_scale"] = 0.9
    socket("back", (0, 0.5, 3.3), c); socket("hand", (1.1, -0.8, 1.9), c)
    return c


def body_pigeon(main="#8a93a3"):
    c = new_part("Body", "Pigeon")
    fe = mat("Pigeon_" + main, main, rough=0.6)
    neck = mat("PigeonNeck", "#4fa38a", rough=0.25, metal=0.4, coat=0.6)
    wing = mat("PigeonWing", "#6e7684", rough=0.6)
    b = bean_body(c, fe, height=2.1, width=1.0, depth=1.05, z0=1.35)
    paint_faces(b, neck, lambda ctr, n: ctr.z > 0.55)
    for s in (-1, 1):
        sphere(f"wing{s}", wing, (s * 0.95, 0.25, 2.5), (0.25, 0.8, 0.85), rot=(R(25), 0, R(s * -8)), coll=c)
        for i in range(2):
            box(f"bar{s}{i}", mat("WingBar", "#2e333b"), (s * 1.12, 0.35 + i * 0.25, 2.3), (0.06, 0.1, 0.5), bevel=0.02, coll=c)
    cylinder("tail", wing, (0, 1.05, 1.7), r=0.45, r2=0.2, depth=0.9, rot=(R(-60), 0, 0), coll=c, fn=lambda v: Vector((v.x, v.y * 0.3, v.z)))
    legs_with_sneakers(c, hip_z=1.45, spread=0.3, skin="#e08a6e", thickness=0.08, accent="#22a8ff")
    socket("neck", (0, -0.1, 4.25), c); socket("back", (0, 0.9, 2.6), c); socket("hand", (1.15, -0.3, 2.0), c)
    return c


def body_potato(main="#b88a4a"):
    c = new_part("Body", "Potato")
    sk = mat("Potato_" + main, main, rough=0.85)
    def lumpy(v):
        k = 1 + 0.07 * math.sin(v.x * 7) * math.cos(v.z * 5) + 0.05 * math.sin(v.y * 9 + v.z * 3)
        return Vector((v.x * 1.05 * k, v.y * 0.9 * k, v.z * 1.25 * k))
    sphere("torso", sk, (0, 0, 2.4), coll=c, fn=lumpy, segs=40, rings=24)
    for i, (x, z) in enumerate(((0.55, 2.9), (-0.4, 1.9), (0.7, 1.75), (-0.75, 2.7))):
        sphere(f"eye{i}", mat("PotatoSpot", "#7b5a2a", rough=0.9), (x, -0.82, z), (0.1, 0.05, 0.08), coll=c)
    arms(c, sk, 2.75, x=0.95, length=0.85, hand=mat("Glove", "#ffffff", rough=0.4), r=0.1)
    legs_with_sneakers(c, hip_z=1.35, spread=0.38, skin="#6b4b2e", thickness=0.11, accent="#ff2bd6")
    socket("neck", (0, 0, 4.4), c); socket("back", (0, 0.9, 2.4), c); socket("hand", (1.35, -0.4, 1.85), c)
    return c


def body_burger(main="#d9953e"):
    c = new_part("Body", "Burger")
    bun = mat("Bun_" + main, main, rough=0.5, coat=0.3)
    cylinder("bunBottom", bun, (0, 0, 1.55), r=1.3, r2=1.35, depth=0.5, coll=c, bevel=0.15)
    cylinder("patty", mat("Patty", "#5b3416", rough=0.9), (0, 0, 1.97), r=1.42, depth=0.38, coll=c, bevel=0.12)
    box("cheese", mat("Cheese", "#f6c638", rough=0.35), (0, 0, 2.2), (2.6, 2.6, 0.08), bevel=0.02, coll=c, rot=(0, 0, R(45)),
        fn=lambda v: Vector((v.x, v.y, v.z - (0.25 if abs(v.x) > 1.1 or abs(v.y) > 1.1 else 0))))
    cylinder("lettuce", mat("Lettuce", "#6cc24a", rough=0.5), (0, 0, 2.3), r=1.5, depth=0.1, segs=48, coll=c,
             fn=lambda v: Vector((v.x, v.y, v.z + 0.07 * math.sin(math.atan2(v.y, v.x) * 12))))
    cylinder("tomato", mat("Tomato", "#e0352f", rough=0.3, coat=0.5), (0, 0, 2.4), r=1.25, depth=0.14, coll=c, bevel=0.05)
    sphere("bunTop", bun, (0, 0, 2.5), (1.4, 1.4, 0.95), coll=c, fn=lambda v: v if v.z > 0 else Vector((v.x, v.y, v.z * 0.15)))
    for i in range(10):
        a = i * 2.4
        rr = 0.35 + 0.55 * ((i * 7) % 10) / 10
        sphere(f"seed{i}", mat("Seed", "#fff3d1", rough=0.5), (math.cos(a) * rr, math.sin(a) * rr, 2.5 + 0.95 * math.sqrt(max(0, 1 - (rr / 1.4) ** 2)) - 0.02),
               (0.08, 0.05, 0.035), rot=(0, 0, a), coll=c)
    legs_with_sneakers(c, hip_z=1.4, spread=0.5, skin="#3a2a1a", thickness=0.11, accent="#e0352f")
    arms(c, mat("Skin_#e9b48f", "#e9b48f"), 2.0, x=1.35, length=0.8, hand=mat("Glove", "#ffffff", rough=0.4), r=0.09)
    socket("neck", (0, 0, 4.4), c); socket("back", (0, 1.4, 2.2), c); socket("hand", (1.75, -0.4, 1.15), c)
    return c


def body_phone(main="#222831"):
    c = new_part("Body", "Phone")
    case = mat("Phone_" + main, main, rough=0.25, coat=1.0)
    box("case", case, (0, 0, 2.7), (1.7, 0.4, 3.0), bevel=0.25, coll=c)
    box("screen", mat("PhoneScreen", "#43c6ff", emit=1.8), (0, -0.2, 2.75), (1.45, 0.04, 2.6), bevel=0.18, coll=c)
    for i, col in enumerate(("#ff2bd6", "#ffe14a", "#2fe6a8", "#ff7a1a", "#8a4ce0", "#ffffff")):
        box(f"app{i}", mat("App" + col, col, emit=1.2), (-0.4 + (i % 3) * 0.4, -0.23, 3.6 - (i // 3) * 0.45), (0.28, 0.03, 0.28), bevel=0.06, coll=c)
    box("notch", mat("Notch", "#0b0b0b"), (0, -0.23, 3.95), (0.45, 0.03, 0.1), bevel=0.04, coll=c)
    arms(c, case, 3.4, x=0.85, length=1.0, hand=mat("Glove", "#ffffff", rough=0.4), r=0.09)
    legs_with_sneakers(c, hip_z=1.3, spread=0.4, skin="#111111", thickness=0.1, accent="#43c6ff")
    socket("neck", (0, 0, 5.15), c); socket("back", (0, 0.25, 2.8), c); socket("hand", (1.25, -0.4, 2.35), c)
    return c


def body_duck(main="#f7d84a"):
    c = new_part("Body", "Duck")
    fe = mat("Duck_" + main, main, rough=0.55)
    b = sphere("torso", fe, (0, 0.2, 2.2), (1.15, 1.35, 0.95), coll=c)
    cylinder("tail", fe, (0, 1.45, 2.65), r=0.45, r2=0.05, depth=0.7, rot=(R(-55), 0, 0), coll=c, fn=lambda v: Vector((v.x, v.y * 0.4, v.z)))
    for s in (-1, 1):
        sphere(f"wing{s}", mat("DuckWing", "#e8c437", rough=0.55), (s * 1.05, 0.3, 2.3), (0.2, 0.9, 0.55), rot=(R(15), 0, 0), coll=c)
    legs_with_sneakers(c, hip_z=1.4, spread=0.4, skin="#f39a2b", thickness=0.1, accent="#22a8ff")
    socket("neck", (0, -0.75, 3.55), c); socket("back", (0, 0.6, 3.0), c); socket("hand", (1.25, -0.2, 2.0), c)
    return c


def body_penguin(main="#1f2430"):
    c = new_part("Body", "Penguin")
    sk = mat("Penguin_" + main, main, rough=0.4, coat=0.3)
    b = bean_body(c, sk, height=2.6, width=1.05, depth=0.95, z0=1.05)
    sphere("belly", mat("PenguinBelly", "#f5f5f5", rough=0.5), (0, -0.4, 2.25), (0.8, 0.6, 1.1), coll=c)
    for s in (-1, 1):
        sphere(f"flipper{s}", sk, (s * 1.1, 0.05, 2.5), (0.16, 0.42, 0.85), rot=(0, R(s * 20), 0), coll=c)
    legs_with_sneakers(c, hip_z=1.1, spread=0.38, skin="#f39a2b", thickness=0.1, accent="#ffe14a")
    socket("neck", (0, 0, 4.4), c); socket("back", (0, 0.9, 2.4), c); socket("hand", (1.25, -0.3, 2.0), c)
    return c


def body_sock(main="#f2f2f2"):
    c = new_part("Body", "Sock")
    knit = mat("Sock_" + main, main, rough=0.95)
    tube("leg", knit, [(0, 0.1, 4.0), (0, 0.1, 2.6), (0, -0.05, 1.6), (0, -0.7, 1.35)], [0.75, 0.75, 0.72, 0.6], coll=c, segs=28)
    for i, col in enumerate(("#d93b3b", "#2f6fe0")):
        torus(f"stripe{i}", mat("SockStripe" + col, col, rough=0.9), (0, 0.1, 3.75 - i * 0.35), R=0.74, r=0.08, coll=c)
    sphere("heel", mat("SockHeel", "#c9c9c9", rough=0.95), (0, 0.55, 1.45), (0.55, 0.35, 0.45), coll=c)
    legs_with_sneakers(c, hip_z=1.2, spread=0.4, y=-0.2, skin="#e9b48f", thickness=0.12, accent="#d93b3b")
    socket("neck", (0, 0.1, 5.0), c); socket("back", (0, 0.85, 2.8), c); socket("hand", (1.0, -0.3, 2.4), c)
    return c


def body_cactus(main="#4f9b4a"):
    c = new_part("Body", "Cactus")
    sk = mat("Cactus_" + main, main, rough=0.55)
    def ribbed(v):
        a = math.atan2(v.y, v.x)
        k = 1 + 0.07 * math.cos(a * 8)
        return Vector((v.x * k, v.y * k, v.z))
    cylinder("pot", mat("Pot", "#c0643a", rough=0.7), (0, 0, 1.75), r=0.85, r2=1.05, depth=0.9, coll=c, bevel=0.06)
    cylinder("potRim", mat("Pot", "#c0643a", rough=0.7), (0, 0, 2.25), r=1.12, depth=0.2, coll=c, bevel=0.05)
    cylinder("trunk", sk, (0, 0, 3.2), r=0.75, depth=2.0, segs=48, coll=c, fn=ribbed)
    sphere("trunkTop", sk, (0, 0, 4.2), (0.75, 0.75, 0.45), coll=c, fn=ribbed)
    for s in (-1, 1):
        tube(f"arm{s}", sk, [(s * 0.6, 0, 3.0), (s * 1.2, 0, 3.0), (s * 1.3, 0, 3.4), (s * 1.3, 0, 3.9)], [0.28, 0.28, 0.26, 0.24], coll=c)
    for i in range(14):
        a = i * 2.2
        z = 2.5 + (i * 0.37) % 1.8
        cylinder(f"spine{i}", mat("Spine", "#f5f0c8"), (math.cos(a) * 0.8, math.sin(a) * 0.8, z), r=0.025, r2=0.002, depth=0.2, rot=(0, R(90), a), coll=c)
    legs_with_sneakers(c, hip_z=1.4, spread=0.4, skin="#c0643a", thickness=0.11, accent="#2fe6a8")
    socket("neck", (0, 0, 5.15), c); socket("back", (0, 0.8, 3.2), c); socket("hand", (1.3, -0.2, 3.9), c)
    return c


def body_robot(main="#9aa4ad"):
    c = new_part("Body", "Robot")
    m = mat("Robot_" + main, main, rough=0.25, metal=0.9)
    dark = mat("RobotDark", "#4b525a", rough=0.3, metal=0.9)
    box("torso", m, (0, 0, 2.6), (1.8, 1.2, 1.7), bevel=0.2, coll=c)
    box("panel", mat("RobotScreen", "#2fe6a8", emit=2.5), (0, -0.61, 2.7), (1.0, 0.04, 0.55), bevel=0.06, coll=c)
    for i in range(3):
        cylinder(f"btn{i}", mat("Btn" + str(i), ("#ff3b3b", "#ffe14a", "#2f6fe0")[i], emit=1.5), (-0.35 + i * 0.35, -0.62, 2.15), r=0.09, depth=0.06, rot=(R(90), 0, 0), coll=c)
    cylinder("waist", dark, (0, 0, 1.6), r=0.55, depth=0.35, coll=c)
    for s in (-1, 1):
        sphere(f"shoulder{s}", dark, (s * 1.05, 0, 3.25), (0.3,) * 3, coll=c)
        tube(f"arm{s}", dark, [(s * 1.1, 0, 3.2), (s * 1.3, -0.1, 2.5), (s * 1.35, -0.3, 2.0)], [0.13, 0.12, 0.11], coll=c)
        torus(f"claw{s}", m, (s * 1.35, -0.35, 1.85), R=0.16, r=0.05, rot=(R(90), 0, 0), arc=0.7, coll=c)
    legs_with_sneakers(c, hip_z=1.45, spread=0.4, skin="#4b525a", thickness=0.14, accent="#2fe6a8")
    socket("neck", (0, 0, 4.15), c); socket("back", (0, 0.65, 2.7), c); socket("hand", (1.35, -0.35, 1.85), c)
    return c


def body_hamster(main="#e3b37a"):
    c = new_part("Body", "Hamster")
    fur = mat("Hamster_" + main, main, rough=0.85)
    b = sphere("torso", fur, (0, 0, 2.15), (1.25, 1.15, 1.05), coll=c)
    sphere("belly", mat("HamsterBelly", "#fbe8cf", rough=0.85), (0, -0.6, 2.05), (0.85, 0.6, 0.75), coll=c)
    arms(c, fur, 2.4, x=0.9, length=0.6, hand=mat("Paw", "#f0a7a0", rough=0.6), r=0.12)
    sphere("tail", fur, (0, 1.1, 1.6), (0.18,) * 3, coll=c)
    legs_with_sneakers(c, hip_z=1.3, spread=0.45, skin="#f0a7a0", thickness=0.1, accent="#8a4ce0")
    socket("neck", (0, -0.1, 3.75), c); socket("back", (0, 1.05, 2.3), c); socket("hand", (1.3, -0.4, 1.75), c)
    return c


def body_pizza(main="#f1c15a"):
    c = new_part("Body", "Pizza")
    cheese = mat("PizzaCheese_" + main, main, rough=0.4, coat=0.3)
    crust = mat("Crust", "#c98a3a", rough=0.6)
    bm = bmesh.new()
    verts = [Vector((-1.25, 0, 4.0)), Vector((1.25, 0, 4.0)), Vector((0, 0, 0.9))]
    bot = [bm.verts.new(v + Vector((0, 0.18, 0))) for v in verts]
    top = [bm.verts.new(v + Vector((0, -0.18, 0))) for v in verts]
    bm.faces.new(top); bm.faces.new(list(reversed(bot)))
    for i in range(3):
        j = (i + 1) % 3
        bm.faces.new((bot[i], bot[j], top[j], top[i]))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bmesh.ops.bevel(bm, geom=list(bm.edges), offset=0.12, segments=3, affect="EDGES")
    slice_ = _obj_from_bm("slice", bm, cheese, c)
    tube("crust", crust, [(-1.35, 0, 4.05), (0, -0.02, 4.12), (1.35, 0, 4.05)], [0.27, 0.3, 0.27], coll=c)
    for i, (x, z) in enumerate(((-0.5, 3.4), (0.45, 3.05), (0, 2.3), (-0.2, 1.7), (0.55, 3.75))):
        cylinder(f"pep{i}", mat("Pepperoni", "#b5302a", rough=0.5, coat=0.4), (x, -0.2, z), r=0.24 - 0.03 * (i % 2), depth=0.06, rot=(R(90), 0, 0), coll=c, bevel=0.02)
    for i in range(3):
        tube(f"drip{i}", cheese, [(-0.6 + i * 0.6, -0.15, 2.2 + i * 0.4), (-0.6 + i * 0.6, -0.2, 1.9 + i * 0.4)], [0.08, 0.1], coll=c)
    arms(c, crust, 3.4, x=1.0, length=1.0, hand=mat("Glove", "#ffffff", rough=0.4), r=0.09)
    legs_with_sneakers(c, hip_z=1.35, spread=0.3, skin="#5a3e1b", thickness=0.1, accent="#2fe6a8")
    socket("neck", (0, 0, 5.15), c); socket("back", (0, 0.25, 3.0), c); socket("hand", (1.4, -0.4, 2.35), c)
    return c


def body_fridge(main="#e6eef2"):
    c = new_part("Body", "Fridge")
    m = mat("Fridge_" + main, main, rough=0.2, coat=0.8)
    chrome = mat("Chrome", "#d8dde3", rough=0.15, metal=1.0)
    box("cabinet", m, (0, 0, 2.95), (2.0, 1.6, 3.4), bevel=0.2, coll=c)
    box("seam", mat("Seam", "#9aa0a6"), (0, -0.81, 3.6), (2.0, 0.03, 0.05), bevel=0.0, coll=c)
    for z, h in ((4.1, 0.7), (2.5, 1.4)):
        box(f"handle{z}", chrome, (0.78, -0.92, z), (0.1, 0.12, h), bevel=0.04, coll=c)
    for i, col in enumerate(("#ff2bd6", "#ffe14a", "#22a8ff")):
        box(f"magnet{i}", mat("Mag" + col, col, rough=0.3, coat=1.0), (-0.5 + i * 0.3, -0.83, 3.0 - i * 0.35), (0.25, 0.06, 0.22), bevel=0.06, coll=c, rot=(0, R(i * 15 - 10), 0))
    arms(c, m, 4.0, x=1.0, length=1.2, hand=mat("Glove", "#ffffff", rough=0.4), r=0.1)
    legs_with_sneakers(c, hip_z=1.3, spread=0.5, skin="#555555", thickness=0.12, accent="#22a8ff")
    socket("neck", (0, 0, 5.4), c); socket("back", (0, 0.85, 3.0), c); socket("hand", (1.4, -0.4, 2.75), c)
    return c


# =============================================================== TÊTES (suite)
def head_toilet(main="#f4f4f4"):
    c = new_part("Head", "Toilet")
    por = mat("Porcelain_" + main, main, rough=0.12, coat=1.0)
    sphere("bowl", por, (0, 0, -0.1), (0.95, 1.05, 0.7), coll=c, fn=lambda v: v if v.z < 0.6 else Vector((v.x, v.y, 0.6)))
    torus("seat", por, (0, 0, 0.35), R=0.82, r=0.13, coll=c); c.objects["seat"].scale = (1, 1.15, 1)
    cylinder("water", mat("Water", "#3fb4ff", rough=0.05, coat=1.0), (0, 0, 0.32), r=0.72, depth=0.03, coll=c); c.objects["water"].scale = (1, 1.15, 1)
    box("tank", por, (0, 0.95, 0.55), (1.5, 0.5, 1.1), bevel=0.12, coll=c)
    face(c, -0.95, 0.0, spacing=0.36, size=0.22, iris="#2e6bff", mouth_dz=-0.38, open_mouth=True)
    socket("top", (0, 0.95, 1.1), c); socket("face", (0, -1.12, 0.0), c)
    return c


def head_cat(main="#e8964a"):
    c = new_part("Head", "Cat")
    fur = mat("Fur_" + main, main, rough=0.8)
    sphere("skull", fur, (0, 0, 0), (1.1, 0.95, 0.9), coll=c)
    sphere("muzzle", mat("FurBelly", "#fff1e0", rough=0.8), (0, -0.75, -0.3), (0.5, 0.3, 0.32), coll=c)
    sphere("nose", mat("Nose", "#f08aa0", rough=0.3, coat=1.0), (0, -1.02, -0.15), (0.1, 0.07, 0.07), coll=c)
    for s in (-1, 1):
        cylinder(f"ear{s}", fur, (s * 0.6, 0.05, 0.85), r=0.32, r2=0.02, depth=0.6, rot=(0, R(s * 18), 0), segs=4, coll=c)
        for k in (-1, 1):
            cylinder(f"whisker{s}{k}", mat("Whisker", "#ffffff"), (s * 0.62, -0.88, -0.28 + k * 0.08), r=0.012, depth=0.4, rot=(0, R(90 + s * k * 8), R(s * 15)), coll=c)
    face(c, -0.78, 0.25, spacing=0.4, size=0.25, iris="#3fae3f", mouth_dz=-0.7, mouth_w=0.12)
    socket("top", (0, 0, 0.95), c); socket("face", (0, -1.0, 0.25), c)
    return c


def head_frog(main="#59b947"):
    c = new_part("Head", "Frog")
    sk = mat("Frog_" + main, main, rough=0.3, coat=0.8)
    sphere("skull", sk, (0, 0, 0), (1.2, 0.95, 0.75), coll=c)
    for s in (-1, 1):
        sphere(f"eyeBump{s}", sk, (s * 0.55, -0.25, 0.6), (0.42,) * 3, coll=c)
        cartoon_eye(f"eye{s}", (s * 0.55, -0.45, 0.7), 0.3, c, iris="#c99700", look=(s * 0.1, -1, 0.1))
    sphere("mouthLine", mat("Mouth", "#5a0f1e", rough=0.6), (0, -0.82, -0.12), (0.95, 0.12, 0.08), coll=c)
    sphere("tongue", mat("Tongue", "#ff6f91", rough=0.3, coat=0.8), (0.25, -0.95, -0.25), (0.18, 0.28, 0.07), rot=(R(-30), 0, 0), coll=c)
    socket("top", (0, 0, 0.8), c); socket("face", (0, -0.75, 0.7), c)
    return c


def head_duck(main="#f7d84a"):
    c = new_part("Head", "Duck")
    fe = mat("Duck_" + main, main, rough=0.55)
    sphere("skull", fe, (0, 0, 0), (0.95, 0.95, 0.95), coll=c)
    bill = mat("Bill", "#f39a2b", rough=0.4, coat=0.5)
    sphere("billTop", bill, (0, -1.0, -0.18), (0.55, 0.5, 0.14), coll=c)
    sphere("billLow", bill, (0, -0.92, -0.33), (0.45, 0.42, 0.1), coll=c)
    sphere("tuft", fe, (0, 0.1, 0.95), (0.12, 0.25, 0.3), rot=(R(-30), 0, 0), coll=c)
    for s in (-1, 1):
        cartoon_eye(f"eye{s}", (s * 0.4, -0.72, 0.3), 0.25, c, iris="#2b2b80")
    socket("top", (0, 0, 0.95), c); socket("face", (0, -0.95, 0.3), c)
    return c


def head_pigeon(main="#8a93a3"):
    c = new_part("Head", "Pigeon")
    fe = mat("Pigeon_" + main, main, rough=0.6)
    sphere("skull", fe, (0, 0, 0), (0.8, 0.9, 0.85), coll=c)
    cylinder("beak", mat("Beak", "#3b3b3b", rough=0.4), (0, -1.0, -0.05), r=0.15, r2=0.02, depth=0.4, rot=(R(90), 0, 0), coll=c)
    sphere("cere", mat("Cere", "#f1ece0", rough=0.6), (0, -0.82, 0.05), (0.14, 0.1, 0.08), coll=c)
    for s in (-1, 1):
        cartoon_eye(f"eye{s}", (s * 0.42, -0.5, 0.2), 0.22, c, iris="#ff6a00", look=(s * 0.6, -0.8, 0))
    socket("top", (0, 0, 0.85), c); socket("face", (0, -0.8, 0.2), c)
    return c


def head_potato(main="#b88a4a"):
    c = new_part("Head", "Potato")
    sk = mat("Potato_" + main, main, rough=0.85)
    def lumpy(v):
        k = 1 + 0.08 * math.sin(v.x * 6) * math.cos(v.z * 5)
        return Vector((v.x * 0.9 * k, v.y * 0.85 * k, v.z * 1.05 * k))
    sphere("skull", sk, (0, 0, 0), coll=c, fn=lumpy)
    sphere("nose", sk, (0, -0.9, 0.0), (0.18, 0.18, 0.22), coll=c)
    face(c, -0.72, 0.3, spacing=0.34, size=0.24, mouth_dz=-0.65, open_mouth=True)
    socket("top", (0, 0, 1.0), c); socket("face", (0, -0.95, 0.3), c)
    return c


def head_burger(main="#d9953e"):
    c = new_part("Head", "Burger")
    bun = mat("Bun_" + main, main, rough=0.5, coat=0.3)
    cylinder("bunBottom", bun, (0, 0, -0.55), r=0.95, depth=0.35, coll=c, bevel=0.1)
    cylinder("patty", mat("Patty", "#5b3416", rough=0.9), (0, 0, -0.25), r=1.03, depth=0.28, coll=c, bevel=0.08)
    cylinder("lettuce", mat("Lettuce", "#6cc24a", rough=0.5), (0, 0, -0.06), r=1.08, depth=0.08, coll=c,
             fn=lambda v: Vector((v.x, v.y, v.z + 0.05 * math.sin(math.atan2(v.y, v.x) * 10))))
    sphere("bunTop", bun, (0, 0, 0.0), (1.0, 1.0, 0.85), coll=c, fn=lambda v: v if v.z > 0 else Vector((v.x, v.y, v.z * 0.1)))
    for s in (-1, 1):
        cartoon_eye(f"eye{s}", (s * 0.34, -0.78, 0.38), 0.22, c)
    smile(c, (0, -0.83, -0.25), w=0.3, open_mouth=False)
    socket("top", (0, 0, 0.85), c); socket("face", (0, -0.95, 0.38), c)
    return c


def head_phone(main="#222831"):
    c = new_part("Head", "Phone")
    case = mat("Phone_" + main, main, rough=0.25, coat=1.0)
    box("case", case, (0, 0, 0.1), (1.2, 0.3, 2.1), bevel=0.2, coll=c)
    box("screen", mat("PhoneScreen", "#43c6ff", emit=1.8), (0, -0.15, 0.1), (1.0, 0.03, 1.8), bevel=0.14, coll=c)
    face_m = mat("TVFace", "#06283a", emit=0.6)
    for s in (-1, 1):
        sphere(f"pix_eye{s}", face_m, (s * 0.24, -0.18, 0.35), (0.1, 0.02, 0.14), coll=c)
    torus("pix_smile", face_m, (0, -0.18, 0.0), R=0.22, r=0.035, rot=(R(-90), 0, 0), arc=0.5, coll=c)
    socket("top", (0, 0, 1.15), c); socket("face", (0, -0.25, 0.35), c)
    return c


def head_capybara(main="#a87a4f"):
    c = new_part("Head", "Capybara")
    fur = mat("Capy_" + main, main, rough=0.85)
    box("skull", fur, (0, 0.1, 0.05), (1.3, 1.5, 1.2), bevel=0.45, coll=c)
    box("snout", mat("CapySnout", "#8c6440", rough=0.85), (0, -0.85, -0.15), (1.1, 0.6, 0.85), bevel=0.35, coll=c)
    for s in (-1, 1):
        sphere(f"ear{s}", mat("CapyEar", "#6b4b2e", rough=0.85), (s * 0.5, 0.45, 0.7), (0.17, 0.12, 0.13), coll=c)
        sphere(f"nostril{s}", mat("Nostril", "#2d1d10"), (s * 0.2, -1.15, 0.0), (0.07, 0.04, 0.05), coll=c)
        cartoon_eye(f"eye{s}", (s * 0.45, -0.45, 0.35), 0.17, c, lid=main, squash=0.7)
    socket("top", (0, 0.1, 0.65), c); socket("face", (0, -0.6, 0.35), c)
    return c


def head_penguin(main="#1f2430"):
    c = new_part("Head", "Penguin")
    sk = mat("Penguin_" + main, main, rough=0.4, coat=0.3)
    h = sphere("skull", sk, (0, 0, 0), (0.95, 0.9, 0.9), coll=c)
    sphere("facePatch", mat("PenguinBelly", "#f5f5f5", rough=0.5), (0, -0.42, 0.05), (0.72, 0.55, 0.62), coll=c)
    cylinder("beak", mat("Bill", "#f39a2b", rough=0.4, coat=0.5), (0, -0.95, -0.05), r=0.2, r2=0.02, depth=0.45, rot=(R(90), 0, 0), coll=c)
    for s in (-1, 1):
        cartoon_eye(f"eye{s}", (s * 0.34, -0.72, 0.3), 0.22, c, iris="#3a2a1a")
    socket("top", (0, 0, 0.9), c); socket("face", (0, -0.9, 0.3), c)
    return c


def head_hamster(main="#e3b37a"):
    c = new_part("Head", "Hamster")
    fur = mat("Hamster_" + main, main, rough=0.85)
    sphere("skull", fur, (0, 0, 0), (1.05, 0.95, 0.9), coll=c)
    for s in (-1, 1):
        sphere(f"cheek{s}", mat("HamsterBelly", "#fbe8cf", rough=0.85), (s * 0.62, -0.5, -0.25), (0.48, 0.42, 0.4), coll=c)
        sphere(f"ear{s}", mat("Paw", "#f0a7a0", rough=0.6), (s * 0.6, 0.1, 0.8), (0.25, 0.12, 0.25), coll=c)
        cartoon_eye(f"eye{s}", (s * 0.36, -0.76, 0.25), 0.2, c)
    sphere("nose", mat("Nose", "#f08aa0", rough=0.3, coat=1.0), (0, -0.95, -0.05), (0.09, 0.06, 0.07), coll=c)
    box("teeth", mat("Tooth", "#ffffff", rough=0.2, coat=1.0), (0, -0.92, -0.3), (0.2, 0.05, 0.16), bevel=0.03, coll=c)
    socket("top", (0, 0, 0.9), c); socket("face", (0, -0.95, 0.25), c)
    return c


def head_cactus(main="#4f9b4a"):
    c = new_part("Head", "Cactus")
    sk = mat("Cactus_" + main, main, rough=0.55)
    def ribbed(v):
        a = math.atan2(v.y, v.x)
        k = 1 + 0.07 * math.cos(a * 8)
        return Vector((v.x * 0.8 * k, v.y * 0.8 * k, v.z * 1.15))
    sphere("skull", sk, (0, 0, 0), coll=c, fn=ribbed)
    sphere("flower", mat("Flower", "#ff6fb1", rough=0.4), (0.15, 0, 1.15), (0.3, 0.3, 0.14), coll=c)
    sphere("flowerHeart", mat("FlowerHeart", "#ffe14a", rough=0.4), (0.15, 0, 1.25), (0.1, 0.1, 0.06), coll=c)
    face(c, -0.72, 0.15, spacing=0.3, size=0.22, mouth_dz=-0.45)
    socket("top", (0, 0, 1.2), c); socket("face", (0, -0.9, 0.15), c)
    return c


def head_robot(main="#9aa4ad"):
    c = new_part("Head", "Robot")
    m = mat("Robot_" + main, main, rough=0.25, metal=0.9)
    box("skull", m, (0, 0, 0), (1.6, 1.4, 1.35), bevel=0.25, coll=c)
    box("visor", mat("RobotVisor", "#0b0b10", rough=0.1, coat=1.0), (0, -0.69, 0.15), (1.3, 0.05, 0.55), bevel=0.15, coll=c)
    for s in (-1, 1):
        sphere(f"led{s}", mat("RobotEye", "#ff3b3b", emit=6.0), (s * 0.32, -0.72, 0.15), (0.16, 0.04, 0.16), coll=c)
        cylinder(f"bolt{s}", mat("RobotDark", "#4b525a", rough=0.3, metal=0.9), (s * 0.85, 0, 0), r=0.18, depth=0.15, rot=(0, R(90), 0), coll=c)
    box("grill", mat("RobotDark", "#4b525a", rough=0.3, metal=0.9), (0, -0.69, -0.35), (0.7, 0.05, 0.18), bevel=0.05, coll=c)
    cylinder("antenna", mat("RobotDark", "#4b525a", rough=0.3, metal=0.9), (0, 0, 0.95), r=0.04, depth=0.5, coll=c)
    sphere("antTip", mat("RobotEye", "#ff3b3b", emit=6.0), (0, 0, 1.25), (0.12,) * 3, coll=c)
    socket("top", (0, 0, 0.7), c); socket("face", (0, -0.75, 0.15), c)
    return c


def head_pizza(main="#f1c15a"):
    c = new_part("Head", "Pizza")
    cheese = mat("PizzaCheese_" + main, main, rough=0.4, coat=0.3)
    bm = bmesh.new()
    verts = [Vector((-0.9, 0, 0.9)), Vector((0.9, 0, 0.9)), Vector((0, 0, -1.0))]
    bot = [bm.verts.new(v + Vector((0, 0.13, 0))) for v in verts]
    top = [bm.verts.new(v + Vector((0, -0.13, 0))) for v in verts]
    bm.faces.new(top); bm.faces.new(list(reversed(bot)))
    for i in range(3):
        j = (i + 1) % 3
        bm.faces.new((bot[i], bot[j], top[j], top[i]))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bmesh.ops.bevel(bm, geom=list(bm.edges), offset=0.1, segments=3, affect="EDGES")
    _obj_from_bm("slice", bm, cheese, c)
    tube("crust", mat("Crust", "#c98a3a", rough=0.6), [(-1.0, 0, 0.95), (0, -0.02, 1.0), (1.0, 0, 0.95)], [0.2, 0.22, 0.2], coll=c)
    for i, (x, z) in enumerate(((-0.45, 0.55), (0.5, 0.6), (0.1, -0.55))):
        cylinder(f"pep{i}", mat("Pepperoni", "#b5302a", rough=0.5, coat=0.4), (x, -0.15, z), r=0.16, depth=0.05, rot=(R(90), 0, 0), coll=c)
    for s in (-1, 1):
        cartoon_eye(f"eye{s}", (s * 0.28, -0.2, 0.25), 0.2, c)
    smile(c, (0, -0.16, -0.15), w=0.16)
    socket("top", (0, 0, 1.2), c); socket("face", (0, -0.35, 0.25), c)
    return c


def head_egg(main="#fbf3e4"):
    c = new_part("Head", "Egg")
    sh = mat("Egg_" + main, main, rough=0.35, coat=0.5)
    sphere("shell", sh, (0, 0, 0.1), coll=c, fn=lambda v: Vector((v.x * 0.8 * (1 - 0.2 * v.z), v.y * 0.8 * (1 - 0.2 * v.z), v.z * 1.15)))
    for i, a in enumerate((0, 0.7, 1.4, 2.1, 2.8, 3.5)):
        cylinder(f"crack{i}", mat("Crack", "#6b5b4b"), (0.25 + 0.06 * (i % 2), -0.7, 0.85 - i * 0.12), r=0.015, depth=0.18, rot=(0, R(45 if i % 2 else -45), 0), coll=c)
    face(c, -0.7, 0.2, spacing=0.3, size=0.22, mouth_dz=-0.5, open_mouth=True, mouth_w=0.18)
    socket("top", (0, 0, 1.25), c); socket("face", (0, -0.85, 0.2), c)
    return c


def head_cone(main="#ff7a1a"):
    c = new_part("Head", "Cone")
    o = mat("Cone_" + main, main, rough=0.4, coat=0.4)
    w = mat("ConeStripe", "#ffffff", rough=0.4, coat=0.4)
    box("base", o, (0, 0, -0.95), (1.8, 1.8, 0.2), bevel=0.06, coll=c)
    cylinder("cone", o, (0, 0, 0.15), r=0.8, r2=0.12, depth=2.0, coll=c)
    for z, rr in ((-0.25, 0.64), (0.4, 0.43)):
        cylinder(f"band{z}", w, (0, 0, z), r=rr + 0.02, r2=rr - 0.05, depth=0.3, coll=c)
    for s in (-1, 1):
        cartoon_eye(f"eye{s}", (s * 0.3, -0.62, -0.5), 0.22, c)
    smile(c, (0, -0.73, -0.78), w=0.15)
    socket("top", (0, 0, 1.15), c); socket("face", (0, -0.8, -0.5), c)
    return c


# =============================================================== ACCESSOIRES (suite)
def acc_sword():
    c = new_part("Accessory", "Sword")
    steel = mat("Steel", "#dfe6ea", rough=0.12, metal=1.0)
    gold = mat("Gold", "#f2bd2c", rough=0.18, metal=1.0)
    cylinder("grip", mat("Grip", "#5a3e1b", rough=0.7), (0, 0, 0), r=0.08, depth=0.5, coll=c)
    sphere("pommel", gold, (0, 0, -0.3), (0.12,) * 3, coll=c)
    box("guard", gold, (0, 0, 0.3), (0.75, 0.16, 0.12), bevel=0.05, coll=c)
    box("blade", steel, (0, 0, 1.45), (0.2, 0.05, 2.2), bevel=0.02, coll=c,
        fn=lambda v: Vector((v.x * (1 - max(0, v.z - 0.8) / 0.3 if v.z > 0.8 else v.x), v.y, v.z)) if False else Vector((v.x * (0.15 if v.z > 1.05 else 1), v.y, v.z)))
    cylinder("tip", steel, (0, 0, 2.7), r=0.1, r2=0.0, depth=0.3, segs=4, coll=c, fn=lambda v: Vector((v.x, v.y * 0.25, v.z)))
    return c


def acc_headphones():
    c = new_part("Accessory", "Headphones")
    band = mat("HPBand", "#e03b3b", rough=0.35, coat=0.6)
    cup = mat("HPCup", "#1e1e1e", rough=0.3)
    torus("band", band, (0, 0, -0.35), R=0.95, r=0.08, rot=(R(90), 0, 0), arc=0.5, coll=c)
    for s in (-1, 1):
        cylinder(f"cup{s}", cup, (s * 0.98, 0, -0.45), r=0.32, depth=0.25, rot=(0, R(90), 0), coll=c, bevel=0.06)
        cylinder(f"ring{s}", band, (s * 1.12, 0, -0.45), r=0.2, depth=0.05, rot=(0, R(90), 0), coll=c)
    return c


def acc_cap():
    c = new_part("Accessory", "Cap")
    m = mat("CapColor", "#2f6fe0", rough=0.7)
    sphere("dome", m, (0, 0, -0.35), (0.78, 0.78, 0.5), coll=c, fn=lambda v: v if v.z > 0 else Vector((v.x, v.y, 0)))
    box("brim", m, (0, -0.85, -0.32), (1.1, 0.75, 0.05), bevel=0.03, coll=c, fn=lambda v: Vector((v.x * (1 - 0.3 * max(0, -v.y) / 0.38), v.y, v.z)))
    sphere("button", mat("CapBtn", "#ffffff"), (0, 0, 0.16), (0.07,) * 3, coll=c)
    box("logo", mat("CapLogo", "#ffe14a", rough=0.5), (0, -0.7, -0.15), (0.3, 0.04, 0.2), bevel=0.04, coll=c, rot=(R(-35), 0, 0))
    return c


def acc_cape():
    c = new_part("Accessory", "Cape")
    red = mat("CapeRed", "#c0392b", rough=0.6, sss=0.1)
    bm = bmesh.new()
    rows = []
    for j in range(9):
        z = -j * 0.32
        row = []
        for i in range(9):
            u = (i / 8 - 0.5)
            w = 0.7 + j * 0.08
            x = u * 2 * w
            y = 0.05 + 0.06 * j + 0.08 * math.sin(u * 9 + j * 0.8)
            row.append(bm.verts.new((x, y, z)))
        rows.append(row)
    for a, b in zip(rows, rows[1:]):
        for i in range(8):
            bm.faces.new((a[i], a[i + 1], b[i + 1], b[i]))
    bmesh.ops.solidify(bm, geom=list(bm.faces), thickness=0.05)
    ob = _obj_from_bm("cloth", bm, red, c)
    subsurf(ob, 1)
    ob.location = (0, 0.1, 0.4)
    torus("collar", mat("Gold", "#f2bd2c", rough=0.18, metal=1.0), (0, -0.1, 0.45), R=0.55, r=0.05, arc=0.5, rot=(0, 0, R(0)), coll=c)
    return c


def acc_halo():
    c = new_part("Accessory", "Halo")
    torus("halo", mat("HaloGlow", "#fff3a0", emit=6.0), (0, 0, 0.55), R=0.65, r=0.08, coll=c)
    return c


def acc_antenna():
    c = new_part("Accessory", "Antenna")
    for s in (-1, 1):
        tube(f"stalk{s}", mat("Stalk", "#2b2b2b", rough=0.4), [(s * 0.25, 0, 0), (s * 0.45, 0, 0.5), (s * 0.55, -0.1, 0.95)], [0.04, 0.035, 0.03], coll=c)
        sphere(f"bulb{s}", mat("Bulb", "#2fe6a8", emit=5.0), (s * 0.55, -0.12, 1.02), (0.13,) * 3, coll=c)
    return c


BODIES = {"Shark": body_shark, "Banana": body_banana, "Toilet": body_toilet, "Crocodile": body_crocodile, "Human": body_human, "Cat": body_cat,
          "Frog": body_frog, "Capybara": body_capybara, "Pigeon": body_pigeon, "Potato": body_potato, "Burger": body_burger, "Phone": body_phone,
          "Duck": body_duck, "Penguin": body_penguin, "Sock": body_sock, "Cactus": body_cactus, "Robot": body_robot, "Hamster": body_hamster,
          "Pizza": body_pizza, "Fridge": body_fridge}
HEADS = {"Shark": head_shark, "TV": head_tv, "Banana": head_banana, "Crocodile": head_crocodile, "Toilet": head_toilet, "Cat": head_cat,
         "Frog": head_frog, "Duck": head_duck, "Pigeon": head_pigeon, "Potato": head_potato, "Burger": head_burger, "Phone": head_phone,
         "Capybara": head_capybara, "Penguin": head_penguin, "Hamster": head_hamster, "Cactus": head_cactus, "Robot": head_robot,
         "Pizza": head_pizza, "Egg": head_egg, "Cone": head_cone}
ACCESSORIES = {"Crown": ("top", acc_crown), "Sunglasses": ("face", acc_sunglasses), "Wings": ("back", acc_wings), "Rocket": ("back", acc_rocket),
               "Sword": ("hand", acc_sword), "Headphones": ("top", acc_headphones), "Cap": ("top", acc_cap), "Cape": ("back", acc_cape),
               "Halo": ("top", acc_halo), "Antenna": ("top", acc_antenna)}


def assemble(body, head, acc=None, head_scale=1.0):
    bc = BODIES[body]()
    hc = HEADS[head]()
    head_scale = head_scale * bc.get("head_scale", 1.0)
    neck = bc.objects["SOCKET_neck"].location.copy()
    for ob in hc.objects:
        ob.location = ob.location * head_scale + neck
        ob.scale = ob.scale * head_scale
    if acc:
        where, fn = ACCESSORIES[acc]
        ac = fn()
        if where in ("top", "face"):
            p = hc.objects["SOCKET_" + where].location.copy()
            k = head_scale
        else:
            p = bc.objects["SOCKET_" + where].location.copy()
            k = 1.0
        for ob in ac.objects:
            ob.location = ob.location * k + p
            ob.scale = ob.scale * k
    return bc, hc
