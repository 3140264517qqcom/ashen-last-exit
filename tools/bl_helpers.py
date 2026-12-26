"""Blender helpers shared by the Ashen Last Exit asset builders.

All layout coordinates are authored in Godot space (x east, y up, z south)
and converted to Blender space with ``b(x, y, z) = (x, -z, y)``.
"""
from __future__ import annotations

import math
from pathlib import Path

import bmesh
import bpy
from mathutils import Quaternion, Vector

ROOT = Path(__file__).resolve().parent.parent
ASSETS = ROOT / "assets"
TEX = ASSETS / "textures"
SIGNS = ASSETS / "signs"
DECALS = ASSETS / "decals"
ART = ROOT.parent / "art_source" / "AshenLastExit"
MODELS = ASSETS / "models"


def reset():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    MAT_CACHE.clear()
    s = bpy.context.scene
    s.unit_settings.system = "METRIC"
    s.render.engine = "BLENDER_EEVEE_NEXT"
    return s


def b(p):
    return Vector((float(p[0]), -float(p[2]), float(p[1])))


def g(v):
    """Blender vector interpreted as a Godot-space vector."""
    return Vector((v[0], v[2], -v[1]))


def srgb_to_lin(v):
    v = v / 255.0
    return v / 12.92 if v <= 0.04045 else ((v + 0.055) / 1.055) ** 2.4


def hexcol(h: str):
    h = h.lstrip("#")
    return tuple(srgb_to_lin(int(h[i:i + 2], 16)) for i in (0, 2, 4))


def new_collection(name: str):
    col = bpy.data.collections.new(name)
    bpy.context.scene.collection.children.link(col)
    return col


MAT_CACHE = {}


def solid(name: str, h: str | tuple, rough: float = 0.65, metal: float = 0.0,
          emission: str | tuple | None = None, emission_strength: float = 0.0,
          alpha: float = 1.0, backface: bool = True, coat: float = 0.0):
    key = ("solid", name)
    if key in MAT_CACHE:
        return MAT_CACHE[key]
    mat = bpy.data.materials.new(name)
    mat.use_nodes = True
    mat.use_backface_culling = not backface
    bsdf = mat.node_tree.nodes.get("Principled BSDF")
    col = hexcol(h) if isinstance(h, str) else (tuple(h[:3]) if max(h[:3]) <= 1.0 else tuple(c / 255 for c in h[:3]))
    bsdf.inputs["Base Color"].default_value = (*col, 1.0)
    bsdf.inputs["Roughness"].default_value = rough
    bsdf.inputs["Metallic"].default_value = metal
    if coat:
        try:
            bsdf.inputs["Coat Weight"].default_value = coat
        except Exception:
            pass
    if emission is not None:
        ec = hexcol(emission) if isinstance(emission, str) else tuple(emission[:3])
        bsdf.inputs["Emission Color"].default_value = (*ec, 1.0)
        bsdf.inputs["Emission Strength"].default_value = emission_strength
    if alpha < 1.0:
        bsdf.inputs["Alpha"].default_value = alpha
        try:
            mat.surface_render_method = "DITHERED"
        except Exception:
            pass
    MAT_CACHE[key] = mat
    return mat


def image_mat(name: str, image_name: str, kind: str = "sign", rough: float = 0.8,
              emission_strength: float = 0.0, normal_name: str | None = None,
              backface: bool = True, metallic: float = 0.0, alpha: bool = False):
    key = ("image", name)
    if key in MAT_CACHE:
        return MAT_CACHE[key]
    base = SIGNS if kind == "sign" else TEX
    path = base / image_name
    mat = bpy.data.materials.new(name)
    mat.use_nodes = True
    mat.use_backface_culling = backface
    nt = mat.node_tree
    nodes, links = nt.nodes, nt.links
    bsdf = nodes.get("Principled BSDF")
    bsdf.inputs["Roughness"].default_value = rough
    bsdf.inputs["Metallic"].default_value = metallic
    tex = nodes.new("ShaderNodeTexImage")
    img = bpy.data.images.load(str(path), check_existing=True)
    img.colorspace_settings.name = "sRGB"
    tex.image = img
    links.new(tex.outputs["Color"], bsdf.inputs["Base Color"])
    if emission_strength > 0:
        links.new(tex.outputs["Color"], bsdf.inputs["Emission Color"])
        bsdf.inputs["Emission Strength"].default_value = emission_strength
    if alpha:
        links.new(tex.outputs["Alpha"], bsdf.inputs["Alpha"])
        try:
            mat.surface_render_method = "DITHERED"
        except Exception:
            pass
    if normal_name:
        ntex = nodes.new("ShaderNodeTexImage")
        nimg = bpy.data.images.load(str(TEX / normal_name), check_existing=True)
        nimg.colorspace_settings.name = "Non-Color"
        ntex.image = nimg
        nmap = nodes.new("ShaderNodeNormalMap")
        links.new(ntex.outputs["Color"], nmap.inputs["Color"])
        links.new(nmap.outputs["Normal"], bsdf.inputs["Normal"])
    MAT_CACHE[key] = mat
    return mat


