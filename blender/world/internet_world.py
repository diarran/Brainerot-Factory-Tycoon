"""Monde 1 « Internet Dimension » : composition complète du niveau.

- 1 île centrale (hub) : spawn + Cerveau Mère, titre du jeu, classements, Brainropedia (codex),
  portail de Rebirth « New Reality », boutique, écran géant.
- 6 parcelles joueurs (îles carrées) reliées au hub par des passerelles lumineuses :
  usine héritée + ligne de production avec les machines du jeu + boutons d'achat.
- Ciel internet : mer de données, nuages de pixels, fenêtres de navigateur, icônes flottantes.
"""
import math
from mathutils import Vector
from world_lib import (M, NEON, METAL, GLASS, PAL, screen_mat, new_asset, sphere, box, cylinder, torus, tube, prism,
                       rounded_rect_pts, star_pts, heart_pts, text3d, chevrons, pipe, cable, rng, place, level_coll,
                       grid_floor_mat, hazard_band)
import machines as MC
import props as PR

PLOT_HALF = 50          # parcelle = 100 x 100 studs
HUB_R = 50
BRIDGE_LEN = 58
PLOT_DIST = HUB_R + BRIDGE_LEN - 2 + PLOT_HALF
PLOT_ANGLES = [0, 60, 120, 180, 240, 300]


def squircle_k(x, y, p=5.0):
    a = math.atan2(y, x)
    return 1.0 / (abs(math.cos(a)) ** p + abs(math.sin(a)) ** p) ** (1.0 / p)


# ------------------------------------------------------------------ Brainrots (modèles de l'autre fil, réutilisés)
def brainrot_asset(body, head, acc=None):
    import bpy
    import brainrot_parts as BP
    before = set(bpy.data.collections)
    BP.assemble(body, head, acc)
    c = new_asset("Brainrot", f"{body}_{head}_{acc}")
    for nc in set(bpy.data.collections) - before:
        if nc is c:
            continue
        if nc.name in bpy.context.scene.collection.children:
            bpy.context.scene.collection.children.unlink(nc)
            c.children.link(nc)
        for ob in nc.objects:  # noms uniques pour le prochain assemblage
            ob.name = f"{c.name}|{ob.name}"
    return c


# ------------------------------------------------------------------ socle d'île (couches façon gâteau)
def island_layers(c, half=None, radius=None, grass="#3be3a0", grass2="#7cf5c2", dirt="#8a63e6", prefix="Isl"):
    if radius:
        cylinder(prefix + "Grass", M(grass, rough=0.6, coat=0.1), (0, 0, -0.6), r=radius, depth=1.2, segs=96, bevel=0.35, coll=c)
        cylinder(prefix + "GrassLip", M(grass2, rough=0.6, coat=0.1), (0, 0, -1.25), r=radius + 0.4, depth=0.5, segs=96, bevel=0.2, coll=c)
        cylinder(prefix + "Dirt", M(dirt, rough=0.7, coat=0.0), (0, 0, -3.2), r=radius - 0.3, depth=3.6, segs=96, bevel=0.5, coll=c)
    else:
        prism(prefix + "Grass", M(grass, rough=0.6, coat=0.1), rounded_rect_pts(2 * half, 2 * half, 12, 10), 1.2, loc=(0, 0, -1.2), axis="Z", bevel=0.35, coll=c)
        prism(prefix + "GrassLip", M(grass2, rough=0.6, coat=0.1), rounded_rect_pts(2 * half + 0.8, 2 * half + 0.8, 12.4, 10), 0.5, loc=(0, 0, -1.5), axis="Z", bevel=0.2, coll=c)
        prism(prefix + "Dirt", M(dirt, rough=0.7, coat=0.0), rounded_rect_pts(2 * half - 0.6, 2 * half - 0.6, 11.7, 10), 3.6, loc=(0, 0, -5.0), axis="Z", bevel=0.5, coll=c)


def island_bottom(name, rx, ry, depth, seed, square=False):
    """Dessous rocheux (asset séparé, instancié sous l'île)."""
    c = new_asset("Island", name)
    R = rng(seed)

    def shape(v):
        k_sq = squircle_k(v.x, v.y) if square else 1.0
        if v.z > 0:
            return Vector((v.x * k_sq, v.y * k_sq, 0))
        t = -v.z
        k = (1 - 0.7 * t ** 0.9) * k_sq
        a = math.atan2(v.y, v.x)
        n = 1 + 0.05 * math.sin(7 * a) + 0.035 * math.sin(13 * a + 2) + 0.03 * math.sin(5 * t * 6)
        return Vector((v.x * k * n, v.y * k * n, v.z))
    sphere("Rock", M("#5b3db0", rough=0.8, coat=0.0), (0, 0, -4.5), (rx, ry, depth), segs=56, rings=28, coll=c, fn=shape)
    sphere("RockMid", M("#4a2f96", rough=0.8, coat=0.0), (0, 0, -4.5 - depth * 0.45), (rx * 0.5, ry * 0.5, depth * 0.55), segs=40, rings=20, coll=c, fn=shape)
    for i in range(22):
        a = R.uniform(0, 6.28)
        t = R.uniform(0.15, 0.75)
        k = (1 - 0.7 * t ** 0.9) * (squircle_k(math.cos(a), math.sin(a)) if square else 1.0) * 0.97
        x, y, z = rx * k * math.cos(a), ry * k * math.sin(a), -4.5 - t * depth
        h = R.uniform(3, 8)
        ob = cylinder(f"Crys{i}", M(R.choice(["cyan", "pink", "violet", "cyan"]), emit=2.2, rough=0.1, coat=1.0), (x, y, z), r=R.uniform(0.8, 1.8), r2=0.05, depth=h, segs=6, coll=c)
        ob.rotation_euler = Vector((math.cos(a), math.sin(a), -0.4)).to_track_quat("Z", "Y").to_euler()
    for i in range(9):
        a = R.uniform(0, 6.28)
        k = (squircle_k(math.cos(a), math.sin(a)) if square else 1.0) * 0.82
        x, y = rx * k * math.cos(a), ry * k * math.sin(a)
        L_ = R.uniform(8, 20)
        tube(f"Hang{i}", M(R.choice(["ink", "cyan_dk", "pink", "yellow"]), rough=0.4), [(x, y, -4), (x * 1.03, y * 1.03, -4 - L_ * 0.5), (x * 0.99, y * 0.99, -4 - L_)], [0.35, 0.3, 0.3], coll=c, segs=8)
        sphere(f"GLOW_Plug{i}", NEON(R.choice(["cyan", "lime", "pink"]), 4), (x * 0.99, y * 0.99, -4 - L_ - 0.4), (0.5, 0.5, 0.7), coll=c)
    return c


