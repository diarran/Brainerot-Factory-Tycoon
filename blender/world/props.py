"""Décor du Monde 1 « Internet Dimension » : arbres câblés, icônes flottantes, fenêtres de navigateur,
lampadaires wifi, serveurs, cristaux, nuages de pixels, barrières, etc.
Chaque fonction crée un asset (Collection) à l'origine, posé au sol."""
import math
from mathutils import Vector
from world_lib import (M, NEON, METAL, GLASS, PAL, screen_mat, new_asset, sphere, box, cylinder, torus, tube, prism,
                       rounded_rect_pts, heart_pts, star_pts, text3d, chevrons, pipe, cable, rng, cartoon_eye)


# ------------------------------------------------------------------ végétation numérique
def cyber_tree(variant=0):
    """Arbre stylisé : tronc torsadé façon câble, feuillage en grappes de boules douces."""
    pal = [("pink", "pink_lt", "#ffd1ec"), ("cyan", "#7ff3ff", "#d4fbff"), ("lime", "#b6ff8f", "#eaffd9"), ("violet", "#c7a2ff", "#efe4ff")][variant % 4]
    c = new_asset("Prop", f"Tree{variant}")
    R = rng(100 + variant)
    h = 9 + R.uniform(-1, 2)
    bark = M("#5a3fa8", rough=0.6)
    # tronc torsadé (3 brins)
    for k in range(3):
        pts, rad = [], []
        for i in range(9):
            t = i / 8
            a = 2 * math.pi * k / 3 + t * 2.4
            r = 0.55 * (1 - 0.5 * t)
            pts.append((r * math.cos(a), r * math.sin(a), t * h))
            rad.append(0.5 * (1 - 0.45 * t))
        tube(f"Trunk{k}", bark, pts, rad, coll=c, segs=10)
    # racines
    for k in range(4):
        a = 2 * math.pi * k / 4 + 0.4
        tube(f"Root{k}", bark, [(0, 0, 0.9), (1.2 * math.cos(a), 1.2 * math.sin(a), 0.3), (1.9 * math.cos(a), 1.9 * math.sin(a), 0.0)], [0.4, 0.3, 0.15], coll=c, segs=8)
    # feuillage
    cols = [M(pal[0], rough=0.55, coat=0.2), M(pal[1], rough=0.55, coat=0.2), M(pal[2], rough=0.55, coat=0.2)]
    centers = [(0, 0, h + 1.0, 3.4)]
    for i in range(7):
        a = 2 * math.pi * i / 7 + R.uniform(-0.3, 0.3)
        r = R.uniform(2.2, 3.2)
        centers.append((r * math.cos(a), r * math.sin(a), h + R.uniform(-0.6, 1.6), R.uniform(1.9, 2.6)))
    for i in range(4):
        a = R.uniform(0, 6.28)
        centers.append((1.3 * math.cos(a), 1.3 * math.sin(a), h + R.uniform(2.5, 3.5), R.uniform(1.6, 2.2)))
    for i, (x, y, z, r) in enumerate(centers):
        sphere(f"Leaf{i}", cols[i % 3 if i else 0], (x, y, z), (r, r, r * 0.88), segs=24, rings=14, coll=c)
    # baies lumineuses
    for i in range(8):
        a = R.uniform(0, 6.28)
        r = R.uniform(2.6, 3.8)
        sphere(f"GLOW_Berry{i}", NEON("white" if variant % 2 else "yellow", 3), (r * math.cos(a), r * math.sin(a), h + R.uniform(-0.8, 1.8)), (0.25, 0.25, 0.25), segs=10, rings=6, coll=c)
    return c


