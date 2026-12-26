"""Render the game's key art and ending illustrations in Blender (Eevee)."""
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
from bl_helpers import reset, b, g, MODELS, ROOT, new_collection, solid, box, sphere, cone, image_mat, ART

RENDERS = ROOT / "assets" / "renders"
RENDERS.mkdir(parents=True, exist_ok=True)
random.seed(1307)


def setup_world(color=(0.004, 0.011, 0.014), strength=0.4):
    s = bpy.context.scene
    w = bpy.data.worlds.new("World")
    s.world = w
    w.use_nodes = True
    bg = w.node_tree.nodes["Background"]
    bg.inputs["Color"].default_value = (*color, 1)
    bg.inputs["Strength"].default_value = strength


def import_asset(name, pos_gd=(0, 0, 0), yaw_deg=0.0, scale=1.0, move=True):
    before = set(bpy.data.objects)
    bpy.ops.import_scene.gltf(filepath=str(MODELS / name))
    new = [o for o in bpy.data.objects if o not in before]
    roots = [o for o in new if o.parent is None]
    if move:
        # character files have exactly one Empty root; levels/trains carry world-space transforms
        for r in roots:
            r.location = b(pos_gd)
            r.rotation_mode = "XYZ"
            r.rotation_euler.z += math.radians(yaw_deg)
            r.scale = (r.scale[0] * scale, r.scale[1] * scale, r.scale[2] * scale)
    return new, roots


def find_obj(objs, name):
    for o in objs:
        if o.name == name or o.name.startswith(name + "."):
            return o
    raise KeyError(name)


def pose(objs, rotations=None, locations=None):
    for name, (rx, ry, rz) in (rotations or {}).items():
        o = find_obj(objs, name)
        o.rotation_mode = "XYZ"
        o.rotation_euler.x += math.radians(rx)
        o.rotation_euler.y += math.radians(ry)
        o.rotation_euler.z += math.radians(rz)
    for name, loc in (locations or {}).items():
        find_obj(objs, name).location += Vector(loc)


def camera(pos_gd, target_gd, lens=32.0):
    s = bpy.context.scene
    cd = bpy.data.cameras.new("KeyCam")
    cd.lens = lens
    cd.sensor_width = 36
    cd.clip_end = 300
    cam = bpy.data.objects.new("KeyCam", cd)
    s.collection.objects.link(cam)
    s.camera = cam
    cam.location = b(pos_gd)
    d = b(target_gd) - cam.location
    cam.rotation_euler = d.to_track_quat("-Z", "Y").to_euler()
    return cam


def light(kind, name, pos_gd, target_gd, energy, color, size=1.0, spot_size=50.0, blend=0.4, radius=0.2):
    s = bpy.context.scene
    ld = bpy.data.lights.new(name, kind)
    ld.energy = energy
    ld.color = color
    if kind == "AREA":
        ld.size = size
    elif kind == "SPOT":
        ld.spot_size = math.radians(spot_size)
        ld.spot_blend = blend
        ld.shadow_soft_size = radius
    elif kind == "POINT":
        ld.shadow_soft_size = radius
    ob = bpy.data.objects.new(name, ld)
    s.collection.objects.link(ob)
    ob.location = b(pos_gd)
    d = b(target_gd) - ob.location
    ob.rotation_euler = d.to_track_quat("-Z", "Y").to_euler()
    return ob


def add_fog(col, center_gd=(0, 2.6, 36), size_gd=(22, 7, 32), density=0.018, color=(0.46, 0.64, 0.62)):
    mat = bpy.data.materials.new("FogVolume")
    mat.use_nodes = True
    nt = mat.node_tree
    nt.nodes.clear()
    out = nt.nodes.new("ShaderNodeOutputMaterial")
    vol = nt.nodes.new("ShaderNodeVolumePrincipled")
    vol.inputs["Density"].default_value = density
    vol.inputs["Color"].default_value = (*color, 1)
    vol.inputs["Anisotropy"].default_value = 0.35
    nt.links.new(vol.outputs["Volume"], out.inputs["Volume"])
    ob = box("FogVolume", center_gd, size_gd, mat, col)
    ob.visible_shadow = False
    return ob


def add_particles(col, count=140, center=(0, 1.9, 32), extent=(7, 2.2, 15), seed=1):
    r = random.Random(seed)
    embers = solid("KeyEmber", "#ffd6a0", 0.2, 0.0, "#ff9b47", 12.0)
    ash = solid("KeyAsh", "#c4d6cb", 0.3, 0.0, "#a3cfc4", 5.0)
    for i in range(count):
        p = (center[0] + r.uniform(-extent[0], extent[0]), center[1] + r.uniform(-extent[1], extent[1]) * 0.45 + 1.5,
             center[2] + r.uniform(-extent[2], extent[2]))
        if p[1] < 0.1:
            p = (p[0], r.uniform(0.3, 3.0), p[2])
        sz = r.uniform(0.006, 0.022)
        ob = sphere(f"KeyParticle_{i}", p, (sz, sz, sz), embers if i % 3 == 0 else ash, col, segments=6, rings=4)
        ob.visible_shadow = False