# ------------------------------------------------------------------ usine héritée (bâtiment)
def factory_hall():
    c = new_asset("Struct", "FactoryHall")
    W, D, H = 70, 16, 15
    box("Walls", M("purple"), (0, 0, H / 2), (W, D, H), bevel=1.0, coll=c)
    box("Plinth", M("ink"), (0, 0, 0.8), (W + 0.6, D + 0.6, 1.6), bevel=0.3, coll=c)
    box("Cornice", M("pink"), (0, 0, H + 0.3), (W + 1.2, D + 1.2, 1.0), bevel=0.35, coll=c)
    box("BandMid", M("violet"), (0, 0, 9.4), (W + 0.3, D + 0.3, 0.8), bevel=0.25, coll=c)
    fy = -D / 2
    # grande porte (ouverte, sas lumineux)
    box("DoorRecess", M("#0d0a26", rough=0.9, coat=0), (0, fy + 0.6, 4.6), (18, 1.6, 9.0), bevel=0.2, coll=c)
    prism("DoorFrame", M("yellow"), [(-10, 0), (10, 0), (10, 9.8), (-10, 9.8)], 0.8, loc=(0, fy - 0.15, 0.2), coll=c)
    box("DoorFrameHole", M("#120c33", rough=0.9, coat=0), (0, fy - 0.2, 4.6), (18, 1.0, 8.9), bevel=0.1, coll=c)
    for i in range(6):  # rideau à lamelles relevé
        box(f"Shutter{i}", M("steel", metal=0.5, rough=0.4), (0, fy - 0.1, 8.5 - i * 0.55), (17.6, 0.3, 0.5), bevel=0.1, coll=c)
    hazard_y = fy - 0.55
    for i in range(12):
        box(f"DoorHz{i}", M("ink" if i % 2 else "yellow"), (-8.25 + i * 1.5, hazard_y, 0.45), (1.5, 0.3, 0.5), bevel=0.0, coll=c)
    box("GLOW_DoorLight", NEON("cyan", 6), (0, fy - 0.5, 9.95), (19.0, 0.25, 0.25), bevel=0, coll=c)
    box("InnerGlow", M("#7a3cff", emit=1.5), (0, fy + 1.45, 4.5), (17.5, 0.1, 8.5), bevel=0, coll=c)
    # fenêtres-écrans
    kinds = ["code", "grid", "wave", "glitch"]
    for side in (-1, 1):
        for i in range(3):
            x = side * (15.5 + i * 7.0)
            prism(f"WinFrame{side}{i}", M("white"), rounded_rect_pts(5.2, 5.0, 1.0), 0.6, loc=(x, fy - 0.15, 5.0), bevel=0.12, coll=c)
            prism(f"SCREEN_Win{side}{i}", screen_mat(f"Win{side}{i}", kinds[(i + (side > 0)) % 4], "#0b1033", PAL[["cyan", "pink", "lime"][i]], 2.5, 0.7),
                  rounded_rect_pts(4.2, 4.0, 0.7), 0.05, loc=(x, fy - 0.5, 5.0), coll=c)
            for j in range(2):
                prism(f"Win2Frame{side}{i}{j}", M("white"), rounded_rect_pts(2.4, 2.4, 0.6), 0.6, loc=(x + (j - 0.5) * 2.9, fy - 0.15, 12.1), bevel=0.1, coll=c)
                prism(f"SCREEN_Win2{side}{i}{j}", screen_mat("Win2", "grid", "#1b1050", PAL["yellow"], 2.0, 0.4), rounded_rect_pts(1.8, 1.8, 0.4), 0.05,
                      loc=(x + (j - 0.5) * 2.9, fy - 0.5, 12.1), coll=c)
    # toit en dents de scie
    n = 7
    for i in range(n):
        x = -W / 2 + W / n * (i + 0.5)
        prism(f"Saw{i}", M(["pink", "violet"][i % 2], rough=0.4), [(-D / 2, 0), (D / 2, 0), (D / 2, 5.0), (D / 2 - 2, 5.0)], W / n - 0.4, loc=(x, 0, H + 0.8),
              rot=(0, 0, math.radians(90)), bevel=0.25, coll=c)
        box(f"SawGlass{i}", M("#9ff4ff", emit=0.8, coat=1.0, rough=0.05), (x, D / 2 - 1.0, H + 3.3), (W / n - 1.4, 0.3, 4.4), bevel=0.1, coll=c)
    # cheminées
    for i, x in enumerate((-26, -18, 24)):
        cylinder(f"Chimney{i}", M("steel_dk"), (x, 3, H + 6), r=1.6, depth=12, bevel=0.2, coll=c)
        for k in range(3):
            torus(f"ChimStripe{i}{k}", M("red" if k % 2 == 0 else "white"), (x, 3, H + 3 + k * 3.0), R=1.62, r=0.3, coll=c)
        torus(f"ChimLip{i}", M("ink"), (x, 3, H + 12), R=1.6, r=0.35, coll=c)
        R = rng(70 + i)
        for k in range(5):
            s = 1.6 + k * 0.55
            sphere(f"Smoke{i}{k}", M(["#ffd6f2", "#e6dcff", "#ffffff"][k % 3], rough=0.9, coat=0.0),
                   (x + R.uniform(-0.6, 0.6) + k * 0.9, 3 + R.uniform(-0.5, 0.5), H + 13.5 + k * 2.2), (s, s, s * 0.85), coll=c)
    # enseigne du toit
    box("SignBack", M("ink"), (0, fy + 2.5, H + 8.2), (34, 1.0, 6.6), bevel=0.6, coll=c)
    for side in (-1, 1):
        box(f"SignLeg{side}", M("steel_dk"), (side * 13, fy + 3.0, H + 3.0), (0.8, 0.8, 5.0), bevel=0.1, coll=c)
    box("GLOW_SignEdge", NEON("pink", 5), (0, fy + 3.1, H + 8.2), (35.2, 0.3, 7.8), bevel=0.6, coll=c)
    text3d("SignText", "BRAINROT FACTORY", M("yellow", coat=1.0), loc=(0, fy + 1.4, H + 8.2), size=3.6, extrude=0.45, bevel=0.08, coll=c,
           outline=M("#ff7a00"), outline_w=0.12)
    # écran cathodique géant mascotte sur le toit
    box("MascotCase", M("#e9e1cf", rough=0.45), (28, 0, H + 5.5), (8.0, 7.0, 7.0), bevel=1.0, coll=c)
    prism("SCREEN_Mascot", screen_mat("Mascot", "grid", "#0b1a44", PAL["cyan"], 2.8, 0.6), rounded_rect_pts(6.0, 4.8, 1.0), 0.05, loc=(28, -3.55, H + 5.6), coll=c)
    for sx in (-1, 1):
        sphere(f"MascotEye{sx}", NEON("cyan", 7), (28 + sx * 1.3, -3.7, H + 6.4), (0.45, 0.1, 0.75), coll=c)
    t = torus("MascotSmile", NEON("cyan", 7), (28, -3.7, H + 5.6), R=1.6, r=0.18, coll=c, segs=24, arc=0.5)
    t.rotation_euler = (math.radians(90), math.radians(180), 0)
    for sx in (-1, 1):
        cylinder(f"MascotAnt{sx}", METAL(), (28 + sx * 1.6, 0, H + 10.5), r=0.12, depth=4.0, rot=(0, math.radians(sx * 25), 0), coll=c)
        sphere(f"GLOW_MascotAntBall{sx}", NEON("pink", 6), (28 + sx * 2.45, 0, H + 12.3), (0.45, 0.45, 0.45), coll=c)
    # tuyaux et silos
    for side in (-1, 1):
        x = side * (W / 2 + 3.5)
        cylinder(f"Silo{side}", M("cyan_dk" if side < 0 else "pink"), (x, 2, 6.5), r=3.0, depth=13, bevel=1.0, coll=c)
        sphere(f"SiloTop{side}", M("white"), (x, 2, 13.0), (3.0, 3.0, 1.6), coll=c, fn=lambda v: v if v.z > 0 else Vector((v.x, v.y, 0)))
        for k in range(3):
            torus(f"SiloBand{side}{k}", M("ink"), (x, 2, 2.5 + 4 * k), R=3.02, r=0.22, coll=c)
        pipe(f"SiloPipe{side}", M("yellow"), [(x - side * 2.6, 2, 10.5), (side * (W / 2 + 0.2), 2, 10.5), (side * (W / 2 + 0.2), -4, 10.5)], r=0.5, coll=c)
    for i in range(3):
        pipe(f"WallPipe{i}", M(["cyan", "lime", "orange"][i]), [(-W / 2 + 2 + i * 1.2, fy - 0.6, 0.5), (-W / 2 + 2 + i * 1.2, fy - 0.6, 13.0 - i), (-W / 2 + 8 + i * 1.2, fy - 0.6, 13.0 - i)],
             r=0.35, coll=c)
    return c