def bush(variant=0):
    c = new_asset("Prop", f"Bush{variant}")
    R = rng(200 + variant)
    cols = [["green", "lime"], ["pink", "pink_lt"], ["cyan_dk", "cyan"]][variant % 3]
    for i in range(5):
        a = 2 * math.pi * i / 5
        r = R.uniform(1.0, 1.4)
        sphere(f"B{i}", M(cols[i % 2], rough=0.6, coat=0.2), (1.1 * math.cos(a), 1.1 * math.sin(a), r * 0.75), (r, r, r * 0.85), segs=20, rings=12, coll=c)
    sphere("Btop", M(cols[1], rough=0.6, coat=0.2), (0, 0, 1.6), (1.4, 1.4, 1.2), segs=20, rings=12, coll=c)
    return c


def pixel_bush(variant=0):
    """Buisson en cubes (pixels) – rappel du monde numérique."""
    c = new_asset("Prop", f"PixelBush{variant}")
    R = rng(300 + variant)
    cols = [("green", "lime", "#c8ff9a"), ("violet", "pink", "pink_lt")][variant % 2]
    for i in range(16):
        x, y = R.randint(-2, 2), R.randint(-2, 2)
        zmax = 3 - (abs(x) + abs(y)) * 0.6
        if zmax <= 0:
            continue
        z = R.randint(0, max(0, int(zmax)))
        box(f"P{i}", M(cols[R.randrange(3)], rough=0.5), (x * 0.9, y * 0.9, 0.45 + z * 0.9), (0.9, 0.9, 0.9), bevel=0.08, segments=2, coll=c)
    box("Core", M(cols[0], rough=0.5), (0, 0, 0.9), (2.6, 2.6, 1.8), bevel=0.1, segments=2, coll=c)
    return c


def crystal_cluster(variant=0):
    c = new_asset("Prop", f"Crystal{variant}")
    R = rng(400 + variant)
    col = ["cyan", "pink", "violet"][variant % 3]
    for i in range(6):
        h = R.uniform(1.5, 4.0)
        r = R.uniform(0.35, 0.7)
        a = R.uniform(0, 6.28)
        d = 0 if i == 0 else R.uniform(0.5, 1.3)
        ob = cylinder(f"Cr{i}", M(col, emit=1.8, rough=0.1, coat=1.0), (d * math.cos(a), d * math.sin(a), h / 2), r=r, r2=0.02, depth=h, segs=6, coll=c)
        ob.rotation_euler = (R.uniform(-0.35, 0.35), R.uniform(-0.35, 0.35), R.uniform(0, 6))
    return c


# ------------------------------------------------------------------ éclairage / mobilier
def wifi_lamp():
    c = new_asset("Prop", "WifiLamp")
    cylinder("Base", M("ink"), (0, 0, 0.3), r=0.8, depth=0.6, bevel=0.1, coll=c)
    cylinder("Pole", M("purple_dk", metal=0.4), (0, 0, 4.2), r=0.18, depth=7.6, coll=c)
    torus("PoleRing", M("pink"), (0, 0, 1.2), R=0.25, r=0.08, coll=c)
    sphere("GLOW_Bulb", NEON("#fff2b0", 8), (0, 0, 8.4), (0.55, 0.55, 0.55), coll=c)
    cylinder("Cap", M("pink"), (0, 0, 9.0), r=0.7, r2=0.2, depth=0.5, coll=c)
    # symbole wifi au-dessus
    for i, R_ in enumerate((0.5, 0.95, 1.4)):
        t = torus(f"GLOW_Wifi{i}", NEON("cyan", 5), (0, 0, 9.4), R=R_, r=0.1, coll=c, segs=24, arc=0.25)
        t.rotation_euler = (math.radians(90), math.radians(-45), 0)
    sphere("GLOW_WifiDot", NEON("cyan", 5), (0, 0, 9.45), (0.16, 0.16, 0.16), coll=c)
    return c


