"""Build the Blender-authored 3D environments for Ashen Last Exit.

Outputs:
    assets/models/level_b1.glb   concourse, signal room, pharmacy, power room, tunnel
    assets/models/level_b2.glb   platform, relay room, track
    assets/models/train.glb      three-car last evacuation train
    assets/models/train_door.glb sliding door leaf
    art_source/AshenLastExit/AshenLastExit_station.blend
"""
from __future__ import annotations

import math
import random
import sys
from pathlib import Path

TOOLS = Path(__file__).resolve().parent
if str(TOOLS) not in sys.path:
    sys.path.insert(0, str(TOOLS))

import bpy
from mathutils import Vector
from bl_helpers import *  # noqa

random.seed(1907)
scene = reset()

C_B1 = new_collection("B1_LEVEL")
C_B2 = new_collection("B2_LEVEL")
C_TRAIN = new_collection("TRAIN_STATIC")
C_DOOR = new_collection("TRAIN_DOOR")

# ---------------------------------------------------------------------------
# Materials
# ---------------------------------------------------------------------------
M_FLOOR = image_mat("FloorTile", "tiles_floor.png", "texture", rough=0.32, normal_name="tiles_floor_n.png", backface=False)
M_WALL = image_mat("WallTile", "tiles_wall.png", "texture", rough=0.48, normal_name="tiles_wall_n.png", backface=False)
M_CONC = image_mat("Concrete", "concrete.png", "texture", rough=0.82, normal_name="concrete_n.png", backface=False)
M_CEIL = image_mat("CeilingPanel", "ceiling.png", "texture", rough=0.86, backface=False)
M_PLAT = image_mat("PlatformFloor", "platform_floor.png", "texture", rough=0.34, normal_name="platform_floor_n.png", backface=False)
M_METAL = image_mat("MetalTeal", "metal_teal.png", "texture", rough=0.46, metallic=0.45)
M_METAL_DARK = image_mat("MetalDark", "metal_dark.png", "texture", rough=0.42, metallic=0.6)
M_RUST = image_mat("RustMetal", "rust.png", "texture", rough=0.8, metallic=0.25)
M_HAZARD = image_mat("HazardStripe", "hazard.png", "texture", rough=0.62)
M_SPORE = image_mat("SporeTissue", "spore_tissue.png", "texture", rough=0.72)
M_TRAIN = image_mat("TrainSkin", "train_skin.png", "texture", rough=0.42, metallic=0.35)
M_TRAIN_DARK = solid("TrainDark", "#182326", 0.48, 0.55)
M_TRIM_ORANGE = solid("OrangeTrim", "#d75b23", 0.42, 0.25, "#d75b23", 0.35)
M_TRIM_DIM = solid("OrangeTrimDim", "#8d4020", 0.5, 0.2)
M_STEEL = solid("SteelBright", "#8b9792", 0.28, 0.85)
M_STEEL_DIM = solid("SteelDim", "#4c5a58", 0.42, 0.65)
M_BLACK = solid("RubberBlack", "#090d0e", 0.72)
M_PLASTIC = solid("DarkPlastic", "#131c1e", 0.5)
M_DESK = solid("DeskLaminate", "#4e4335", 0.62)
M_DESK_TOP = solid("DeskTop", "#88765c", 0.5)
M_PAPER = solid("PaperWarm", "#d0c6a8", 0.92)
M_PAPER_DARK = solid("PaperOld", "#8e836b", 0.95)
M_MATT = solid("Mattress", "#6d7d70", 0.85)
M_BLANKET = solid("Blanket", "#b1a487", 0.92)
M_CLOTH_TEAL = solid("CurtainTeal", "#416d66", 0.92, backface=False)
M_YELLOW = solid("SafetyYellow", "#d1a331", 0.62)
M_RED = solid("SignalRed", "#c53627", 0.4, 0.05, "#c53627", 1.5)
M_GLASS_DARK = solid("GlassDark", "#0a161b", 0.12, 0.25, "#15353d", 0.25)
M_GLASS_WARM = solid("GlassWarm", "#5b4528", 0.15, 0.1, "#ffab57", 0.8)
M_LIGHT_WARM = solid("LightTubeWarm", "#fff0ce", 0.4, 0.0, "#ffe0a6", 6.0)
M_LIGHT_COOL = solid("LightTubeCool", "#d8fff5", 0.4, 0.0, "#b9f7ee", 6.5)
M_LIGHT_ORANGE = solid("LightStripOrange", "#ff9a52", 0.45, 0.0, "#ff7a25", 5.0)
M_LIGHT_RED = solid("LightStripRed", "#ff4b3f", 0.45, 0.0, "#ff2c1b", 5.0)
M_LIGHT_GREEN = solid("LightLedGreen", "#8dffa5", 0.35, 0.0, "#46e587", 4.0)
M_LIGHT_AMBER = solid("LightLedAmber", "#ffc45d", 0.35, 0.0, "#ff9b2f", 4.0)
M_EYE_GLOW = solid("EyeGlow", "#ffce85", 0.2, 0.0, "#ff8e2e", 8.0)
M_BONE = solid("Bone", "#b5b19d", 0.55)
M_BODY_HAZ = solid("HazmatSuit", "#c5c1a8", 0.85)
M_BODY_YELLOW = solid("HazmatTape", "#dbb238", 0.55, 0.0, "#dbb238", 0.15)

SIGN_MATS = {}


def sign_mat(file: str, emit: float = 0.0, rough: float = 0.82):
    key = (file, emit)
    if key not in SIGN_MATS:
        SIGN_MATS[key] = image_mat(f"SG_{file}_{emit:g}", file, "sign", rough=rough,
                                   emission_strength=emit, backface=False)
    return SIGN_MATS[key]


def add_sign(name, col, center, w, h, normal, file, emit=0.0):
    return plane(name, center, w, h, normal, sign_mat(file, emit), col)


# ---------------------------------------------------------------------------
# Generic helpers
# ---------------------------------------------------------------------------
def walls_x(name, col, x, spans, y0, y1, positive, lower=M_WALL, upper=M_CONC, split=2.15):
    for i, (z0, z1) in enumerate(spans):
        if z1 - z0 < 0.02 or y1 - y0 < 0.02:
            continue
        wall_segment(f"{name}_{i}", "x", x, z0, z1, y0, y1, positive, lower, upper, split, M_TRIM_ORANGE, col)


def walls_z(name, col, z, spans, y0, y1, positive, lower=M_WALL, upper=M_CONC, split=2.15):
    for i, (x0, x1) in enumerate(spans):
        if x1 - x0 < 0.02 or y1 - y0 < 0.02:
            continue
        wall_segment(f"{name}_{i}", "z", z, x0, x1, y0, y1, positive, lower, upper, split, M_TRIM_ORANGE, col)


def ceiling_quad(name, col, x0, x1, z0, z1, y, mat=M_CEIL, tile=2.4):
    return floor_quad(name, x0, x1, z0, z1, y, mat, col, tile=tile, normal_up=False)


def glow_floor_strip(col, x0, x1, z, width=0.16, mat=M_YELLOW, y=0.012, name="FloorStrip"):
    return box(name, ((x0 + x1) / 2, y, z), (abs(x1 - x0), 0.024, width), mat, col)


def glow_wall_strip(col, axis, fixed, a0, a1, y, positive, mat=M_LIGHT_ORANGE, name="WallGlowStrip"):
    n = 1 if positive else -1
    if axis == "x":
        return box(name, (fixed + n * 0.035, y, (a0 + a1) / 2), (0.04, 0.045, abs(a1 - a0)), mat, col)
    return box(name, ((a0 + a1) / 2, y, fixed + n * 0.035), (abs(a1 - a0), 0.045, 0.04), mat, col)


def potted_spores(col, base, count=18, radius=1.0, tall=1.0, seed=1, glow=True):
    """Blobby ceiling/floor fungal bloom with tendrils and glowing pods."""
    rng = random.Random(seed)
    bx, by, bz = base
    for i in range(count):
        ang = rng.random() * math.tau
        rr = rng.random() ** 0.7 * radius
        sx = bx + math.cos(ang) * rr
        sz = bz + math.sin(ang) * rr
        sy = by + rng.random() * 0.15 * tall
        size = rng.uniform(0.1, 0.36) * max(0.5, radius)
        sphere(f"{col.name}_SporeBlob_{seed}_{i}", (sx, sy + size * 0.45, sz),
               (size * rng.uniform(0.9, 1.6), size * rng.uniform(0.45, 0.85), size * rng.uniform(0.9, 1.6)),
               M_SPORE, col, segments=10, rings=6)
        # tendril reaching outward / upward
        if i % 2 == 0:
            dx = math.cos(ang + rng.uniform(-0.6, 0.6)) * rng.uniform(0.3, 0.9) * radius
            dz = math.sin(ang + rng.uniform(-0.6, 0.6)) * rng.uniform(0.3, 0.9) * radius
            tip = (sx + dx, sy + rng.uniform(0.3, 0.85) * tall, sz + dz)
            cone(f"{col.name}_SporeTendril_{seed}_{i}", (sx, sy + 0.05, sz), tip, size * 0.22,
                 M_SPORE, col, radius_tip=0.015, segments=6)
        if glow and i % 5 == 0:
            sphere(f"{col.name}_SporePod_{seed}_{i}", (sx, sy + size * 0.9, sz),
                   (size * 0.36, size * 0.26, size * 0.36), M_LIGHT_AMBER, col, segments=8, rings=5)


def scatter_papers(col, points, mat=M_PAPER, seed=3):
    rng = random.Random(seed)
    for i, (x, y, z) in enumerate(points):
        w = rng.uniform(0.18, 0.32)
        d = rng.uniform(0.25, 0.42)
        a = rng.random() * math.pi
        ca, sa = math.cos(a), math.sin(a)
        u = Vector((ca, 0, sa)) * (w / 2)
        v = Vector((-sa, 0, ca)) * (d / 2)
        p = Vector((x, y, z))
        quad(f"PaperLitter_{seed}_{i}", p - u - v, p + u - v, p + u + v, p - u + v, mat, col)


def suitcase(col, center, size=(0.42, 0.62, 0.25), color="#5a4132", name="Suitcase", rot=0.0):
    cx, cy, cz = center
    mat = solid(f"Luggage_{color}", color, 0.68)
    w, h, d = size
    # rotate around Y manually via sphere approach not needed; keep axis aligned boxes
    box(name, (cx, cy + h / 2, cz), (w, h, d), mat, col, bevel=0.035)
    box(name + "_Handle", (cx, cy + h + 0.09, cz), (w * 0.42, 0.04, 0.05), M_STEEL_DIM, col, bevel=0.01)
    box(name + "_Stripe", (cx, cy + h * 0.56, cz), (w + 0.01, 0.035, d + 0.01), solid("LuggageStripe", "#a2815d", 0.7), col)