def plot_gate():
    c = new_asset("Struct", "PlotGate")
    for side in (-1, 1):
        x = side * 9
        box(f"Pillar{side}", M("purple"), (x, 0, 5.5), (3.0, 3.0, 11.0), bevel=0.6, coll=c)
        box(f"PillarBand{side}", M("pink"), (x, 0, 1.0), (3.3, 3.3, 1.2), bevel=0.3, coll=c)
        sphere(f"GLOW_PillarOrb{side}", NEON("cyan", 6), (x, 0, 12.2), (1.1, 1.1, 1.1), coll=c)
        torus(f"PillarRing{side}", M("yellow"), (x, 0, 11.2), R=1.2, r=0.25, coll=c)
    box("Beam", M("ink"), (0, 0, 9.6), (20, 2.2, 3.6), bevel=0.6, coll=c)
    box("GLOW_BeamEdge", NEON("pink", 5), (0, -1.15, 9.6), (19.4, 0.15, 3.8), bevel=0.4, coll=c)
    prism("SCREEN_Owner", screen_mat("Owner", "grid", "#0e0a33", PAL["violet"], 2.0, 0.4), rounded_rect_pts(14, 2.4, 0.6), 0.05, loc=(0, -1.25, 9.6), coll=c)
    text3d("GateText", "MON USINE", M("white", coat=1.0), loc=(0, -1.45, 9.55), size=1.7, extrude=0.15, bevel=0.03, coll=c, outline=M("ink"), outline_w=0.06)
    prism("GateHeart", M("red", coat=1.0), heart_pts(1.4), 0.6, loc=(0, -0.2, 12.4), bevel=0.15, coll=c)
    return c


# ------------------------------------------------------------------ parcelle joueur
def player_plot(conv, mach, pads, trees, bushes, pix, lamp, fence_seg, gate, hall, rack, crt, crys, fall, bottom, extra):
    c = new_asset("Plot", "PlayerPlot")
    island_layers(c, half=PLOT_HALF, prefix="Plot")
    # sol de l'usine : dalles damier
    fx0, fx1, fy0, fy1, t = -40, 40, -34, 30, 8
    prism("FloorBase", M("#3b2c8c", rough=0.5), rounded_rect_pts(fx1 - fx0 + 2, fy1 - fy0 + 2, 3), 0.3, loc=(0, (fy0 + fy1) / 2, 0), axis="Z", bevel=0.1, coll=c)
    for i in range(int((fx1 - fx0) / t)):
        for j in range(int((fy1 - fy0) / t)):
            col = "#9d8bf2" if (i + j) % 2 else "#b9acff"
            box(f"Tile{i}_{j}", M(col, rough=0.45, coat=0.4), (fx0 + t * (i + 0.5), fy0 + t * (j + 0.5), 0.36), (t - 0.25, t - 0.25, 0.14), bevel=0.06, segments=2, coll=c)
    # allée d'entrée
    for k in range(4):
        box(f"Path{k}", M("#ffe2f4", rough=0.5), (0, -36.5 - 3.2 * k, 0.15), (9, 2.8, 0.3), bevel=0.1, coll=c)
    sub = []

    def P(asset, x, y, rz=0, s=1.0, z=0.4):
        sub.append(place(asset, (x, y, z), rz, s, parent_coll=c))

    # zones colorées sous les machines (marquage au sol)
    zones = [(-32, -16, 12, 12, "#ffd23f"), (-7, -16, 13, 12, "#ff8fd6"), (21.5, -16, 16, 12, "#7ff3ff"), (-29, 5, 13, 13, "#b6ff8f"),
             (-11, 5, 14, 14, "#ffb347"), (9, 5, 16, 12, "#c7a2ff"), (29, 5, 15, 15, "#7ff3ff"), (0, 22, 14, 13, "#ff8fd6")]
    for i, (x, y, w, d, col) in enumerate(zones):
        prism(f"Zone{i}", M(col, rough=0.45, coat=0.3), rounded_rect_pts(w, d, 1.5), 0.1, loc=(x, y, 0.43), axis="Z", coll=c)
        prism(f"ZoneEdge{i}", M("ink", rough=0.5), rounded_rect_pts(w + 0.8, d + 0.8, 1.8), 0.08, loc=(x, y, 0.42), axis="Z", coll=c)
    # allée centrale rose entre les deux rangées
    box("Walkway", M("#ffc2e6", rough=0.45, coat=0.3), (0, -5.5, 0.45), (78, 3.0, 0.1), bevel=0.04, coll=c)
    for k in range(12):
        box(f"WalkDash{k}", M("white"), (-36 + k * 6.5, -5.5, 0.52), (3.0, 0.4, 0.05), bevel=0.0, coll=c)
    # usine héritée au fond
    P(hall, 0, 37, z=0)
    # ligne de production 1 : Générateur -> convoyeurs -> Fusionneur -> convoyeurs -> Stockage
    y1 = -16
    P(mach["generator"], -32, y1)
    for x in (-23.5, -15.5):
        P(conv, x, y1)
    P(mach["fusioner"], -7, y1)
    for x in (1.5, 9.5):
        P(conv, x, y1)
    P(mach["storage"], 21.5, y1)
    # rang 3 : deuxième générateur (même modèle), devant le premier, face à l'entrée
    P(mach["generator"], -32, -27)
    # rangée 2 : machines avancées
    y2 = 5
    P(mach["mutation_chamber"], -29, y2)
    P(mach["reactor"], -11, y2)
    P(mach["laboratory"], 9, y2)
    P(mach["quantum_generator"], 29, y2)
    P(mach["reality_core"], 0, 22)
    # convoyeurs qui relient la rangée 2 au stockage
    P(conv, 21.5, -6.5, rz=90)
    # boutons d'achat
    # boutons d'achat (rangs 2 à 6), décalés à droite pour laisser la place au 2e générateur
    for (x, y), pad in zip([(-20, -27), (-8, -27), (4, -27), (16, -27), (28, -27)], pads[:5]):
        P(pad, x, y)
    # boutons d'achat des rangs 7 à 10 : sur l'allée centrale, devant chaque machine (le Reality Core : devant lui)
    for (x, y), pad in zip([(-11, -6), (9, -6), (29, -6), (0, 13)], pads[5:]):
        P(pad, x, y)
    # tableau d'améliorations (joueur / Brainrots), derrière le Réacteur, face à l'entrée
    P(extra["board"], -22, 20, z=0.3)
    # décor
    P(gate, 0, -46, z=0)
    for x in range(-44, 45, 8):
        if abs(x) < 12:
            continue
        P(fence_seg, x, -47.5, z=0)
    for y in range(-40, 45, 8):
        P(fence_seg, -47.5, y, rz=90, z=0)
        P(fence_seg, 47.5, y, rz=90, z=0)
    for i, (x, y) in enumerate([(-43, -42), (43, -42), (-43, 18), (43, 22), (-44, -5), (44, -10)]):
        P(trees[i % len(trees)], x, y, rz=i * 47, z=0)
    for i, (x, y) in enumerate([(-38, -42), (-14, -42), (14, -42), (38, -42), (-44, 30), (44, 36), (-44, 8), (44, 0)]):
        P((bushes + pix)[i % (len(bushes) + len(pix))], x, y, rz=i * 33, z=0)
    for x in (-7.5, 7.5):
        P(lamp, x, -40, z=0)
    for x in (-42, 42):
        P(lamp, x, -24, z=0)
    P(rack, -40, 30, rz=90)
    P(rack, -40, 26, rz=90)
    P(crt, 39, 14, rz=-100)
    P(crys[0], -44, -26, z=0)
    P(crys[1], 45, -30, z=0)
    # Brainrots qui circulent sur la ligne + pièces de BrainCoins
    br = extra["brainrots"]
    for i, x in enumerate((-24.5, -14.5, 2.5, 10.5)):
        P(br[i % len(br)], x, y1, rz=90, s=0.75, z=0.4 + 2.2)
    # atelier : emplacements où travaillent les Brainrots du joueur (ordre = ordre de remplissage dans le jeu)
    # rangée 1 (6) + 2 au fond = 8 de base ; puis 2 pour le Stockage, et 2 pour la gamepass +2 Places.
    YARD = [(-24, -34), (-16, -34), (-8, -34), (8, -34), (16, -34), (24, -34), (-22, -40), (22, -40), (-32, -40), (32, -40),
            (-32, -34), (32, -34)]
    for i, (x, y) in enumerate(YARD):
        P(br[(i + 2) % len(br)], x, y, rz=180, s=1.0)
    R = rng(17)
    for i in range(10):
        P(extra["coin"], R.uniform(14, 30), R.uniform(-22, -10), rz=R.uniform(0, 360), s=R.uniform(0.6, 0.9), z=R.uniform(9.5, 13))
    P(extra["crates"][0], -38, 24, rz=10)
    P(extra["crates"][1], 37, 26, rz=-15)
    P(extra["crates"][0], 39, -32, rz=40)
    P(extra["barrels"], -38, -32, rz=0)
    P(extra["barrels"], 36, 18, rz=60)
    # sous l'île + cascades de données
    P(bottom, 0, 0, z=-5.0)
    P(fall, -PLOT_HALF - 0.6, 10, rz=90, z=-1.0)
    P(fall, PLOT_HALF + 0.6, -20, rz=-90, z=-1.0)
    return c