def bench():
    c = new_asset("Prop", "Bench")
    for i in range(3):
        box(f"Slat{i}", M("pink"), (0, -0.4 + 0.4 * i, 1.4), (4.0, 0.35, 0.18), bevel=0.06, coll=c)
    for i in range(2):
        box(f"Back{i}", M("pink"), (0, 0.55, 1.9 + 0.45 * i), (4.0, 0.12, 0.3), bevel=0.05, coll=c)
    for sx in (-1, 1):
        box(f"Leg{sx}", M("ink"), (sx * 1.7, 0.05, 0.7), (0.25, 1.3, 1.4), bevel=0.08, coll=c)
    return c


def server_rack():
    c = new_asset("Prop", "ServerRack")
    box("Body", M("navy"), (0, 0, 3.2), (2.6, 2.2, 6.4), bevel=0.25, coll=c)
    R = rng(55)
    for i in range(7):
        z = 0.9 + i * 0.8
        box(f"Unit{i}", M("ink"), (0, -1.08, z), (2.2, 0.1, 0.6), bevel=0.04, coll=c)
        for j in range(4):
            sphere(f"GLOW_Led{i}{j}", NEON(R.choice(["lime", "cyan", "pink", "yellow"]), 6), (-0.8 + 0.25 * j, -1.15, z), (0.07, 0.04, 0.07), segs=8, rings=6, coll=c)
        box(f"Slot{i}", M("steel_dk"), (0.5, -1.15, z), (0.9, 0.05, 0.12), bevel=0.0, coll=c)
    box("Top", M("cyan_dk"), (0, 0, 6.45), (2.4, 2.0, 0.15), bevel=0.05, coll=c)
    return c


def crt_stack():
    """Pile de vieux écrans cathodiques (internet chaotique)."""
    c = new_asset("Prop", "CrtStack")
    specs = [((0, 0, 0), 3.0, "code", "lime"), ((3.2, 0.3, 0), 2.6, "glitch", "pink"), ((1.4, 0.2, 2.9), 2.8, "grid", "cyan"), ((-1.5, -0.2, 0), 2.2, "wave", "yellow")]
    for i, ((x, y, z), s, kind, glow) in enumerate(specs):
        rz = (i - 1.5) * 0.18
        case = box(f"Case{i}", M(["#e8e2d0", "#c9c3b0", "purple", "steel"][i], rough=0.5), (x, y, z + s * 0.45), (s, s * 0.9, s * 0.9), rot=(0, 0, rz), bevel=0.25 * s / 3, coll=c)
        d = Vector((0, -s * 0.46, 0))
        d.rotate(case.rotation_euler)
        prism(f"SCREEN_Crt{i}", screen_mat(f"Crt{i}", kind, "#081028", PAL.get(glow, glow), 3.0, 0.6), rounded_rect_pts(s * 0.75, s * 0.58, 0.25 * s / 3), 0.05,
              loc=(x + d.x, y + d.y, z + s * 0.48), rot=(0, 0, rz), coll=c)
    return c


def fence(length=8.0, color="pink"):
    c = new_asset("Prop", f"Fence_{color}")
    for x in (-length / 2, length / 2):
        cylinder(f"Post{x:+.0f}", M("ink"), (x, 0, 1.3), r=0.3, depth=2.6, bevel=0.08, coll=c)
        sphere(f"GLOW_PostCap{x:+.0f}", NEON(color, 5), (x, 0, 2.75), (0.32, 0.32, 0.32), coll=c)
    for z in (1.0, 2.0):
        box(f"Rail{z:.0f}", M("white"), (0, 0, z), (length, 0.25, 0.3), bevel=0.1, coll=c)
    box("GLOW_RailLight", NEON(color, 4), (0, -0.14, 1.5), (length - 0.6, 0.05, 0.1), bevel=0.0, coll=c)
    return c


