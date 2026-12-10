"""Les machines de l'usine (Monde 1 : Internet Dimension), modélisées par script.

Chaque fonction construit une machine dans sa Collection, centrée sur l'origine,
posée au sol (z = 0), avant vers -Y. Tailles en studs.
Les noms des objets portent le rôle utile au jeu : OUT_ (sortie), IN_ (entrée),
SCREEN_ (écran animable), GLOW_ (pièce lumineuse animable).
"""
import math
from world_lib import (M, NEON, METAL, GLASS, PAL, screen_mat, new_asset, sphere, box, cylinder, torus, tube,
                       prism, rounded_rect_pts, text3d, chevrons, rivets, hazard_band, pipe, cable, heart_pts, star_pts,
                       cartoon_eye, rng, subsurf)
from mathutils import Vector


# ------------------------------------------------------------------ pièces communes
def plinth(c, w, d, h=0.8, color="steel_dk", trim="yellow", feet=True):
    box("Base", M(color, rough=0.45), (0, 0, h / 2), (w, d, h), bevel=0.18, coll=c)
    box("BaseTrim", M(trim), (0, 0, h * 0.55), (w + 0.12, d + 0.12, 0.22), bevel=0.06, coll=c)
    box("BaseTop", M("#d9d6f2", rough=0.5), (0, 0, h + 0.02), (w - 0.5, d - 0.5, 0.1), bevel=0.04, coll=c)
    if feet:
        for sx in (-1, 1):
            for sy in (-1, 1):
                cylinder(f"Foot{sx}{sy}", M("ink"), (sx * (w / 2 - 0.5), sy * (d / 2 - 0.5), 0.12), r=0.45, depth=0.25, bevel=0.05, coll=c)
    return h + 0.1


def brain(name, loc, s, c, color="#ff8fc8"):
    """Cerveau cartoon (deux hémisphères bosselés)."""
    m = M(color, rough=0.45, coat=0.6, sss=0.2)

    def bump(v):
        th = math.atan2(v.y, v.x)
        ph = math.acos(max(-1, min(1, v.z)))
        k = 1 + 0.07 * math.sin(9 * th + 3 * math.sin(4 * ph)) * math.sin(7 * ph)
        if v.z < -0.3:
            k *= 0.92
        return v * k
    out = []
    for side in (-1, 1):
        out.append(sphere(f"{name}_half{side}", m, (loc[0] + side * 0.52 * s, loc[1], loc[2]), (0.56 * s, 0.95 * s, 0.7 * s), segs=40, rings=24, coll=c, fn=bump, lod=False))
    return out


def dial(name, loc, r, c, face="white", needle="red", rot=(math.radians(90), 0, 0)):
    cylinder(name + "_rim", METAL(), loc, r=r, depth=0.16, rot=rot, bevel=0.04, coll=c)
    cylinder(name + "_face", M(face), (loc[0], loc[1] - 0.06, loc[2]), r=r * 0.82, depth=0.1, rot=rot, coll=c)
    box(name + "_needle", M(needle), (loc[0] + r * 0.25, loc[1] - 0.13, loc[2] + r * 0.2), (r * 0.7, 0.04, 0.07), rot=(0, math.radians(-35), 0), bevel=0, coll=c)


def push_button(name, loc, r, color, c, face_y=-1):
    cylinder(name + "_ring", M("ink"), loc, r=r * 1.25, depth=0.16, rot=(math.radians(90), 0, 0), bevel=0.04, coll=c)
    sphere(name + "_cap", M(color, coat=1.0, rough=0.2), (loc[0], loc[1] + face_y * 0.1, loc[2]), (r, r * 0.6, r), coll=c)


def vent(name, loc, w, h, c, n=4, axis="Y"):
    for i in range(n):
        z = loc[2] - h / 2 + (i + 0.5) * h / n
        size = (w, 0.12, h / n * 0.45) if axis == "Y" else (0.12, w, h / n * 0.45)
        box(f"{name}_slat{i}", M("ink"), (loc[0], loc[1], z), size, bevel=0.04, coll=c)


def warning_light(name, loc, c, color="red"):
    cylinder(name + "_base", M("ink"), loc, r=0.35, depth=0.25, bevel=0.05, coll=c)
    sphere("GLOW_" + name, NEON(color, 6), (loc[0], loc[1], loc[2] + 0.35), (0.3, 0.3, 0.38), coll=c)


def screen(name, loc, w, h, c, kind="code", glow="cyan", base="#0b1640", frame="ink", rot=(0, 0, 0), depth=0.3):
    """Écran encadré, face vers -Y (dans son repère)."""
    fr = prism(name + "_frame", M(frame, rough=0.4), rounded_rect_pts(w + 0.5, h + 0.5, 0.3), depth, loc=loc, rot=rot, bevel=0.06, coll=c)
    off = Vector((0, -depth / 2 - 0.01, 0))
    off.rotate(fr.rotation_euler)
    sc = prism("SCREEN_" + name, screen_mat(name, kind, base, PAL.get(glow, glow)), rounded_rect_pts(w, h, 0.2), 0.04,
               loc=Vector(loc) + off, rot=rot, coll=c)
    return fr, sc