def finish_obj(name, bm, mat, collection, parent=None, local=(0, 0, 0), smooth=False):
    """bm vertices must already be in Blender local coordinates."""
    mesh = bpy.data.meshes.new(name)
    bm.to_mesh(mesh)
    bm.free()
    if smooth:
        for poly in mesh.polygons:
            poly.use_smooth = True
    obj = bpy.data.objects.new(name, mesh)
    collection.objects.link(obj)
    if mat is not None:
        mesh.materials.append(mat)
    if parent is not None:
        obj.parent = parent
        obj.matrix_parent_inverse.identity()
    obj.location = b(local)
    return obj


def new_empty(name, collection, parent=None, local=(0, 0, 0)):
    e = bpy.data.objects.new(name, None)
    e.empty_display_size = 0.2
    collection.objects.link(e)
    if parent is not None:
        e.parent = parent
        e.matrix_parent_inverse.identity()
    e.location = b(local)
    return e


def obj_from_verts_faces(name, verts_gd, faces, mat, collection, parent=None, uvs=None, local=(0, 0, 0), smooth=False):
    mesh = bpy.data.meshes.new(name)
    mesh.from_pydata([b(v) for v in verts_gd], [], faces)
    mesh.update()
    if uvs is not None:
        uv_layer = mesh.uv_layers.new(name="UVMap")
        for poly in mesh.polygons:
            for li in poly.loop_indices:
                vi = mesh.loops[li].vertex_index
                uv_layer.data[li].uv = uvs[vi]
    obj = bpy.data.objects.new(name, mesh)
    collection.objects.link(obj)
    mesh.materials.append(mat)
    if smooth:
        for poly in mesh.polygons:
            poly.use_smooth = True
    if parent is not None:
        obj.parent = parent
        obj.matrix_parent_inverse.identity()
    obj.location = b(local)
    return obj


def box(name, center, size, mat, collection, parent=None, bevel: float = 0.0, smooth=False):
    bm = bmesh.new()
    bmesh.ops.create_cube(bm, size=1.0)
    sx, sy, sz = size
    for v in bm.verts:
        gv = g(v.co)
        gv = Vector((gv.x * sx, gv.y * sy, gv.z * sz))
        v.co = b(gv)
    obj = finish_obj(name, bm, mat, collection, parent=parent, local=center, smooth=smooth)
    if bevel > 0:
        mod = obj.modifiers.new("Bevel", "BEVEL")
        mod.width = bevel
        mod.segments = 2
    return obj


def sphere(name, center, scale, mat, collection, parent=None, local=None, segments=18, rings=10, smooth=True):
    bm = bmesh.new()
    bmesh.ops.create_uvsphere(bm, u_segments=segments, v_segments=rings, radius=1.0)
    uv_layer = bm.loops.layers.uv.verify()
    sc = (scale, scale, scale) if isinstance(scale, (int, float)) else scale
    orig = {}
    for v in bm.verts:
        orig[v.index] = g(v.co).copy()
    for face in bm.faces:
        for loop in face.loops:
            og = orig[loop.vert.index].normalized() if orig[loop.vert.index].length > 1e-9 else Vector((0, 1, 0))
            loop[uv_layer].uv = (math.atan2(og.z, og.x) / math.tau + 0.5, math.asin(max(-1.0, min(1.0, og.y))) / math.pi + 0.5)
    for v in bm.verts:
        gv = g(v.co)
        gv = Vector((gv.x * sc[0], gv.y * sc[1], gv.z * sc[2])) + Vector(center)
        v.co = b(gv)
    return finish_obj(name, bm, mat, collection, parent=parent, local=local if local is not None else (0, 0, 0), smooth=smooth)