def compositor_glare(strength=0.7, threshold=1.2, size=7):
    s = bpy.context.scene
    s.use_nodes = True
    nt = s.node_tree
    nt.nodes.clear()
    rl = nt.nodes.new("CompositorNodeRLayers")
    glare = nt.nodes.new("CompositorNodeGlare")
    try:
        glare.glare_type = "FOG_GLOW"
        glare.quality = "HIGH"
        glare.threshold = threshold
        glare.size = size
        if hasattr(glare, "mix"):
            glare.mix = -0.25
    except Exception as e:
        print("Glare setting issue", e)
    comp = nt.nodes.new("CompositorNodeComposite")
    nt.links.new(rl.outputs["Image"], glare.inputs["Image"])
    nt.links.new(glare.outputs["Image"], comp.inputs["Image"])


def limit_shadows(keep):
    """Keep shadows only on the named key lights and strip shadow casting from tiny meshes."""
    for o in bpy.context.scene.objects:
        if o.type == "LIGHT":
            o.data.use_shadow = o.name in keep
        elif o.type == "MESH":
            try:
                if max(o.dimensions) < 0.45:
                    o.visible_shadow = False
            except Exception:
                pass


def render(path, width=1920, height=1080, samples=48):
    s = bpy.context.scene
    s.render.engine = "BLENDER_EEVEE_NEXT"
    s.render.resolution_x = width
    s.render.resolution_y = height
    s.render.resolution_percentage = 100
    s.render.image_settings.file_format = "PNG"
    s.render.image_settings.color_mode = "RGB"
    s.render.filepath = str(path)
    try:
        s.eevee.taa_render_samples = samples
    except Exception:
        pass
    s.view_settings.view_transform = "AgX"
    s.view_settings.look = "AgX - Medium High Contrast"
    s.view_settings.exposure = 0.45
    bpy.ops.render.render(write_still=True)
    print("RENDERED", path)