def smiley_face(name, loc, s, c, color="cyan", rot=(0, 0, 0)):
    """Visage :) en néon posé sur un écran (yeux + sourire), face -Y."""
    m = NEON(color, 6)
    R = Vector(loc)
    for sx in (-1, 1):
        sphere(f"{name}_eye{sx}", m, R + Vector((sx * 0.35 * s, -0.02, 0.22 * s)), (0.1 * s, 0.05, 0.16 * s), segs=12, rings=8, coll=c)
    t = torus(f"{name}_smile", m, R + Vector((0, -0.02, 0.05 * s)), R=0.42 * s, r=0.05 * s, rot=(math.radians(90), 0, math.radians(0)), coll=c, segs=24, arc=0.5)
    t.rotation_euler = (math.radians(90), math.radians(180), 0)


# ------------------------------------------------------------------ 1. Générateur
def generator():
    c = new_asset("Machine", "Generator")
    z = plinth(c, 8, 8)
    body = box("Body", M("purple"), (0, 0, z + 2.4), (6, 6, 4.8), bevel=0.6, coll=c)
    box("BodyBand", M("violet"), (0, 0, z + 4.5), (6.1, 6.1, 0.45), bevel=0.15, coll=c)
    box("BodyBandLow", M("pink"), (0, 0, z + 0.45), (6.15, 6.15, 0.35), bevel=0.12, coll=c)
    # façade : écran souriant + boutons + cadrans
    screen("GenScreen", (0, -3.05, z + 2.9), 3.2, 1.9, c, kind="grid", glow="cyan", base="#071a3d")
    smiley_face("GenFace", (0, -3.25, z + 2.85), 1.5, c)
    push_button("BtnRed", (-1.6, -3.05, z + 1.1), 0.38, "red", c)
    push_button("BtnGreen", (-0.55, -3.05, z + 1.1), 0.38, "lime", c)
    dial("Dial", (1.3, -3.05, z + 1.15), 0.6, c)
    rivets("Front", METAL("#c9cde6"), (0, -3.02, z + 2.4), 5.6, 4.4, c, r=0.12)
    # côtés : aérations
    vent("VentL", (-3.03, 0, z + 2.2), 3.2, 2.0, c, axis="X")
    # dôme de verre + cerveau
    cylinder("DomeRing", METAL("#c9cde6"), (0, 0, z + 4.95), r=2.6, depth=0.5, bevel=0.15, coll=c)
    torus("DomeGlow", NEON("pink", 5), (0, 0, z + 5.2), R=2.55, r=0.09, coll=c)
    sphere("Dome", GLASS(), (0, 0, z + 5.2), (2.4, 2.4, 2.4), segs=48, rings=24, coll=c,
           fn=lambda v: v if v.z > 0 else Vector((v.x, v.y, 0)))
    brain("Brain", (0, 0, z + 6.25), 1.35, c)
    cylinder("BrainStand", METAL(), (0, 0, z + 5.6), r=0.25, depth=0.8, coll=c)
    # antenne
    cylinder("Antenna", METAL(), (2.0, 2.0, z + 6.4), r=0.1, depth=3.0, coll=c)
    sphere("GLOW_AntennaBall", NEON("lime", 6), (2.0, 2.0, z + 8.0), (0.32, 0.32, 0.32), coll=c)
    torus("AntennaRing", NEON("cyan", 4), (2.0, 2.0, z + 7.3), R=0.4, r=0.05, coll=c)
    # tuyaux latéraux
    pipe("PipeA", M("cyan_dk"), [(-3.0, 1.8, z + 4.0), (-3.6, 1.8, z + 4.0), (-3.6, 1.8, z + 0.3)], r=0.28, coll=c)
    pipe("PipeB", M("pink"), [(-3.0, -1.0, z + 3.6), (-3.9, -1.0, z + 3.6), (-3.9, -1.0, z + 0.3)], r=0.22, coll=c)
    # goulotte de sortie (+X) vers le convoyeur
    prism("OUT_Chute", M("yellow"), [(-1.1, 0.0), (1.1, 0.0), (1.4, 1.3), (-1.4, 1.3)], 2.0, loc=(3.6, 0, z + 1.4),
          rot=(0, math.radians(90), math.radians(90)), bevel=0.08, coll=c)
    box("ChuteGlow", NEON("cyan", 5), (4.45, 0, z + 1.35), (0.12, 2.6, 0.12), bevel=0, coll=c)
    warning_light("GenLight", (-2.2, 2.2, z + 4.75), c, "orange")
    return c