# ------------------------------------------------------------------ hub central
def brain_statue():
    c = new_asset("Struct", "MotherBrain")
    for i, (r, col) in enumerate(((9.0, "#ff9ad5"), (7.0, "#c7b6ff"), (5.0, "#ffffff"))):
        cylinder(f"Tier{i}", M(col, rough=0.4), (0, 0, 0.5 + i * 1.0), r=r, depth=1.0, segs=72, bevel=0.25, coll=c)
        torus(f"TierGlow{i}", NEON(["pink", "violet", "cyan"][i], 5), (0, 0, 1.0 + i * 1.0), R=r - 0.15, r=0.08, coll=c, segs=72)
    cylinder("Column", M("purple"), (0, 0, 5.0), r=1.4, r2=0.9, depth=4.0, bevel=0.2, coll=c)
    MC.brain("Mother", (0, 0, 10.5), 4.0, c, "#ff8fc8")
    for i in range(3):
        torus(f"GLOW_Halo{i}", NEON(["cyan", "yellow", "lime"][i], 5), (0, 0, 10.5), R=5.2 + 0.6 * i, r=0.12,
              rot=(math.radians(70), 0, math.radians(60 * i)), coll=c, segs=72)
    from brainrot_lib import cartoon_eye
    for sx in (-1, 1):
        cartoon_eye(f"MotherEye{sx}", (sx * 1.6, -3.5, 11.2), 1.1, c, look=(0, -1, 0), iris="#2a7bff")
    t = torus("MotherSmile", M("#7a1b4a"), (0, -3.6, 9.6), R=1.2, r=0.22, coll=c, segs=24, arc=0.5)
    t.rotation_euler = (math.radians(90), math.radians(180), 0)
    return c


def title_sign():
    c = new_asset("Struct", "TitleSign")
    for side in (-1, 1):
        box(f"Leg{side}", M("ink"), (side * 15, 0.6, 6), (1.5, 1.5, 12), bevel=0.3, coll=c)
    prism("Panel", M("purple"), rounded_rect_pts(40, 13, 3.0), 1.6, loc=(0, 1.2, 15), bevel=0.4, coll=c)
    text3d("T1", "BRAINROT", M("yellow", coat=1.0, rough=0.2), loc=(0, -0.2, 17.7), size=6.0, extrude=0.9, bevel=0.15, coll=c,
           outline=M("#ff5a00"), outline_w=0.22)
    text3d("T2", "FACTORY TYCOON", M("white", coat=1.0, rough=0.2), loc=(0, -0.2, 11.8), size=3.4, extrude=0.6, bevel=0.1, coll=c,
           outline=M("pink"), outline_w=0.16)
    for i, (x, z) in enumerate(((-20.5, 22), (21, 9), (-18, 8.5))):
        prism(f"Star{i}", M("yellow", coat=1.0, emit=0.6), star_pts(1.8, 0.8), 0.8, loc=(x, -0.3, z), bevel=0.15, coll=c)
    return c


def leaderboard(title, color, kind):
    c = new_asset("Struct", f"Leaderboard_{title}")
    for side in (-1, 1):
        box(f"Post{side}", M("ink"), (side * 4.5, 0.4, 5.5), (0.9, 0.9, 11.0), bevel=0.2, coll=c)
    prism("Board", M(color), rounded_rect_pts(11, 13, 1.5), 1.0, loc=(0, 0, 9.0), bevel=0.25, coll=c)
    prism("Header", M("white"), rounded_rect_pts(9.4, 2.2, 0.8), 1.2, loc=(0, 0, 13.6), bevel=0.1, coll=c)
    text3d("Title", title, M(color, coat=1.0), loc=(0, -0.68, 13.6), size=1.35, extrude=0.08, bevel=0.02, coll=c)
    prism("SCREEN_Rows", screen_mat(f"LB_{title}", "code", "#0b1033", PAL["white"], 1.6, 0.8), rounded_rect_pts(9.4, 8.6, 0.6), 0.05, loc=(0, -0.53, 7.6), coll=c)
    for i, col in enumerate(("#ffd23f", "#d9dde8", "#d98b4a")):
        cylinder(f"Medal{i}", M(col, metal=0.8, rough=0.2), (-3.9, -0.62, 10.9 - i * 1.5), r=0.5, depth=0.2, rot=(math.radians(90), 0, 0), bevel=0.05, coll=c)
    if kind == "coin":
        cylinder("Icon", M("yellow", metal=0.6, rough=0.2), (0, 0, 16.3), r=1.6, depth=0.5, rot=(math.radians(90), 0, 0), bevel=0.12, coll=c)
        text3d("IconB", "B", M("#c98a00"), loc=(0, -0.3, 16.3), size=1.8, extrude=0.05, bevel=0.0, coll=c)
    elif kind == "rebirth":
        torus("Icon", M("lime", coat=1.0), (0, 0, 16.3), R=1.3, r=0.35, rot=(math.radians(90), 0, 0), coll=c, arc=0.8)
        prism("IconArrow", M("lime", coat=1.0), [(-0.7, 0), (0.7, 0), (0, 0.9)], 0.6, loc=(1.3, 0, 16.0), rot=(0, math.radians(180), 0), coll=c)
    else:
        prism("Icon", M("violet", coat=1.0), [(-1.5, -1.1), (1.5, -1.1), (1.5, 1.1), (-1.5, 1.1)], 0.6, loc=(0, 0, 16.3), bevel=0.2, coll=c)
        box("IconSpine", M("white"), (0, -0.35, 16.3), (0.15, 0.1, 2.0), bevel=0, coll=c)
    return c


