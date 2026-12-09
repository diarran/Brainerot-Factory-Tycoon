"""Pièces des Brainrots (Monde 1 - Internet Dimension), modélisées par script.
Chaque fonction construit une pièce dans sa propre collection et renvoie la collection.
Têtes : construites autour de leur centre (0,0,0), avant vers -Y, rayon ~1.1.
Corps : posés au sol (z=0). SOCKET_neck = où va le centre de la tête.
"""
import math
from mathutils import Vector
from brainrot_lib import *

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
            L = 1.5 - i * 0.18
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


BODIES = {"Shark": body_shark, "Banana": body_banana, "Toilet": body_toilet, "Crocodile": body_crocodile}
HEADS = {"Shark": head_shark, "TV": head_tv, "Banana": head_banana, "Crocodile": head_crocodile}
ACCESSORIES = {"Crown": ("top", acc_crown), "Sunglasses": ("face", acc_sunglasses), "Wings": ("back", acc_wings), "Rocket": ("back", acc_rocket)}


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