# ------------------------------------------------------------------ 2. Convoyeur (segment droit de 8 studs, sens +X)
def conveyor(length=8.0):
    c = new_asset("Machine", "Conveyor")
    W, H = 3.2, 2.2
    box("Belt", M("ink", rough=0.7), (0, 0, H - 0.15), (length, W - 0.5, 0.3), bevel=0.08, coll=c)
    for i, x in enumerate([-length / 2 + 1.33 * k + 0.66 for k in range(6)]):
        chevrons(f"Arrow{i}", NEON("cyan", 4), (x, 0, H + 0.02), n=1, size=0.9, coll=c)
    for side in (-1, 1):
        box(f"Rail{side}", M("steel", metal=0.6, rough=0.35), (0, side * (W / 2 - 0.15), H), (length, 0.35, 0.7), bevel=0.1, coll=c)
        box(f"RailStripe{side}", M("yellow"), (0, side * (W / 2 - 0.15), H + 0.38), (length, 0.37, 0.08), bevel=0.02, coll=c)
        box(f"RailGlow{side}", NEON("pink", 4), (0, side * (W / 2 + 0.04), H - 0.05), (length - 0.4, 0.05, 0.1), bevel=0, coll=c)
    for x in (-length / 2 + 0.3, length / 2 - 0.3):
        cylinder(f"Roller{x:+.0f}", METAL("#c9cde6"), (x, 0, H - 0.15), r=0.35, depth=W - 0.4, rot=(math.radians(90), 0, 0), coll=c)
    for x in (-length / 2 + 1.0, length / 2 - 1.0):
        for side in (-1, 1):
            box(f"Leg{x:+.0f}{side}", M("steel_dk"), (x, side * (W / 2 - 0.35), (H - 0.3) / 2), (0.35, 0.35, H - 0.3), bevel=0.06, coll=c)
            cylinder(f"LegFoot{x:+.0f}{side}", M("ink"), (x, side * (W / 2 - 0.35), 0.08), r=0.35, depth=0.16, coll=c)
        box(f"Brace{x:+.0f}", M("steel_dk"), (x, 0, 0.7), (0.22, W - 0.7, 0.22), bevel=0.04, coll=c)
    return c


# ------------------------------------------------------------------ 3. Fusionneur
def fusioner():
    c = new_asset("Machine", "Fuser")
    z = plinth(c, 9, 8, color="navy", trim="pink")
    cylinder("Pedestal", M("steel_dk"), (0, 0, z + 0.6), r=3.2, depth=1.2, segs=8, bevel=0.15, coll=c)
    sphere("Chamber", M("violet"), (0, 0, z + 3.6), (2.8, 2.8, 2.6), segs=48, rings=24, coll=c)
    torus("ChamberBelt", METAL("#c9cde6"), (0, 0, z + 3.6), R=2.8, r=0.22, coll=c)
    # hublot avec tourbillon
    cylinder("PortRim", METAL("#c9cde6"), (0, -2.55, z + 3.6), r=1.55, depth=0.4, rot=(math.radians(90), 0, 0), bevel=0.1, coll=c)
    cylinder("SCREEN_Vortex", screen_mat("Vortex", "wave", "#2b0b4f", "#ff3fb4", 4.5, 1.4), (0, -2.72, z + 3.6), r=1.3, depth=0.1,
             rot=(math.radians(90), 0, 0), coll=c)
    for i, (col, R) in enumerate((("cyan", 1.0), ("pink_lt", 0.65), ("white", 0.3))):
        torus(f"GLOW_Swirl{i}", NEON(col, 6), (0, -2.8, z + 3.6), R=R, r=0.06, rot=(math.radians(90), 0, 0), coll=c, arc=0.75)
    sphere("PortGlass", GLASS(), (0, -2.75, z + 3.6), (1.32, 0.25, 1.32), coll=c)
    # deux entonnoirs d'entrée (gauche / droite)
    for side in (-1, 1):
        x = side * 3.4
        cylinder(f"IN_Funnel{side}", M("cyan_dk"), (x, 0, z + 6.6), r=1.5, r2=0.5, depth=1.8, rot=(math.pi, 0, 0), bevel=0.06, coll=c, segs=32)
        torus(f"FunnelLip{side}", NEON("cyan", 4), (x, 0, z + 7.5), R=1.5, r=0.1, coll=c)
        pipe(f"FunnelPipe{side}", M("cyan_dk"), [(x, 0, z + 5.7), (x, 0, z + 4.6), (side * 2.3, 0, z + 4.2)], r=0.45, coll=c)
        cylinder(f"FunnelLeg{side}", M("steel_dk"), (x, 1.2, z + 2.6), r=0.18, depth=5.0, coll=c)
    # bobines tesla sur le dessus
    cylinder("CoilBase", M("ink"), (0, 0, z + 6.25), r=0.6, depth=0.4, coll=c)
    for k in range(5):
        torus(f"Coil{k}", METAL("orange", 0.3), (0, 0, z + 6.55 + 0.25 * k), R=0.45 - 0.04 * k, r=0.08, coll=c)
    sphere("GLOW_CoilBall", NEON("pink", 7), (0, 0, z + 8.0), (0.55, 0.55, 0.55), coll=c)
    # symbole fusion (deux anneaux entrelacés) sur la base
    for sx in (-1, 1):
        torus(f"FusionSign{sx}", NEON("lime", 5), (sx * 0.35, -3.25, z + 0.6), R=0.45, r=0.07, rot=(math.radians(90), 0, 0), coll=c)
    box("OUT_Port", M("yellow"), (0, 3.2, z + 1.6), (1.8, 1.4, 1.4), bevel=0.2, coll=c)
    warning_light("FuseLight", (2.6, 2.6, z + 0.2), c, "pink")
    return c