# ------------------------------------------------------------------ icônes d'internet flottantes
def icon_heart():
    c = new_asset("Icon", "Heart")
    prism("Heart", M("red", coat=1.0, rough=0.15), heart_pts(2.2), 1.0, bevel=0.3, coll=c)
    prism("HeartShine", M("white", emit=1.5), rounded_rect_pts(0.45, 0.8, 0.2), 0.1, loc=(-0.9, -0.85, 0.7), rot=(0, math.radians(-30), 0), coll=c)
    return c


def icon_play():
    c = new_asset("Icon", "Play")
    prism("Button", M("red", coat=1.0, rough=0.15), rounded_rect_pts(4.4, 3.1, 1.0), 0.9, bevel=0.25, coll=c)
    prism("Triangle", M("white", coat=1.0), [(-0.6, 0.85), (-0.6, -0.85), (0.95, 0)], 0.4, loc=(0.1, -0.6, 0), bevel=0.12, coll=c)
    return c


def icon_cursor():
    c = new_asset("Icon", "Cursor")
    pts = [(0, 0), (0, -3.4), (0.85, -2.6), (1.5, -4.0), (2.1, -3.7), (1.45, -2.35), (2.5, -2.35)]
    prism("Outline", M("ink"), pts, 0.5, bevel=0.15, coll=c)
    prism("Fill", M("white", coat=1.0), [(x * 0.82 + 0.2, y * 0.82 - 0.35) for x, y in pts], 0.6, bevel=0.08, coll=c)
    return c


def icon_wifi():
    c = new_asset("Icon", "Wifi")
    for i, R_ in enumerate((0.9, 1.7, 2.5)):
        t = torus(f"Arc{i}", M("cyan", coat=1.0, emit=0.8), (0, 0, -1.2), R=R_, r=0.26, coll=c, segs=32, arc=0.25)
        t.rotation_euler = (math.radians(90), math.radians(-45), 0)
    sphere("Dot", M("cyan", coat=1.0, emit=0.8), (0, 0, -1.2), (0.38, 0.38, 0.38), coll=c)
    return c


def icon_like():
    c = new_asset("Icon", "Like")
    cylinder("Disc", M("blue", coat=1.0, rough=0.15), (0, 0, 0), r=2.0, depth=0.8, rot=(math.radians(90), 0, 0), bevel=0.25, coll=c)
    # pouce stylisé
    prism("Thumb", M("white"), [(-0.9, -1.0), (0.9, -1.0), (1.0, 0.2), (0.2, 0.25), (0.35, 1.2), (0.0, 1.3), (-0.5, 0.25), (-0.9, 0.2)], 0.3, loc=(0.1, -0.5, -0.05), bevel=0.1, coll=c)
    box("Cuff", M("white"), (-1.25, -0.5, -0.4), (0.45, 0.3, 1.3), bevel=0.1, coll=c)
    return c


def icon_emoji():
    c = new_asset("Icon", "Emoji")
    sphere("Face", M("yellow", coat=1.0, rough=0.2), (0, 0, 0), (2.0, 1.4, 2.0), coll=c)
    for sx in (-1, 1):
        sphere(f"Eye{sx}", M("ink"), (sx * 0.65, -1.25, 0.45), (0.25, 0.15, 0.4), coll=c)
    t = torus("Smile", M("ink"), (0, -1.15, -0.25), R=0.9, r=0.13, coll=c, segs=24, arc=0.5)
    t.rotation_euler = (math.radians(90), math.radians(180), 0)
    for sx in (-1, 1):
        sphere(f"Cheek{sx}", M("#ff8a6a"), (sx * 1.25, -1.0, -0.15), (0.35, 0.12, 0.22), coll=c)
    return c


def icon_loading():
    c = new_asset("Icon", "Loading")
    for i in range(8):
        a = 2 * math.pi * i / 8
        s = 0.25 + 0.05 * i
        sphere(f"Dot{i}", M("white", emit=0.3 + 0.35 * i, coat=1.0), (1.8 * math.cos(a), 0, 1.8 * math.sin(a)), (s, s, s), coll=c)
    return c