def cone(name, base, tip, radius, mat, collection, parent=None, local=None, radius_tip=0.0, segments=10, smooth=True):
    """A tapered cone/cylinder from base to tip (Godot coordinates, local to object/parent)."""
    base_v, tip_v = Vector(base), Vector(tip)
    delta = tip_v - base_v
    length = delta.length
    if length < 1e-6:
        length = 0.001
    direction = delta.normalized()
    quat = Vector((0, 1, 0)).rotation_difference(direction)
    bm = bmesh.new()
    # normalize radii around 1 first so shared helper meshes behave predictably
    bmesh.ops.create_cone(bm, cap_ends=True, cap_tris=False, segments=segments,
                          radius1=1.0, radius2=1.0 if radius_tip > 0 else 0.0, depth=1.0)
    uv_layer = bm.loops.layers.uv.verify()
    for face in bm.faces:
        for loop in face.loops:
            og = g(loop.vert.co)
            ang = math.atan2(og.z, og.x) / math.tau + 0.5
            loop[uv_layer].uv = (ang, max(0.0, min(1.0, og.y + 0.5)))
    for v in bm.verts:
        gv = g(v.co)
        taper = radius + (radius_tip - radius) * (gv.y + 0.5)
        gv = Vector((gv.x * taper, gv.y * length, gv.z * taper))
        gv = quat @ gv
        gv += base_v + direction * (length * 0.5)
        v.co = b(gv)
    return finish_obj(name, bm, mat, collection, parent=parent, local=local if local is not None else (0, 0, 0), smooth=smooth)


def cyl_x(name, center, radius, length, mat, collection, parent=None):
    c = Vector(center)
    return cone(name, (c.x - length / 2, c.y, c.z), (c.x + length / 2, c.y, c.z), radius, mat, collection, parent=parent)


def cyl_y(name, center, radius, length, mat, collection, parent=None):
    c = Vector(center)
    return cone(name, (c.x, c.y - length / 2, c.z), (c.x, c.y + length / 2, c.z), radius, mat, collection, parent=parent)


def cyl_z(name, center, radius, length, mat, collection, parent=None):
    c = Vector(center)
    return cone(name, (c.x, c.y, c.z - length / 2), (c.x, c.y, c.z + length / 2), radius, mat, collection, parent=parent)


def quad(name, bl, br, tr, tl, mat, collection, uvs=None, parent=None, local=(0, 0, 0)):
    verts = [bl, br, tr, tl]
    if uvs is None:
        uvs = [(0, 0), (1, 0), (1, 1), (0, 1)]
    return obj_from_verts_faces(name, verts, [(0, 1, 2, 3)], mat, collection, parent=parent, uvs=uvs, local=local)


def plane(name, center, width, height, normal, mat, collection, uv_repeat=(1.0, 1.0), parent=None, local=(0, 0, 0)):
    """Textured plane facing ``normal``; text reads upright for a viewer looking at it."""
    n = Vector(normal).normalized()
    up = Vector((0, 1, 0))
    right = (-n).cross(up)
    if right.length < 1e-5:
        right = Vector((1, 0, 0))
    right.normalize()
    c = Vector(center)
    bl = c - right * (width / 2) - up * (height / 2)
    br = c + right * (width / 2) - up * (height / 2)
    tr = c + right * (width / 2) + up * (height / 2)
    tl = c - right * (width / 2) + up * (height / 2)
    u, v = uv_repeat
    return quad(name, bl, br, tr, tl, mat, collection,
                uvs=[(0, 0), (u, 0), (u, v), (0, v)], parent=parent, local=local)


def floor_quad(name, x0, x1, z0, z1, y, mat, collection, tile=2.0, normal_up=True):
    u = abs(x1 - x0) / tile
    v = abs(z1 - z0) / tile
    if normal_up:
        bl, br, tr, tl = (x0, y, z1), (x1, y, z1), (x1, y, z0), (x0, y, z0)
    else:
        bl, br, tr, tl = (x0, y, z0), (x1, y, z0), (x1, y, z1), (x0, y, z1)
    return quad(name, bl, br, tr, tl, mat, collection, uvs=[(0, 0), (u, 0), (u, v), (0, v)])