# ------------------------------------------------------------------ 4. Stockage
def storage():
    c = new_asset("Machine", "Storage")
    z = plinth(c, 12, 8, color="steel_dk", trim="cyan")
    box("Vault", M("blue"), (0, 0.4, z + 3.0), (6.0, 5.5, 6.0), bevel=0.7, coll=c)
    box("VaultTop", M("cyan"), (0, 0.4, z + 6.1), (5.2, 4.7, 0.4), bevel=0.15, coll=c)
    # porte de coffre ronde
    cylinder("DoorRim", METAL("#c9cde6"), (0, -2.45, z + 3.0), r=2.3, depth=0.5, rot=(math.radians(90), 0, 0), bevel=0.15, coll=c, segs=48)
    cylinder("Door", M("steel", metal=0.7, rough=0.3), (0, -2.75, z + 3.0), r=1.95, depth=0.35, rot=(math.radians(90), 0, 0), bevel=0.1, coll=c, segs=48)
    for k in range(8):
        a = 2 * math.pi * k / 8
        sphere(f"Bolt{k}", METAL("#e6e8f5"), (1.7 * math.cos(a), -2.95, z + 3.0 + 1.7 * math.sin(a)), (0.13, 0.1, 0.13), segs=10, rings=6, coll=c)
    cylinder("Hub", M("yellow", metal=0.6), (0, -3.05, z + 3.0), r=0.45, depth=0.3, rot=(math.radians(90), 0, 0), bevel=0.06, coll=c)
    for k in range(3):
        a = 2 * math.pi * k / 3 + 0.3
        box(f"Spoke{k}", M("yellow", metal=0.6), (0.65 * math.cos(a), -3.15, z + 3.0 + 0.65 * math.sin(a)), (1.3, 0.12, 0.16), rot=(0, -a, 0), bevel=0.04, coll=c)
        sphere(f"SpokeKnob{k}", M("red"), (1.3 * math.cos(a), -3.15, z + 3.0 + 1.3 * math.sin(a)), (0.18, 0.18, 0.18), coll=c)
    # compteur au-dessus de la porte
    screen("StoreCount", (0, -2.0, z + 5.6), 2.6, 0.7, c, kind="code", glow="lime", base="#06260e")
    # étagères à capsules sur les côtés
    R = rng(4)
    cols = ["pink", "lime", "yellow", "cyan", "orange", "violet"]
    for side in (-1, 1):
        x0 = side * 4.6
        box(f"Shelf{side}", M("navy"), (x0, 0.4, z + 3.0), (2.6, 4.6, 6.0), bevel=0.25, coll=c)
        for row in range(3):
            zz = z + 1.1 + row * 1.9
            box(f"ShelfLip{side}{row}", M("yellow"), (x0, -1.95, zz - 0.72), (2.5, 0.25, 0.14), bevel=0.04, coll=c)
            for k in range(2):
                xx = x0 + (k - 0.5) * 1.15
                col = cols[R.randrange(len(cols))]
                cylinder(f"Pod{side}{row}{k}", GLASS("#d9fbff", 0.2), (xx, -1.6, zz), r=0.48, depth=1.3, coll=c, segs=24)
                for cap_z in (zz - 0.68, zz + 0.68):
                    cylinder(f"PodCap{side}{row}{k}{cap_z:.0f}", METAL("#c9cde6"), (xx, -1.6, cap_z), r=0.5, depth=0.12, bevel=0.03, coll=c)
                sphere(f"Blob{side}{row}{k}", M(col, coat=0.8), (xx, -1.6, zz - 0.2), (0.34, 0.34, 0.36), coll=c)
                for ex in (-1, 1):
                    sphere(f"BlobEye{side}{row}{k}{ex}", M("white", coat=1, rough=0.1), (xx + ex * 0.12, -1.9, zz - 0.08), (0.09, 0.05, 0.1), segs=10, rings=6, coll=c)
                    sphere(f"BlobPupil{side}{row}{k}{ex}", M("ink"), (xx + ex * 0.12, -1.95, zz - 0.1), (0.045, 0.03, 0.05), segs=8, rings=6, coll=c)
    box("IN_Hatch", M("yellow"), (0, 3.2, z + 1.4), (2.0, 0.6, 1.6), bevel=0.2, coll=c)
    warning_light("StoreLight", (0, 0.4, z + 6.3), c, "lime")
    return c