def bench(col, x, z, length=2.6, facing=1):
    """Bench with its back near wall, running along z. facing=1 seat extends toward +x."""
    box(f"BenchSeat_{x:g}_{z:g}", (x, 0.52, z), (0.58, 0.09, length), M_METAL_DARK, col, bevel=0.025)
    box(f"BenchBack_{x:g}_{z:g}", (x - facing * 0.3, 0.9, z), (0.09, 0.72, length), M_METAL_DARK, col, bevel=0.025)
    for dz in (-length * 0.4, length * 0.4):
        box(f"BenchLeg_{x:g}_{z:g}_{dz:g}", (x, 0.26, z + dz), (0.48, 0.52, 0.09), M_METAL, col, bevel=0.02)


def locker(col, x, y, z, w=0.8, h=2.0, d=0.45, name="Locker", doors=True):
    box(name, (x, y + h / 2, z), (w, h, d), M_METAL_DARK, col, bevel=0.03)
    if doors:
        for dx in (-w * 0.25, w * 0.25):
            box(name + "_Panel", (x + dx, y + h / 2, z + d / 2 + 0.018), (w * 0.44, h * 0.9, 0.03), M_METAL, col, bevel=0.015)
            box(name + "_Vent", (x + dx, y + h * 0.78, z + d / 2 + 0.045), (w * 0.26, 0.05, 0.012), M_BLACK, col)
            box(name + "_Handle", (x + dx + w * 0.16, y + h / 2, z + d / 2 + 0.05), (0.035, 0.18, 0.04), M_STEEL, col)


# ===========================================================================
# B1 — CONCOURSE
# ===========================================================================
def build_concourse():
    c = C_B1
    H = 5.6
    floor_quad("HallFloor", -7, 7, -7, 7, 0, M_FLOOR, c, tile=2.3)
    ceiling_quad("HallCeiling", c, -7, 7, -7, 7, H)
    walls_z("HallNorth", c, -7, [(-7, 7)], 0, H, True)
    walls_z("HallSouth", c, 7, [(-7, -2), (2, 7)], 0, H, False)
    walls_z("HallSouthLintel", c, 7, [(-2, 2)], 2.85, H, False)
    walls_x("HallWest", c, -7, [(-7, -5), (-3, 2.2), (4.2, 7)], 0, H, True)
    walls_x("HallWestLintelA", c, -7, [(-5, -3)], 2.55, H, True)
    walls_x("HallWestLintelB", c, -7, [(2.2, 4.2)], 2.55, H, True)
    walls_x("HallEast", c, 7, [(-7, -1.8), (0.2, 7)], 0, H, False)
    walls_x("HallEastLintel", c, 7, [(-1.8, 0.2)], 2.55, H, False)

    # ceiling beams / industrial character
    for z in (-4.4, -1.4, 1.6, 4.6):
        box(f"HallBeam_{z}", (0, H - 0.24, z), (14, 0.36, 0.42), M_METAL_DARK, c, bevel=0.03)
    ceiling_pipes(c, -6.3, [5.12, 5.27], -7, 7, [M_STEEL_DIM, M_METAL_DARK])
    ceiling_pipes(c, 6.1, [5.05, 5.23, 5.36], -7, 7, [M_STEEL_DIM, M_RUST, M_METAL_DARK], radius=0.04)
    # hanging cable swags
    for i, x in enumerate((-4.8, -1.4, 2.2, 5.0)):
        pts = [(x, H - 0.16, -6.6), (x + 0.5, H - 0.62, -3.0), (x - 0.25, H - 0.5, 0.5), (x + 0.2, H - 0.2, 3.6), (x, H - 0.1, 6.6)]
        pipe_run(c, pts, 0.022, M_BLACK, name=f"HallCable_{i}")

    # big station sign & locked exit shutter on north wall
    add_sign("StationSign", c, (0, 4.3, -6.93), 6.6, 1.82, (0, 0, 1), "sign_station.png", emit=0.35)
    # shutter with slats
    box("NorthExitShutter", (0, 1.5, -6.78), (3.6, 2.95, 0.16), M_METAL_DARK, c, bevel=0.02)
    for i in range(12):
        box(f"NorthShutterSlat_{i}", (0, 0.28 + i * 0.23, -6.685), (3.5, 0.045, 0.035), M_METAL, c, bevel=0.01)
    add_sign("NorthExitLabel", c, (0, 2.35, -6.65), 2.5, 1.12, (0, 0, 1), "label_concourse.png")
    box("NorthShutterHeader", (0, 3.08, -6.7), (3.9, 0.28, 0.26), M_METAL_DARK, c, bevel=0.03)
    box("NorthShutterHeaderLight", (0, 3.08, -6.55), (2.6, 0.05, 0.03), M_LIGHT_RED, c)
    add_sign("PosterQuarantineNorth", c, (-4.45, 2.35, -6.93), 1.55, 2.07, (0, 0, 1), "poster_quarantine.png")

    # pillars
    for px, pz in ((-3.9, -2.2), (3.9, -2.2), (-3.9, 2.4), (3.9, 2.4)):
        box(f"HallColBase_{px}_{pz}", (px, 0.18, pz), (1.05, 0.36, 1.05), M_METAL_DARK, c, bevel=0.04)
        box(f"HallCol_{px}_{pz}", (px, 2.8, pz), (0.78, 5.2, 0.78), M_METAL, c, bevel=0.035)
        box(f"HallColBand_{px}_{pz}", (px, 1.55, pz), (0.82, 0.2, 0.82), M_TRIM_ORANGE, c, bevel=0.02)
        box(f"HallColTop_{px}_{pz}", (px, 5.32, pz), (0.95, 0.16, 0.95), M_METAL_DARK, c, bevel=0.03)

    # directional signs and wall dressing
    add_sign("HallSignPlatformL", c, (-6.94, 3.2, 0.0), 2.15, 0.76, (1, 0, 0), "sign_platform.png")
    add_sign("HallSignPower", c, (6.94, 3.42, -3.0), 2.2, 0.9, (-1, 0, 0), "sign_power.png")
    add_sign("HallPosterEvac", c, (6.93, 2.2, 4.2), 1.55, 2.07, (-1, 0, 0), "poster_evac.png")
    add_sign("HallSignExit", c, (-3.5, 2.0, 6.93), 1.7, 0.6, (0, 0, -1), "sign_exit.png")

    # ticket gate bank along south side — central passage is open, banks frame it
    for bank_x in (-4.55, 4.55):
        for j in range(3):
            gx = bank_x + (j - 1) * 1.0
            box(f"FareGate_{bank_x}_{j}", (gx, 0.55, 5.55), (0.34, 1.1, 1.05), M_STEEL_DIM, c, bevel=0.035)
            box(f"FareGateTop_{bank_x}_{j}", (gx, 1.12, 5.55), (0.38, 0.08, 1.12), M_METAL_DARK, c, bevel=0.025)
            box(f"FareGateLED_{bank_x}_{j}", (gx, 1.17, 5.12), (0.18, 0.035, 0.045), M_LIGHT_RED if j != 1 else M_LIGHT_AMBER, c)
            box(f"FareGateGlass_{bank_x}_{j}", (gx + 0.45, 0.93, 5.55), (0.4, 0.55, 0.045), M_GLASS_DARK, c)
        box(f"FareGateRail_{bank_x}", (bank_x + (1.8 if bank_x > 0 else -1.8), 0.95, 5.55), (0.06, 0.06, 1.0), M_STEEL, c)
    # side queue barriers on southern wall
    for sx in (-6.2, 6.2):
        for i in range(3):
            box(f"QueuePost_{sx}_{i}", (sx, 0.55, 6.0 + i * 0.0), (0.08, 1.1, 0.08), M_STEEL, c)
    # hazard strip leading to south corridor
    for k in range(5):
        box(f"GateFloorChevron_{k}", (0, 0.012, 6.15 + k * 0.16), (3.6, 0.02, 0.09), M_YELLOW, c)
    glow_floor_strip(c, -2, 2, 5.35, 0.16, M_LIGHT_ORANGE, y=0.013, name="GateThresholdGlow")

    # east side tool cart with fuse spot (near north-east)
    tx, tz = 5.35, -5.45
    box("ToolCartBody", (tx, 0.55, tz), (1.55, 0.72, 0.9), M_METAL_DARK, c, bevel=0.035)
    box("ToolCartTop", (tx, 0.95, tz), (1.72, 0.09, 1.05), M_STEEL_DIM, c, bevel=0.025)
    for dx in (-0.62, 0.62):
        for dz in (-0.32, 0.32):
            cone(f"ToolCartWheel_{dx}_{dz}", (tx + dx + 0.16, 0.13, tz + dz), (tx + dx - 0.16, 0.13, tz + dz),
                 0.13, M_BLACK, c, segments=14)
    # toolbox, wrench, hazmat roll, fuse cradle (fuse object itself lives in Godot)
    box("ToolBox", (tx + 0.45, 1.12, tz + 0.2), (0.55, 0.26, 0.34), solid("ToolBoxRed", "#782b23", 0.5, 0.25), c, bevel=0.025)
    box("ToolBoxHandle", (tx + 0.45, 1.28, tz + 0.2), (0.22, 0.04, 0.05), M_STEEL, c, bevel=0.01)
    box("FuseCradle", (tx - 0.35, 1.015, tz + 0.15), (0.42, 0.08, 0.24), M_TRIM_ORANGE, c, bevel=0.015)
    cone("Wrench", (tx - 0.62, 1.03, tz - 0.25), (tx - 0.12, 1.03, tz - 0.38), 0.03, M_STEEL, c, segments=6)
    add_sign("ToolCartLabel", c, (5.98, 1.42, -6.90), 1.15, 0.52, (0, 0, 1), "label_breaker.png")

    # body of a containment worker near the power room door
    body_x, body_z = 4.6, 1.35
    sphere("BodyTorso", (body_x, 0.22, body_z), (0.3, 0.24, 0.56), M_BODY_HAZ, c, segments=14, rings=8)
    sphere("BodyHood", (body_x + 0.66, 0.22, body_z + 0.12), (0.24, 0.25, 0.25), M_BODY_HAZ, c)
    sphere("BodyVisor", (body_x + 0.81, 0.25, body_z + 0.12), (0.12, 0.16, 0.17), M_GLASS_DARK, c)
    for side in (-0.3, 0.24):
        cone(f"BodyLeg_{side}", (body_x - 0.1, 0.16, body_z + side), (body_x - 0.85, 0.1, body_z + side + 0.14), 0.113, M_BODY_HAZ, c, segments=10)
    cone("BodyArm", (body_x + 0.25, 0.2, body_z + 0.43), (body_x + 0.86, 0.17, body_z + 0.56), 0.085, M_BODY_HAZ, c, segments=10)
    cone("BodyArm2", (body_x + 0.18, 0.18, body_z - 0.35), (body_x - 0.25, 0.14, body_z - 0.7), 0.08, M_BODY_HAZ, c, segments=10)
    for t in (-0.2, 0.2):
        box(f"BodyTape_{t}", (body_x + t, 0.42, body_z + 0.05), (0.07, 0.05, 0.7), M_BODY_YELLOW, c)
    # dropped flashlight near body
    cyl_z("DroppedFlashlight", (4.0, 0.06, 2.25), 0.035, 0.26, M_STEEL_DIM, c)

    # scattered luggage near benches and walls
    suitcase(c, (-5.8, 0, 4.9), (0.42, 0.62, 0.25), "#5a4132", "SuitcaseA")
    suitcase(c, (-6.15, 0, 3.15), (0.36, 0.52, 0.23), "#3e5556", "SuitcaseB")
    suitcase(c, (5.75, 0, 3.8), (0.46, 0.68, 0.27), "#4e3a2a", "SuitcaseC")
    suitcase(c, (-0.9, 0, -5.9), (0.42, 0.56, 0.24), "#334246", "SuitcaseD")
    # quarantine checkpoint crates near NW
    for i, (cx, cz, cw, ch, cd) in enumerate([(-6.1, -5.8, 1.0, 0.7, 0.8), (-5.1, -6.1, 0.9, 0.55, 0.75),
                                               (-6.0, -5.8, 0.75, 0.55, 0.6)]):
        cy = 0.0 if i < 2 else 0.7
        box(f"QuarantineCrate_{i}", (cx, cy + ch / 2, cz), (cw, ch, cd),
            solid("CrateGreen", "#3a4b3e" if i != 1 else "#524434", 0.85), c, bevel=0.03)
        box(f"QuarantineCrateBand_{i}", (cx, cy + ch / 2, cz), (cw + 0.02, 0.07, cd + 0.02), M_HAZARD, c)
    # info booth remnant / stand near center-west
    box("InfoStand", (-4.9, 0.85, -4.8), (1.4, 1.7, 0.75), M_METAL_DARK, c, bevel=0.04)
    add_sign("InfoStandPanel", c, (-4.9, 1.02, -4.4), 1.18, 0.62, (0, 0, 1), "sign_exit.png")
    box("InfoStandLight", (-4.9, 1.73, -4.42), (1.24, 0.045, 0.03), M_LIGHT_GREEN, c)

    # ceiling fixtures
    for i, z in enumerate((-4.8, -1.2, 2.2, 5.0)):
        cx = -1.6 if i % 2 == 0 else 1.5
        ceiling_light(c, (cx, H - 0.55, z), length=1.7, width=0.3,
                      mat_tube=M_LIGHT_COOL if i in (1, 2) else M_LIGHT_WARM, along=("x" if i % 2 else "z"))
    # wall fan / vent grills
    for x, z, n in ((-6.95, -1.0, (1, 0, 0)), (6.95, 1.5, (-1, 0, 0))):
        for i in range(4):
            box(f"Vent_{x}_{z}_{i}", (x + n[0] * 0.04, 2.9 + i * 0.07, z), (0.035, 0.04, 0.9), M_METAL_DARK, c)

    # organic growth crawling from the southern exit
    potted_spores(c, (-5.8, 0, 6.5), 16, 1.1, 1.2, 41)
    potted_spores(c, (5.9, 0, 6.4), 14, 1.0, 1.1, 42)
    potted_spores(c, (-6.5, 2.4, 3.8), 9, 0.8, 0.6, 43)
    potted_spores(c, (4.75, 0, -6.55), 8, 0.55, 0.5, 44)

    scatter_papers(c, [(-2.2, 0.015, 2.2), (1.3, 0.015, 1.0), (-1.1, 0.015, -3.0), (2.7, 0.015, 4.2),
                       (-4.0, 0.015, 0.9), (0.4, 0.015, -4.9), (3.4, 0.015, 0.4), (-2.8, 0.015, -4.4)], seed=4)


