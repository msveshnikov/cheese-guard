"""Build every 3D asset of Cheese Guard and the level layout.

    blender -b --factory-startup -P blender/scripts/build_assets.py [-- --only cheese,mouse --render]

Writes assets/models/*.glb and assets/levels/kitchen_layout.json (Godot coordinates).
"""
import json
import math
import os
import random
import sys

import bmesh
import bpy
from mathutils import Euler, Matrix, Vector

sys.path.insert(0, os.path.dirname(__file__))
import lib_geo as G  # noqa: E402

ARGS = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
ONLY = None
if "--only" in ARGS:
    ONLY = set(ARGS[ARGS.index("--only") + 1].split(","))
RENDER = "--render" in ARGS


def want(n):
    return ONLY is None or n in ONLY


# ====================================================================== cheese
CHEESE = dict(R=1.5, H=0.82, z0=0.05, phi0=20.0, phi1=100.0)   # Blender polar angles (deg)


def cheese_center():
    a0, a1 = math.radians(CHEESE["phi0"]), math.radians(CHEESE["phi1"])
    beta = (a1 - a0) / 2
    bis = (a0 + a1) / 2
    d = 2 * CHEESE["R"] * math.sin(beta) / (3 * beta)          # centroid of the sector
    return Vector((-d * math.cos(bis), -d * math.sin(bis), 0)), bis


def build_cheese():
    R, H, z0 = CHEESE["R"], CHEESE["H"], CHEESE["z0"]
    a0, a1 = math.radians(CHEESE["phi0"]), math.radians(CHEESE["phi1"])
    C, bis = cheese_center()
    bm = bmesh.new()
    n_arc = 56
    bot, top = [], []
    pts = [Vector((0, 0, 0))] + [Vector((R * math.cos(a0 + (a1 - a0) * i / n_arc),
                                         R * math.sin(a0 + (a1 - a0) * i / n_arc), 0)) for i in range(n_arc + 1)]
    for p in pts:
        bot.append(bm.verts.new(C + p + Vector((0, 0, z0))))
        top.append(bm.verts.new(C + p + Vector((0, 0, z0 + H))))
    bm.faces.new(list(reversed(bot)))
    bm.faces.new(top)
    n = len(pts)
    for i in range(n):
        j = (i + 1) % n
        bm.faces.new((bot[i], bot[j], top[j], top[i]))
    bm.normal_update()
    me = bpy.data.meshes.new("cheese_raw")
    bm.to_mesh(me)
    bm.free()
    ob = bpy.data.objects.new("cheese", me)
    bpy.context.scene.collection.objects.link(ob)

    # Maasdam holes: spheres on both cut faces + inside
    rnd = random.Random(42)
    holes = []

    def ok(c, r):
        for (c2, r2) in holes:
            if (c - c2).length < r + r2 + 0.035:
                return False
        rel = c - C
        rr = math.hypot(rel.x, rel.y)
        if rr + r > R - 0.07:             # keep the rind intact
            return False
        if c.z - r < z0 + 0.06 or c.z + r > z0 + H - 0.06:
            return False
        return True

    for face_a in (a0, a1):
        dirv = Vector((math.cos(face_a), math.sin(face_a), 0))
        inward = Vector((-dirv.y, dirv.x, 0)) if face_a == a0 else Vector((dirv.y, -dirv.x, 0))
        placed, tries = 0, 0
        while placed < 15 and tries < 3000:
            tries += 1
            r = rnd.uniform(0.045, 0.16)
            along = rnd.uniform(0.25, R - 0.1)
            depth = rnd.uniform(-0.15, 0.55) * r          # centre inside by up to 0.55r -> crater
            c = C + dirv * along + inward * depth + Vector((0, 0, rnd.uniform(z0 + 0.08, z0 + H - 0.08)))
            if ok(c, r):
                holes.append((c, r))
                placed += 1
    # craters on the top face too: the game camera looks mostly from above
    placed, tries = 0, 0
    while placed < 16 and tries < 4000:
        tries += 1
        r = rnd.uniform(0.05, 0.15)
        a = rnd.uniform(a0 + 0.06, a1 - 0.06)
        rr = rnd.uniform(0.3, R - 0.12)
        c = C + Vector((rr * math.cos(a), rr * math.sin(a), z0 + H + rnd.uniform(-0.55, 0.1) * r))
        rel = c - C
        if math.hypot(rel.x, rel.y) + r > R - 0.07:
            continue
        # keep off the two cut faces' edges
        ang = math.atan2(rel.y, rel.x)
        if min(ang - a0, a1 - ang) * math.hypot(rel.x, rel.y) < r + 0.05:
            continue
        if all((c - c2).length > r + r2 + 0.035 for (c2, r2) in holes):
            holes.append((c, r))
            placed += 1
    tries = 0
    while len(holes) < 78 and tries < 5000:
        tries += 1
        r = rnd.uniform(0.05, 0.15)
        a = rnd.uniform(a0 + 0.08, a1 - 0.08)
        rr = rnd.uniform(0.3, R - 0.2)
        c = C + Vector((rr * math.cos(a), rr * math.sin(a), rnd.uniform(z0 + 0.1, z0 + H - 0.1)))
        if ok(c, r):
            holes.append((c, r))

    hb = bmesh.new()
    for (c, r) in holes:
        s = bmesh.ops.create_uvsphere(hb, u_segments=20, v_segments=12, radius=r)
        for v in s["verts"]:
            v.co += c
    hme = bpy.data.meshes.new("holes")
    hb.to_mesh(hme)
    hb.free()
    hob = bpy.data.objects.new("holes", hme)
    bpy.context.scene.collection.objects.link(hob)
    hob.hide_render = True

    bev = ob.modifiers.new("bevel", "BEVEL")
    bev.width = 0.022
    bev.segments = 3
    bev.limit_method = "ANGLE"
    boo = ob.modifiers.new("holes", "BOOLEAN")
    boo.operation = "DIFFERENCE"
    boo.object = hob
    try:
        boo.solver = "EXACT"
    except Exception:
        pass
    dg = bpy.context.evaluated_depsgraph_get()
    new_me = bpy.data.meshes.new_from_object(ob.evaluated_get(dg))
    ob.modifiers.clear()
    ob.data = new_me
    bpy.data.objects.remove(hob, do_unlink=True)

    # materials: 0 paste (cut faces, holes), 1 rind (arc, top, bottom)
    paste = G.mat("cheese_paste", (0.98, 0.84, 0.42), rough=0.45)
    rind = G.mat("cheese_rind", (0.93, 0.68, 0.18), rough=0.35)
    new_me.materials.clear()
    new_me.materials.append(paste)
    new_me.materials.append(rind)
    for p in new_me.polygons:
        c = p.center
        nrm = p.normal
        rel = c - C
        rr = math.hypot(rel.x, rel.y)
        radial = Vector((rel.x, rel.y, 0)).normalized() if rr > 1e-4 else Vector((0, 0, 0))
        is_rind = False
        if c.z < z0 + 0.03 and nrm.z < -0.35:
            is_rind = True
        if rr > R - 0.035 and nrm.dot(radial) > 0.35:
            is_rind = True
        p.material_index = 1 if is_rind else 0
    new_me.shade_smooth()
    try:
        new_me.set_sharp_from_angle(angle=math.radians(38))
    except Exception as e:
        print("sharp", e)
    # holes info (Godot coords) for crumbs / debugging
    return ob, holes