# ------------------------------------------------------------------ 5. Chambre de mutation
def mutation_chamber():
    c = new_asset("Machine", "MutationChamber")
    z = plinth(c, 9, 9, color="ink", trim="lime")
    cylinder("BaseCap", M("steel_dk"), (0, 0, z + 0.7), r=2.9, depth=1.4, bevel=0.2, coll=c, segs=48)
    hazard_band("BaseHz", (0, 0, z + 0.7), 2.92, 0.6, c, n=24)
    cylinder("Tube", GLASS("#c8ffd0", 0.2), (0, 0, z + 4.6), r=2.3, depth=6.4, coll=c, segs=48)
    cylinder("GLOW_Liquid", M("#5dff3a", emit=2.5, alpha=0.75, rough=0.1), (0, 0, z + 3.9), r=2.1, depth=4.9, coll=c, segs=48)
    R = rng(7)
    for i in range(22):
        a, r = R.uniform(0, 6.28), R.uniform(0.2, 1.8)
        s = R.uniform(0.1, 0.28)
        sphere(f"Bubble{i}", M("#d8ffcf", emit=1.5, rough=0.05), (r * math.cos(a), r * math.sin(a), z + R.uniform(1.8, 6.2)), (s, s, s), segs=12, rings=8, coll=c)
    # créature en mutation (silhouette) dans le tube
    sphere("Specimen", M("#2b6e2b", rough=0.6), (0, 0, z + 4.4), (0.9, 0.8, 1.2), coll=c)
    for ex in (-1, 1):
        sphere(f"SpecimenEye{ex}", NEON("yellow", 4), (ex * 0.3, -0.72, z + 4.75), (0.18, 0.1, 0.22), coll=c)
    for zz in (z + 2.2, z + 7.4):
        torus(f"TubeRing{zz:.0f}", METAL("#c9cde6"), (0, 0, zz), R=2.35, r=0.18, coll=c)
    cylinder("Cap", M("steel_dk"), (0, 0, z + 8.1), r=2.7, depth=1.2, bevel=0.25, coll=c, segs=48)
    hazard_band("CapHz", (0, 0, z + 8.1), 2.72, 0.4, c, n=24)
    cylinder("CapTop", M("lime"), (0, 0, z + 8.8), r=1.6, depth=0.3, bevel=0.1, coll=c)
    warning_light("MutLight", (0, 0, z + 8.95), c, "red")
    # réservoirs latéraux + tuyaux
    for side in (-1, 1):
        x = side * 3.5
        cylinder(f"Tank{side}", M("violet"), (x, 1.8, z + 1.9), r=0.9, depth=3.6, bevel=0.3, coll=c)
        cylinder(f"TankWin{side}", M("#5dff3a", emit=2.5), (x, 0.92, z + 2.0), r=0.3, depth=1.8, coll=c)
        pipe(f"TankPipe{side}", M("lime", rough=0.3), [(x, 1.8, z + 3.7), (x, 1.8, z + 6.4), (side * 2.4, 1.0, z + 6.4)], r=0.25, coll=c)
    # plaque radioactive en façade
    cylinder("RadPlate", M("yellow"), (0, -2.95, z + 0.75), r=0.55, depth=0.08, rot=(math.radians(90), 0, 0), coll=c)
    for k in range(3):
        a = math.radians(90 + 120 * k)
        pts = [(0, 0)] + [(0.48 * math.cos(a + t), 0.48 * math.sin(a + t)) for t in [math.radians(-30 + 6 * j) for j in range(11)]]
        prism(f"RadBlade{k}", M("ink"), pts, 0.05, loc=(0, -3.0, z + 0.75), coll=c)
    screen("MutScreen", (3.1, -2.6, z + 2.2), 1.6, 1.1, c, kind="glitch", glow="lime", base="#0c2a10", rot=(0, 0, math.radians(-30)))
    box("MutConsole", M("navy"), (3.3, -2.3, z + 0.9), (2.0, 1.4, 1.6), bevel=0.2, rot=(0, 0, math.radians(-30)), coll=c)
    return c


# ------------------------------------------------------------------ 6. Réacteur
def reactor():
    c = new_asset("Machine", "Reactor")
    z = plinth(c, 10, 10, color="navy", trim="orange")
    cylinder("Pedestal", M("steel_dk"), (0, 0, z + 0.8), r=3.6, r2=2.8, depth=1.6, segs=12, bevel=0.15, coll=c)
    cylinder("PedTop", M("orange"), (0, 0, z + 1.7), r=2.4, depth=0.3, bevel=0.08, coll=c)
    sphere("GLOW_Core", NEON("#ffb020", 9), (0, 0, z + 5.0), (1.5, 1.5, 1.5), coll=c)
    sphere("CoreHalo", M("#ffd27a", emit=1.2, alpha=0.3, rough=0.1), (0, 0, z + 5.0), (2.0, 2.0, 2.0), coll=c)
    for i, (rx, ry, col) in enumerate(((70, 0, "cyan"), (-35, 60, "pink"), (-35, -60, "lime"))):
        torus(f"Ring{i}", METAL("#c9cde6"), (0, 0, z + 5.0), R=2.9 + 0.25 * i, r=0.2, rot=(math.radians(rx), 0, math.radians(ry)), coll=c, segs=64)
        torus(f"GLOW_RingLight{i}", NEON(col, 5), (0, 0, z + 5.0), R=2.9 + 0.25 * i, r=0.08, rot=(math.radians(rx), math.radians(3), math.radians(ry)), coll=c, segs=64)
    # cage de confinement
    for k in range(8):
        a = 2 * math.pi * k / 8
        cylinder(f"Bar{k}", METAL(), (3.9 * math.cos(a), 3.9 * math.sin(a), z + 4.2), r=0.14, depth=6.0, coll=c)
    torus("CageTop", M("orange"), (0, 0, z + 7.2), R=3.9, r=0.22, coll=c)
    torus("CageMid", M("steel_dk"), (0, 0, z + 1.9), R=3.9, r=0.22, coll=c)
    # tours de refroidissement
    for side in (-1, 1):
        x = side * 4.3
        cylinder(f"Tower{side}", M("white"), (x, 3.3, z + 2.2), r=1.1, r2=0.75, depth=4.4, coll=c, segs=32,
                 fn=lambda v: Vector((v.x * (1 - 0.25 * math.sin(math.pi * (v.z / 4.4 + 0.5))), v.y * (1 - 0.25 * math.sin(math.pi * (v.z / 4.4 + 0.5))), v.z)))
        torus(f"TowerStripe{side}", M("red"), (x, 3.3, z + 3.6), R=0.82, r=0.12, coll=c)
        sphere(f"Steam{side}", M("#ffffff", rough=0.9), (x, 3.3, z + 5.0), (0.9, 0.9, 0.6), coll=c)
        sphere(f"Steam2{side}", M("#ffffff", rough=0.9), (x + 0.4 * side, 3.5, z + 5.7), (0.6, 0.6, 0.45), coll=c)
    # panneau de contrôle
    box("Panel", M("purple"), (0, -4.3, z + 0.9), (3.4, 0.9, 1.8), bevel=0.2, coll=c)
    screen("ReactorScreen", (0, -4.78, z + 1.15), 2.4, 0.9, c, kind="code", glow="orange", base="#2a1200")
    for i, col in enumerate(("lime", "yellow", "red")):
        sphere(f"Led{i}", NEON(col, 5), (-0.8 + 0.8 * i, -4.6, z + 1.95), (0.15, 0.15, 0.15), coll=c)
    return c