def rebirth_portal():
    c = new_asset("Struct", "RebirthPortal")
    cylinder("Base", M("ink"), (0, 0, 0.6), r=8.0, depth=1.2, segs=8, bevel=0.3, coll=c)
    for k in range(3):
        box(f"Step{k}", M("violet"), (0, -7.4 - k * 1.1, 0.2 + 0.0), (8 - k, 1.2, 0.4 + (2 - k) * 0.4), bevel=0.12, coll=c)
    torus("Ring", M("purple_dk", metal=0.4, rough=0.3), (0, 0, 9.0), R=7.0, r=1.0, rot=(math.radians(90), 0, 0), coll=c, segs=72)
    torus("GLOW_RingIn", NEON("lime", 6), (0, -0.4, 9.0), R=6.05, r=0.22, rot=(math.radians(90), 0, 0), coll=c, segs=72)
    torus("GLOW_RingOut", NEON("pink", 5), (0, -0.4, 9.0), R=8.0, r=0.15, rot=(math.radians(90), 0, 0), coll=c, segs=72)
    cylinder("SCREEN_Vortex", screen_mat("RebirthVortex", "wave", "#12002e", "#7dff4a", 3.5, 1.6), (0, 0, 9.0), r=6.0, depth=0.2, rot=(math.radians(90), 0, 0), coll=c, segs=72)
    for k in range(8):
        a = 2 * math.pi * k / 8
        sphere(f"Rune{k}", NEON(["cyan", "yellow"][k % 2], 5), (7.0 * math.cos(a), -1.0, 9.0 + 7.0 * math.sin(a)), (0.55, 0.3, 0.55), coll=c)
    prism("Banner", M("lime"), rounded_rect_pts(12, 2.4, 0.8), 0.8, loc=(0, -0.6, 18.2), bevel=0.15, coll=c)
    text3d("BannerText", "NEW REALITY", M("ink"), loc=(0, -1.05, 18.2), size=1.4, extrude=0.1, bevel=0.02, coll=c)
    return c


def upgrade_board():
    """Tableau d'améliorations de la parcelle : à gauche le JOUEUR, à droite les BRAINROTS."""
    c = new_asset("Struct", "UpgradeBoard")
    # pieds + socle
    for side in (-1, 1):
        box(f"Post{side}", M("ink"), (side * 6.2, 0.5, 5.0), (0.9, 0.9, 10.0), bevel=0.2, coll=c)
        box(f"Foot{side}", M("purple_dk"), (side * 6.2, 0.5, 0.35), (2.4, 2.4, 0.7), bevel=0.2, coll=c)
    # grand panneau
    prism("Frame", M("purple"), rounded_rect_pts(14.4, 10.4, 1.4), 1.0, loc=(0, 0, 7.6), bevel=0.25, coll=c)
    prism("Header", M("white"), rounded_rect_pts(11.4, 2.0, 0.8), 1.2, loc=(0, 0, 13.2), bevel=0.1, coll=c)
    text3d("Title", "AMÉLIORATIONS", M("purple", coat=1.0), loc=(0, -0.68, 13.2), size=1.1, extrude=0.08, bevel=0.02, coll=c)
    # icône Brain Cell au sommet
    sphere("CellIcon", M("pink_lt", coat=1.0), (0, 0, 15.3), (1.0, 0.7, 0.85), coll=c)
    torus("GLOW_CellRing", NEON("pink", 5), (0, 0, 15.3), R=1.25, r=0.08, rot=(math.radians(90), 0, 0), coll=c)
    # deux colonnes
    for side, col, title in ((-1, "cyan", "JOUEUR"), (1, "pink", "BRAINROTS")):
        x = side * 3.45
        prism(f"Panel{side}", M("navy"), rounded_rect_pts(6.3, 8.6, 0.8), 0.3, loc=(x, -0.55, 7.4), bevel=0.06, coll=c)
        prism(f"PanelHead{side}", M(col), rounded_rect_pts(5.7, 1.4, 0.6), 0.3, loc=(x, -0.75, 10.8), bevel=0.06, coll=c)
        text3d(f"PanelTitle{side}", title, M("ink"), loc=(x, -0.95, 10.8), size=0.75, extrude=0.05, bevel=0.01, coll=c)
        # lignes d'amélioration : pastille icône + barre de niveaux
        rows = 2 if side < 0 else 3
        for r in range(rows):
            z = (8.3 - r * 2.8) if side < 0 else (9.0 - r * 1.75)
            cylinder(f"Bullet{side}_{r}", M("white"), (x - 2.15, -0.8, z), r=0.6, depth=0.25, rot=(math.radians(90), 0, 0), bevel=0.06, coll=c)
            for k in range(5):
                lit = k < 2
                box(f"Pip{side}_{r}_{k}", NEON(col, 4) if lit else M("steel_dk"), (x - 1.0 + k * 0.78, -0.78, z), (0.6, 0.2, 0.5), bevel=0.06, coll=c)
    # icônes joueur : basket (vitesse) et flèche (saut)
    box("ShoeSole", M("white"), (-5.6, -1.0, 8.05), (0.8, 0.12, 0.18), bevel=0.05, coll=c)
    box("ShoeTop", M("red"), (-5.68, -1.0, 8.35), (0.6, 0.14, 0.42), bevel=0.12, coll=c)
    prism("JumpArrow", M("lime"), [(-0.32, -0.3), (0.32, -0.3), (0.32, 0.05), (0.5, 0.05), (0, 0.45), (-0.5, 0.05), (-0.32, 0.05)], 0.12,
          loc=(-5.6, -1.0, 5.45), coll=c)
    # icônes Brainrots : pièce (revenus), trèfle (chance), éclair (production)
    cylinder("CoinIcon", M("yellow", metal=0.6, rough=0.2), (1.3, -1.0, 9.0), r=0.38, depth=0.12, rot=(math.radians(90), 0, 0), bevel=0.04, coll=c)
    for k in range(4):
        a = math.pi / 4 + k * math.pi / 2
        sphere(f"Clover{k}", M("green"), (1.3 + 0.2 * math.cos(a), -1.0, 7.25 + 0.2 * math.sin(a)), (0.2, 0.08, 0.2), coll=c)
    prism("Bolt", M("orange"), [(0.05, 0.45), (-0.25, -0.02), (-0.02, -0.02), (-0.12, -0.45), (0.25, 0.08), (0.02, 0.08)], 0.12,
          loc=(1.3, -1.0, 5.5), coll=c)
    # néons du cadre
    box("GLOW_Base", NEON("lime", 4), (0, -0.55, 2.55), (13.0, 0.15, 0.15), bevel=0.0, coll=c)
    return c