def build_plate():
    """Lathe: u around, v = radius fraction (plate.png has the cobalt rim at v>0.9)."""
    prof = [(0.0, 0.05), (1.05, 0.05), (1.22, 0.075), (1.42, 0.13), (1.6, 0.16), (1.64, 0.155),
            (1.6, 0.135), (1.4, 0.1), (1.15, 0.035), (1.0, 0.0), (0.0, 0.0)]
    seg = 72
    p = G.Part()
    rings = []
    for (r, z) in prof:
        ring = []
        for k in range(seg):
            a = 2 * math.pi * k / seg
            ring.append(p.bm.verts.new((max(r, 1e-4) * math.cos(a), max(r, 1e-4) * math.sin(a), z)))
        rings.append(ring)
    faces = []
    for i in range(len(prof) - 1):
        for k in range(seg):
            a, b = rings[i][k], rings[i][(k + 1) % seg]
            c, d = rings[i + 1][(k + 1) % seg], rings[i + 1][k]
            f = p.bm.faces.new((a, b, c, d))
            faces.append(f)
            for l, (kk, ii) in zip(f.loops, ((k, i), (k + 1, i), (k + 1, i + 1), (k, i + 1))):
                rr = prof[ii][0] / 1.64
                l[p.uv].uv = (kk / seg, min(rr, 0.999) if ii <= 5 else 0.5)
    p.bm.normal_update()
    bmesh.ops.remove_doubles(p.bm, verts=p.bm.verts, dist=1e-5)
    bmesh.ops.recalc_face_normals(p.bm, faces=p.bm.faces)
    p.paint(p.bm.faces, (1, 1, 1))
    return p.obj("plate", [G.mat("plate", rough=0.18, tex="plate.png")], sharp_angle=50)


# ====================================================================== kitchen
FLOOR_Z = -3.2
TABLE_R = 4.6