# ===========================================================================
# 1. Title key art — Guihong station platform, the last train
# ===========================================================================
def render_title():
    s = reset()
    s.render.film_transparent = False
    setup_world((0.003, 0.010, 0.014), 0.35)
    col = s.collection
    _, lvl = import_asset("level_b2.glb", move=False)
    _, trn = import_asset("train.glb", move=False)
    # Shoot around the nearest pair of platform columns so the train nose and door are unobstructed.
    for o in lvl:
        if any(o.name.startswith(f"B2Col{part}_{ci}") for part in ("Base", "Shaft", "Band", "BaseBand", "Cap") for ci in (0, 1)):
            o.hide_render = True
    new_l, root_l = import_asset("linqi.glb", pos_gd=(0.35, 0.0, 27.25), yaw_deg=42.0)
    new_e, root_e = import_asset("echo.glb", pos_gd=(-0.45, 0.0, 40.8), yaw_deg=170.0)
    # Lin Qi: flashlight raised, mid-stride
    pose(new_l, {
        "LinQiArmR": (-38, 0, 8), "LinQiElbowR": (-52, 0, 0),
        "LinQiArmL": (18, 0, -4), "LinQiElbowL": (24, 0, 0),
        "LinQiLegL": (-25, 0, 0), "LinQiKneeL": (22, 0, 0),
        "LinQiLegR": (15, 0, 0), "LinQiKneeR": (18, 0, 0),
        "LinQiHead": (4, 0, -12), "LinQiTorso": (4, 0, 0),
    })
    # Echo: unsteady hunch, arms reaching
    pose(new_e, {
        "Torso": (24, 0, 0), "Head": (12, 0, 14), "Jaw": (-24, 0, 0),
        "ArmL": (-58, 0, -18), "ElbowL": (-34, 0, 0),
        "ArmR": (-42, 0, 18), "ElbowR": (-48, 0, 0),
        "LegL": (-18, 0, 0), "KneeL": (22, 0, 0),
        "LegR": (14, 0, 0), "KneeR": (16, 0, 0),
    })
    # fog + floating particles
    add_fog(col, center_gd=(-0.5, 2.7, 34.5), size_gd=(23, 7, 30), density=0.013, color=(0.40, 0.59, 0.60))
    add_particles(col, count=140, center=(-0.4, 1.9, 32), extent=(6.5, 2.3, 13), seed=4)

    # camera — wide shot that includes the train's nose, the glowing door and Lin Qi's silhouette
    camera((-5.35, 1.72, 23.72), (1.0, 1.95, 30.1), lens=26.0)
    # lights
    light("AREA", "KeyCool", (-3.4, 4.4, 26.6), (0.2, 1.2, 28.0), 300, (0.50, 0.78, 0.84), size=3.5)
    light("AREA", "WarmBack", (4.0, 3.9, 35.0), (0.0, 1.4, 28.5), 900, (1.0, 0.44, 0.16), size=3.0)
    light("SPOT", "LinQiTorch", (1.28, 1.40, 28.25), (4.2, 1.0, 33.0), 1300, (1.0, 0.83, 0.58), spot_size=36, blend=0.45)
    light("AREA", "TrainDoorWarm", (3.1, 2.0, 30.2), (1.0, 1.3, 29.0), 300, (1.0, 0.59, 0.27), size=1.7)
    light("POINT", "TrainHeadlampGlow", (4.0, 1.35, 26.45), (1.5, 1.0, 27.0), 340, (1.0, 0.74, 0.42), radius=0.5)
    light("POINT", "TrainHeadlampGlow2", (6.05, 1.35, 26.45), (2.0, 1.0, 27.5), 280, (1.0, 0.74, 0.42), radius=0.5)
    light("POINT", "EchoRimOrange", (-2.4, 2.7, 42.6), (-0.45, 1.55, 40.8), 520, (1.0, 0.33, 0.13), radius=0.6)
    light("POINT", "EchoRimCyan", (1.8, 3.0, 43.5), (-0.45, 1.7, 40.8), 220, (0.30, 0.74, 0.8), radius=0.7)
    # hanging pools of warm light down the platform
    light("POINT", "FarWarmA", (-3.8, 3.7, 38.0), (-3.5, 0.5, 38.0), 220, (1.0, 0.58, 0.30), radius=0.8)
    light("POINT", "FarWarmB", (-3.2, 3.7, 44.5), (-1.8, 0.5, 44.5), 250, (1.0, 0.6, 0.32), radius=0.8)
    light("POINT", "WarmEntry", (-1.5, 3.4, 26.0), (-1.0, 0.7, 26.0), 110, (1.0, 0.46, 0.22), radius=0.7)
    # subtle red accent in the tunnel mouth
    light("POINT", "TunnelRed", (5.6, 2.6, 47.7), (4.2, 1.0, 42.0), 320, (1.0, 0.12, 0.06), radius=0.7)

    limit_shadows({"KeyCool", "LinQiTorch", "WarmBack"})
    s.view_settings.exposure = 0.25
    compositor_glare(strength=0.55, threshold=1.4)
    render(RENDERS / "title_bg.png", 1920, 1080, 48)
    bpy.ops.wm.save_as_mainfile(filepath=str(ART / "AshenLastExit_keyart.blend"))