def codex_book():
    c = new_asset("Struct", "Brainropedia")
    cylinder("Pedestal", M("navy"), (0, 0, 1.5), r=3.0, r2=2.2, depth=3.0, segs=8, bevel=0.25, coll=c)
    cylinder("PedTop", M("yellow"), (0, 0, 3.1), r=3.2, depth=0.3, segs=8, bevel=0.08, coll=c)
    for side in (-1, 1):  # livre ouvert géant
        box(f"Cover{side}", M("violet"), (side * 2.6, 0, 4.3), (5.4, 7.2, 0.5), rot=(0, math.radians(-side * 14), 0), bevel=0.2, coll=c)
        box(f"Pages{side}", M("#fffaf0", rough=0.7), (side * 2.5, 0, 4.75), (5.0, 6.8, 0.6), rot=(0, math.radians(-side * 14), 0), bevel=0.25, coll=c)
    box("SCREEN_PageL", screen_mat("CodexPage", "code", "#fff4d6", "#6c3cf0", 0.8, 0.5), (-2.4, 0, 5.12), (4.2, 6.0, 0.05), rot=(0, math.radians(14), 0), bevel=0, coll=c)
    sphere("PageCreature", M("pink", coat=1.0), (2.4, -0.5, 5.8), (1.1, 1.1, 1.2), coll=c)
    from brainrot_lib import cartoon_eye
    for sx in (-1, 1):
        cartoon_eye(f"PCEye{sx}", (2.4 + sx * 0.42, -1.4, 6.1), 0.35, c, look=(0, -1, 0.2))
    prism("Banner", M("violet"), rounded_rect_pts(12, 2.2, 0.8), 0.8, loc=(0, 3.2, 10.0), bevel=0.15, coll=c)
    text3d("BannerText", "BRAINROPEDIA", M("white"), loc=(0, 2.75, 10.0), size=1.3, extrude=0.08, bevel=0.02, coll=c)
    for side in (-1, 1):
        cylinder(f"BannerPole{side}", M("ink"), (side * 5.5, 3.6, 5.5), r=0.25, depth=9, coll=c)
    for i in range(10):
        a = 2 * math.pi * i / 10
        sphere(f"GLOW_Sparkle{i}", NEON(["yellow", "cyan", "pink"][i % 3], 5), (4.2 * math.cos(a), 4.2 * math.sin(a), 6.5 + 1.5 * math.sin(3 * a)), (0.25, 0.25, 0.25), coll=c)
    return c


def shop_stand():
    """Boutique des gamepasses (hub) : comptoir rayé + mur de 5 vitrines, une par gamepass
    (x2 Revenus, Auto Fusion, Lucky, VIP, +2 Places). E devant le comptoir ouvre la boutique dans le jeu."""
    c = new_asset("Struct", "ShopStand")
    W = 17.0
    box("Counter", M("white"), (0, -1.2, 1.8), (W, 3.6, 3.6), bevel=0.4, coll=c)
    box("CounterTop", M("pink"), (0, -1.4, 3.75), (W + 0.6, 4.4, 0.4), bevel=0.15, coll=c)
    for i in range(6):  # bandes colorées sur l'avant du comptoir
        box(f"CounterBand{i}", M(["yellow", "pink", "lime", "cyan", "violet", "yellow"][i]), (-7 + i * 2.8, -3.05, 1.8), (1.2, 0.1, 2.6), bevel=0.05, coll=c)
    # mur du fond avec les vitrines
    box("BackWall", M("purple_dk"), (0, 1.6, 5.5), (W, 1.0, 11.0), bevel=0.3, coll=c)
    box("BackTrim", M("purple"), (0, 1.0, 10.9), (W + 0.4, 0.6, 0.5), bevel=0.15, coll=c)
    for side in (-1, 1):
        box(f"Pole{side}", M("ink"), (side * (W / 2 - 0.3), -3.1, 6.0), (0.5, 0.5, 8.0), bevel=0.1, coll=c)
    n = int(W / 1.55)
    for i in range(n):  # auvent rayé
        x = -W / 2 + 0.78 + i * 1.55
        box(f"Awning{i}", M("pink" if i % 2 else "white"), (x, -1.3, 10.2), (1.55, 6.0, 0.4), rot=(math.radians(-14), 0, 0), bevel=0.08, coll=c)
        sphere(f"AwningScallop{i}", M("pink" if i % 2 else "white"), (x, -4.2, 9.45), (0.77, 0.3, 0.55), coll=c)
    prism("Sign", M("yellow"), rounded_rect_pts(11, 2.4, 0.9), 0.6, loc=(0, 1.0, 12.6), bevel=0.15, coll=c)
    text3d("SignText", "BOUTIQUE", M("purple"), loc=(0, 0.6, 12.55), size=1.6, extrude=0.12, bevel=0.03, coll=c)
    sphere("GLOW_SignStar", NEON("pink", 5), (5.5, 0.6, 13.6), (0.35, 0.3, 0.35), coll=c)
    # 5 vitrines
    tiles = [("x2", "yellow"), ("AUTO", "pink"), ("LUCKY", "green"), ("VIP", "cyan"), ("+2", "violet")]
    for i, (txt, col) in enumerate(tiles):
        x = -6.6 + i * 3.3
        z = 6.3
        prism(f"Tile{i}", M(col, coat=1.0), rounded_rect_pts(2.9, 3.6, 0.6), 0.4, loc=(x, 1.0, z), bevel=0.1, coll=c)
        prism(f"TileBack{i}", M("ink"), rounded_rect_pts(3.2, 3.9, 0.7), 0.2, loc=(x, 1.15, z), coll=c)
        prism(f"TileFace{i}", M("navy"), rounded_rect_pts(2.5, 2.2, 0.5), 0.1, loc=(x, 0.78, z + 0.45), coll=c)
        text3d(f"TileTxt{i}", txt, M("white"), loc=(x, 0.7, z - 1.15), size=0.8 if len(txt) <= 2 else 0.55, extrude=0.05, bevel=0.01, coll=c)
        ix, iy, iz = x, 0.6, z + 0.45
        if i == 0:  # pièce BrainCoin dorée
            cylinder("IconCoin", M("yellow", metal=0.6, rough=0.2), (ix, iy, iz), r=0.75, depth=0.18, rot=(math.radians(90), 0, 0), bevel=0.05, coll=c)
            torus("IconCoinRim", M("orange", metal=0.5, rough=0.25), (ix, iy - 0.1, iz), R=0.6, r=0.06, rot=(math.radians(90), 0, 0), coll=c)
        elif i == 1:  # hélice ADN
            for k in range(6):
                t = k / 5.0
                zz = iz - 0.75 + 1.5 * t
                dx = 0.45 * math.cos(t * math.pi * 2)
                sphere(f"IconDnaA{k}", M("pink_lt"), (ix + dx, iy, zz), (0.16, 0.16, 0.16), coll=c)
                sphere(f"IconDnaB{k}", M("white"), (ix - dx, iy, zz), (0.16, 0.16, 0.16), coll=c)
                box(f"IconDnaBar{k}", M("pink"), (ix, iy + 0.05, zz), (abs(2 * dx) + 0.05, 0.06, 0.07), bevel=0.0, coll=c)
        elif i == 2:  # trèfle à 4 feuilles
            for k in range(4):
                a = math.pi / 4 + k * math.pi / 2
                sphere(f"IconClover{k}", M("lime"), (ix + 0.32 * math.cos(a), iy, iz + 0.15 + 0.32 * math.sin(a)), (0.34, 0.1, 0.34), coll=c)
            box("IconCloverStem", M("green"), (ix + 0.12, iy, iz - 0.45), (0.1, 0.08, 0.6), rot=(0, math.radians(-20), 0), bevel=0.03, coll=c)
        elif i == 3:  # étoile VIP + couronne
            prism("IconStar", M("yellow", coat=1.0, emit=0.6), star_pts(0.8, 0.36), 0.18, loc=(ix, iy, iz), bevel=0.04, coll=c)
        else:  # caisse « 2 places »
            box("IconCrate", M("orange"), (ix, iy, iz - 0.05), (1.2, 0.3, 1.0), bevel=0.08, coll=c)
            for k in (-1, 1):
                box(f"IconCrateBand{k}", M("ink"), (ix + k * 0.35, iy - 0.17, iz - 0.05), (0.12, 0.05, 1.0), bevel=0.0, coll=c)
            text3d("IconCratePlus", "+", M("white"), loc=(ix, iy - 0.25, iz + 0.75), size=0.6, extrude=0.04, bevel=0.01, coll=c)
        sphere(f"GLOW_TileLight{i}", NEON(col, 5), (x, 0.6, z + 2.25), (0.25, 0.2, 0.25), coll=c)
    # petits Brainrots-cadeaux sur le comptoir (boîtes à rubans)
    for i, (x, col) in enumerate(((-7.6, "cyan"), (7.6, "lime"))):
        box(f"GiftBox{i}", M(col), (x, -1.6, 4.55), (1.2, 1.2, 1.2), bevel=0.12, coll=c)
        box(f"GiftRibbonA{i}", M("pink"), (x, -1.6, 4.55), (1.25, 0.25, 1.25), bevel=0.04, coll=c)
        box(f"GiftRibbonB{i}", M("pink"), (x, -1.6, 4.55), (0.25, 1.25, 1.25), bevel=0.04, coll=c)
        sphere(f"GiftBow{i}", M("pink_lt"), (x, -1.6, 5.3), (0.35, 0.35, 0.25), coll=c)
    box("GLOW_CounterLine", NEON("lime", 4), (0, -3.15, 3.4), (W - 0.6, 0.12, 0.12), bevel=0.0, coll=c)
    return c