def build_kitchen():
    root = G.empty("kitchen")
    # floor
    fl = G.Part()
    f = fl.box((-14, -14, FLOOR_Z - 0.2), (14, 14, FLOOR_Z), (1, 1, 1))
    fl.box_uv(f, 4.0)
    fl.obj("floor", [G.mat("floor", tex="floor_tiles.png", rough=0.35)], parent=root, smooth=False)
    # walls (back +Y, left -X, right +X) with baseboards
    wl = G.Part()
    walls = []
    walls += wl.box((-14, 10.5, FLOOR_Z), (14, 11, 9), (1, 1, 1))
    walls += wl.box((-11.5, -14, FLOOR_Z), (-11, 11, 9), (1, 1, 1))
    walls += wl.box((11, -14, FLOOR_Z), (11.5, 11, 9), (1, 1, 1))
    wl.box_uv(walls, 3.0)
    wl.obj("walls", [G.mat("wallpaper", tex="wallpaper.png", rough=0.8)], parent=root, smooth=False)
    bb = G.Part()
    fb = []
    fb += bb.box((-11, 10.3, FLOOR_Z), (11, 10.5, FLOOR_Z + 0.45), (1, 1, 1))
    fb += bb.box((-11, -14, FLOOR_Z), (-10.8, 10.5, FLOOR_Z + 0.45), (1, 1, 1))
    fb += bb.box((10.8, -14, FLOOR_Z), (11, 10.5, FLOOR_Z + 0.45), (1, 1, 1))
    bb.box_uv(fb, 2.0)
    bb.obj("baseboard", [G.mat("wood_dark", tex="wood_dark.png", rough=0.5)], parent=root, smooth=False)
    # mouse holes: dark arches in the baseboard/walls
    mh = G.Part()
    for (x, y, rotz) in ((-6.0, 10.28, 0.0), (5.0, 10.28, 0.0), (-10.78, -3.0, math.pi / 2), (10.78, 2.0, -math.pi / 2)):
        R = Matrix.Rotation(rotz, 3, "Z")
        verts = []
        segs = 16
        base = []
        for k in range(segs + 1):
            a = math.pi * k / segs
            base.append(Vector((0.42 * math.cos(a), 0, 0.55 * math.sin(a))))
        vs = [mh.bm.verts.new(R @ (Vector((0.42 - 0.84 * 0, 0, 0)) * 0) + Vector((x, y, FLOOR_Z)))]
        for b in base:
            vs.append(mh.bm.verts.new(R @ b + Vector((x, y, FLOOR_Z))))
        faces = []
        for k in range(segs):
            faces.append(mh.bm.faces.new((vs[0], vs[k + 2], vs[k + 1])))
        mh.paint(faces, (0.03, 0.02, 0.02))
        # frame
        pts = [R @ b * 1.12 + Vector((x, y, FLOOR_Z)) + R @ Vector((0, -0.02, 0)) for b in base]
        mh.tube(pts, [0.045] * len(pts), (0.42, 0.26, 0.15), segs=6)
    mh.obj("mouse_holes", [G.mat("vcol_matte", vcol=True, rough=0.85)], parent=root, sharp_angle=40)
    # counter + cabinets along the back wall
    cb = G.Part()
    cab = []
    for (x0, x1) in ((-10.8, -2.6), (2.6, 10.8)):
        cab += cb.box((x0, 7.9, FLOOR_Z + 0.45), (x1, 10.3, 0.55), (1, 1, 1))
    cb.box_uv(cab, 3.0)
    doors = []
    for (x0, x1) in ((-10.8, -2.6), (2.6, 10.8)):
        n = 4
        w = (x1 - x0) / n
        for i in range(n):
            doors += cb.box((x0 + i * w + 0.08, 7.82, FLOOR_Z + 0.65), (x0 + (i + 1) * w - 0.08, 7.9, 0.4), (1, 1, 1), mi=1)
    cb.box_uv(doors, 3.0)
    top = []
    for (x0, x1) in ((-10.9, -2.5), (2.5, 10.9)):
        top += cb.box((x0, 7.7, 0.55), (x1, 10.4, 0.8), (1, 1, 1), mi=2)
    cb.box_uv(top, 3.0)
    cb.obj("cabinets", [G.mat("cab_paint", (0.93, 0.9, 0.82), rough=0.6), G.mat("cab_door", (0.55, 0.75, 0.82), rough=0.5),
                        G.mat("counter", tex="wood.png", rough=0.4)], parent=root, smooth=False)
    kn = G.Part()
    for (x0, x1) in ((-10.8, -2.6), (2.6, 10.8)):
        n = 4
        w = (x1 - x0) / n
        for i in range(n):
            kn.sphere((x0 + (i + 0.5) * w, 7.75, 0.1), (0.09, 0.09, 0.09), (0.85, 0.65, 0.25), segs=(12, 8))
    kn.obj("knobs", [G.mat("brass", (0.9, 0.7, 0.3), rough=0.25, metal=1.0)], parent=root)
    # window on the back wall
    wi = G.Part()
    wi.box((-2.6, 10.42, 1.6), (2.6, 10.48, 6.6), (1, 1, 1), mi=0)
    fr = []
    for (lo, hi) in (((-2.8, 10.3, 1.4), (2.8, 10.5, 1.6)), ((-2.8, 10.3, 6.6), (2.8, 10.5, 6.8)),
                     ((-2.8, 10.3, 1.4), (-2.6, 10.5, 6.8)), ((2.6, 10.3, 1.4), (2.8, 10.5, 6.8)),
                     ((-0.07, 10.3, 1.6), (0.07, 10.45, 6.6)), ((-2.6, 10.3, 4.05), (2.6, 10.45, 4.17)),
                     ((-3.0, 10.0, 1.25), (3.0, 10.5, 1.42))):
        fr += wi.box(lo, hi, (1, 1, 1), mi=1)
    wi.obj("window", [G.mat("sky", (0.75, 0.88, 1.0), emit=(0.8, 0.9, 1.0), emit_strength=1.6),
                      G.mat("frame", (0.97, 0.97, 0.95), rough=0.5)], parent=root, smooth=False)
    # curtains (wavy)
    cu = G.Part()
    for side in (-1, 1):
        x_in, x_out = side * 2.2, side * 3.6
        rows, cols = 10, 16
        grid = []
        for r in range(rows + 1):
            z = 6.9 - r * (5.6 / rows)
            row = []
            gather = 0.6 + 0.4 * (r / rows)
            for c in range(cols + 1):
                t = c / cols
                x = x_out + (x_in - x_out) * t * gather
                y = 10.15 - 0.12 * math.sin(t * math.pi * 7)
                row.append(cu.bm.verts.new((x, y, z)))
            grid.append(row)
        faces = []
        for r in range(rows):
            for c in range(cols):
                q = (grid[r][c], grid[r][c + 1], grid[r + 1][c + 1], grid[r + 1][c])
                faces.append(cu.bm.faces.new(q if side > 0 else tuple(reversed(q))))
        cu.bm.normal_update()
        cu.paint(faces, (0.95, 0.55, 0.45))
    cu.obj("curtains", [G.mat("curtain", (0.96, 0.6, 0.5), rough=0.9)], parent=root)

    # table: tablecloth (top + wavy skirt) and wooden pedestal
    tc = G.Part()
    seg = 96
    ctr = tc.bm.verts.new((0, 0, 0.004))
    ring_top = [tc.bm.verts.new((TABLE_R * math.cos(2 * math.pi * k / seg), TABLE_R * math.sin(2 * math.pi * k / seg), 0.004))
                for k in range(seg)]
    faces = []
    for k in range(seg):
        f = tc.bm.faces.new((ctr, ring_top[k], ring_top[(k + 1) % seg]))
        faces.append(f)
    # rounded edge + skirt
    prof = [(TABLE_R + 0.05, -0.03), (TABLE_R + 0.08, -0.12)]
    for i in range(1, 9):
        t = i / 8
        prof.append((TABLE_R + 0.08 + 0.32 * t ** 1.5, -0.12 - 1.1 * t))
    rings = [ring_top]
    for (r, z) in prof:
        ring = []
        for k in range(seg):
            a = 2 * math.pi * k / seg
            depth = max(0.0, -z - 0.15) / 1.0
            rr = r + 0.13 * depth * math.sin(a * 14)
            ring.append(tc.bm.verts.new((rr * math.cos(a), rr * math.sin(a), z)))
        rings.append(ring)
    for i in range(len(rings) - 1):
        for k in range(seg):
            faces.append(tc.bm.faces.new((rings[i][k], rings[i + 1][k], rings[i + 1][(k + 1) % seg], rings[i][(k + 1) % seg])))
    tc.bm.normal_update()
    bmesh.ops.recalc_face_normals(tc.bm, faces=faces)
    for f in faces:
        for l in f.loops:
            co = l.vert.co
            if co.z > 0.0:
                l[tc.uv].uv = (co.x / 2.4, co.y / 2.4)
            else:
                a = math.atan2(co.y, co.x)
                l[tc.uv].uv = (a * TABLE_R / 2.4, (co.z - 0.0) / 2.4 + 0.004)
    # fix the seam for the skirt (u jumps at +-pi): duplicate-free approach = accept, texture is periodic at 2*pi*R/2.4
    tc.paint(faces, (1, 1, 1))
    tc.obj("tablecloth", [G.mat("gingham", tex="gingham.png", rough=0.85)], parent=root, sharp_angle=70)
    pd = G.Part()
    f = pd.cyl((0, 0, FLOOR_Z), (0, 0, -0.15), 0.42, 0.42, (1, 1, 1), segs=24)
    f |= pd.cyl((0, 0, FLOOR_Z), (0, 0, FLOOR_Z + 0.35), 1.7, 1.2, (1, 1, 1), segs=32)
    f |= pd.cyl((0, 0, FLOOR_Z + 0.35), (0, 0, FLOOR_Z + 1.0), 0.7, 0.42, (1, 1, 1), segs=24)
    pd.box_uv(f, 2.0)
    pd.obj("pedestal", [G.mat("wood", tex="wood.png", rough=0.45)], parent=root, sharp_angle=40)
    # a chair hint on the floor (seat + legs), at the far side
    ch = G.Part()
    cf = set()
    for (cx, cy, rz) in ((-7.6, 3.2, 0.6), (7.4, 4.2, -0.5)):
        Rz = Matrix.Rotation(rz, 3, "Z")
        def P(x, y, z):
            return Rz @ Vector((x, y, z)) + Vector((cx, cy, 0))
        seat_z = FLOOR_Z + 1.9
        for (lx, ly) in ((-0.9, -0.9), (0.9, -0.9), (-0.9, 0.9), (0.9, 0.9)):
            cf |= ch.cyl(P(lx, ly, FLOOR_Z), P(lx, ly, seat_z), 0.1, 0.12, (1, 1, 1), segs=10)
        cf |= ch.cyl(P(0, 0, seat_z), P(0, 0, seat_z + 0.18), 1.15, 1.15, (1, 1, 1), segs=28)
        for (lx) in (-0.8, 0.8):
            cf |= ch.cyl(P(lx, 0.95, seat_z), P(lx, 1.0, seat_z + 2.6), 0.08, 0.08, (1, 1, 1), segs=8)
        for zz in (seat_z + 1.4, seat_z + 2.5):
            cf |= ch.cyl(P(-0.85, 1.0, zz), P(0.85, 1.0, zz), 0.12, 0.12, (1, 1, 1), segs=8)
    ch.box_uv(cf, 2.0)
    ch.obj("chairs", [G.mat("wood", tex="wood.png", rough=0.45)], parent=root, sharp_angle=45)
    return root