# ------------------------------------------------------------------ 7. Laboratoire
def laboratory():
    c = new_asset("Machine", "Laboratory")
    z = plinth(c, 12, 8, color="steel_dk", trim="violet")
    # paillasse
    box("Counter", M("white"), (0, 0.8, z + 1.5), (10.5, 3.2, 3.0), bevel=0.25, coll=c)
    box("CounterTop", M("purple"), (0, 0.8, z + 3.1), (11.0, 3.6, 0.3), bevel=0.1, coll=c)
    for i in range(4):
        box(f"Drawer{i}", M("#e7e3ff"), (-3.9 + 2.6 * i, -0.82, z + 1.7), (2.2, 0.1, 1.6), bevel=0.08, coll=c)
        box(f"Handle{i}", METAL(), (-3.9 + 2.6 * i, -0.92, z + 2.2), (0.9, 0.1, 0.15), bevel=0.04, coll=c)
    top = z + 3.25
    # ballons et fioles
    flasks = [(-4.4, 0.0, "pink"), (-3.4, 0.6, "lime"), (-2.6, -0.1, "cyan"), (3.6, 0.0, "orange"), (4.5, 0.6, "violet")]
    for i, (x, y, col) in enumerate(flasks):
        if i % 2 == 0:
            sphere(f"Flask{i}", GLASS("#e8fbff", 0.2), (x, y, top + 0.6), (0.6, 0.6, 0.6), coll=c)
            cylinder(f"FlaskNeck{i}", GLASS("#e8fbff", 0.2), (x, y, top + 1.4), r=0.18, depth=0.8, coll=c)
            sphere(f"GLOW_Potion{i}", M(col, emit=3.0, alpha=0.9), (x, y, top + 0.48), (0.5, 0.5, 0.4), coll=c)
        else:
            cylinder(f"Beaker{i}", GLASS("#e8fbff", 0.2), (x, y, top + 0.7), r=0.4, r2=0.12, depth=1.4, coll=c)
            cylinder(f"GLOW_Potion{i}", M(col, emit=3.0, alpha=0.9), (x, y, top + 0.35), r=0.35, r2=0.25, depth=0.6, coll=c)
    cable("LabTube", M("cyan", rough=0.2), (-4.4, 0.0, top + 1.8), (-3.4, 0.6, top + 1.4), sag=0.4, r=0.07, coll=c)
    # cerveau dans un bocal (pièce maîtresse)
    cylinder("JarBase", M("ink"), (0, 0.8, top + 0.2), r=1.3, depth=0.4, bevel=0.08, coll=c)
    cylinder("Jar", GLASS("#c8f7ff", 0.2), (0, 0.8, top + 1.7), r=1.15, depth=2.6, coll=c)
    cylinder("JarLiquid", M("#59e1ff", emit=1.4, alpha=0.6), (0, 0.8, top + 1.5), r=1.05, depth=2.2, coll=c)
    brain("LabBrain", (0, 0.8, top + 1.6), 0.8, c, "#ffa3d4")
    cylinder("JarLid", METAL(), (0, 0.8, top + 3.1), r=1.22, depth=0.25, bevel=0.06, coll=c)
    cable("JarCable", M("ink"), (0, 0.8, top + 3.2), (2.0, 2.0, top + 3.0), sag=-0.5, r=0.08, coll=c)
    # écran / ordinateur
    box("MonitorStand", M("ink"), (2.4, 1.5, top + 0.6), (0.3, 0.3, 1.2), bevel=0.05, coll=c)
    screen("LabMonitor", (2.4, 1.5, top + 2.0), 2.2, 1.4, c, kind="wave", glow="lime", base="#06260e")
    # microscope
    box("MicroBase", M("white"), (-1.9, 1.6, top + 0.15), (0.9, 1.1, 0.3), bevel=0.1, coll=c)
    tube("MicroArm", M("purple"), [(-1.9, 2.0, top + 0.3), (-1.9, 2.1, top + 1.2), (-1.9, 1.7, top + 1.9)], [0.18, 0.18, 0.16], coll=c)
    cylinder("MicroTube", M("ink"), (-1.9, 1.5, top + 1.6), r=0.16, depth=1.0, rot=(math.radians(-20), 0, 0), coll=c)
    # étagère murale haute
    box("Backboard", M("navy"), (0, 2.7, z + 5.4), (11.0, 0.4, 4.8), bevel=0.2, coll=c)
    box("ShelfBoard", M("purple"), (0, 2.2, z + 6.2), (10.0, 0.9, 0.2), bevel=0.06, coll=c)
    R = rng(11)
    for i in range(9):
        x = -4.5 + i * 1.1
        col = ["pink", "lime", "cyan", "yellow", "orange", "violet"][R.randrange(6)]
        h = R.uniform(0.6, 1.1)
        cylinder(f"Bottle{i}", M(col, emit=1.5, alpha=0.9), (x, 2.2, z + 6.3 + h / 2), r=0.25, depth=h, bevel=0.06, coll=c)
        cylinder(f"Cork{i}", M("#b07a4a", rough=0.8), (x, 2.2, z + 6.35 + h), r=0.13, depth=0.2, coll=c)
    # tableau avec formule
    box("Board", M("white", rough=0.6), (0, 2.45, z + 4.3), (4.0, 0.1, 1.6), bevel=0.05, coll=c)
    text3d("BoardText", "E=MC²", NEON("blue", 1.0), loc=(0, 2.38, z + 4.3), size=0.9, extrude=0.02, bevel=0.0, coll=c)
    return c