def text_plane_wall(name, x_or_z, a0, a1, y0, y1, axis, positive, mat, collection, tile=2.0, offset=0.025):
    """Textured wall rectangle along z (axis='x') or x (axis='z'). Returns plane object."""
    if axis == "x":
        n = Vector((1 if positive else -1, 0, 0))
        c = (x_or_z + n.x * offset, (y0 + y1) / 2, (a0 + a1) / 2)
        w = abs(a1 - a0)
        h = abs(y1 - y0)
    else:
        n = Vector((0, 0, 1 if positive else -1))
        c = ((a0 + a1) / 2, (y0 + y1) / 2, x_or_z + n.z * offset)
        w = abs(a1 - a0)
        h = abs(y1 - y0)
    u = w / tile
    v = h / tile
    # text upright
    up = Vector((0, 1, 0))
    right = (-n).cross(up).normalized()
    bl = Vector(c) - right * (w / 2) - up * (h / 2)
    br = Vector(c) + right * (w / 2) - up * (h / 2)
    tr = Vector(c) + right * (w / 2) + up * (h / 2)
    tl = Vector(c) - right * (w / 2) + up * (h / 2)
    return quad(name, bl, br, tr, tl, mat, collection, uvs=[(0, 0), (u, 0), (u, v), (0, v)])


def wall_segment(name, axis, fixed, a0, a1, y0, y1, positive, lower, upper, split, trim_mat, collection, tile=2.0, trim_h=0.12):
    """Build an interior wall section with tile wainscot below ``split`` and concrete above."""
    objs = []
    if y0 < split:
        lo_y1 = min(split, y1)
        objs.append(text_plane_wall(name + "_tile", fixed, a0, a1, y0, lo_y1, axis, positive, lower, collection, tile=tile))
    if y1 > split + 0.01:
        hi_y0 = max(split + trim_h, y0)
        if y1 > hi_y0:
            objs.append(text_plane_wall(name + "_upper", fixed, a0, a1, hi_y0, y1, axis, positive, upper, collection, tile=tile))
        # trim strip
        if y1 > split and split + trim_h > y0:
            ta = split
            tb = min(split + trim_h, y1)
            if tb > ta:
                objs.append(text_plane_wall(name + "_trim", fixed, a0, a1, ta, tb, axis, positive, trim_mat, collection, tile=1.0, offset=0.035))
    return objs


def door_frame(collection, axis, fixed, a0, a1, height, mats, depth=0.32, jamb=0.12):
    """Visual metal door frame; opening axis is z if axis='x' else x."""
    metal, accent = mats
    if axis == "x":
        for side, p in (("a", a0 - jamb / 2), ("b", a1 + jamb / 2)):
            box(f"Frame_{fixed:g}_{p:g}_{side}", (fixed, height / 2, p), (depth, height, jamb), metal, collection, bevel=0.015)
            box(f"FrameGlow_{fixed:g}_{p:g}_{side}", (fixed, 0.14, p), (depth + 0.02, 0.04, jamb + 0.02), accent, collection)
        box(f"Frame_{fixed:g}_top", (fixed, height + jamb / 2, (a0 + a1) / 2), (depth, jamb, a1 - a0), metal, collection, bevel=0.015)
        box(f"FrameGlow_{fixed:g}_top", (fixed, height - 0.025, (a0 + a1) / 2), (depth + 0.02, 0.04, a1 - a0 + jamb), accent, collection)
    else:
        for side, p in (("a", a0 - jamb / 2), ("b", a1 + jamb / 2)):
            box(f"Frame_{fixed:g}_{p:g}_{side}", (p, height / 2, fixed), (jamb, height, depth), metal, collection, bevel=0.015)
            box(f"FrameGlow_{fixed:g}_{p:g}_{side}", (p, 0.14, fixed), (jamb + 0.02, 0.04, depth + 0.02), accent, collection)
        box(f"Frame_{fixed:g}_top", ((a0 + a1) / 2, height + jamb / 2, fixed), (a1 - a0, jamb, depth), metal, collection, bevel=0.015)
        box(f"FrameGlow_{fixed:g}_top", ((a0 + a1) / 2, height - 0.025, fixed), (a1 - a0 + jamb, 0.04, depth + 0.02), accent, collection)