# ====================================================================== mice
PINK = (0.93, 0.62, 0.64)


def build_mouse(name, fur, belly, fat=1.0, snout=1.0, ear=1.0, tail_len=1.0, tail_r=1.0, whisk=(0.92, 0.92, 0.92)):
    root = G.empty(name)

    def furcol(co, nrm):
        t = max(0.0, min(1.0, (-nrm.z - 0.05) * 2.2))
        return [fur[i] * (1 - t) + belly[i] * t for i in range(3)]

    def body_def(co):
        k = 1.0 + (0.12 if co.y < 0 else 0.0) * min(1, -co.y / 0.16)
        return Vector((co.x * k * fat, co.y * (1 + 0.15 * (fat - 1)), co.z * k * (1 + 0.6 * (fat - 1))))

    b = G.Part()
    b.sphere((0, -0.01, 0.105 * (1 + 0.5 * (fat - 1))), (0.105, 0.16, 0.095), furcol, segs=(28, 18), deform=body_def)
    body = b.obj("body", [G.mat("vcol_fur", vcol=True, rough=0.75)], parent=root)

    neck = Vector((0, 0.1, 0.13 * (1 + 0.3 * (fat - 1))))
    h = G.Part()
    hc = neck + Vector((0, 0.055, 0.01))
    h.sphere(hc, (0.088, 0.1, 0.082), furcol, segs=(24, 16))
    sn = hc + Vector((0, 0.075 * snout, -0.018))
    h.sphere(sn, (0.05, 0.085 * snout, 0.046), furcol, segs=(20, 12))
    tip = sn + Vector((0, 0.08 * snout, 0.004))
    h.sphere(tip, (0.024, 0.022, 0.021), (0.95, 0.45, 0.55), segs=(12, 8))
    for s in (-1, 1):
        e = hc + Vector((s * 0.047, 0.055, 0.03))
        h.sphere(e, (0.024, 0.022, 0.026), (0.02, 0.02, 0.03), segs=(14, 10))
        h.sphere(e + Vector((s * -0.006, 0.016, 0.012)), (0.0075, 0.0075, 0.0075), (1, 1, 1), segs=(8, 6))
        # ear: outer disc + pink inner disc
        ec = hc + Vector((s * 0.075, -0.02, 0.085))
        rot = (math.radians(-12), math.radians(s * 28), math.radians(-s * 10))
        h.sphere(ec, (0.072 * ear, 0.016, 0.07 * ear), fur, segs=(18, 10), rot=rot)
        h.sphere(ec + Euler(rot).to_matrix() @ Vector((0, 0.01, -0.004)), (0.054 * ear, 0.008, 0.052 * ear), PINK,
                 segs=(16, 8), rot=rot)
        # whiskers
        for k, ang in enumerate((-14, 2, 16)):
            p0 = sn + Vector((s * 0.035, 0.05 * snout, 0.0))
            d = Vector((s * math.cos(math.radians(ang)), 0.35, math.sin(math.radians(ang)) * 0.8)).normalized()
            h.cyl(p0, p0 + d * 0.13, 0.0035, 0.0015, whisk, segs=4, caps=False)
        # cheek tuft
    # buck teeth
    for s in (-1, 1):
        h.box((s * 0.0105 - 0.0085, tip.y - 0.03, tip.z - 0.06), (s * 0.0105 + 0.0085, tip.y - 0.018, tip.z - 0.03), (1, 0.98, 0.9))
    head = h.obj("head", [G.mat("vcol_fur", vcol=True, rough=0.75)], pivot=neck, parent=root, sharp_angle=None)
    G.empty("hat", loc=hc + Vector((0, -0.005, 0.07)), parent=head)
    G.empty("mouth", loc=tip + Vector((0, -0.01, -0.035)), parent=head)

    # legs (pivot at hip)
    for nm, (x, y, z, sc) in {"leg_fl": (0.055, 0.09, 0.07, 0.8), "leg_fr": (-0.055, 0.09, 0.07, 0.8),
                              "leg_bl": (0.07, -0.08, 0.08, 1.0), "leg_br": (-0.07, -0.08, 0.08, 1.0)}.items():
        x *= fat
        L = G.Part()
        hip = Vector((x, y, z))
        L.sphere(hip + Vector((0, 0, -0.015)), (0.032 * sc * fat, 0.042 * sc, 0.04 * sc), furcol, segs=(12, 8))
        L.cyl(hip + Vector((0, 0, -0.02)), Vector((x, y + 0.01, 0.018)), 0.014 * sc, 0.011 * sc, PINK, segs=8)
        L.sphere(Vector((x, y + 0.022 * sc, 0.011)), (0.019 * sc, 0.032 * sc, 0.011), PINK, segs=(12, 8))
        L.obj(nm, [G.mat("vcol_fur", vcol=True, rough=0.75)], pivot=hip, parent=root)

    # tail (pivot at base), many rings along -Y so the Godot vertex shader can bend it
    base = Vector((0, -0.165 * (1 + 0.15 * (fat - 1)), 0.07))
    pts, radii = [], []
    n = 24
    for i in range(n + 1):
        t = i / n
        L = 0.45 * tail_len
        pts.append(base + Vector((0.03 * math.sin(t * 3.0), -L * t, -0.055 * math.sin(min(1, t * 2.2) * math.pi / 2) + 0.03 * t * t)))
        radii.append((0.019 * (1 - t) + 0.004 * t) * tail_r)
    T = G.Part()
    T.tube(pts, radii, (0.9, 0.62, 0.62), segs=8)
    T.obj("tail", [G.mat("vcol_fur", vcol=True, rough=0.75)], pivot=base, parent=root)
    return root