# ------------------------------------------------------------------ 8. Générateur quantique
def quantum_generator():
    c = new_asset("Machine", "QuantumGenerator")
    z = plinth(c, 11, 11, color="ink", trim="cyan")
    cylinder("Hex", M("purple_dk"), (0, 0, z + 0.4), r=4.6, depth=0.8, segs=6, bevel=0.15, coll=c)
    torus("HexGlow", NEON("cyan", 5), (0, 0, z + 0.85), R=4.0, r=0.07, coll=c, segs=6)
    pyl = []
    for k in range(3):
        a = math.radians(90 + 120 * k)
        x, y = 3.5 * math.cos(a), 3.5 * math.sin(a)
        cylinder(f"PylonBase{k}", M("steel_dk"), (x, y, z + 1.3), r=0.8, r2=0.5, depth=1.2, bevel=0.1, coll=c)
        cylinder(f"Pylon{k}", METAL("#c9cde6"), (x, y, z + 4.3), r=0.28, depth=5.0, coll=c)
        for j in range(4):
            torus(f"PylonCoil{k}{j}", M("violet", metal=0.6), (x, y, z + 3.0 + 1.0 * j), R=0.5 - 0.05 * j, r=0.12, coll=c)
        sphere(f"GLOW_PylonBall{k}", NEON("cyan", 7), (x, y, z + 7.1), (0.55, 0.55, 0.55), coll=c)
        pyl.append((x, y, z + 7.1))
    for k in range(3):
        a, b = pyl[k], pyl[(k + 1) % 3]
        cable(f"GLOW_Arc{k}", NEON("#bfe9ff", 6), a, b, sag=-0.6, r=0.06, coll=c, n=18)
    # anneaux horizontaux + cubes quantiques flottants
    for i, R_ in enumerate((2.4, 1.8)):
        torus(f"GLOW_Orbit{i}", NEON(("violet", "pink")[i], 5), (0, 0, z + 3.2 + 1.4 * i), R=R_, r=0.08, rot=(math.radians(12 * (1 - 2 * i)), 0, 0), coll=c)
    R = rng(21)
    for i in range(7):
        s = R.uniform(0.45, 1.0) if i else 1.3
        pos = (0, 0, z + 4.4) if i == 0 else (R.uniform(-1.6, 1.6), R.uniform(-1.6, 1.6), z + R.uniform(2.8, 6.2))
        col = "cyan" if i == 0 else R.choice(["violet", "pink", "cyan", "white"])
        rot = (R.uniform(0, 6), R.uniform(0, 6), R.uniform(0, 6))
        box(f"QCube{i}", M(col, emit=2.5 if i == 0 else 1.2, coat=1.0, rough=0.15), pos, (s, s, s), rot=rot, bevel=0.08 * s, coll=c)
        if i == 0:
            box("QCubeShell", GLASS("#d6c8ff", 0.2), pos, (2.0, 2.0, 2.0), rot=rot, bevel=0.15, coll=c)
    box("QPanel", M("navy"), (0, -4.8, z + 0.9), (3.0, 0.8, 1.4), bevel=0.2, coll=c)
    screen("QScreen", (0, -5.23, z + 1.0), 2.2, 0.8, c, kind="grid", glow="violet", base="#140630")
    return c


