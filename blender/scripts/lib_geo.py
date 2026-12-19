"""Shared Blender helpers (Blender 4.2+/5.x, headless).

Conventions (decisions.md): 1 unit ~ 23 cm, Z up, table top at z=0, table centre at the origin.
Characters face +Y in Blender (= -Z, Godot's forward). Pivots: characters on the ground between the
feet, limbs at the hip, tail at its base. Godot coords = (x, z, -y).
"""
import math
import os

import bmesh
import bpy
from mathutils import Euler, Matrix, Vector

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
TEX = os.path.join(ROOT, "assets", "textures")
MODELS = os.path.join(ROOT, "assets", "models")

_MATS = {}


def reset():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    _MATS.clear()


# ------------------------------------------------------------------ materials
def _bsdf(m):
    return next(n for n in m.node_tree.nodes if n.type == "BSDF_PRINCIPLED")


def mat(name, color=(1, 1, 1), rough=0.6, metal=0.0, tex=None, vcol=False, emit=None, emit_strength=1.0):
    if name in _MATS:
        return _MATS[name]
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    nt = m.node_tree
    p = _bsdf(m)
    p.inputs["Roughness"].default_value = rough
    p.inputs["Metallic"].default_value = metal
    p.inputs["Base Color"].default_value = (*color[:3], 1)
    if tex:
        t = nt.nodes.new("ShaderNodeTexImage")
        path = os.path.join(TEX, tex)
        t.image = bpy.data.images.load(path, check_existing=True)
        nt.links.new(t.outputs["Color"], p.inputs["Base Color"])
    elif vcol:
        v = nt.nodes.new("ShaderNodeVertexColor")
        v.layer_name = "Col"
        nt.links.new(v.outputs["Color"], p.inputs["Base Color"])
    if emit:
        p.inputs["Emission Color"].default_value = (*emit[:3], 1)
        p.inputs["Emission Strength"].default_value = emit_strength
    _MATS[name] = m
    return m