# ===========================================================================
# 2. Ending scenes
# ===========================================================================
def render_endings():
    # ---- Dawn: the train pulls out toward sunrise ----
    s = reset()
    setup_world((0.014, 0.008, 0.004), 0.5)
    col = s.collection
    import_asset("level_b2.glb", move=False)
    import_asset("train.glb", move=False)
    new_l, root_l = import_asset("linqi.glb", pos_gd=(-3.9, 0.0, 32.8), yaw_deg=168.0)
    new_x, root_x = import_asset("xiaoman.glb", pos_gd=(-2.75, 0.0, 32.35), yaw_deg=168.0)
    pose(new_l, {"LinQiArmL": (12, 0, -20), "LinQiArmR": (-6, 0, 14), "LinQiHead": (-4, 0, 0)})
    pose(new_x, {"XiaomanArmL": (-20, 0, -42), "XiaomanArmR": (22, 0, 24), "XiaomanHead": (-5, 0, 0)})
    # giant dawn glow plane at the tunnel mouth
    glow = solid("DawnGlow", "#ffd591", 0.2, 0.0, "#ffad55", 18.0)
    box("DawnPortal", (4.8, 2.5, 48.68), (5.8, 5.4, 0.12), glow, col)
    # volumetric warm fog
    mat = bpy.data.materials.new("FogDawn"); mat.use_nodes = True; nt = mat.node_tree; nt.nodes.clear()
    outn = nt.nodes.new("ShaderNodeOutputMaterial"); vn = nt.nodes.new("ShaderNodeVolumePrincipled")
    vn.inputs["Density"].default_value = 0.022; vn.inputs["Color"].default_value = (1.0, 0.62, 0.36, 1); vn.inputs["Anisotropy"].default_value = 0.5
    nt.links.new(vn.outputs["Volume"], outn.inputs["Volume"])
    box("DawnFog", (0.0, 2.8, 39.5), (22, 8, 22), mat, col)
    add_particles(col, count=150, center=(0, 2.0, 37), extent=(6.5, 2.5, 10), seed=9)
    camera((-4.9, 1.65, 29.3), (1.6, 2.2, 44.5), lens=29.0)
    light("AREA", "SunKey", (6.0, 5.5, 47.0), (0.0, 1.0, 34.0), 3000, (1.0, 0.57, 0.29), size=6.0)
    light("AREA", "WarmFill", (-4.0, 3.0, 34.0), (-2.6, 1.2, 32.5), 330, (1.0, 0.68, 0.43), size=2.5)
    light("AREA", "CoolRim", (-5.5, 3.7, 30.8), (-3.4, 1.2, 32.6), 180, (0.35, 0.66, 0.75), size=2.4)
    light("SPOT", "DawnShaft", (4.8, 4.8, 47.7), (-1.2, 1.1, 34.0), 4500, (1.0, 0.55, 0.27), spot_size=52, blend=0.5)
    light("POINT", "TorchGlow", (2.6, 1.4, 36.8), (2.8, 0.6, 38.0), 400, (1.0, 0.65, 0.34), radius=0.5)
    compositor_glare()
    render(RENDERS / "ending_dawn.png", 1600, 900, 40)

    # ---- Echo: Xiaoman alone in the warm train doorway ----
    s = reset()
    setup_world((0.003, 0.009, 0.011), 0.33)
    col = s.collection
    import_asset("level_b2.glb", move=False)
    import_asset("train.glb", move=False)
    new_x, root_x = import_asset("xiaoman.glb", pos_gd=(4.18, 0.378, 29.95), yaw_deg=180.0)
    # seated-ish little figure looking down, hugging bunny would be too complex; hands clasped
    pose(new_x, {"XiaomanHead": (16, 0, -8), "XiaomanArmL": (-25, 0, -18), "XiaomanElbowL": (-58, 0, 0),
                 "XiaomanArmR": (-25, 0, 18), "XiaomanElbowR": (-58, 0, 0), "XiaomanTorso": (6, 0, 0)})
    add_fog(col, center_gd=(2.6, 2.5, 31.0), size_gd=(14, 6, 18), density=0.012, color=(0.42, 0.55, 0.55))
    add_particles(col, count=90, center=(2.0, 1.7, 30.0), extent=(4.5, 1.8, 6.0), seed=13)
    camera((0.65, 1.42, 27.6), (3.62, 1.36, 30.0), lens=44.0)
    # warm interior bloom
    light("POINT", "CarWarm", (4.05, 2.46, 30.0), (3.6, 1.2, 30.0), 240, (1.0, 0.64, 0.32), radius=0.28)
    light("AREA", "XiaomanKey", (2.1, 2.2, 29.0), (4.2, 0.95, 30.0), 170, (1.0, 0.74, 0.47), size=1.3)
    light("AREA", "ColdRim", (-0.5, 3.6, 32.8), (3.8, 1.0, 30.0), 380, (0.24, 0.62, 0.7), size=2.6)
    light("POINT", "PlatformRed", (1.2, 2.9, 33.2), (2.2, 0.6, 31.4), 170, (1.0, 0.24, 0.09), radius=0.5)
    light("SPOT", "DoorBeam", (1.95, 1.55, 29.4), (4.3, 1.0, 30.0), 500, (1.0, 0.82, 0.54), spot_size=38, blend=0.5)
    compositor_glare()
    render(RENDERS / "ending_echo.png", 1600, 900, 36)

    # ---- Alone: the same doorway, empty, a single red thread on the seat ----
    # Re-use the just-built scene: hide Xiaoman, add a small red object on the bench
    for o in new_x:
        o.hide_render = True
    red = solid("RedThreadKey", "#cd402b", 0.45, 0.0, "#e25434", 0.8)
    box("RedThreadA", (4.88, 0.985, 29.84), (0.06, 0.02, 0.36), red, col)
    box("RedThreadB", (4.88, 0.985, 30.07), (0.16, 0.02, 0.035), red, col)
    # slightly cooler more distant framing, same camera adjusted
    s.camera.location = b((1.35, 1.5, 27.25))
    d = b((3.62, 1.42, 30.0)) - s.camera.location
    s.camera.rotation_euler = d.to_track_quat("-Z", "Y").to_euler()
    s.camera.data.lens = 42.0
    # dim interior key
    for name, e in [("CarWarm", 170), ("XiaomanKey", 90)]:
        if name in bpy.data.lights:
            bpy.data.lights[name].energy = e
    render(RENDERS / "ending_alone.png", 1600, 900, 32)


if __name__ == "__main__":
    which = sys.argv[-1] if len(sys.argv) > 1 else "all"
    if "--" in sys.argv:
        args = sys.argv[sys.argv.index("--") + 1:]
        which = args[0] if args else "all"
    if which in ("all", "title"):
        render_title()
    if which in ("all", "endings"):
        render_endings()
    print("KEYART_DONE")