# ===========================================================================
# B1 — SIGNAL CONTROL ROOM
# ===========================================================================
def build_signal_room():
    c = C_B1
    H = 3.4
    x0, x1, z0, z1 = -14.0, -7.0, 0.5, 6.0
    floor_quad("SignalFloor", x0, x1, z0, z1, 0, M_FLOOR, c, tile=1.8)
    ceiling_quad("SignalCeiling", c, x0, x1, z0, z1, H, tile=2.0)
    walls_x("SignalWest", c, x0, [(z0, z1)], 0, H, True, split=1.85)
    walls_z("SignalNorth", c, z0, [(x0, x1)], 0, H, True, split=1.85)
    walls_z("SignalSouth", c, z1, [(x0, x1)], 0, H, False, split=1.85)
    door_frame(c, "x", -7, 2.2, 4.2, 2.55, (M_METAL_DARK, M_TRIM_ORANGE))
    add_sign("SignalRoomSign", c, (-6.95, 3.02, 3.2), 2.15, 0.88, (1, 0, 0), "sign_signal.png")

    # main console desk
    box("SignalDeskTop", (-10.8, 0.84, 1.22), (4.9, 0.10, 1.02), M_DESK_TOP, c, bevel=0.025)
    for dx in (-1.95, 1.95):
        box(f"SignalDeskPed_{dx}", (-10.8 + dx, 0.4, 1.22), (0.7, 0.8, 0.86), M_METAL_DARK, c, bevel=0.02)
    box("SignalDeskBack", (-10.8, 0.52, 0.78), (4.8, 0.62, 0.07), M_METAL_DARK, c)
    # CRT monitors
    monitors = [(-12.5, 1.17, 1.12, 0.95, 0.72, 0.58, "screen_power.png", 0.85, 0.48),
                (-10.8, 1.22, 1.10, 1.34, 0.84, 0.64, "screen_alert.png", 1.18, 0.65),
                (-9.12, 1.17, 1.12, 0.95, 0.72, 0.58, "screen_truth.png", 0.85, 0.48)]
    for i, (mx, my, mz, mw, mh, md, tex, sw, sh) in enumerate(monitors):
        box(f"SignalMonitor_{i}", (mx, my, mz), (mw, mh, md), M_PLASTIC, c, bevel=0.04)
        box(f"SignalMonitorBezel_{i}", (mx, my, mz + md / 2 + 0.008), (mw * 0.96, mh * 0.94, 0.025), M_METAL_DARK, c, bevel=0.02)
        add_sign(f"SignalScreen_{i}", c, (mx, my + 0.02, mz + md / 2 + 0.025), sw, sh, (0, 0, 1), tex, emit=2.2)
        box(f"SignalMonitorStand_{i}", (mx, my - mh / 2 - 0.04, mz + 0.03), (0.36, 0.09, 0.32), M_PLASTIC, c, bevel=0.02)
    # radio unit
    box("SignalRadio", (-8.64, 1.025, 1.31), (0.68, 0.25, 0.46), M_METAL_DARK, c, bevel=0.025)
    add_sign("SignalRadioFace", c, (-8.64, 1.035, 1.552), 0.56, 0.2, (0, 0, 1), "screen_relay.png", emit=1.4)
    for i in range(3):
        cyl_z(f"SignalRadioKnob_{i}", (-8.89 + i * 0.11, 1.11, 1.57), 0.025, 0.035, M_STEEL, c)
    box("SignalRadioLed", (-8.45, 1.13, 1.572), (0.035, 0.035, 0.02), M_LIGHT_GREEN, c)
    cone("SignalRadioAntenna", (-8.4, 1.14, 1.28), (-8.34, 1.92, 1.22), 0.012, M_STEEL, c, segments=6)
    # keyboard, papers, desk lamp, mug
    box("SignalKeyboard", (-10.55, 0.915, 1.62), (1.05, 0.045, 0.28), M_PLASTIC, c, bevel=0.015)
    for i in range(7):
        box(f"SignalKeyRow_{i}", (-10.55, 0.943, 1.53 + i * 0.028), (0.92, 0.01, 0.012), M_STEEL_DIM, c)
    scatter_papers(c, [(-11.7, 0.902, 1.58), (-9.78, 0.902, 1.53), (-12.15, 0.902, 1.35)], seed=5)
    # desk lamp
    cone("SignalLampBase", (-9.75, 0.90, 1.05), (-9.75, 0.94, 1.05), 0.11, M_METAL_DARK, c, segments=12)
    pipe_run(c, [(-9.75, 0.95, 1.05), (-9.75, 1.38, 1.06), (-9.5, 1.55, 1.28)], 0.02, M_STEEL_DIM, "SignalLampArm")
    cone("SignalLampShade", (-9.5, 1.55, 1.28), (-9.54, 1.42, 1.48), 0.11, M_METAL_DARK, c, radius_tip=0.04, segments=12)
    sphere("SignalLampBulb", (-9.54, 1.415, 1.47), (0.045, 0.05, 0.045), M_LIGHT_WARM, c)
    cyl_y("SignalMug", (-9.2, 0.97, 1.62), 0.05, 0.1, solid("MugCream", "#a9a086", 0.55), c)

    # notices on walls
    add_sign("MissingPoster", c, (-13.05, 2.13, 0.53), 1.05, 1.48, (0, 0, 1), "poster_missing.png")
    add_sign("EvacPosterSignal", c, (-13.95, 1.95, 4.4), 1.3, 1.73, (1, 0, 0), "poster_evac.png")
    add_sign("SignalControlPlaque", c, (-10.5, 2.25, 5.94), 1.6, 0.58, (0, 0, -1), "sign_controls.png")

    # chair pushed aside
    box("SignalChairSeat", (-12.15, 0.52, 2.7), (0.62, 0.1, 0.62), M_PLASTIC, c, bevel=0.07)
    box("SignalChairBack", (-12.15, 0.95, 2.95), (0.6, 0.72, 0.1), M_PLASTIC, c, bevel=0.06)
    cyl_y("SignalChairPost", (-12.15, 0.26, 2.7), 0.045, 0.48, M_STEEL_DIM, c)
    for i in range(5):
        a = i * math.tau / 5
        cone(f"SignalChairLeg_{i}", (-12.15, 0.07, 2.7), (-12.15 + math.cos(a) * 0.34, 0.07, 2.7 + math.sin(a) * 0.34), 0.03, M_PLASTIC, c)

    # lockers and shelf against south wall
    for i in range(3):
        locker(c, -13.15 + i * 0.86, 0, 5.63, 0.82, 2.0, 0.45, f"SignalLocker_{i}")
    # west wall shelves with binders and boxes
    for s in range(4):
        sy = 0.55 + s * 0.52
        box(f"SignalShelf_{s}", (-13.68, sy, 1.75), (0.42, 0.045, 1.55), M_DESK, c, bevel=0.01)
    for i in range(9):
        bh = random.uniform(0.22, 0.36)
        box(f"SignalBinder_{i}", (-13.66, 0.57 + (i % 4) * 0.52 + bh / 2, 1.15 + (i % 3) * 0.34),
            (0.26, bh, 0.09), solid(f"BinderCol_{i % 3}", ("#38514e", "#59473a", "#763d2c")[i % 3], 0.78), c, bevel=0.01)

    # ceiling fixture and cables
    ceiling_light(c, (-10.6, H - 0.12, 3.7), length=1.5, width=0.28, mat_tube=M_LIGHT_WARM, along="x")
    pipe_run(c, [(-13.6, H - 0.15, 1.0), (-13.6, H - 0.15, 5.4)], 0.045, M_STEEL_DIM, "SignalConduitA")
    pipe_run(c, [(-8.0, H - 0.22, 1.0), (-8.0, H - 0.22, 3.4), (-8.0, 2.55, 3.4)], 0.025, M_BLACK, "SignalConduitB")
    potted_spores(c, (-13.55, 0, 5.4), 7, 0.45, 0.45, 51, glow=False)
    scatter_papers(c, [(-9.35, 0.016, 3.4), (-11.2, 0.016, 4.45), (-8.8, 0.016, 2.5), (-12.7, 0.016, 4.2)], mat=M_PAPER_DARK, seed=6)