def build_helmet():
    root = G.empty("helmet")
    p = G.Part()
    yel = (1.0, 0.78, 0.08)
    p.sphere((0, 0, 0.0), (0.105, 0.115, 0.085), yel, segs=(24, 12),
             deform=lambda c: Vector((c.x, c.y, max(c.z, 0.0))))
    p.sphere((0, 0.035, 0.0), (0.13, 0.15, 0.012), yel, segs=(24, 8))   # brim (longer at the front)
    p.cyl((0, -0.1, 0.07), (0, 0.11, 0.07), 0.014, 0.014, yel, segs=8)    # ridge
    p.box((-0.02, 0.1, 0.02), (0.02, 0.118, 0.05), (0.2, 0.2, 0.22))       # lamp
    p.sphere((0, 0.12, 0.035), (0.018, 0.01, 0.018), (1, 1, 0.8), segs=(10, 6))
    p.obj("helmet_mesh", [G.mat("vcol_glossy", vcol=True, rough=0.3)], parent=root)
    return root


def build_crown():
    root = G.empty("crown")
    p = G.Part()
    gold = (1.0, 0.75, 0.15)
    n = 5
    r = 0.075
    p.cyl((0, 0, 0), (0, 0, 0.035), r, r * 1.05, gold, segs=24, caps=False)
    for i in range(n):
        a = 2 * math.pi * i / n
        c = Vector((r * math.cos(a), r * math.sin(a), 0.03))
        p.cyl(c, c + Vector((0.012 * math.cos(a), 0.012 * math.sin(a), 0.055)), 0.022, 0.004, gold, segs=6)
        p.sphere(c + Vector((0.016 * math.cos(a), 0.016 * math.sin(a), 0.064)), (0.011, 0.011, 0.011), gold, segs=(8, 6))
        g = Vector((r * 1.04 * math.cos(a + math.pi / n), r * 1.04 * math.sin(a + math.pi / n), 0.018))
        p.sphere(g, (0.011, 0.011, 0.011), (0.85, 0.05, 0.15) if i % 2 else (0.1, 0.35, 0.95), segs=(8, 6))
    p.obj("crown_mesh", [G.mat("vcol_metal", vcol=True, rough=0.25, metal=0.8)], parent=root)
    return root


