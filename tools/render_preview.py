import bpy, sys, math
from pathlib import Path
from mathutils import Vector
TOOLS = Path(__file__).resolve().parent
if str(TOOLS) not in sys.path:
    sys.path.insert(0, str(TOOLS))
from bl_helpers import reset, b, MODELS, ROOT

scene = reset()
s = scene
s.render.engine = 'BLENDER_EEVEE_NEXT'
s.render.resolution_x = 1500
s.render.resolution_y = 800
s.render.image_settings.file_format = 'PNG'
s.render.film_transparent = False
s.view_settings.look = 'AgX - Medium High Contrast'

# world
w = bpy.data.worlds.new('W'); s.world = w; w.use_nodes = True
bg = w.node_tree.nodes['Background']; bg.inputs['Color'].default_value = (0.012, 0.024, 0.028, 1); bg.inputs['Strength'].default_value = 0.6

def import_glb(name, pos_gd, scale=1.0):
    before = set(bpy.data.objects)
    bpy.ops.import_scene.gltf(filepath=str(MODELS / name))
    new = [o for o in bpy.data.objects if o not in before]
    roots = [o for o in new if o.parent is None]
    for r in roots:
        r.location = b(r.location) + b(pos_gd) if False else r.location
        r.location += b(pos_gd)
        r.scale = (r.scale[0] * scale,) * 3
        r.rotation_mode = 'XYZ'
    return new, roots

new_e, re = import_glb('echo.glb', (-3.0, 0, 0))
new_x, rx = import_glb('xiaoman.glb', (0.0, 0, 0))
new_l, rl = import_glb('linqi.glb', (2.9, 0, 0), 1.0)
# ground
mat = bpy.data.materials.new('G'); mat.use_nodes = True
mat.node_tree.nodes['Principled BSDF'].inputs['Base Color'].default_value = (0.015, 0.025, 0.027, 1)
mat.node_tree.nodes['Principled BSDF'].inputs['Roughness'].default_value = 0.35
bpy.ops.mesh.primitive_plane_add(size=30, location=(0, 0, -0.002)); bpy.context.object.data.materials.append(mat)
# pose LinQi slightly: raise right arm
for o in new_l:
    if o.name == 'LinQiElbowR':
        o.rotation_mode = 'XYZ'; o.rotation_euler = (math.radians(-70), 0, 0)
# back wall
bpy.ops.mesh.primitive_cube_add(size=1, location=b((0, 2.5, -2.5)))
wall = bpy.context.object; wall.scale = (14, 6, 6) if False else (14, 0.2, 6)
wm = bpy.data.materials.new('Wm'); wm.use_nodes = True; wm.node_tree.nodes['Principled BSDF'].inputs['Base Color'].default_value=(0.025,0.045,0.047,1); wall.data.materials.append(wm)
# lights
def area(name, pos_gd, energy, color, size=3.0, target=(0,1.1,0)):
    l = bpy.data.lights.new(name, 'AREA'); l.energy = energy; l.color = color; l.size = size
    o = bpy.data.objects.new(name, l); s.collection.objects.link(o); o.location = b(pos_gd)
    d = b(target) - o.location; o.rotation_euler = d.to_track_quat('-Z','Y').to_euler(); return o
area('Key', (-1.5, 3.6, 4.5), 900, (0.68, 0.86, 0.88), 4.0)
area('RimAmber', (4.0, 2.5, -1.8), 1100, (1.0, 0.42, 0.14), 3.0)
area('Fill', (0.5, 2.2, 3.8), 500, (1.0, 0.66, 0.33), 3.0)
area('RimCyan', (-4.0, 3.0, -2.5), 900, (0.2, 0.7, 0.75), 2.5)
# camera
cam_data = bpy.data.cameras.new('Cam'); cam_data.lens = 42
cam = bpy.data.objects.new('Cam', cam_data); s.collection.objects.link(cam); s.camera = cam
cam.location = b((0, 1.45, 9.2)); d = b((0, 1.15, 0)) - cam.location
cam.rotation_euler = d.to_track_quat('-Z','Y').to_euler()
s.render.filepath = str(ROOT / 'tests' / 'screenshots' / '_char_preview.png')
bpy.ops.render.render(write_still=True)
print('PREVIEW_DONE')