# ===========================================================================
# B1 — PHARMACY / AID POST
# ===========================================================================
def build_pharmacy():
    c = C_B1
    H = 3.3
    x0, x1, z0, z1 = -14.0, -7.0, -7.0, -0.5
    floor_quad("PharmFloor", x0, x1, z0, z1, 0, M_FLOOR, c, tile=1.9)
    ceiling_quad("PharmCeiling", c, x0, x1, z0, z1, H, tile=2.0)
    walls_x("PharmWest", c, x0, [(z0, z1)], 0, H, True, split=1.75)
    walls_z("PharmNorth", c, z0, [(x0, x1)], 0, H, True, split=1.75)
    walls_z("PharmSouth", c, z1, [(x0, x1)], 0, H, False, split=1.75)
    door_frame(c, "x", -7, -5.0, -3.0, 2.55, (M_METAL_DARK, M_TRIM_ORANGE))
    add_sign("PharmacySign", c, (-6.95, 3.0, -4.0), 2.15, 0.88, (1, 0, 0), "sign_pharmacy.png")

    # medicine cabinet on north wall
    cx, cy, cz = -10.45, 1.82, -6.76
    box("PharmCabinet", (cx, cy, cz), (1.9, 1.95, 0.4), M_STEEL_DIM, c, bevel=0.035)
    box("PharmCabinetDoorL", (cx - 0.455, cy, cz + 0.218), (0.86, 1.74, 0.045), M_METAL, c, bevel=0.025)
    box("PharmCabinetDoorR", (cx + 0.455, cy, cz + 0.218), (0.86, 1.74, 0.045), M_METAL, c, bevel=0.025)
    box("PharmCabinetSeam", (cx, cy, cz + 0.25), (0.035, 1.75, 0.02), M_BLACK, c)
    box("PharmCabinetCrossV", (cx, 2.38, cz + 0.258), (0.085, 0.4, 0.022), M_LIGHT_GREEN, c)
    box("PharmCabinetCrossH", (cx, 2.38, cz + 0.262), (0.4, 0.085, 0.022), M_LIGHT_GREEN, c)
    box("PharmCabinetKeypad", (cx + 0.72, 1.42, cz + 0.27), (0.24, 0.34, 0.08), M_PLASTIC, c, bevel=0.02)
    for i in range(9):
        box(f"PharmKey_{i}", (cx + 0.65 + (i % 3) * 0.07, 1.51 - (i // 3) * 0.075, cz + 0.318),
            (0.036, 0.036, 0.015), M_LIGHT_AMBER if i != 4 else M_LIGHT_GREEN, c)
    add_sign("PharmCabinetLabel", c, (cx, 1.03, cz + 0.25), 1.35, 0.61, (0, 0, 1), "label_pharmacy_cabinet.png")

    # counter beneath/left of cabinet
    box("PharmCounter", (-12.72, 0.5, -5.62), (1.9, 1.0, 0.8), M_METAL_DARK, c, bevel=0.035)
    box("PharmCounterTop", (-12.72, 1.015, -5.62), (2.02, 0.08, 0.92), M_DESK_TOP, c, bevel=0.025)
    box("PharmRegister", (-13.15, 1.22, -5.64), (0.55, 0.38, 0.42), M_PLASTIC, c, bevel=0.03)
    add_sign("PharmRegisterScreen", c, (-13.15, 1.24, -5.415), 0.4, 0.22, (0, 0, 1), "screen_alert.png", emit=1.0)
    # pill bottles on counter top
    for i, (bx, bz, col) in enumerate([(-12.25, -5.72, "#a55a24"), (-12.05, -5.52, "#cdbf9d"), (-12.48, -5.42, "#607d71")]):
        cone(f"PharmBottle_{i}", (bx, 1.06, bz), (bx, 1.27, bz), 0.055, solid(f"Bottle_{col}", col, 0.35), c, segments=10, radius_tip=0.045)
        cone(f"PharmBottleCap_{i}", (bx, 1.27, bz), (bx, 1.32, bz), 0.045, M_PAPER, c, segments=10)

    # observation bed along south wall
    bx, bz = -11.7, -1.25
    box("PharmBedFrame", (bx, 0.34, bz), (2.45, 0.15, 0.88), M_STEEL_DIM, c, bevel=0.025)
    box("PharmBedMattress", (bx, 0.52, bz), (2.34, 0.2, 0.78), M_MATT, c, bevel=0.08)
    box("PharmBedPillow", (bx - 0.82, 0.66, bz), (0.5, 0.1, 0.56), M_PAPER, c, bevel=0.06)
    # rumpled blanket
    sphere("PharmBlanketA", (bx + 0.38, 0.65, bz), (0.75, 0.12, 0.37), M_BLANKET, c, segments=14, rings=8)
    sphere("PharmBlanketB", (bx + 0.92, 0.63, bz + 0.08), (0.34, 0.15, 0.35), M_BLANKET, c, segments=12, rings=7)
    for dx in (-1.0, 1.0):
        for dz in (-0.33, 0.33):
            cone(f"PharmBedLeg_{dx}_{dz}", (bx + dx, 0.0, bz + dz), (bx + dx, 0.31, bz + dz), 0.035, M_STEEL, c, segments=8)
    # IV stand near the bed
    cone("PharmIVStand", (-9.95, 0.03, -1.0), (-9.95, 1.9, -1.0), 0.025, M_STEEL, c, segments=8)
    cone("PharmIVHook", (-9.95, 1.9, -1.0), (-9.62, 1.97, -1.0), 0.016, M_STEEL, c, segments=6)
    sphere("PharmIVBag", (-9.66, 1.78, -1.0), (0.11, 0.2, 0.055), solid("IVBag", "#b9d7cd", 0.22, 0.0, "#b9d7cd", 0.08), c, segments=12, rings=7)
    pipe_run(c, [(-9.66, 1.6, -1.0), (-9.72, 1.06, -1.0), (-10.15, 0.78, -1.05)], 0.011, M_PAPER, "PharmIVTube")
    # partial privacy curtain above bed
    plane("PharmCurtain", (-11.25, 2.25, -2.05), 3.4, 1.9, (0, 0, -1), M_CLOTH_TEAL, c, uv_repeat=(4, 1.5))
    box("PharmCurtainRail", (-11.25, 3.22, -2.05), (3.6, 0.05, 0.05), M_STEEL, c)

    # shelving along west wall
    for bay in range(3):
        zc = -3.0 - bay * 1.4
        box(f"PharmShelfBack_{bay}", (-13.88, 1.35, zc), (0.08, 2.3, 1.3), M_METAL_DARK, c)
        for s in range(5):
            sy = 0.42 + s * 0.48
            box(f"PharmShelf_{bay}_{s}", (-13.62, sy, zc), (0.46, 0.035, 1.28), M_STEEL_DIM, c, bevel=0.01)
            for k in range(4):
                if random.random() < 0.76:
                    col = random.choice(["#9d6c30", "#bdb49a", "#4f756a", "#8a4b3b"])
                    bw = random.uniform(0.1, 0.19)
                    bh = random.uniform(0.16, 0.33)
                    bx2 = -13.6
                    bz2 = zc - 0.48 + k * 0.31 + random.uniform(-0.03, 0.03)
                    box(f"PharmStock_{bay}_{s}_{k}", (bx2, sy + 0.018 + bh / 2, bz2), (0.24, bh, bw),
                        solid(f"Pack_{col}", col, 0.78), c, bevel=0.012)
    # supply boxes & bags by door, without blocking walkway
    box("PharmCrateA", (-7.75, 0.4, -0.98), (0.75, 0.8, 0.62), solid("PharmCrate", "#72654b", 0.88), c, bevel=0.03)
    sphere("PharmTrashBag", (-8.0, 0.23, -1.55), (0.28, 0.3, 0.3), M_BLACK, c)

    # whiteboard on east wall, south of pharmacy door
    add_sign("PharmWhiteboard", c, (-7.035, 2.05, -1.75), 2.25, 1.55, (-1, 0, 0), "whiteboard_pharmacy.png")

    # small counter/stool for Xiaoman
    cone("PharmStoolSeat", (-12.55, 0.48, -3.15), (-12.55, 0.56, -3.15), 0.24, M_PLASTIC, c, segments=14)
    cyl_y("PharmStoolPost", (-12.55, 0.25, -3.15), 0.035, 0.46, M_STEEL_DIM, c)
    for i in range(5):
        a = i * math.tau / 5
        cone(f"PharmStoolFoot_{i}", (-12.55, 0.035, -3.15), (-12.55 + math.cos(a) * 0.26, 0.035, -3.15 + math.sin(a) * 0.26), 0.025, M_STEEL_DIM, c, segments=6)

    ceiling_light(c, (-10.4, H - 0.12, -3.4), length=1.4, width=0.26, mat_tube=M_LIGHT_COOL, along="z")
    pipe_run(c, [(-8.0, H - 0.15, -6.6), (-8.0, H - 0.15, -4.6), (-8.1, 2.65, -4.6)], 0.025, M_STEEL_DIM, "PharmCable")
    potted_spores(c, (-13.55, 0, -0.9), 6, 0.38, 0.4, 52, glow=False)
    scatter_papers(c, [(-9.15, 0.016, -2.3), (-10.0, 0.016, -3.5), (-8.15, 0.016, -6.3)], mat=M_PAPER, seed=7)


# ===========================================================================
# B1 — POWER ROOM
# ===========================================================================
def build_power_room():
    c = C_B1
    H = 4.0
    x0, x1, z0, z1 = 7.0, 13.5, -4.5, 3.0
    floor_quad("PowerFloor", x0, x1, z0, z1, 0, M_CONC, c, tile=2.0)
    ceiling_quad("PowerCeiling", c, x0, x1, z0, z1, H, tile=2.2)
    walls_x("PowerEast", c, x1, [(z0, z1)], 0, H, False, lower=M_METAL, upper=M_CONC, split=1.6)
    walls_z("PowerNorth", c, z0, [(x0, x1)], 0, H, True, lower=M_METAL, upper=M_CONC, split=1.6)
    walls_z("PowerSouth", c, z1, [(x0, x1)], 0, H, False, lower=M_METAL, upper=M_CONC, split=1.6)
    door_frame(c, "x", 7, -1.8, 0.2, 2.55, (M_METAL_DARK, M_YELLOW))
    add_sign("PowerSign", c, (6.94, 3.3, -2.75), 2.1, 0.86, (-1, 0, 0), "sign_power.png")

    # breaker panel on east wall
    pz = -0.8
    box("BreakerBody", (13.24, 1.72, pz), (0.42, 2.25, 2.25), M_METAL_DARK, c, bevel=0.035)
    box("BreakerFace", (13.0, 1.72, pz), (0.08, 1.98, 2.0), M_PLASTIC, c, bevel=0.025)
    box("BreakerHazardTop", (12.95, 2.82, pz), (0.035, 0.2, 2.1), M_HAZARD, c)
    box("BreakerHazardBottom", (12.95, 0.63, pz), (0.035, 0.18, 2.1), M_HAZARD, c)
    # 5 feeder LEDs and 3 chunky switch handles
    for i in range(5):
        lz = pz - 0.72 + i * 0.36
        box(f"BreakerLed_{i}", (12.945, 2.45, lz), (0.035, 0.08, 0.15), M_LIGHT_RED if i not in (2, 3) else M_LIGHT_AMBER, c)
        box(f"BreakerLedFrame_{i}", (12.955, 2.45, lz), (0.035, 0.13, 0.2), M_METAL_DARK, c)
    for i in range(3):
        lz = pz - 0.55 + i * 0.55
        box(f"BreakerHandle_{i}", (12.93, 1.62, lz), (0.16, 0.3, 0.18), M_STEEL_DIM, c, bevel=0.025)
        box(f"BreakerHandleGrip_{i}", (12.83, 1.68, lz), (0.13, 0.09, 0.22), M_TRIM_ORANGE, c, bevel=0.025)
        box(f"BreakerLabel_{i}", (12.94, 1.34, lz), (0.025, 0.12, 0.26), M_PAPER_DARK, c)
    add_sign("BreakerLabelSign", c, (12.93, 3.12, pz), 1.5, 0.7, (-1, 0, 0), "label_breaker.png", emit=0.15)
    # big conduit up the wall
    pipe_run(c, [(13.04, 2.86, pz - 0.6), (13.04, 3.35, pz - 0.6), (13.04, 3.35, pz + 0.6), (13.04, 2.86, pz + 0.6)], 0.045, M_STEEL_DIM, "BreakerConduit")
    # transformer and generator blocks along south wall
    box("TransformerMain", (10.35, 0.95, 2.35), (2.5, 1.9, 1.05), M_METAL_DARK, c, bevel=0.05)
    for i in range(7):
        box(f"TransformerFin_{i}", (9.3 + i * 0.35, 1.0, 1.79), (0.07, 1.35, 0.06), M_STEEL_DIM, c)
    for i in range(3):
        cyl_y(f"TransformerInsulator_{i}", (9.7 + i * 0.65, 2.15, 2.25), 0.11, 0.5, solid("Insulator", "#8d4c25", 0.32, 0.1), c)
        sphere(f"TransformerSpark_{i}", (9.7 + i * 0.65, 2.42, 2.25), (0.08, 0.09, 0.08), M_LIGHT_ORANGE, c)
    box("GeneratorA", (9.0, 0.72, -3.25), (2.4, 1.44, 1.45), M_METAL, c, bevel=0.05)
    for i in range(8):
        box(f"GeneratorVent_{i}", (8.0 + i * 0.29, 0.86, -2.5), (0.11, 0.85, 0.04), M_BLACK, c)
    box("GeneratorControl", (9.65, 1.20, -2.46), (0.52, 0.36, 0.08), M_PLASTIC, c, bevel=0.025)
    for i in range(3):
        box(f"GeneratorLed_{i}", (9.5 + i * 0.15, 1.25, -2.405), (0.06, 0.06, 0.025), M_LIGHT_AMBER if i == 0 else M_LIGHT_RED, c)
    # cable bundles on the floor / walls
    pipe_run(c, [(8.2, 0.05, 2.2), (11.0, 0.05, 2.2), (12.2, 0.05, 1.7), (12.85, 0.05, 0.7)], 0.065, M_BLACK, "PowerCableA")
    pipe_run(c, [(8.2, 0.05, 2.06), (10.9, 0.05, 2.06), (12.1, 0.05, 1.55)], 0.04, M_RUST, "PowerCableB")
    pipe_run(c, [(12.93, 3.2, -0.8), (12.93, 3.68, -0.8), (11.8, 3.68, -1.2), (10.2, 3.68, -1.2)], 0.055, M_STEEL_DIM, "PowerConduitA")
    # tool shelves on north wall east side and fire extinguisher
    box("PowerWorkbench", (11.5, 0.45, -4.08), (2.6, 0.9, 0.65), M_DESK, c, bevel=0.03)
    box("PowerWorkbenchTop", (11.5, 0.93, -4.08), (2.72, 0.07, 0.75), M_STEEL_DIM, c, bevel=0.02)
    for i in range(4):
        box(f"PowerPartsBox_{i}", (10.55 + i * 0.55, 1.12, -4.07), (0.34, 0.3 if i % 2 else 0.22, 0.4),
            solid(("PartsBoxA", "#7a6b51")[0], "#7a6b51" if i % 2 else "#495c54", 0.8), c, bevel=0.02)
    cyl_y("PowerExtinguisher", (12.95, 0.55, 2.73), 0.125, 0.75, M_RED, c)
    # hazard floor zone in front of breaker
    box("PowerFloorHazard", (12.3, 0.013, pz), (1.15, 0.025, 2.25), M_HAZARD, c)
    ceiling_light(c, (10.0, H - 0.12, -1.7), length=1.4, width=0.27, mat_tube=M_LIGHT_WARM, along="x")
    ceiling_light(c, (10.6, H - 0.12, 1.2), length=1.2, width=0.24, mat_tube=M_LIGHT_COOL, along="z")
    potted_spores(c, (13.0, 0, 2.45), 9, 0.5, 0.5, 53, glow=False)


# ===========================================================================
# B1 — CORRIDOR, SHUTTER PORTAL, TUNNEL TO B2
# ===========================================================================
def build_corridor():
    c = C_B1
    H = 3.1
    x0, x1, z0, z1 = -2.0, 2.0, 7.0, 23.0
    floor_quad("CorridorFloor", x0, x1, z0, z1, 0, M_FLOOR, c, tile=1.8)
    ceiling_quad("CorridorCeiling", c, x0, x1, z0, z1, H, tile=2.0)
    walls_x("CorridorWest", c, x0, [(z0, z1)], 0, H, True, split=1.9)
    walls_x("CorridorEast", c, x1, [(z0, z1)], 0, H, False, split=1.9)

    # structural ribs along the tunnel
    for i in range(8):
        z = 8.2 + i * 2.0
        for sx, pos in ((-1.94, True), (1.94, False)):
            box(f"CorridorRib_{i}_{sx}", (sx, H / 2, z), (0.16, H, 0.2), M_METAL_DARK, c, bevel=0.025)
        box(f"CorridorRibTop_{i}", (0, H - 0.1, z), (4.0, 0.2, 0.2), M_METAL_DARK, c, bevel=0.025)
    # ceiling pipe runs
    ceiling_pipes(c, -1.38, [2.68, 2.82], 7, 23, [M_STEEL_DIM, M_BLACK], radius=0.05)
    ceiling_pipes(c, 1.3, [2.72], 7, 23, [M_RUST], radius=0.06)
    # cable swags
    for i in range(4):
        z = 9.0 + i * 3.5
        pipe_run(c, [(-1.9, 2.4, z), (-0.7, 2.2, z + 0.8), (0.4, 2.26, z + 1.7), (1.9, 2.48, z + 1.1)], 0.025, M_BLACK, f"CorridorCable_{i}")

    # emergency strip lights on both walls
    for z in (8.7, 10.0, 14.5, 17.0, 19.5, 22.0):
        for fixed, pos in ((-2.0, True), (2.0, False)):
            glow_wall_strip(c, "x", fixed, z - 0.45, z + 0.45, 2.55, pos,
                            M_LIGHT_ORANGE if z < 13 else M_LIGHT_RED, name=f"CorridorStrip_{z}_{fixed}")

    # signs
    add_sign("CorridorSignPlatformW", c, (-1.94, 2.3, 9.3), 1.9, 0.67, (1, 0, 0), "sign_platform.png")
    add_sign("CorridorSignPowerE", c, (1.94, 2.3, 9.3), 1.9, 0.67, (-1, 0, 0), "sign_exit.png")
    add_sign("TunnelSignStation", c, (-1.94, 2.25, 15.2), 2.0, 0.7, (1, 0, 0), "sign_platform.png")
    add_sign("TunnelSignRelay", c, (1.94, 2.3, 18.8), 2.1, 0.86, (-1, 0, 0), "sign_relay.png")
    add_sign("TunnelPosterQuarantine", c, (1.935, 2.05, 21.3), 1.15, 1.53, (-1, 0, 0), "poster_quarantine.png")
    add_sign("TunnelPosterEvac", c, (-1.935, 2.08, 20.2), 1.2, 1.6, (1, 0, 0), "poster_evac.png")

    # heavy steel portal frame at shutter z=11.5
    gz = 11.5
    for sx in (-1.91, 1.91):
        box(f"PortalPost_{sx}", (sx, H / 2, gz), (0.26, H, 0.4), M_METAL_DARK, c, bevel=0.035)
        box(f"PortalPostGlow_{sx}", (sx - (0.14 if sx > 0 else -0.14), 1.45, gz - 0.205), (0.035, 1.8, 0.04), M_TRIM_ORANGE, c)
    box("PortalTop", (0, H - 0.15, gz), (4.0, 0.3, 0.44), M_METAL_DARK, c, bevel=0.035)
    add_sign("PortalSignPlatform", c, (0, H - 0.47, gz - 0.19), 2.3, 0.81, (0, 0, -1), "sign_platform.png", emit=0.25)

    # hazard floor decals (shallow boxes)
    box("CorridorHazardA", (0, 0.014, 10.6), (3.5, 0.025, 0.45), M_HAZARD, c)
    box("CorridorHazardB", (0, 0.014, 12.25), (3.5, 0.025, 0.45), M_HAZARD, c)
    for i in range(4):
        box(f"TunnelChevron_{i}", (-1.1 + i * 0.72, 0.015, 21.8), (0.35, 0.02, 2.0), M_YELLOW, c)
    # low orange guide strips along floor edges (outside walking middle)
    for z in (8.0, 14.0, 17.0, 20.0):
        for sx in (-1.82, 1.82):
            box(f"FloorGuide_{sx}_{z}", (sx, 0.018, z + 1.15), (0.035, 0.035, 2.2), M_LIGHT_ORANGE, c)

    # hanging plastic curtain strips inside the tunnel
    for i in range(8):
        sx = -1.66 + i * 0.47
        quad(f"PlasticStrip_{i}", (sx - 0.2, 0.45, 19.05), (sx + 0.2, 0.45, 19.08),
             (sx + 0.2, 2.72, 19.08), (sx - 0.2, 2.72, 19.05),
             solid("PlasticStripMat", "#81938c", 0.35, 0.0, "#5c7e76", 0.16, alpha=0.34, backface=False), c)
    # clutter along sides (kept off central path)
    for i, (cx, cz, w, h, d, col) in enumerate([(-1.65, 14.2, 0.5, 0.6, 0.55, "#4b4538"), (1.62, 16.4, 0.55, 0.75, 0.6, "#3f514b"),
                                              (1.66, 22.1, 0.45, 0.55, 0.5, "#5a3e2d"), (-1.65, 18.2, 0.45, 0.45, 0.5, "#3e4548")]):
        box(f"TunnelCrate_{i}", (cx, h / 2, cz), (w, h, d), solid(f"TunnelCrateCol_{i}", col, 0.85), c, bevel=0.03)
    suitcase(c, (1.55, 0, 13.2), (0.35, 0.5, 0.22), "#4e3d31", "TunnelSuitcase")
    # fungal mass inside the tunnel edges
    potted_spores(c, (-1.55, 0, 16.0), 9, 0.55, 0.9, 61)
    potted_spores(c, (1.6, 0, 21.0), 8, 0.5, 0.9, 62)
    potted_spores(c, (1.5, 1.9, 16.5), 6, 0.4, 0.5, 63)
    potted_spores(c, (-1.55, 0, 9.5), 5, 0.38, 0.4, 64, glow=False)
    scatter_papers(c, [(-0.9, 0.016, 8.0), (0.7, 0.016, 10.2), (-0.5, 0.016, 14.8), (0.9, 0.016, 17.6), (-0.3, 0.016, 21.2)], mat=M_PAPER_DARK, seed=8)

    # ceiling lights (some broken) — z 8.4, 14.7, 17.7, 20.5
    for i, z in enumerate((8.5, 14.8, 17.6, 20.6)):
        ceiling_light(c, (0, H - 0.38, z), length=1.0, width=0.22, mat_tube=M_LIGHT_WARM if i in (0, 2) else M_LIGHT_RED, along="z")


# ===========================================================================
# B2 — PLATFORM
# ===========================================================================
def build_platform():
    c = C_B2
    H = 5.2
    x0, x1, z0, z1 = -7.0, 7.0, 23.0, 49.0
    # platform floor & track bed
    floor_quad("PlatformFloorMain", -7, 3.05, z0, z1, 0, M_PLAT, c, tile=3.2)
    floor_quad("PlatformTrackBed", 3.05, 8.2, z0, z1, -0.06, M_CONC, c, tile=2.3)
    # ceiling across platform + track
    ceiling_quad("PlatformCeiling", c, -7, 8.2, z0, z1, H, tile=2.6)
    # west wall (with relay room doorway)
    walls_x("PlatformWest", c, -7, [(23, 39), (41, 49)], 0, H, True, split=2.15)
    walls_x("PlatformWestLintel", c, -7, [(39, 41)], 2.55, H, True)
    # north wall at z=23 with tunnel opening x[-2,2], y 0..3.1
    walls_z("PlatformNorth", c, 23, [(-7, -2), (2, 7)], 0, H, True, split=2.15)
    walls_z("PlatformNorthLintel", c, 23, [(-2, 2)], 3.1, H, True, split=2.15)
    # south wall: solid on platform side, tunnel mouth on track side
    walls_z("PlatformSouth", c, 49, [(-7, 3.05)], 0, H, True, split=1.8, lower=M_CONC, upper=M_CONC)
    walls_z("PlatformSouthLintel", c, 49, [(3.05, 8.2)], 4.45, H, True, split=1.0)
    # dark tunnel background inside the southern track mouth
    plane("SouthTunnelDark", (5.6, 2.2, 48.95), 5.25, 4.45, (0, 0, 1),
          solid("TunnelBlack", "#010303", 1.0, 0.0, "#07100f", 0.2, backface=False), c)
    # east wall beyond track
    walls_x("PlatformEast", c, 8.2, [(z0, z1)], 0, H, False, split=1.8, lower=M_CONC, upper=M_CONC)

    # platform edge & tactile strip
    box("PlatformEdgeCurb", (3.05, -0.02, 36), (0.16, 0.1, 26), M_STEEL_DIM, c, bevel=0.02)
    box("PlatformTactileStrip", (2.75, 0.012, 36), (0.34, 0.024, 25.6), M_YELLOW, c)
    box("PlatformEdgeGlow", (2.93, 0.014, 36), (0.04, 0.024, 25.6), M_LIGHT_ORANGE, c)
    # expansion joints / drain strip down platform center
    for z in range(25, 49, 4):
        box(f"PlatformJoint_{z}", (-2.0, 0.011, z), (6.0, 0.012, 0.035), M_METAL_DARK, c)

    # rails and sleepers
    for rx in (4.18, 5.86):
        cone(f"TrackRail_{rx}", (rx, 0.0, 26.5), (rx, 0.0, 49.0), 0.055, M_STEEL, c, segments=8)
    for i in range(20):
        rz = 26.6 + i * 1.15
        box(f"TrackSleeper_{i}", (5.02, -0.035, rz), (2.45, 0.065, 0.2), M_DESK if i % 2 else M_METAL_DARK, c)
    # signal light in tunnel mouth
    box("TunnelSignalPost", (7.55, 1.7, 48.85), (0.09, 2.8, 0.09), M_METAL_DARK, c)
    sphere("TunnelSignalRed", (7.55, 3.1, 48.75), (0.12, 0.12, 0.1), M_LIGHT_RED, c)
    sphere("TunnelSignalGreen", (7.55, 2.73, 48.75), (0.1, 0.1, 0.1), solid("SignalGreenOff", "#143526", 0.4, 0.0, "#1a6a45", 0.5), c)

    # columns
    for ci, (cx, cz) in enumerate([(-2.6, 28.5), (0.8, 28.5), (-2.6, 36.0), (0.8, 36.0), (-2.6, 43.5), (0.8, 43.5)]):
        box(f"B2ColBase_{ci}", (cx, 0.2, cz), (1.0, 0.4, 1.0), M_METAL_DARK, c, bevel=0.04)
        box(f"B2ColShaft_{ci}", (cx, 2.6, cz), (0.74, 4.8, 0.74), M_METAL, c, bevel=0.04)
        box(f"B2ColBand_{ci}", (cx, 1.52, cz), (0.79, 0.24, 0.79), M_TRIM_ORANGE, c, bevel=0.025)
        box(f"B2ColBaseBand_{ci}", (cx, 0.43, cz), (0.86, 0.07, 0.86), M_STEEL, c)
        box(f"B2ColCap_{ci}", (cx, 5.02, cz), (0.98, 0.24, 0.98), M_METAL_DARK, c, bevel=0.03)
    # portal frame where the tunnel meets the platform
    for sx in (-1.94, 1.94):
        box(f"B2PortalPost_{sx}", (sx, 1.55, 23.14), (0.28, 3.1, 0.32), M_METAL_DARK, c, bevel=0.04)
    box("B2PortalTop", (0, 3.0, 23.14), (4.16, 0.24, 0.34), M_METAL_DARK, c, bevel=0.04)
    # relay room door frame
    door_frame(c, "x", -7, 39.0, 41.0, 2.55, (M_METAL_DARK, M_LIGHT_ORANGE))

    # signage
    add_sign("PlatformStationSignW", c, (-6.94, 4.04, 30.7), 5.6, 1.53, (1, 0, 0), "sign_station.png", emit=0.45)
    add_sign("PlatformStationSignN", c, (-4.58, 4.14, 23.05), 4.25, 1.16, (0, 0, 1), "sign_station.png", emit=0.35)
    add_sign("PlatformRelaySign", c, (-6.94, 3.22, 40.0), 2.3, 0.94, (1, 0, 0), "sign_relay.png", emit=0.25)
    add_sign("PlatformEvacPoster", c, (-6.93, 2.0, 25.5), 1.5, 2.0, (1, 0, 0), "poster_evac.png")
    add_sign("PlatformQuarantinePoster", c, (-6.93, 2.0, 46.0), 1.5, 2.0, (1, 0, 0), "poster_quarantine.png")
    add_sign("PlatformSouthPoster", c, (-3.7, 2.0, 48.93), 1.65, 2.2, (0, 0, -1), "poster_evac.png")
    add_sign("PlatformSignPlatformN", c, (4.6, 3.95, 23.05), 2.5, 0.88, (0, 0, 1), "sign_platform.png")
    add_sign("PlatformSignControls", c, (6.9, 3.0, 29.0), 1.65, 0.6, (-1, 0, 0), "sign_controls.png")

    # benches (against west wall, leaving center clear)
    bench(c, -6.4, 26.6, 2.5, facing=1)
    bench(c, -6.4, 46.2, 2.4, facing=1)
    # vending machine
    vx, vz = -6.38, 34.0
    box("VendingBody", (vx, 1.16, vz), (0.85, 2.15, 1.3), M_METAL_DARK, c, bevel=0.05)
    box("VendingFace", (vx + 0.43, 1.25, vz), (0.04, 1.85, 1.12), M_PLASTIC, c, bevel=0.02)
    for r in range(4):
        box(f"VendingShelfGlow_{r}", (vx + 0.46, 0.62 + r * 0.4, vz - 0.02), (0.02, 0.05, 0.94),
            M_LIGHT_COOL if r in (0, 2) else M_LIGHT_AMBER, c)
    add_sign("VendingPanel", c, (vx + 0.462, 2.05, vz), 0.76, 0.38, (1, 0, 0), "screen_alert.png", emit=0.8)
    # ticket machine pair against north wall (not blocking tunnel opening)
    for i, tx in enumerate((-5.85, 5.45)):
        if i == 1:
            continue
        box(f"TicketMachine_{i}", (tx, 1.1, 23.6), (1.0, 2.2, 0.62), M_METAL_DARK, c, bevel=0.04)
        add_sign(f"TicketMachineScreen_{i}", c, (tx, 1.55, 23.94), 0.78, 0.45, (0, 0, 1), "screen_alert.png", emit=0.9)
        box(f"TicketMachineGlow_{i}", (tx, 2.12, 23.94), (0.82, 0.05, 0.03), M_LIGHT_ORANGE, c)
    # checkpoint table against north wall west
    box("CheckpointTable", (-5.1, 0.84, 23.55), (2.4, 0.75, 0.6), M_DESK, c, bevel=0.03)
    box("CheckpointTableTop", (-5.1, 1.24, 23.55), (2.5, 0.08, 0.72), M_DESK_TOP, c, bevel=0.02)
    # suitcase piles, luggage, fallen signs along south end
    suitcase(c, (-5.95, 0, 48.1), (0.5, 0.7, 0.28), "#5a4132", "PlatformSuitcaseA")
    suitcase(c, (-5.45, 0, 48.25), (0.42, 0.56, 0.24), "#334b4a", "PlatformSuitcaseB")
    suitcase(c, (-4.9, 0, 48.1), (0.38, 0.48, 0.23), "#6d4a31", "PlatformSuitcaseC")
    box("BarricadeA", (-3.5, 0.5, 47.55), (0.9, 1.0, 0.2), M_HAZARD, c, bevel=0.025)
    box("BarricadeB", (1.6, 0.5, 46.9), (1.1, 1.0, 0.2), M_HAZARD, c, bevel=0.025)
    suitcase(c, (2.0, 0, 25.3), (0.4, 0.56, 0.25), "#4c4f43", "PlatformSuitcaseD")
    # scattered items near trains
    for i, (px, pz) in enumerate([(-4.2, 25.8), (-3.1, 27.4), (-0.2, 32.5), (1.9, 34.6), (-1.4, 39.1), (-4.4, 42.8)]):
        sphere(f"PlatformDebris_{i}", (px, 0.1, pz), (0.2, 0.08, 0.15), M_PAPER_DARK if i % 2 else M_BLACK, c, segments=8, rings=5)
    scatter_papers(c, [(-5.0, 0.016, 29.4), (-2.8, 0.016, 26.0), (1.6, 0.016, 33.2), (-1.6, 0.016, 38.2),
                       (-4.8, 0.016, 41.4), (0.1, 0.016, 45.0), (2.0, 0.016, 27.7), (-3.7, 0.016, 32.0)], seed=9)
    scatter_papers(c, [(-4.9, 0.016, 36.6), (1.2, 0.016, 40.4), (-1.0, 0.016, 23.8)], mat=M_PAPER_DARK, seed=10)

    # heavy ceiling beams and pipes
    for z in (25.2, 30.0, 35.0, 40.0, 45.0):
        box(f"PlatformBeam_{z}", (0, H - 0.27, z), (15.2, 0.42, 0.44), M_METAL_DARK, c, bevel=0.03)
    ceiling_pipes(c, -6.25, [4.72, 4.88], 23, 49, [M_STEEL_DIM, M_BLACK], radius=0.06)
    ceiling_pipes(c, 7.45, [4.6, 4.78, 4.95], 23, 49, [M_STEEL_DIM, M_RUST, M_BLACK], radius=0.055)
    for i in range(5):
        z = 25.0 + i * 5.4
        pipe_run(c, [(-6.9, H - 0.16, z), (-3.0, H - 0.75, z + 0.7), (0.2, H - 0.62, z + 1.4), (3.0, H - 0.26, z + 2.3), (4.8, H - 0.24, z + 2.6)],
                 0.03, M_BLACK, f"PlatformCable_{i}")

    # hanging ceiling lights across platform
    for i, z in enumerate((25.4, 30.8, 36.2, 41.4, 46.4)):
        cx = -1.4 if i % 2 == 0 else -3.3
        ceiling_light(c, (cx, H - 0.72, z), length=1.8, width=0.28,
                      mat_tube=M_LIGHT_COOL if i in (0, 2) else M_LIGHT_WARM, along=("x" if i % 2 == 0 else "z"))
    # small guide lights near floor along the platform edge columns
    for z in (24.2, 26.6, 30.2, 33.4, 37.4, 41.0, 45.2, 47.6):
        box(f"PlatformGuide_{z}", (-6.7, 0.16, z), (0.04, 0.045, 1.1), M_LIGHT_ORANGE, c)

    # overgrowth clusters near south & track mouth
    potted_spores(c, (-6.25, 0, 48.2), 22, 1.25, 1.7, 71)
    potted_spores(c, (-5.3, 2.4, 48.7), 13, 1.1, 1.0, 72)
    potted_spores(c, (2.35, 0, 47.75), 16, 0.9, 1.2, 73)
    potted_spores(c, (7.4, 0, 47.7), 12, 0.85, 1.3, 74)
    potted_spores(c, (7.45, 0, 24.3), 8, 0.55, 0.7, 75)
    potted_spores(c, (-6.45, 0, 32.3), 7, 0.45, 0.5, 76, glow=False)
    # thick hyphae root cones climbing the south wall corner
    for i in range(9):
        bx = -6.2 + i * 0.28
        cone(f"RootVeinA_{i}", (bx, 0.05, 48.75), (bx - 0.45 + i * 0.1, 2.7 + (i % 3) * 0.6, 48.45), 0.09, M_SPORE, c, radius_tip=0.015, segments=6)
    for i in range(5):
        bx = 5.2 + i * 0.55
        cone(f"RootVeinB_{i}", (bx, 0.0, 48.7), (bx + 0.3, 2.4 + i * 0.25, 48.35), 0.085, M_SPORE, c, radius_tip=0.015, segments=6)


# ===========================================================================
# B2 — RELAY / SIGNAL ROOM
# ===========================================================================
def build_relay_room():
    c = C_B2
    H = 3.4
    x0, x1, z0, z1 = -13.0, -7.0, 36.0, 43.0
    floor_quad("RelayFloor", x0, x1, z0, z1, 0, M_CONC, c, tile=1.8)
    ceiling_quad("RelayCeiling", c, x0, x1, z0, z1, H, tile=2.0)
    walls_x("RelayWest", c, x0, [(z0, z1)], 0, H, True, lower=M_METAL, upper=M_CONC, split=1.5)
    walls_z("RelayNorth", c, z0, [(x0, x1)], 0, H, True, lower=M_METAL, upper=M_CONC, split=1.5)
    walls_z("RelaySouth", c, z1, [(x0, x1)], 0, H, False, lower=M_METAL, upper=M_CONC, split=1.5)

    # terminal desk + screen wall against west wall, facing east
    box("RelayDesk", (-12.36, 0.5, 39.5), (0.95, 1.0, 3.15), M_DESK, c, bevel=0.035)
    box("RelayDeskTop", (-12.36, 1.03, 39.5), (1.05, 0.08, 3.3), M_DESK_TOP, c, bevel=0.025)
    box("RelayMonitorBank", (-12.77, 2.0, 39.5), (0.36, 1.52, 2.95), M_METAL_DARK, c, bevel=0.04)
    add_sign("RelayScreenMain", c, (-12.57, 2.05, 39.5), 2.62, 1.4, (1, 0, 0), "screen_relay.png", emit=2.6)
    # small secondary monitor
    box("RelaySmallMonitor", (-12.52, 1.38, 41.35), (0.4, 0.48, 0.6), M_PLASTIC, c, bevel=0.03)
    add_sign("RelayScreenSmall", c, (-12.305, 1.4, 41.35), 0.5, 0.32, (1, 0, 0), "screen_truth.png", emit=1.4)
    # console keyboards / button deck / recorder
    box("RelayKeyboard", (-12.02, 1.095, 39.35), (0.42, 0.055, 1.25), M_PLASTIC, c, bevel=0.02)
    box("RelayDeck", (-12.05, 1.105, 40.55), (0.46, 0.06, 0.7), M_METAL_DARK, c, bevel=0.02)
    for i in range(5):
        box(f"RelayDeckButton_{i}", (-12.05, 1.15, 40.32 + i * 0.11), (0.12, 0.055, 0.055),
            [M_LIGHT_AMBER, M_LIGHT_RED, M_LIGHT_GREEN, M_STEEL, M_LIGHT_AMBER][i], c, bevel=0.01)
    # tape recorder (voice log collectible in Godot)
    box("RelayRecorder", (-12.05, 1.16, 38.25), (0.4, 0.16, 0.5), M_PLASTIC, c, bevel=0.025)
    box("RelayRecorderLed", (-11.96, 1.25, 38.1), (0.03, 0.025, 0.08), M_LIGHT_RED, c)
    for dz in (-0.1, 0.1):
        cyl_x(f"RelayRecorderReel_{dz}", (-12.05, 1.27, 38.25 + dz), 0.065, 0.025, M_STEEL_DIM, c)
    # chair
    box("RelayChairSeat", (-11.15, 0.54, 39.5), (0.66, 0.11, 0.66), M_PLASTIC, c, bevel=0.07)
    box("RelayChairBack", (-10.86, 0.98, 39.5), (0.1, 0.75, 0.62), M_PLASTIC, c, bevel=0.06)
    cyl_y("RelayChairPost", (-11.15, 0.27, 39.5), 0.05, 0.5, M_STEEL_DIM, c)
    for i in range(5):
        a = i * math.tau / 5
        cone(f"RelayChairFoot_{i}", (-11.15, 0.07, 39.5), (-11.15 + math.cos(a) * 0.35, 0.07, 39.5 + math.sin(a) * 0.35), 0.03, M_PLASTIC, c)

    # server racks on north & south walls
    for side, zr in (("N", 36.62), ("S", 42.38)):
        for i in range(3):
            rx = -12.0 + i * 1.25
            box(f"RelayRack_{side}_{i}", (rx, 1.2, zr), (1.08, 2.3, 0.72), M_METAL_DARK, c, bevel=0.035)
            box(f"RelayRackFace_{side}_{i}", (rx, 1.2, zr + (0.38 if side == "N" else -0.38)), (0.96, 2.05, 0.035), M_PLASTIC, c)
            for r in range(8):
                ledmat = random.choice([M_LIGHT_GREEN, M_LIGHT_GREEN, M_LIGHT_AMBER, M_LIGHT_RED, M_STEEL_DIM])
                for k in range(3):
                    if random.random() < 0.72:
                        box(f"RelayLed_{side}_{i}_{r}_{k}", (rx - 0.36 + k * 0.08, 0.48 + r * 0.21, zr + (0.405 if side == "N" else -0.405)),
                            (0.035, 0.032, 0.02), ledmat, c)
                box(f"RelayRackSlot_{side}_{i}_{r}", (rx + 0.12, 0.48 + r * 0.21, zr + (0.4 if side == "N" else -0.4)),
                    (0.5, 0.12, 0.022), M_BLACK, c)
    # cable tray overhead
    pipe_run(c, [(-12.6, 3.18, 36.5), (-12.6, 3.18, 42.5)], 0.055, M_BLACK, "RelayCableA")
    pipe_run(c, [(-12.5, 3.05, 36.5), (-8.4, 3.05, 36.5), (-8.4, 2.3, 36.5)], 0.035, M_BLACK, "RelayCableB")
    # wall label & posters
    add_sign("RelaySignInner", c, (-12.97, 3.0, 37.15), 1.6, 0.64, (1, 0, 0), "sign_relay.png", emit=0.2)
    add_sign("RelayNotice", c, (-7.03, 2.06, 37.1), 1.12, 1.5, (-1, 0, 0), "poster_quarantine.png")
    # floor hazard in front of desk
    box("RelayFloorHazard", (-11.32, 0.014, 39.5), (0.9, 0.025, 2.8), M_HAZARD, c)
    ceiling_light(c, (-10.0, H - 0.12, 39.5), length=1.25, width=0.25, mat_tube=M_LIGHT_COOL, along="x")
    potted_spores(c, (-12.7, 0, 42.55), 8, 0.45, 0.6, 54, glow=True)
    scatter_papers(c, [(-10.2, 0.016, 38.5), (-9.3, 0.016, 41.0), (-11.9, 0.016, 37.1)], mat=M_PAPER, seed=11)


# ===========================================================================
# TRAIN
# ===========================================================================
def build_train():
    c = C_TRAIN
    x_side = 3.29
    x_far = 6.72
    z0, z1 = 27.0, 44.4
    y0, y1 = 0.32, 3.95
    dz0, dz1 = 29.1, 30.9
    dy0, dy1 = 0.36, 2.78
    # Side wall facing the platform, built in pieces around the open door
    # skin planes (slightly recessed behind windows/details)
    def skin_panel(name, za, zb, ya, yb):
        plane(name, ((x_side - 0.005), (ya + yb) / 2, (za + zb) / 2), abs(zb - za), abs(yb - ya), (-1, 0, 0), M_TRAIN, c,
              uv_repeat=(abs(zb - za) / 3.6, abs(yb - ya) / 3.6))

    skin_panel("TrainSideLower", z0, z1, y0, 0.68)
    skin_panel("TrainSideFrontUpper", z0, dz0, 0.68, y1)
    skin_panel("TrainSideRearUpper", dz1, z1, 0.68, y1)
    skin_panel("TrainSideDoorHeader", dz0, dz1, dy1, y1)
    # thick roof & far wall & end caps
    box("TrainRoof", ((x_side + x_far) / 2 + 0.05, 3.86, (z0 + z1) / 2), (x_far - x_side + 0.1, 0.3, z1 - z0 + 0.16), M_TRAIN_DARK, c, bevel=0.12)
    box("TrainFarSide", (x_far + 0.08, 2.15, (z0 + z1) / 2), (0.1, 3.55, z1 - z0), M_TRAIN, c, bevel=0.05)
    box("TrainUnder", ((x_side + x_far) / 2, 0.29, (z0 + z1) / 2), (x_far - x_side - 0.18, 0.26, z1 - z0 - 0.2), M_TRAIN_DARK, c)
    # inner wall (behind interior), dark solid slab ensures no see-through
    box("TrainInnerCore", (5.38, 1.9, (z0 + z1) / 2), (0.12, 3.1, z1 - z0 - 0.4), M_TRAIN_DARK, c)
    # roof equipment
    for i, zc in enumerate((30.0, 34.2, 38.6, 42.3)):
        box(f"TrainAC_{i}", (5.0, 4.12, zc), (1.8, 0.28, 1.6), M_METAL_DARK, c, bevel=0.09)
        for k in range(4):
            box(f"TrainACGrille_{i}_{k}", (4.55 + k * 0.3, 4.27, zc), (0.12, 0.025, 1.15), M_BLACK, c)
    # orange waist stripe
    box("TrainStripeFront", (x_side - 0.03, 1.44, (z0 + dz0) / 2), (0.045, 0.23, dz0 - z0), M_TRIM_ORANGE, c)
    box("TrainStripeRear", (x_side - 0.03, 1.44, (dz1 + z1) / 2), (0.045, 0.23, z1 - dz1), M_TRIM_ORANGE, c)
    # car separators & roof seam
    for sz in (32.8, 38.6):
        box(f"TrainSeparator_{sz}", (x_side - 0.02, 2.12, sz), (0.075, 3.48, 0.16), M_BLACK, c, bevel=0.02)
        box(f"TrainSeparatorTop_{sz}", (5.0, 3.77, sz), (3.45, 0.34, 0.19), M_BLACK, c, bevel=0.03)
    # windows: [center z, width, warm?]
    windows = [(28.08, 0.86, True), (31.95, 1.08, True), (33.95, 1.5, True), (35.78, 1.5, False),
               (39.82, 1.5, True), (41.62, 1.5, False), (43.18, 0.82, True)]
    for i, (wz, ww, warm) in enumerate(windows):
        box(f"TrainWindowFrame_{i}", (x_side - 0.04, 2.55, wz), (0.075, 0.93, ww + 0.14), M_TRAIN_DARK, c, bevel=0.06)
        box(f"TrainWindow_{i}", (x_side - 0.075, 2.55, wz), (0.05, 0.78, ww), M_GLASS_WARM if warm else M_GLASS_DARK, c, bevel=0.045)
        # silhouette bars in some windows
        if i in (1, 4):
            box(f"TrainWindowBar_{i}", (x_side - 0.11, 2.55, wz), (0.02, 0.78, 0.035), M_TRAIN_DARK, c)
    # door frame (dark) around the opening
    for pz in (dz0 - 0.06, dz1 + 0.06):
        box(f"TrainDoorFramePost_{pz}", (x_side - 0.04, (dy0 + dy1) / 2, pz), (0.14, dy1 - dy0 + 0.16, 0.13), M_TRAIN_DARK, c, bevel=0.025)
        box(f"TrainDoorFrameGlow_{pz}", (x_side - 0.115, 2.55, pz), (0.025, 0.55, 0.035), M_TRIM_ORANGE, c)
    box("TrainDoorHeader", (x_side - 0.04, dy1 + 0.09, (dz0 + dz1) / 2), (0.14, 0.18, dz1 - dz0 + 0.26), M_TRAIN_DARK, c, bevel=0.025)
    box("TrainDoorSill", (x_side - 0.06, dy0 - 0.03, (dz0 + dz1) / 2), (0.16, 0.07, dz1 - dz0), M_STEEL_DIM, c, bevel=0.015)
    # interior vestibule
    box("TrainInteriorFloor", (4.25, 0.355, (dz0 + dz1) / 2), (1.9, 0.07, dz1 - dz0 + 0.35), M_STEEL_DIM, c)
    box("TrainInteriorCeil", (4.25, 2.79, (dz0 + dz1) / 2), (1.9, 0.07, dz1 - dz0 + 0.35), solid("InteriorCream", "#b2aa91", 0.8), c)
    for iz in (dz0 - 0.16, dz1 + 0.16):
        box(f"TrainInteriorWall_{iz}", (4.25, 1.57, iz), (1.9, 2.45, 0.08), solid("InteriorCream", "#b2aa91", 0.8), c)
    box("TrainInteriorBack", (5.26, 1.57, (dz0 + dz1) / 2), (0.06, 2.45, dz1 - dz0 + 0.3), solid("InteriorCream", "#a3987e", 0.8), c)
    box("TrainInteriorBench", (4.96, 0.68, (dz0 + dz1) / 2), (0.46, 0.58, dz1 - dz0 + 0.2), solid("BenchOrange", "#9b4d27", 0.6), c, bevel=0.04)
    box("TrainInteriorLight", (4.15, 2.735, (dz0 + dz1) / 2), (1.05, 0.035, 0.72), M_LIGHT_WARM, c)
    for pz in (dz0 + 0.15, dz1 - 0.15):
        cone(f"TrainPole_{pz}", (3.7, 0.36, pz), (3.7, 2.76, pz), 0.026, M_STEEL, c, segments=8)
    # interior ceiling strips / ad panels
    for k in range(3):
        box(f"TrainAdPanel_{k}", (5.215, 1.95, dz0 + 0.45 + k * 0.45), (0.025, 0.55, 0.3), M_LIGHT_COOL, c)

    # nose (front faces north, -z) and tail (south)
    zf = z0 - 0.02
    box("TrainFrontMask", (5.0, 2.15, z0 - 0.02), (3.5, 3.6, 0.32), M_TRAIN, c, bevel=0.15)
    # bumper
    box("TrainBumper", (5.0, 0.56, z0 - 0.24), (3.42, 0.42, 0.26), M_TRAIN_DARK, c, bevel=0.08)
    box("TrainCowcatcher", (5.0, 0.18, z0 - 0.42), (2.7, 0.26, 0.5), M_METAL_DARK, c, bevel=0.06)
    # windshield & destination display (plane facing -z, readable from platform entry north of train)
    add_sign_plane = plane("TrainWindshield", (5.0, 2.74, z0 - 0.19), 2.35, 0.82, (0, 0, -1), M_GLASS_DARK, c)
    box("TrainWindshieldDivider", (5.0, 2.74, z0 - 0.215), (0.06, 0.84, 0.02), M_TRAIN_DARK, c)
    plane("TrainDestination", (5.0, 3.55, z0 - 0.2), 2.55, 0.66, (0, 0, -1), sign_mat("train_dest.png", 2.2), c)
    for hx in (3.95, 6.05):
        box(f"TrainHeadlightFrame_{hx}", (hx, 1.32, z0 - 0.19), (0.42, 0.3, 0.06), M_TRAIN_DARK, c, bevel=0.09)
        cyl_z(f"TrainHeadlight_{hx}", (hx, 1.32, z0 - 0.225), 0.115, 0.035, M_LIGHT_WARM, c)
    # front number plate
    box("TrainPlate", (5.0, 1.02, z0 - 0.196), (0.95, 0.2, 0.03), M_TRIM_ORANGE, c, bevel=0.02)
    # tail
    box("TrainTailMask", (5.0, 2.15, z1 + 0.02), (3.5, 3.6, 0.3), M_TRAIN, c, bevel=0.12)
    box("TrainTailWindow", (5.0, 2.7, z1 + 0.175), (2.2, 0.8, 0.025), M_GLASS_DARK, c, bevel=0.04)
    for tx in (4.05, 5.95):
        box(f"TrainTailLight_{tx}", (tx, 1.38, z1 + 0.18), (0.35, 0.2, 0.04), M_LIGHT_RED, c, bevel=0.04)
    # bogies / wheels
    for bz in (28.5, 31.6, 35.4, 38.0, 41.2, 43.5):
        box(f"TrainBogie_{bz}", (5.0, 0.33, bz), (2.15, 0.38, 1.05), M_TRAIN_DARK, c, bevel=0.06)
        for wx in (4.2, 5.86):
            for dz in (-0.34, 0.34):
                cyl_x(f"TrainWheel_{bz}_{wx}_{dz}", (wx, 0.28, bz + dz), 0.285, 0.13, M_METAL_DARK, c)
    # roof cables / pantograph
    for i in range(3):
        pipe_run(c, [(4.2, 4.22, 30.5 + i * 1.4), (5.0, 4.55, 31.1 + i * 1.4), (5.8, 4.24, 31.7 + i * 1.4)], 0.035, M_BLACK, f"TrainRoofCable_{i}")
    # side decals: number 13 plate and route strip near door
    box("TrainNumberPlate", (x_side - 0.045, 3.28, 31.9), (0.04, 0.42, 0.95), M_TRAIN_DARK, c, bevel=0.03)
    # simple geometric '13' using three boxes on plate is too much; use a generated sign texture
    plane("TrainNumberDecal", (x_side - 0.07, 3.28, 31.9), 0.9, 0.36, (-1, 0, 0), sign_mat("sign_train13.png", 0.35), c)

    # Door leaf in separate collection, closed at world position
    d = C_DOOR
    box("TrainDoorLeaf", (x_side - 0.12, 1.57, (dz0 + dz1) / 2), (0.07, 2.42, 1.8), M_TRAIN, d, bevel=0.025)
    box("TrainDoorLeafStripe", (x_side - 0.162, 1.44, (dz0 + dz1) / 2), (0.02, 0.23, 1.8), M_TRIM_ORANGE, d)
    box("TrainDoorLeafWindow", (x_side - 0.165, 2.26, (dz0 + dz1) / 2), (0.025, 0.55, 0.82), M_GLASS_DARK, d, bevel=0.045)
    box("TrainDoorLeafSeam", (x_side - 0.17, 1.57, (dz0 + dz1) / 2), (0.02, 2.3, 0.025), M_TRAIN_DARK, d)
    box("TrainDoorHandle", (x_side - 0.185, 1.45, (dz0 + dz1) / 2 - 0.16), (0.035, 0.26, 0.045), M_STEEL, d, bevel=0.015)


# Need an additional generated sign for the train number; create it with PIL from this script if missing
def ensure_train13():
    target = SIGNS / "sign_train13.png"
    if not target.exists():
        raise RuntimeError("Missing sign_train13.png — run tools/gen_textures.py first (or generate the sign separately).")


ensure_train13()

# ---------------------------------------------------------------------------
# Build everything
# ---------------------------------------------------------------------------
build_concourse()
build_signal_room()
build_pharmacy()
build_power_room()
build_corridor()
build_platform()
build_relay_room()
build_train()

export_glb(C_B1, MODELS / "level_b1.glb")
export_glb(C_B2, MODELS / "level_b2.glb")
export_glb(C_TRAIN, MODELS / "train.glb")
export_glb(C_DOOR, MODELS / "train_door.glb")
save_blend("AshenLastExit_station.blend")
print("LEVEL_BUILD_OK")