# ====================================================================== slipper
def build_slipper():
    root = G.empty("slipper")
    L, W = 1.0, 0.42

    def outline(t):
        # t 0..1 around: footprint, heel at -Y, toe at +Y, a bit narrower at the arch
        a = 2 * math.pi * t
        x = math.cos(a)
        y = math.sin(a)
        w = W / 2 * (0.82 + 0.18 * max(0.0, y)) * (1 - 0.08 * math.exp(-((y + 0.15) ** 2) / 0.05))
        return Vector((x * w, y * L / 2, 0))

    s = G.Part()
    N = 48
    th = 0.07
    bot = [s.bm.verts.new(outline(i / N)) for i in range(N)]
    top = [s.bm.verts.new(outline(i / N) * 1.0 + Vector((0, 0, th))) for i in range(N)]
    faces = [s.bm.faces.new(list(reversed(bot))), s.bm.faces.new(top)]
    for i in range(N):
        j = (i + 1) % N
        faces.append(s.bm.faces.new((bot[i], bot[j], top[j], top[i])))
    s.bm.normal_update()
    s.paint(faces[:1] + faces[2:], (0.22, 0.14, 0.1))
    s.paint(faces[1:2], (0.9, 0.82, 0.7))       # insole
    s.obj("sole", [G.mat("vcol_matte", vcol=True, rough=0.85)], parent=root, sharp_angle=40)

    # upper: arched shell over the front 60 %, plaid texture
    u = G.Part()
    rows, cols = 14, 20
    grid = []
    for r in range(rows + 1):
        y = -0.02 + (L / 2 - 0.0) * (r / rows) * 1.0
        yy = min(y, L / 2 - 0.01)
        # width at this y from the outline
        w = W / 2 * (0.82 + 0.18 * max(0.0, yy / (L / 2))) * 1.04
        tip = max(0.0, (yy / (L / 2)))
        hgt = 0.2 * math.sqrt(max(0.0, 1 - tip ** 2.2)) + 0.012
        row = []
        for c in range(cols + 1):
            a = math.pi * c / cols
            x = -math.cos(a) * w * math.sqrt(max(0.0, 1 - tip ** 2))
            z = th + math.sin(a) * hgt
            row.append(u.bm.verts.new((x, yy, z)))
        grid.append(row)
    faces = []
    for r in range(rows):
        for c in range(cols):
            f = u.bm.faces.new((grid[r][c], grid[r + 1][c], grid[r + 1][c + 1], grid[r][c + 1]))
            faces.append(f)
            for l in f.loops:
                co = l.vert.co
                l[u.uv].uv = (co.x * 2.2 + 0.5, co.y * 2.2 + co.z * 2.2)
    u.bm.normal_update()
    u.paint(faces, (1, 1, 1))
    u.obj("upper", [G.mat("plaid", tex="plaid.png", rough=0.95)], parent=root)
    # fluffy cuff at the opening + pompom
    c = G.Part()
    pts = []
    w0 = W / 2 * 0.82 * 1.06
    for i in range(21):
        a = math.pi * i / 20
        pts.append(Vector((-math.cos(a) * w0, -0.02, th + math.sin(a) * 0.23)))
    c.tube(pts, [0.045] * len(pts), (0.95, 0.9, 0.82), segs=10)
    c.sphere((0, 0.12, th + 0.24), (0.075, 0.075, 0.07), (0.95, 0.9, 0.82), segs=(16, 10),
             deform=lambda v: v * (1 + 0.12 * math.sin(v.x * 90) * math.sin(v.y * 80) * math.sin(v.z * 70)))
    c.obj("cuff", [G.mat("vcol_matte", vcol=True, rough=0.85)], parent=root)
    return root