def icon_at():
    c = new_asset("Icon", "At")
    text3d("At", "@", M("lime", coat=1.0, emit=0.6), size=5.0, extrude=0.4, bevel=0.1, coll=c)
    return c


def icon_bell():
    c = new_asset("Icon", "Bell")
    sphere("Bell", M("yellow", coat=1.0, metal=0.3), (0, 0, 0.3), (1.4, 1.4, 1.6), coll=c, fn=lambda v: v if v.z > -0.2 else Vector((v.x * 1.25, v.y * 1.25, -0.2)))
    sphere("Clapper", M("orange"), (0, 0, -0.7), (0.45, 0.45, 0.45), coll=c)
    sphere("Badge", M("red"), (1.2, -0.6, 1.4), (0.65, 0.3, 0.65), coll=c)
    text3d("BadgeN", "99+", M("white"), loc=(1.2, -0.92, 1.4), size=0.45, extrude=0.03, bevel=0.0, coll=c)
    return c


ICONS = [icon_heart, icon_play, icon_cursor, icon_wifi, icon_like, icon_emoji, icon_loading, icon_at, icon_bell]


# ------------------------------------------------------------------ ciel
def pixel_cloud(variant=0):
    c = new_asset("Sky", f"PixelCloud{variant}")
    R = rng(500 + variant)
    s = 2.2
    rows = [(-3, 3), (-4, 4), (-5, 5), (-2, 3)]
    for zi, (a, b) in enumerate(rows[:3]):
        for xi in range(a, b + 1):
            if R.random() < 0.15:
                continue
            for yi in (-1, 0, 1):
                box(f"C{zi}_{xi}_{yi}", M("white" if zi > 0 else "#e3dcff", rough=0.7, coat=0.0), (xi * s, yi * s, (2 - zi) * s), (s, s, s), bevel=0.15, segments=2, coll=c)
    return c


def browser_window(variant=0, w=16, h=11):
    """Fenêtre de navigateur géante qui flotte dans le ciel."""
    c = new_asset("Sky", f"Browser{variant}")
    kind, glow = [("code", "cyan"), ("glitch", "pink"), ("wave", "lime"), ("grid", "yellow")][variant % 4]
    prism("Frame", M("white", rough=0.4), rounded_rect_pts(w, h, 0.8), 0.6, bevel=0.15, coll=c)
    prism("TitleBar", M(["purple", "pink", "blue", "teal"][variant % 4]), rounded_rect_pts(w - 0.4, 1.4, 0.5), 0.7, loc=(0, 0, h / 2 - 1.0), coll=c)
    for i, col in enumerate(("red", "yellow", "lime")):
        cylinder(f"Btn{i}", M(col), (-w / 2 + 1.0 + 0.8 * i, -0.4, h / 2 - 1.0), r=0.27, depth=0.15, rot=(math.radians(90), 0, 0), coll=c)
    prism("UrlBar", M("#ece8ff"), rounded_rect_pts(w * 0.55, 0.7, 0.3), 0.72, loc=(0.8, 0, h / 2 - 1.0), coll=c)
    prism("SCREEN_Page", screen_mat(f"Page{variant}", kind, "#101848", PAL[glow], 2.5, 1.0), rounded_rect_pts(w - 1.0, h - 2.6, 0.4), 0.05,
          loc=(0, -0.33, -0.7), coll=c)
    return c


