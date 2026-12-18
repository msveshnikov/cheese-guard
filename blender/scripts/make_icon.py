"""App icon: the cheese wedge with a mouse peeking at it, rendered with Cycles.

    blender -b --factory-startup -P blender/scripts/make_icon.py

Writes assets/ui/icon.png (512), icon_192.png, adaptive_fg_432.png (transparent), adaptive_bg_432.png,
adaptive_mono_432.png and icon.ico, plus renders/icon_preview.png.
"""
import math
import os
import struct
import sys

import bpy
from mathutils import Vector

sys.path.insert(0, os.path.dirname(__file__))
import lib_geo as G  # noqa: E402

UI = os.path.join(G.ROOT, "assets", "ui")


def imp(name, loc=(0, 0, 0), rot_z=0.0, scale=1.0):
    before = set(bpy.data.objects)
    bpy.ops.import_scene.gltf(filepath=os.path.join(G.MODELS, name + ".glb"))
    new = [o for o in bpy.data.objects if o not in before]
    roots = [o for o in new if o.parent is None]
    for r in roots:
        r.location = loc
        r.rotation_mode = "XYZ"
        r.rotation_euler = (0, 0, rot_z)
        r.scale = (scale, scale, scale)
    return new


def principled(o, color, rough):
    for slot in o.material_slots:
        m = slot.material
        if not m or not m.use_nodes:
            continue
        p = next((n for n in m.node_tree.nodes if n.type == "BSDF_PRINCIPLED"), None)
        if p:
            nm = m.name.lower()
            if "rind" in nm:
                p.inputs["Base Color"].default_value = (0.85, 0.4, 0.02, 1)
            elif "paste" in nm:
                p.inputs["Base Color"].default_value = (1.0, 0.7, 0.16, 1)
            p.inputs["Roughness"].default_value = rough


def render(path, res, transparent):
    sc = bpy.context.scene
    sc.render.resolution_x = sc.render.resolution_y = res
    sc.render.film_transparent = transparent
    sc.render.filepath = path
    bpy.ops.render.render(write_still=True)


def main():
    G.reset()
    sc = bpy.context.scene
    sc.render.engine = "CYCLES"
    sc.cycles.samples = 64
    sc.cycles.device = "CPU"
    try:
        sc.view_settings.view_transform = "Standard"
        pass
    except Exception:
        pass
    ch = imp("cheese")
    for o in ch:
        if o.type == "MESH":
            principled(o, None, 0.45)
    # mouse peeking from the right, looking at the cheese
    imp("mouse_grey", loc=(1.05, -1.0, 0.0), rot_z=math.radians(122), scale=2.6)
    w = bpy.data.worlds.new("w")
    w.use_nodes = True
    w.node_tree.nodes["Background"].inputs[0].default_value = (1.0, 0.75, 0.45, 1)
    w.node_tree.nodes["Background"].inputs[1].default_value = 0.7
    sc.world = w
    sun = bpy.data.objects.new("sun", bpy.data.lights.new("sun", "SUN"))
    sun.data.energy = 4.0
    sun.data.angle = math.radians(8)
    sc.collection.objects.link(sun)
    sun.rotation_euler = (math.radians(40), math.radians(-10), math.radians(-35))
    cam = bpy.data.objects.new("cam", bpy.data.cameras.new("cam"))
    sc.collection.objects.link(cam)
    cam.data.lens = 62
    cam.location = (0.9, -4.6, 2.5)
    tgt = Vector((0.3, -0.3, 0.42))
    cam.rotation_euler = (tgt - cam.location).to_track_quat("-Z", "Y").to_euler()
    sc.camera = cam
    os.makedirs(UI, exist_ok=True)
    fg = os.path.join(UI, "adaptive_fg_432.png")
    render(fg, 432, True)
    # full icon: same render over a round-cornered warm background
    full = os.path.join(G.ROOT, "renders", "icon_preview.png")
    render(full, 512, True)
    import numpy as np
    img = bpy.data.images.load(full)
    px = np.array(img.pixels[:], dtype=np.float32).reshape(512, 512, 4)
    yy, xx = np.mgrid[0:512, 0:512] / 511.0
    bg = np.zeros_like(px)
    top = np.array([1.0, 0.86, 0.52])
    bot = np.array([0.93, 0.45, 0.2])
    t = (1 - yy)[..., None]          # blender pixels start at the bottom row
    bg[..., :3] = top * (1 - t) + bot * t
    # rounded square mask
    r = 0.18
    dx = np.maximum(np.abs(xx - 0.5) - (0.5 - r), 0)
    dy = np.maximum(np.abs(yy - 0.5) - (0.5 - r), 0)
    mask = np.clip((r - np.sqrt(dx * dx + dy * dy)) * 512, 0, 1)
    a = px[..., 3:4]
    out = np.zeros_like(px)
    out[..., :3] = px[..., :3] * a + bg[..., :3] * (1 - a)
    out[..., 3] = mask
    def save(arr, path, size):
        im = bpy.data.images.new("tmp", arr.shape[1], arr.shape[0], alpha=True)
        im.pixels.foreach_set(arr.ravel())
        if size != arr.shape[0]:
            im.scale(size, size)
        im.filepath_raw = path
        im.file_format = "PNG"
        im.save()
        bpy.data.images.remove(im)
    save(out, os.path.join(UI, "icon.png"), 512)
    save(out, os.path.join(UI, "icon_192.png"), 192)
    bgonly = np.zeros((432, 432, 4), dtype=np.float32)
    yy2 = np.mgrid[0:432, 0:432][0] / 431.0
    t2 = (1 - yy2)[..., None]
    bgonly[..., :3] = top * (1 - t2) + bot * t2
    bgonly[..., 3] = 1
    save(bgonly, os.path.join(UI, "adaptive_bg_432.png"), 432)
    fgi = bpy.data.images.load(fg)
    f = np.array(fgi.pixels[:], dtype=np.float32).reshape(432, 432, 4)
    mono = np.zeros_like(f)
    mono[..., :3] = 1
    mono[..., 3] = f[..., 3]
    save(mono, os.path.join(UI, "adaptive_mono_432.png"), 432)
    # .ico with PNG entries for every size Windows asks for
    entries = []
    for sz in (16, 32, 48, 64, 128, 256):
        pth = os.path.join(UI, "icon_%d_tmp.png" % sz)
        save(out, pth, sz)
        entries.append((sz, open(pth, "rb").read()))
        os.remove(pth)
    with open(os.path.join(UI, "icon.ico"), "wb") as fh:
        fh.write(struct.pack("<HHH", 0, 1, len(entries)))
        off = 6 + 16 * len(entries)
        for sz, data in entries:
            b = 0 if sz == 256 else sz
            fh.write(struct.pack("<BBBBHHII", b, b, 0, 0, 1, 32, len(data), off))
            off += len(data)
        for sz, data in entries:
            fh.write(data)
    print("icons written")


main()