# ------------------------------------------------------------------ 9. Reality Core
def reality_core():
    c = new_asset("Machine", "RealityCore")
    # estrade à gradins
    for i, (r, col) in enumerate(((6.0, "ink"), (4.9, "purple_dk"), (3.8, "navy"))):
        cylinder(f"Step{i}", M(col), (0, 0, 0.45 + 0.9 * i), r=r, depth=0.9, segs=64, bevel=0.15, coll=c)
        torus(f"StepGlow{i}", NEON(("pink", "cyan", "violet")[i], 5), (0, 0, 0.9 + 0.9 * i), R=r - 0.12, r=0.06, coll=c, segs=64)
    top = 2.7
    # griffes qui tiennent l'orbe
    for k in range(4):
        a = math.radians(45 + 90 * k)
        x, y = math.cos(a), math.sin(a)
        tube(f"Claw{k}", M("steel", metal=0.7, rough=0.3), [(2.8 * x, 2.8 * y, top), (3.2 * x, 3.2 * y, top + 2.5), (2.4 * x, 2.4 * y, top + 5.0), (1.6 * x, 1.6 * y, top + 5.8)],
             [0.45, 0.35, 0.28, 0.18], coll=c)
        sphere(f"ClawGem{k}", NEON("pink", 6), (3.2 * x, 3.2 * y, top + 2.5), (0.35, 0.35, 0.35), coll=c)
    # orbe : coquille de verre + noyau glitch
    sphere("SCREEN_CoreGlitch", screen_mat("CoreGlitch", "glitch", "#ff3fb4", "#22e4ff", 4.0, 1.0), (0, 0, top + 4.0), (1.9, 1.9, 1.9), coll=c)
    sphere("CoreShell", GLASS("#ffffff", 0.15), (0, 0, top + 4.0), (2.6, 2.6, 2.6), segs=48, rings=24, coll=c)
    torus("GLOW_CoreBand", NEON("white", 6), (0, 0, top + 4.0), R=2.7, r=0.06, rot=(math.radians(75), 0, 0), coll=c)
    # éclats de réalité en orbite + pixels cassés
    R = rng(33)
    for i in range(16):
        a = 2 * math.pi * i / 16 + R.uniform(-0.15, 0.15)
        rr = R.uniform(3.4, 4.6)
        pos = (rr * math.cos(a), rr * math.sin(a), top + 4.0 + R.uniform(-1.8, 2.4))
        col = R.choice(["pink", "cyan", "white", "violet", "lime"])
        pts = [(0, 0.6), (0.3, 0.0), (0.0, -0.5), (-0.25, 0.05)]
        s = R.uniform(0.6, 1.3)
        prism(f"Shard{i}", M(col, emit=2.0, coat=1.0, rough=0.1), [(x * s, y * s) for x, y in pts], 0.18 * s, loc=pos,
              rot=(R.uniform(0, 6), R.uniform(0, 6), R.uniform(0, 6)), coll=c)
    for i in range(14):
        s = R.uniform(0.25, 0.5)
        pos = (R.uniform(-5.5, 5.5), R.uniform(-5.5, 5.5), top + R.uniform(0.3, 8.0))
        if Vector(pos[:2]).length < 3.2:
            continue
        box(f"Pixel{i}", M(R.choice(["#ff00ff", "#00ffff", "#ffff00", "#ffffff"]), emit=3.0), pos, (s, s, s), bevel=0, coll=c)
    # anneau 'ERROR' flottant
    text3d("ErrText", "ERROR 404", NEON("red", 5), loc=(0, -3.2, top + 7.6), size=0.9, extrude=0.08, bevel=0.02, coll=c)
    return c


# ------------------------------------------------------------------ bouton d'achat tycoon
def buy_pad(label="$100", color="lime"):
    c = new_asset("Machine", f"BuyPad_{color}")
    cylinder("PadBase", M("ink"), (0, 0, 0.2), r=2.0, depth=0.4, bevel=0.1, coll=c, segs=48)
    cylinder("GLOW_Pad", NEON(color, 3), (0, 0, 0.45), r=1.7, depth=0.12, coll=c, segs=48)
    torus("PadRing", M("white"), (0, 0, 0.45), R=1.75, r=0.1, coll=c, segs=48)
    cylinder("Post", METAL(), (0, 1.9, 1.6), r=0.12, depth=3.2, coll=c)
    prism("Sign", M(color), rounded_rect_pts(3.0, 1.2, 0.4), 0.3, loc=(0, 1.9, 3.4), bevel=0.06, coll=c)
    text3d("SignText", label, M("ink" if color == "white" else "white"), loc=(0, 1.72, 3.38), size=0.75 if len(label) <= 4 else 0.6, extrude=0.06, bevel=0.015, coll=c,
           outline=M("violet" if color == "white" else "ink"), outline_w=0.03)
    return c


ALL = [generator, conveyor, fusioner, storage, mutation_chamber, reactor, laboratory, quantum_generator, reality_core]