def open_door_leaf(name, axis, fixed, hinge_pos, width, height, mat, collection, swing_sign=1.0, angle_deg=82.0, thick=0.065):
    """A simple opened metal door leaf lying against the adjacent wall (visual only)."""
    # For axis='x' wall, leaf is a box extending perpendicular from wall into room or flat against wall.
    if axis == "x":
        # hinge at z=hinge_pos, extends along z when closed; opened ~ flat against wall on room side
        center = (fixed + swing_sign * 0.11, height / 2, hinge_pos + (width / 2) * swing_sign)
        meshes = [box(name, center, (thick, height, width), mat, collection, bevel=0.012)]
        # small vision slit + handle
        meshes.append(box(name + "_handle", (fixed + swing_sign * 0.17, height * 0.48, hinge_pos + width * 0.88 * swing_sign),
                          (0.04, 0.22, 0.045), solid("SteelBright", "#8d9994", 0.3, 0.85), collection))
    else:
        center = (hinge_pos + (width / 2) * swing_sign, height / 2, fixed + swing_sign * 0.11)
        meshes = [box(name, center, (width, height, thick), mat, collection, bevel=0.012)]
        meshes.append(box(name + "_handle", (hinge_pos + width * 0.88 * swing_sign, height * 0.48, fixed + swing_sign * 0.17),
                          (0.045, 0.22, 0.04), solid("SteelBright", "#8d9994", 0.3, 0.85), collection))
    return meshes


def pipe_run(collection, points, radius, mat, name="Pipe", segments=10):
    for i in range(len(points) - 1):
        a, b_ = Vector(points[i]), Vector(points[i + 1])
        cone(f"{name}_{i}", a, b_, radius, mat, collection, segments=segments, smooth=True)


def ceiling_light(collection, center, length=1.4, width=0.24, mat_housing=None, mat_tube=None, along="z", dead=False):
    """A basic hanging fluorescent fixture (actual light nodes are added in Godot)."""
    housing = mat_housing or solid("LightHousing", "#283230", 0.5, 0.5)
    tube = mat_tube or solid("LightTubeWarm", "#fff1cd", 0.4, 0.0, "#ffe4b2", 5.0)
    cx, cy, cz = center
    if along == "z":
        box(f"LightHousing_{cx:g}_{cz:g}", (cx, cy, cz), (width, 0.08, length), housing, collection)
        box(f"LightTube_{cx:g}_{cz:g}", (cx, cy - 0.055, cz), (width * 0.5, 0.035, length * 0.86), tube, collection)
        for dz in (-length * 0.36, length * 0.36):
            cone(f"LightCable_{cx:g}_{cz:g}_{dz:g}", (cx, cy, cz + dz), (cx, cy + 0.35, cz + dz), 0.012, housing, collection, segments=6)
    else:
        box(f"LightHousing_{cx:g}_{cz:g}", (cx, cy, cz), (length, 0.08, width), housing, collection)
        box(f"LightTube_{cx:g}_{cz:g}", (cx, cy - 0.055, cz), (length * 0.86, 0.035, width * 0.5), tube, collection)


def ceiling_pipes(collection, x, ys, z0, z1, mats, radius=0.055):
    for i, y in enumerate(ys):
        mat = mats[i % len(mats)]
        pipe_run(collection, [(x, y, z0), (x, y, z1)], radius * (1.0 if i % 2 else 0.75), mat, name=f"CeilPipe_{x:g}_{i}")
    # occasional clamps
    for z in range(int(z0) + 2, int(z1), 4):
        for y in ys:
            box(f"PipeClamp_{x:g}_{z}_{y:g}", (x, y, z), (0.2, 0.04, 0.07), solid("PipeClamp", "#4a5451", 0.5, 0.6), collection)


def export_glb(collection, path, include=None):
    bpy.ops.object.select_all(action="DESELECT")
    objs = list(collection.all_objects) if include is None else include
    for o in objs:
        o.select_set(True)
    bpy.context.view_layer.objects.active = objs[0] if objs else None
    path.parent.mkdir(parents=True, exist_ok=True)
    bpy.ops.export_scene.gltf(
        filepath=str(path), export_format="GLB", use_selection=True, export_apply=True,
        export_yup=True, export_materials="EXPORT", export_cameras=False, export_lights=False,
        export_animations=False, export_extras=True, export_texcoords=True, export_normals=True,
        export_image_format="AUTO",
    )
    print("EXPORTED", path, f"{path.stat().st_size / 1024:.0f} KB")


def save_blend(name):
    ART.mkdir(parents=True, exist_ok=True)
    path = ART / name
    bpy.ops.wm.save_as_mainfile(filepath=str(path))
    print("SAVED_BLEND", path)
    return path