# ------------------------------------------------------------------ dessous des îles
def island_rock(rx, ry, depth=22, seed=0, top_col="#7d5ad6", rock="#5a3aa8", name="IslandRock"):
    """Dessous rocheux en cône arrondi avec cristaux. Retourne la collection (asset)."""
    c = new_asset("Island", name)
    R = rng(seed)

    def shape(v):
        # v sur sphère unitaire ; on aplatit le haut et on étire le bas en cône
        if v.z > 0:
            return Vector((v.x, v.y, v.z * 0.08))
        t = -v.z
        k = 1 - 0.65 * t ** 0.8
        n = 1 + 0.06 * math.sin(7 * math.atan2(v.y, v.x)) + 0.04 * math.sin(13 * math.atan2(v.y, v.x) + 2)
        return Vector((v.x * k * n, v.y * k * n, v.z * 1.0))
    sphere("Rock", M(rock, rough=0.75, coat=0.0), (0, 0, -1.0), (rx, ry, depth), segs=48, rings=24, coll=c, fn=shape)
    sphere("RockBand", M(top_col, rough=0.7, coat=0.0), (0, 0, -1.2), (rx * 1.005, ry * 1.005, depth * 0.18), segs=48, rings=12, coll=c,
           fn=lambda v: Vector((v.x, v.y, min(v.z, 0.0))) if v.z > -0.8 else Vector((v.x * 0.9, v.y * 0.9, -0.8)))
    for i in range(14):
        a = R.uniform(0, 6.28)
        t = R.uniform(0.25, 0.7)
        rr = (1 - 0.65 * t ** 0.8) * 0.98
        x, y, z = rx * rr * math.cos(a), ry * rr * math.sin(a), -1 - t * depth
        h = R.uniform(2.5, 6.0)
        ob = cylinder(f"Crys{i}", M(R.choice(["cyan", "pink", "violet"]), emit=2.0, rough=0.1, coat=1.0), (x, y, z), r=R.uniform(0.6, 1.3), r2=0.05, depth=h, segs=6, coll=c)
        ob.rotation_euler = (Vector((math.cos(a), math.sin(a), -0.6)).to_track_quat("Z", "Y").to_euler())
    # câbles qui pendent
    for i in range(6):
        a = R.uniform(0, 6.28)
        x, y = rx * 0.75 * math.cos(a), ry * 0.75 * math.sin(a)
        L_ = R.uniform(6, 14)
        tube(f"Hang{i}", M(R.choice(["ink", "cyan_dk", "pink"]), rough=0.4), [(x, y, -3), (x * 1.02, y * 1.02, -3 - L_ * 0.5), (x * 0.98, y * 0.98, -3 - L_)], [0.22, 0.2, 0.2], coll=c, segs=8)
        sphere(f"GLOW_HangPlug{i}", NEON(R.choice(["cyan", "lime", "pink"]), 4), (x * 0.98, y * 0.98, -3 - L_ - 0.3), (0.35, 0.35, 0.5), coll=c)
    return c


def data_fall(height=30, w=3.0, color="cyan"):
    """Cascade de données (rideau lumineux) qui tombe du bord d'une île."""
    c = new_asset("Island", f"DataFall_{color}")
    box("SCREEN_Fall", screen_mat(f"Fall_{color}", "code", "#0a1d4a", PAL.get(color, color), 3.0, 0.5), (0, 0, -height / 2), (w, 0.3, height), bevel=0.0, coll=c)
    for i in range(5):
        sphere(f"Splash{i}", M("white", emit=1.0, alpha=0.7), ((i - 2) * 0.7, -0.3, -0.2), (0.7, 0.5, 0.4), coll=c)
    return c