# ====================================================================== mousetrap
def build_trap():
    root = G.empty("trap")
    b = G.Part()
    f = b.box((-0.12, -0.24, 0), (0.12, 0.24, 0.03), (1, 1, 1))
    b.box_uv(f, 0.5)
    b.obj("base", [G.mat("wood", tex="wood.png", rough=0.45)], parent=root, smooth=False)
    m = G.Part()
    steel = (0.78, 0.8, 0.84)
    for s in (-1, 1):
        m.sphere((s * 0.07, 0.0, 0.045), (0.028, 0.028, 0.02), steel, segs=(10, 8), rot=(0, math.pi / 2, 0))
    m.cyl((-0.1, 0.0, 0.04), (0.1, 0.0, 0.04), 0.006, 0.006, steel, segs=6)
    m.box((-0.03, 0.06, 0.03), (0.03, 0.12, 0.036), (0.75, 0.75, 0.78))
    m.obj("springs", [G.mat("vcol_metal", vcol=True, rough=0.3, metal=0.9)], parent=root)
    bar = G.Part()
    pts = [Vector((-0.095, 0.0, 0.045)), Vector((-0.095, -0.17, 0.045)), Vector((0.095, -0.17, 0.045)), Vector((0.095, 0.0, 0.045))]
    bar.tube(pts, [0.006] * 4, steel, segs=6)
    bar.obj("bar", [G.mat("vcol_metal", vcol=True, rough=0.3, metal=0.9)], pivot=(0, 0, 0.045), parent=root)
    ch = G.Part()
    ch.box((-0.03, 0.07, 0.036), (0.03, 0.11, 0.07), (1.0, 0.82, 0.3))
    ch.obj("bait", [G.mat("vcol_matte", vcol=True, rough=0.6)], parent=root, smooth=False)
    return root