def giant_monitor():
    c = new_asset("Struct", "GiantMonitor")
    box("Case", M("#efe6d2", rough=0.45), (0, 0, 11), (20, 14, 14), bevel=2.0, coll=c)
    box("Back", M("#d8ccb2", rough=0.5), (0, 7, 10.5), (14, 6, 10), bevel=2.0, coll=c)
    prism("Bezel", M("#cfc3a8"), rounded_rect_pts(17, 11.6, 2.0), 0.4, loc=(0, -7.05, 11.3), bevel=0.2, coll=c)
    prism("SCREEN_Big", screen_mat("BigCRT", "grid", "#081a3e", PAL["cyan"], 2.6, 0.8), rounded_rect_pts(15, 9.6, 1.6), 0.05, loc=(0, -7.3, 11.4), coll=c)
    for sx in (-1, 1):
        sphere(f"Eye{sx}", NEON("cyan", 7), (sx * 3.0, -7.45, 13.0), (0.9, 0.15, 1.5), coll=c)
    t = torus("Smile", NEON("cyan", 7), (0, -7.45, 11.2), R=3.4, r=0.35, coll=c, segs=32, arc=0.5)
    t.rotation_euler = (math.radians(90), math.radians(180), 0)
    for i in range(3):
        cylinder(f"Knob{i}", M(["red", "yellow", "lime"][i]), (7.5, -7.3, 6.2 + 0.0 * i - 0.0), r=0.45, depth=0.5, rot=(math.radians(90), 0, 0), coll=c)
    box("Stand", M("#d8ccb2"), (0, 0, 2.2), (8, 6, 4.4), bevel=0.8, coll=c)
    # clavier géant en escalier devant
    box("Keyboard", M("#e9e1cf"), (0, -12, 0.7), (18, 6, 1.4), bevel=0.4, coll=c)
    R = rng(91)
    for r_ in range(3):
        for k in range(10):
            col = R.choice(["#ffffff", "#ffffff", "pink", "cyan", "yellow"])
            box(f"Key{r_}_{k}", M(col, rough=0.35), (-7.65 + k * 1.7, -13.8 + r_ * 1.8, 1.7), (1.4, 1.4, 0.7), bevel=0.25, segments=2, coll=c)
    sphere("Ant", METAL(), (0, 1, 18.5), (1.0, 1.0, 0.6), coll=c)
    for sx in (-1, 1):
        cylinder(f"AntRod{sx}", METAL(), (sx * 2.5, 1, 21.5), r=0.18, depth=7, rot=(0, math.radians(sx * 22), 0), coll=c)
        sphere(f"GLOW_AntBall{sx}", NEON("pink", 6), (sx * 3.8, 1, 24.7), (0.6, 0.6, 0.6), coll=c)
    return c


def hub_island(assets):
    c = new_asset("Hub", "HubIsland")
    island_layers(c, radius=HUB_R, prefix="Hub", grass="#3be3a0")
    # place centrale : anneaux de dalles
    for i, (r, col) in enumerate(((30, "#b9acff"), (22, "#ffd1ec"), (14, "#9d8bf2"))):
        cylinder(f"Plaza{i}", M(col, rough=0.45, coat=0.4), (0, 0, 0.15 + 0.05 * i), r=r, depth=0.3, segs=96, bevel=0.08, coll=c)
    for k in range(24):
        a = 2 * math.pi * k / 24
        box(f"PlazaTile{k}", M("white" if k % 2 else "#ffe9a8", rough=0.4), (26 * math.cos(a), 26 * math.sin(a), 0.36), (5.5, 1.6, 0.1),
            rot=(0, 0, a + math.pi / 2), bevel=0.05, coll=c)
    # chemins vers les 6 passerelles
    for ang in PLOT_ANGLES:
        a = math.radians(ang)
        for k in range(4):
            r = 32 + k * 4.5
            box(f"Path{ang}_{k}", M("#ffe2f4", rough=0.5), (r * math.cos(a), r * math.sin(a), 0.15), (3.6, 7, 0.3), rot=(0, 0, a + math.pi / 2), bevel=0.1, coll=c)

    def P(asset, ang, r, face_center=True, rz_extra=0, z=0.3, s=1.0):
        a = math.radians(ang)
        rz = (ang - 90 if face_center else ang) + rz_extra
        place(asset, (r * math.cos(a), r * math.sin(a), z), rz, s, parent_coll=c)

    place(assets["brain"], (0, 0, 0.3), 0, parent_coll=c)
    for i, (ang, r) in enumerate(((235, 18), (300, 19), (20, 20), (160, 18), (95, 22), (262, 26))):
        P(assets["brainrots"][i % len(assets["brainrots"])], ang, r, rz_extra=180 + (i * 37) % 60 - 30, s=1.0, z=0.45)
    P(assets["title"], 90, 38, z=0.3)
    P(assets["lb"][0], 25, 34)
    P(assets["lb"][1], 37, 38, rz_extra=0)
    P(assets["lb"][2], 49, 34)
    P(assets["codex"], 150, 33)
    P(assets["portal"], 210, 34)
    P(assets["shop"], 270, 36)
    P(assets["monitor"], 330, 35, s=0.9)
    R = rng(5)
    for i, ang in enumerate(range(10, 360, 20)):
        if any(abs(((ang - p + 180) % 360) - 180) < 9 for p in PLOT_ANGLES):
            continue
        tree = assets["trees"][i % len(assets["trees"])]
        P(tree, ang, 46 + R.uniform(-1.5, 1.5), rz_extra=R.uniform(0, 360), z=0)
    for i, ang in enumerate(range(0, 360, 15)):
        if any(abs(((ang - p + 180) % 360) - 180) < 8 for p in PLOT_ANGLES):
            continue
        b = (assets["bushes"] + assets["pix"])[i % (len(assets["bushes"]) + len(assets["pix"]))]
        P(b, ang + 7, 41.5, rz_extra=i * 40, z=0)
    for ang in PLOT_ANGLES:
        for d in (-9, 9):
            P(assets["lamp"], ang + d, 44, z=0)
    for i, ang in enumerate((120, 180, 300)):
        P(assets["bench"], ang + 12, 24, z=0.3)
    place(assets["bottom_hub"], (0, 0, -5.0), 0, parent_coll=c)
    for ang in (75, 195, 315):
        a = math.radians(ang)
        place(assets["fall"], ((HUB_R + 0.5) * math.cos(a), (HUB_R + 0.5) * math.sin(a), -1.0), ang - 90, parent_coll=c)
    return c


