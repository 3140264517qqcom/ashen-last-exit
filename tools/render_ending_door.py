"""Re-render the train-door ending illustrations from a clean platform angle."""
import sys, math
from pathlib import Path
TOOLS = Path(__file__).resolve().parent
if str(TOOLS) not in sys.path:
    sys.path.insert(0, str(TOOLS))
import bpy
from bl_helpers import reset, b, MODELS, ROOT, solid, box
from render_keyart import setup_world, import_asset, pose, camera, light, add_fog, add_particles, compositor_glare, render, limit_shadows

RENDERS = ROOT / "assets" / "renders"

def setup(fog_density=0.011):
    s = reset()
    setup_world((0.005, 0.011, 0.014), 0.35)
    col = s.collection
    import_asset("level_b2.glb", move=False)
    import_asset("train.glb", move=False)
    add_fog(col, center_gd=(0.2, 2.4, 31.0), size_gd=(14, 6, 16), density=fog_density, color=(0.48, 0.6, 0.6))
    add_particles(col, count=85, center=(0.6, 1.8, 30.4), extent=(4.0, 1.6, 4.5), seed=23)
    return s, col

def common_lights():
    camera((-2.35, 1.58, 30.92), (3.75, 1.42, 29.95), lens=38.0)
    light("POINT", "CarWarm", (4.05, 2.48, 30.0), (3.5, 1.3, 30.0), 190, (1.0, 0.62, 0.30), radius=0.26)
    light("AREA", "GirlKey", (-0.3, 2.3, 30.6), (4.2, 1.0, 30.0), 360, (1.0, 0.71, 0.44), size=2.0)
    light("AREA", "ColdRim", (-4.2, 3.8, 32.8), (3.8, 1.2, 30.0), 700, (0.26, 0.64, 0.72), size=3.0)
    light("POINT", "PlatformRed", (1.8, 2.8, 33.2), (2.0, 0.6, 31.5), 170, (1.0, 0.25, 0.10), radius=0.5)
    light("SPOT", "DoorBeam", (2.9, 1.9, 30.0), (4.4, 1.0, 30.0), 220, (1.0, 0.83, 0.56), spot_size=34, blend=0.5)
    light("AREA", "TrainsideFill", (1.0, 3.2, 27.2), (3.2, 1.8, 28.8), 140, (0.55, 0.78, 0.84), size=2.5)
    s = bpy.context.scene
    limit_shadows({"GirlKey", "TrainsideFill"})
    s.view_settings.exposure = 0.35
    compositor_glare(strength=0.5, threshold=1.4)

def echo_alone():
    for name in ("ending_echo.png", "ending_alone.png"):
        setup(0.012)
        new_x, _ = import_asset("xiaoman.glb", pos_gd=(4.18, 0.378, 29.98), yaw_deg=180.0)
        pose(new_x, {"XiaomanHead": (12, 0, -6), "XiaomanArmL": (-20, 0, -14), "XiaomanElbowL": (-52, 0, 0),
                     "XiaomanArmR": (-20, 0, 14), "XiaomanElbowR": (-52, 0, 0), "XiaomanTorso": (4, 0, 0)})
        common_lights()
        if name == "ending_alone.png":
            for o in new_x:
                o.hide_render = True
            # A single red bracelet left at the doorway, catching the light.
            red = solid("RedStringKey", "#d24a30", 0.5, 0.0, "#e25133", 1.0)
            s = bpy.context.scene
            col = s.collection
            box("RedStringA", (2.42, 0.045, 30.0), (0.34, 0.025, 0.055), red, col)
            box("RedStringB", (2.59, 0.045, 30.05), (0.055, 0.025, 0.22), red, col)
            light("POINT", "StringSpot", (2.3, 1.0, 29.95), (2.5, 0.0, 30.0), 80, (1.0, 0.42, 0.24), radius=0.2)
        render(RENDERS / name, 1600, 900, 36)

if __name__ == "__main__":
    echo_alone()
    print("ENDING_DOOR_DONE")