def light_bridge(length=40, w=7):
    """Passerelle lumineuse (axe +Y)."""
    c = new_asset("Struct", f"Bridge{int(length)}")
    box("Deck", M("#3c2d8f", rough=0.35, coat=0.6), (0, 0, -0.4), (w, length, 0.8), bevel=0.2, coll=c)
    box("DeckTop", M("#7b67e8", rough=0.3, coat=0.8), (0, 0, 0.02), (w - 1.2, length, 0.08), bevel=0.0, coll=c)
    for i in range(int(length // 5)):
        y = -length / 2 + 2.5 + i * 5
        chevrons(f"Arrow{i}", NEON("cyan", 4), (0, y, 0.1), n=1, size=1.6, coll=c, axis="Y")
    for side in (-1, 1):
        box(f"Rail{side}", M("white"), (side * (w / 2 - 0.2), 0, 1.6), (0.3, length, 0.3), bevel=0.1, coll=c)
        box(f"GLOW_Edge{side}", NEON("pink", 5), (side * (w / 2 + 0.02), 0, -0.4), (0.08, length, 0.25), bevel=0.0, coll=c)
        for i in range(int(length // 6) + 1):
            y = -length / 2 + i * length / max(1, int(length // 6))
            cylinder(f"Post{side}_{i}", M("ink"), (side * (w / 2 - 0.2), y, 0.8), r=0.18, depth=1.6, coll=c)
            sphere(f"GLOW_PostBall{side}_{i}", NEON("cyan", 5), (side * (w / 2 - 0.2), y, 1.95), (0.25, 0.25, 0.25), coll=c)
    return c


def crate_stack(variant=0):
    c = new_asset("Prop", f"Crates{variant}")
    R = rng(600 + variant)
    spots = [(0, 0, 0), (2.3, 0.2, 0), (1.1, 0.1, 2.1), (-2.2, -0.3, 0)]
    for i, (x, y, z) in enumerate(spots[: 3 + variant % 2]):
        s = 2.1
        rz = R.uniform(-0.2, 0.2)
        cr = box(f"Crate{i}", M(["#ffb347", "#c08cff", "#ffd23f"][(i + variant) % 3], rough=0.55), (x, y, z + s / 2), (s, s, s), rot=(0, 0, rz), bevel=0.18, coll=c)
        for k, zz in enumerate((z + 0.25, z + s - 0.25)):
            box(f"CrateBand{i}{k}", M("ink"), (x, y, zz), (s + 0.06, s + 0.06, 0.18), rot=(0, 0, rz), bevel=0.04, coll=c)
        d = Vector((0, -s / 2 - 0.02, 0))
        d.rotate(cr.rotation_euler)
        prism(f"CrateLogo{i}", NEON(["pink", "cyan", "lime"][i % 3], 2.5), heart_pts(0.5) if i % 2 else star_pts(0.55, 0.25), 0.04,
              loc=(x + d.x, y + d.y, z + s / 2), rot=(0, 0, rz), coll=c)
    return c


def barrels():
    c = new_asset("Prop", "Barrels")
    for i, (x, y, col) in enumerate(((0, 0, "lime"), (1.9, 0.4, "pink"), (0.9, 1.8, "cyan"))):
        cylinder(f"Barrel{i}", M("#3d3a7a", metal=0.4, rough=0.35), (x, y, 1.3), r=0.85, depth=2.6, bevel=0.15, coll=c)
        for zz in (0.6, 2.0):
            torus(f"Hoop{i}{zz:.0f}", M("steel"), (x, y, zz), R=0.86, r=0.08, coll=c)
        cylinder(f"GLOW_Goo{i}", NEON(col, 3), (x, y, 2.62), r=0.7, depth=0.06, coll=c)
        sphere(f"Drip{i}", NEON(col, 3), (x + 0.86, y, 2.3), (0.15, 0.15, 0.35), coll=c)
    return c


def coin():
    c = new_asset("Prop", "BrainCoin")
    cylinder("Coin", M("yellow", metal=0.75, rough=0.2, coat=0.5), (0, 0, 0), r=1.0, depth=0.3, rot=(math.radians(90), 0, 0), bevel=0.08, coll=c)
    torus("CoinRim", M("#ffb300", metal=0.8, rough=0.2), (0, -0.0, 0), R=0.92, r=0.1, rot=(math.radians(90), 0, 0), coll=c)
    text3d("CoinB", "B", M("#c98a00", metal=0.6, rough=0.3), loc=(0, -0.17, 0), size=1.1, extrude=0.05, bevel=0.01, coll=c)
    return c