# ------------------------------------------------------------------ ciel / environnement
def sky_dressing(assets, seed=1):
    L = level_coll()
    R = rng(seed)
    data_sea = grid_floor_mat()
    cylinder("DataSea", data_sea, (0, 0, -170), r=3000, depth=1.0, segs=64, coll=L)
    # nuages de pixels
    for i in range(26):
        a = R.uniform(0, 6.28)
        r = R.uniform(150, 420)
        place(assets["clouds"][i % len(assets["clouds"])], (r * math.cos(a), r * math.sin(a), R.uniform(-30, 90)), R.uniform(0, 360), R.uniform(1.4, 3.0))
    # fenêtres de navigateur géantes
    for i in range(10):
        a = math.radians(i * 36 + R.uniform(-10, 10))
        r = R.uniform(230, 330)
        place(assets["browsers"][i % len(assets["browsers"])], (r * math.cos(a), r * math.sin(a), R.uniform(25, 85)), math.degrees(a) + 90, R.uniform(2.2, 3.2))
    # icônes flottantes (proches)
    spots = []
    for i in range(30):
        a = R.uniform(0, 6.28)
        r = R.uniform(60, 260)
        spots.append((r * math.cos(a), r * math.sin(a), R.uniform(40, 80)))
    for i, p in enumerate(spots):
        e = place(assets["icons"][i % len(assets["icons"])], p, math.degrees(math.atan2(p[1], p[0])) + 90 + R.uniform(-30, 30), R.uniform(1.2, 2.2))
        e.rotation_euler.x = math.radians(R.uniform(-15, 15))
    # petites îles flottantes au loin
    for i in range(7):
        a = math.radians(30 + i * 51 + R.uniform(-8, 8))
        r = R.uniform(260, 360)
        x, y, z = r * math.cos(a), r * math.sin(a), R.uniform(-40, 10)
        s = R.uniform(0.25, 0.4)
        place(assets["mini_island"], (x, y, z), R.uniform(0, 360), s)


def mini_island(trees, crys):
    c = new_asset("Island", "MiniIsland")
    island_layers(c, radius=30, prefix="Mini", grass="#5ff0b5")
    place(trees[0], (-8, 4, 0), 0, parent_coll=c)
    place(trees[2], (9, -6, 0), 120, 1.2, parent_coll=c)
    place(crys[0], (2, 10, 0), 0, 2.0, parent_coll=c)
    return c


# ------------------------------------------------------------------ construction complète
def build_world():
    mach = {f.__name__: f() for f in MC.ALL if f.__name__ != "conveyor"}
    conv = MC.conveyor()
    pads = [MC.buy_pad(t, col) for t, col in (("$15", "lime"), ("$100", "cyan"), ("$500", "yellow"), ("$2K", "orange"), ("$10K", "pink"),
                                              ("$50K", "violet"), ("$250K", "red"), ("$1M", "blue"), ("$5M", "white"))]
    trees = [PR.cyber_tree(i) for i in range(4)]
    bushes = [PR.bush(i) for i in range(3)]
    pix = [PR.pixel_bush(i) for i in range(2)]
    crys = [PR.crystal_cluster(i) for i in range(3)]
    lamp = PR.wifi_lamp()
    fence_seg = PR.fence(8.0, "pink")
    rack = PR.server_rack()
    crt = PR.crt_stack()
    fall = PR.data_fall(36, 4.0, "cyan")
    hall = factory_hall()
    gate = plot_gate()
    bottom_plot = island_bottom("PlotBottom", PLOT_HALF * 0.98, PLOT_HALF * 0.98, 40, 3, square=True)
    bottom_hub = island_bottom("HubBottom", HUB_R * 0.98, HUB_R * 0.98, 46, 9)
    brainrots = [brainrot_asset("Banana", "TV", "Crown"), brainrot_asset("Shark", "Shark", "Sunglasses"), brainrot_asset("Toilet", "Crocodile", "Sunglasses"),
                 brainrot_asset("Crocodile", "Banana", "Wings"), brainrot_asset("Shark", "TV", "Rocket"), brainrot_asset("Banana", "Shark", "Crown")]
    extra = dict(board=upgrade_board(), brainrots=brainrots, coin=PR.coin(), crates=[PR.crate_stack(0), PR.crate_stack(1)], barrels=PR.barrels())
    plot = player_plot(conv, mach, pads, trees, bushes, pix, lamp, fence_seg, gate, hall, rack, crt, crys, fall, bottom_plot, extra)
    hub_assets = dict(brain=brain_statue(), title=title_sign(),
                      lb=[leaderboard("RICHESSE", "yellow", "coin"), leaderboard("REBIRTHS", "lime", "rebirth"), leaderboard("CODEX", "violet", "book")],
                      codex=codex_book(), portal=rebirth_portal(), shop=shop_stand(), monitor=giant_monitor(), trees=trees, bushes=bushes,
                      pix=pix, lamp=lamp, bench=PR.bench(), bottom_hub=bottom_hub, fall=fall, brainrots=brainrots)
    hub = hub_island(hub_assets)
    bridge = PR.light_bridge(BRIDGE_LEN + 4, 8)
    place(hub, (0, 0, 0))
    for ang in PLOT_ANGLES:
        a = math.radians(ang)
        place(plot, (PLOT_DIST * math.cos(a), PLOT_DIST * math.sin(a), 0), ang - 90)
        rm = HUB_R + BRIDGE_LEN / 2 - 1
        place(bridge, (rm * math.cos(a), rm * math.sin(a), 0.0), ang - 90)
    sky_assets = dict(clouds=[PR.pixel_cloud(i) for i in range(3)], browsers=[PR.browser_window(i) for i in range(4)],
                      icons=[f() for f in PR.ICONS], mini_island=mini_island(trees, crys))
    sky_dressing(sky_assets)
    return dict(plot=plot, hub=hub, machines=mach, conveyor=conv)