# ------------------------------------------------------------------ bmesh building
class Part:
    """One bmesh with a corner colour layer 'Col' and a material index per face."""

    def __init__(self):
        self.bm = bmesh.new()
        self.col = self.bm.loops.layers.color.new("Col")
        self.uv = self.bm.loops.layers.uv.new("UVMap")

    def _faces(self, verts):
        return {f for v in verts for f in v.link_faces}

    def paint(self, faces, color, mi=0):
        c = (*color[:3], 1.0) if not callable(color) else None
        for f in faces:
            f.material_index = mi
            for l in f.loops:
                if c is None:
                    cc = color(l.vert.co, l.vert.normal)
                    l[self.col] = (*cc[:3], 1.0)
                else:
                    l[self.col] = c

    def sphere(self, center, scale, color, segs=(24, 14), rot=(0, 0, 0), deform=None, mi=0):
        r = bmesh.ops.create_uvsphere(self.bm, u_segments=segs[0], v_segments=segs[1], radius=1.0)
        verts = r["verts"]
        R = Euler(rot).to_matrix()
        for v in verts:
            co = Vector((v.co.x * scale[0], v.co.y * scale[1], v.co.z * scale[2]))
            if deform:
                co = deform(co)
            v.co = R @ co + Vector(center)
        faces = self._faces(verts)
        self.bm.normal_update()
        self.paint(faces, color, mi)
        return faces

    def cyl(self, p0, p1, r0, r1, color, segs=12, caps=True, mi=0):
        p0, p1 = Vector(p0), Vector(p1)
        d = p1 - p0
        L = d.length
        r = bmesh.ops.create_cone(self.bm, cap_ends=caps, cap_tris=False, segments=segs,
                                  radius1=r0, radius2=r1, depth=L)
        verts = r["verts"]
        rot = Vector((0, 0, 1)).rotation_difference(d.normalized()).to_matrix()
        for v in verts:
            v.co = rot @ v.co + (p0 + p1) / 2
        faces = self._faces(verts)
        self.bm.normal_update()
        self.paint(faces, color, mi)
        return faces

    def tube(self, pts, radii, color, segs=8, cap=True, mi=0):
        """Swept circle along pts (list of Vector) with per-point radii."""
        rings = []
        n = len(pts)
        up = Vector((0, 0, 1))
        for i, p in enumerate(pts):
            p = Vector(p)
            t = (Vector(pts[min(i + 1, n - 1)]) - Vector(pts[max(i - 1, 0)])).normalized()
            side = t.cross(up)
            if side.length < 1e-4:
                side = t.cross(Vector((1, 0, 0)))
            side.normalize()
            nrm = side.cross(t).normalized()
            ring = []
            for k in range(segs):
                a = 2 * math.pi * k / segs
                ring.append(self.bm.verts.new(p + (side * math.cos(a) + nrm * math.sin(a)) * radii[i]))
            rings.append(ring)
        faces = []
        for i in range(n - 1):
            for k in range(segs):
                a, b = rings[i][k], rings[i][(k + 1) % segs]
                c, d = rings[i + 1][(k + 1) % segs], rings[i + 1][k]
                faces.append(self.bm.faces.new((a, b, c, d)))
        if cap:
            faces.append(self.bm.faces.new(list(reversed(rings[0]))))
            faces.append(self.bm.faces.new(rings[-1]))
        self.bm.normal_update()
        self.paint(faces, color, mi)
        return faces

    def lathe(self, prof, color, center=(0, 0, 0), segs=32, mi=0, scale=(1, 1)):
        """Surface of revolution around Z through `center`; prof = [(r, z), ...] (open profile)."""
        C = Vector(center)
        rings = []
        for (r, z) in prof:
            ring = []
            for k in range(segs):
                a = 2 * math.pi * k / segs
                ring.append(self.bm.verts.new(C + Vector((max(r, 1e-4) * math.cos(a) * scale[0],
                                                          max(r, 1e-4) * math.sin(a) * scale[1], z))))
            rings.append(ring)
        faces = []
        for i in range(len(prof) - 1):
            for k in range(segs):
                a, b = rings[i][k], rings[i][(k + 1) % segs]
                c, d = rings[i + 1][(k + 1) % segs], rings[i + 1][k]
                faces.append(self.bm.faces.new((a, b, c, d)))
        self.bm.normal_update()
        self.paint(faces, color, mi)
        return set(faces)

    def box(self, lo, hi, color, mi=0):
        lo, hi = Vector(lo), Vector(hi)
        r = bmesh.ops.create_cube(self.bm, size=1.0)
        verts = r["verts"]
        for v in verts:
            v.co = Vector((lo.x + (v.co.x + 0.5) * (hi.x - lo.x), lo.y + (v.co.y + 0.5) * (hi.y - lo.y),
                           lo.z + (v.co.z + 0.5) * (hi.z - lo.z)))
        faces = self._faces(verts)
        self.bm.normal_update()
        self.paint(faces, color, mi)
        return faces

    def box_uv(self, faces, scale=1.0):
        for f in faces:
            n = f.normal
            ax = max(range(3), key=lambda i: abs(n[i]))
            for l in f.loops:
                co = l.vert.co
                if ax == 2:
                    u, v = co.x, co.y
                elif ax == 0:
                    u, v = co.y, co.z
                else:
                    u, v = co.x, co.z
                l[self.uv].uv = (u / scale, v / scale)

    def obj(self, name, mats, pivot=(0, 0, 0), parent=None, smooth=True, sharp_angle=None):
        pv = Vector(pivot)
        for v in self.bm.verts:
            v.co -= pv
        me = bpy.data.meshes.new(name)
        self.bm.to_mesh(me)
        self.bm.free()
        for m in mats:
            me.materials.append(m)
        if smooth:
            me.shade_smooth()
            if sharp_angle is not None:
                try:
                    me.set_sharp_from_angle(angle=math.radians(sharp_angle))
                except Exception as e:
                    print("sharp_from_angle failed", e)
        ob = bpy.data.objects.new(name, me)
        bpy.context.scene.collection.objects.link(ob)
        if parent is not None:
            ob.parent = parent
            ob.location = pv - parent_world(parent)
        else:
            ob.location = pv
        return ob


def parent_world(p):
    return p.matrix_world.to_translation() if p.parent is None else p.location + parent_world(p.parent)


def empty(name, loc=(0, 0, 0), parent=None):
    e = bpy.data.objects.new(name, None)
    bpy.context.scene.collection.objects.link(e)
    if parent is not None:
        e.parent = parent
        e.location = Vector(loc) - parent_world(parent)
    else:
        e.location = loc
    return e


# ------------------------------------------------------------------ export
def select_tree(root):
    bpy.ops.object.select_all(action="DESELECT")
    stack = [root]
    while stack:
        o = stack.pop()
        o.select_set(True)
        stack.extend(o.children)


def export_glb(root, name):
    os.makedirs(MODELS, exist_ok=True)
    path = os.path.join(MODELS, name + ".glb")
    bpy.context.view_layer.update()
    select_tree(root)
    bpy.context.view_layer.objects.active = root
    kw = dict(filepath=path, export_format="GLB", use_selection=True, export_apply=True, export_yup=True,
              export_extras=True, export_animations=False, export_vertex_color="ACTIVE",
              export_import_convert_lighting_mode="RAW")
    for _ in range(3):
        try:
            bpy.ops.export_scene.gltf(**kw)
            break
        except TypeError as e:
            msg = str(e)
            print("export kw fallback:", msg)
            for k in list(kw):
                if k in msg and k not in ("filepath",):
                    kw.pop(k)
                    break
            else:
                kw.pop("export_vertex_color", None)
                kw.pop("export_import_convert_lighting_mode", None)
    print("exported", os.path.relpath(path, ROOT))
    return path


def delete_tree(root):
    stack = [root]
    objs = []
    while stack:
        o = stack.pop()
        objs.append(o)
        stack.extend(o.children)
    for o in objs:
        bpy.data.objects.remove(o, do_unlink=True)