# ====================================================================== preview
def render_preview(objs, path, cam_loc, target, res=(900, 600), lens=50):
    scene = bpy.context.scene
    scene.render.engine = "CYCLES"
    scene.cycles.samples = 24
    scene.cycles.device = "CPU"
    scene.render.resolution_x, scene.render.resolution_y = res
    try:
        scene.view_settings.view_transform = "AgX"
    except Exception:
        pass
    w = bpy.data.worlds.new("w")
    w.use_nodes = True
    w.node_tree.nodes["Background"].inputs[0].default_value = (0.8, 0.75, 0.7, 1)
    w.node_tree.nodes["Background"].inputs[1].default_value = 0.6
    scene.world = w
    ld = bpy.data.lights.new("sun", "SUN")
    ld.energy = 3.5
    sun = bpy.data.objects.new("sun", ld)
    scene.collection.objects.link(sun)
    sun.rotation_euler = (math.radians(45), 0, math.radians(30))
    cd = bpy.data.cameras.new("cam")
    cd.lens = lens
    cam = bpy.data.objects.new("cam", cd)
    scene.collection.objects.link(cam)
    cam.location = cam_loc
    d = Vector(target) - Vector(cam_loc)
    cam.rotation_euler = d.to_track_quat("-Z", "Y").to_euler()
    scene.camera = cam
    scene.render.filepath = path
    bpy.ops.render.render(write_still=True)
    for o in (sun, cam):
        bpy.data.objects.remove(o, do_unlink=True)
    print("rendered", path)


def main():
    G.reset()
    layout = {}
    if want("cheese"):
        ch, holes = build_cheese()
        pl = build_plate()
        root = G.empty("cheese_root")
        ch.parent = root
        G.export_glb(root, "cheese")
        root2 = G.empty("plate_root")
        pl.parent = root2
        G.export_glb(root2, "plate")
        if RENDER:
            render_preview([ch, pl], os.path.join(G.ROOT, "renders", "cheese.png"), (2.6, -3.6, 2.4), (0, 0, 0.35), lens=45)
            render_preview([ch, pl], os.path.join(G.ROOT, "renders", "cheese_top.png"), (0.01, -1.5, 5.0), (0, 0, 0.3), lens=40)
        G.delete_tree(root)
        G.delete_tree(root2)
    if want("kitchen"):
        k = build_kitchen()
        G.export_glb(k, "kitchen")
        G.delete_tree(k)
    if want("mouse"):
        specs = {
            "mouse_grey": dict(fur=(0.68, 0.68, 0.74), belly=(0.96, 0.93, 0.9)),
            "mouse_brown": dict(fur=(0.72, 0.5, 0.3), belly=(0.98, 0.9, 0.76), ear=1.12, tail_len=1.1),
            "rat": dict(fur=(0.48, 0.43, 0.42), belly=(0.8, 0.76, 0.72), fat=1.4, snout=1.25, ear=0.8,
                        tail_len=1.35, tail_r=1.3),
            "king": dict(fur=(0.62, 0.52, 0.58), belly=(0.95, 0.9, 0.88), fat=1.3, snout=1.15, ear=0.95,
                         tail_len=1.3, tail_r=1.25),
        }
        for nm, sp in specs.items():
            r = build_mouse(nm, **sp)
            G.export_glb(r, nm)
            if RENDER and nm in ("mouse_grey", "rat"):
                render_preview([r], os.path.join(G.ROOT, "renders", nm + ".png"), (0.55, 0.75, 0.45), (0, 0.02, 0.1), lens=55)
            G.delete_tree(r)
        for fn in (build_helmet, build_crown):
            r = fn()
            G.export_glb(r, r.name)
            G.delete_tree(r)
    if want("slipper"):
        r = build_slipper()
        G.export_glb(r, "slipper")
        if RENDER:
            render_preview([r], os.path.join(G.ROOT, "renders", "slipper.png"), (1.0, 1.1, 1.0), (0, 0, 0.1), lens=50)
        G.delete_tree(r)
    if want("trap"):
        r = build_trap()
        G.export_glb(r, "trap")
        G.delete_tree(r)

    # ---------------- level layout (Godot coordinates: x, y=z_b, z=-y_b)
    C, bis = cheese_center()
    lay = {
        "table": {"radius": TABLE_R, "floor_y": FLOOR_Z},
        "plate": {"radius": 1.62, "top_y": 0.05},
        "cheese": {
            "wheel_center": [C.x, -C.y], "R": CHEESE["R"], "H": CHEESE["H"], "y0": CHEESE["z0"],
            # Godot angle theta: dir = (cos t, sin t) in (x, z); theta = -phi
            "theta0": -CHEESE["phi1"], "theta1": -CHEESE["phi0"],
        },
        "spawn": {"radius": TABLE_R - 0.15},
        "sun": {"dir_from": [-0.45, 0.8, -0.55], "color": [1.0, 0.92, 0.8]},
        "camera": {"target": [0, 0.2, 0.3]},
        "mouse_holes": [[-6.0, FLOOR_Z, -10.28], [5.0, FLOOR_Z, -10.28], [-10.78, FLOOR_Z, 3.0], [10.78, FLOOR_Z, -2.0]],
    }
    os.makedirs(os.path.join(G.ROOT, "assets", "levels"), exist_ok=True)
    with open(os.path.join(G.ROOT, "assets", "levels", "kitchen_layout.json"), "w") as f:
        json.dump(lay, f, indent=1)
    print("layout written")


main()
