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
TABLE_RX = 6.4
TABLE_RY = 4.5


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

    # table: oval tablecloth (top + wavy skirt), two wooden pedestals
    def er(a, add=0.0):
        return 1.0 / math.sqrt((math.cos(a) / TABLE_RX) ** 2 + (math.sin(a) / TABLE_RY) ** 2) + add

    tc = G.Part()
    seg = 128
    ctr = tc.bm.verts.new((0, 0, 0.004))
    ring_top = [tc.bm.verts.new((er(2 * math.pi * k / seg) * math.cos(2 * math.pi * k / seg),
                                 er(2 * math.pi * k / seg) * math.sin(2 * math.pi * k / seg), 0.004)) for k in range(seg)]
    faces = []
    for k in range(seg):
        faces.append(tc.bm.faces.new((ctr, ring_top[k], ring_top[(k + 1) % seg])))
    prof = [(0.05, -0.03), (0.08, -0.12)]
    for i in range(1, 9):
        t = i / 8
        prof.append((0.08 + 0.32 * t ** 1.5, -0.12 - 1.2 * t))
    rings = [ring_top]
    for (dr, z) in prof:
        ring = []
        for k in range(seg):
            a = 2 * math.pi * k / seg
            depth = max(0.0, -z - 0.15)
            rr = er(a, dr) + 0.13 * depth * math.sin(a * 22)
            ring.append(tc.bm.verts.new((rr * math.cos(a), rr * math.sin(a), z)))
        rings.append(ring)
    for i in range(len(rings) - 1):
        for k in range(seg):
            faces.append(tc.bm.faces.new((rings[i][k], rings[i + 1][k], rings[i + 1][(k + 1) % seg], rings[i][(k + 1) % seg])))
    tc.bm.normal_update()
    bmesh.ops.recalc_face_normals(tc.bm, faces=faces)
    perim = 2 * math.pi * math.sqrt((TABLE_RX ** 2 + TABLE_RY ** 2) / 2)
    for f in faces:
        for l in f.loops:
            co = l.vert.co
            if co.z > 0.0:
                l[tc.uv].uv = (co.x / 2.4, co.y / 2.4)
            else:
                a = math.atan2(co.y, co.x)
                l[tc.uv].uv = (a / (2 * math.pi) * round(perim / 2.4), co.z / 2.4 + 0.004)
    tc.paint(faces, (1, 1, 1))
    tc.obj("tablecloth", [G.mat("gingham", tex="gingham.png", rough=0.85)], parent=root, sharp_angle=70)
    pd = G.Part()
    f = set()
    for px in (-2.8, 2.8):
        f |= pd.cyl((px, 0, FLOOR_Z), (px, 0, -0.15), 0.42, 0.42, (1, 1, 1), segs=24)
        f |= pd.cyl((px, 0, FLOOR_Z), (px, 0, FLOOR_Z + 0.35), 1.5, 1.1, (1, 1, 1), segs=32)
        f |= pd.cyl((px, 0, FLOOR_Z + 0.35), (px, 0, FLOOR_Z + 1.0), 0.7, 0.42, (1, 1, 1), segs=24)
    pd.box_uv(f, 2.0)
    pd.obj("pedestal", [G.mat("wood", tex="wood.png", rough=0.45)], parent=root, sharp_angle=40)
    # oval rug under the table
    rg = G.Part()
    rseg = 96
    c0 = rg.bm.verts.new((0, 0, FLOOR_Z + 0.02))
    rv = [rg.bm.verts.new((TABLE_RX * 1.45 * math.cos(2 * math.pi * k / rseg), TABLE_RY * 1.6 * math.sin(2 * math.pi * k / rseg),
                           FLOOR_Z + 0.02)) for k in range(rseg)]
    rf = [rg.bm.faces.new((c0, rv[k], rv[(k + 1) % rseg])) for k in range(rseg)]
    for fc in rf:
        for l in fc.loops:
            co = l.vert.co
            l[rg.uv].uv = (0.5 + co.x / (TABLE_RX * 2.9), 0.5 + co.y / (TABLE_RY * 3.2))
    rg.paint(rf, (1, 1, 1))
    rg.obj("rug", [G.mat("rug", tex="rug.png", rough=0.95)], parent=root, smooth=False)
    build_chairs(root)
    build_decor(root)
    build_cat(root, (-9.6, -4.2), 0.5)
    build_plant(root, (9.6, -4.6))
    return root



CHAIRS = ((-8.9, 1.2, 1.35, (0.85, 0.25, 0.22)), (8.9, 0.8, -1.35, (0.95, 0.68, 0.15)),
          (-3.0, 6.6, 0.1, (0.25, 0.55, 0.75)), (3.2, 6.6, -0.1, (0.4, 0.65, 0.3)))


def build_chairs(root):
    """Windsor chairs: turned splayed legs with stretchers, a dished seat, a bent crest rail over five
    spindles, and a tied seat cushion in a different colour on every chair."""
    ch = G.Part()       # wood
    cu = G.Part()       # cushions (vertex colours)
    wood = []
    for (cx, cy, rz, col) in CHAIRS:
        Rz = Matrix.Rotation(rz, 3, "Z")

        def P(x, y, z, Rz=Rz, cx=cx, cy=cy):
            return Rz @ Vector((x, y, z)) + Vector((cx, cy, 0))
        seat_z = FLOOR_Z + 1.85
        # turned legs: a stack of cones (bead, waist, bead, taper), splayed outwards
        prof = [(0.0, 0.1), (0.18, 0.13), (0.3, 0.09), (0.42, 0.14), (0.55, 0.1), (0.85, 0.12), (1.0, 0.085)]
        for (lx, ly) in ((-0.78, -0.72), (0.78, -0.72), (-0.72, 0.72), (0.72, 0.72)):
            top = P(lx, ly, seat_z - 0.02)
            bot = P(lx * 1.22, ly * 1.22, FLOOR_Z)
            for i in range(len(prof) - 1):
                t0, r0 = prof[i]
                t1, r1 = prof[i + 1]
                wood += ch.cyl(bot.lerp(top, t0), bot.lerp(top, t1), r0, r1, (1, 1, 1), segs=12, caps=(i == 0))
        # H stretcher
        z = FLOOR_Z + 0.75
        for sx in (-1, 1):
            wood += ch.cyl(P(sx * 0.92, -0.86, z), P(sx * 0.88, 0.86, z), 0.06, 0.06, (1, 1, 1), segs=8)
        wood += ch.cyl(P(-0.9, 0, z), P(0.9, 0, z), 0.065, 0.065, (1, 1, 1), segs=8)
        # dished seat: a rounded slab
        seat = [(0.0, seat_z), (1.02, seat_z), (1.12, seat_z + 0.06), (1.12, seat_z + 0.16), (1.05, seat_z + 0.22),
                (0.0, seat_z + 0.2)]
        sf = ch.lathe(seat, (1, 1, 1), center=P(0, 0, 0), segs=36)
        wood += sf
        # back: two posts, five spindles, a bent crest rail
        crest_z = seat_z + 2.55
        arc = [P(1.05 * math.sin(t), 1.0 + 0.25 * math.cos(t), crest_z + 0.08 * math.cos(t)) for t in
               [math.radians(-70 + 140 * k / 12) for k in range(13)]]
        wood += ch.tube(arc, [0.13] * 13, (1, 1, 1), segs=10)
        for k in range(7):
            t = math.radians(-60 + 120 * k / 6)
            x = 0.98 * math.sin(t)
            yb = 0.78 + 0.12 * math.cos(t)
            yt = 1.0 + 0.25 * math.cos(t)
            r = 0.09 if k in (0, 6) else 0.05
            wood += ch.cyl(P(x * 0.9, yb, seat_z + 0.15), P(x, yt, crest_z), r, r * 0.8, (1, 1, 1), segs=8)
        # tied cushion with a piped edge
        cc = P(0, -0.05, seat_z + 0.3)

        def cushion_col(co, n, col=col, cc=cc):
            k = math.sin((co.x - cc.x) * 9) * math.sin((co.y - cc.y) * 9)
            return tuple(c * (0.82 if k > 0.25 else 1.0) for c in col)
        cu.sphere(cc, (1.0, 0.95, 0.17), cushion_col, segs=(28, 10), rot=(0, 0, rz))
        for sx in (-1, 1):
            knot = P(sx * 0.62, 0.78, seat_z + 0.34)
            cu.sphere(knot, (0.07, 0.07, 0.07), col, segs=(8, 6))
            cu.tube([knot, knot + Rz @ Vector((sx * 0.05, 0.12, -0.25)), knot + Rz @ Vector((sx * 0.1, 0.16, -0.5))],
                    [0.025] * 3, col, segs=5)
    ch.box_uv(wood, 2.0)
    ch.obj("chairs", [G.mat("wood_chair", tex="wood.png", rough=0.35)], parent=root, sharp_angle=50)
    cu.obj("cushions", [G.mat("vcol_soft", vcol=True, rough=0.85)], parent=root)


def build_decor(root):
    """Floor and wall details around the table: the cat's milk bowl and a basket of yarn, a crate of apples,
    a wall shelf with plates and jars, a clock."""
    p = G.Part()
    rnd = random.Random(11)
    # milk bowl near the sleeping cat
    bc = Vector((-8.6, -1.6, FLOOR_Z))
    p.lathe([(0.0, 0.0), (0.5, 0.0), (0.62, 0.32), (0.55, 0.34), (0.45, 0.1), (0.0, 0.1)], (0.85, 0.2, 0.2), bc, 28)
    p.lathe([(0.0, 0.24), (0.55, 0.24)], (0.98, 0.97, 0.94), bc, 28)
    # wicker basket with yarn balls (back left corner)
    kc = Vector((-8.4, 5.6, FLOOR_Z))
    p.lathe([(0.0, 0.0), (0.85, 0.0), (1.05, 0.75), (1.12, 0.82), (1.0, 0.84), (0.9, 0.2), (0.0, 0.15)],
            lambda co, n: (0.62, 0.42, 0.2) if math.sin(co.z * 28) > 0 else (0.5, 0.32, 0.14), kc, 36)
    yarn = [(0.9, 0.3, 0.45), (0.3, 0.6, 0.9), (0.95, 0.8, 0.25), (0.45, 0.75, 0.4)]
    for i, (dx, dy, dz) in enumerate(((-0.35, -0.2, 0.85), (0.3, 0.15, 0.9), (0.0, 0.35, 1.05), (0.05, -0.35, 1.0))):
        c = kc + Vector((dx, dy, dz))
        yc = yarn[i]
        p.sphere(c, (0.38, 0.38, 0.38), lambda co, n, yc=yc, c=c: tuple(x * (0.8 if math.sin((co - c).x * 14 + (co - c).z * 9) > 0.5 else 1.0) for x in yc),
                 segs=(18, 12))
    # a loose strand from the pink ball across the floor
    st = [kc + Vector((-0.6, -0.5, 0.9)), kc + Vector((-1.1, -0.9, 0.3)), kc + Vector((-1.2, -1.6, 0.03)),
          kc + Vector((-0.4, -2.4, 0.03)), kc + Vector((0.6, -2.6, 0.03)), kc + Vector((1.2, -3.3, 0.03))]
    p.tube(st, [0.03] * len(st), yarn[0], segs=5)
    # crate of apples (back right corner)
    cr = Vector((8.3, 5.5, FLOOR_Z))
    for (lo, hi) in (((-0.9, -0.7, 0), (0.9, 0.7, 0.08)),):
        p.box(cr + Vector(lo), cr + Vector(hi), (0.72, 0.52, 0.3))
    for z in (0.12, 0.45, 0.78):
        for (lo, hi) in (((-0.95, -0.75, z), (0.95, -0.67, z + 0.26)), ((-0.95, 0.67, z), (0.95, 0.75, z + 0.26)),
                         ((-0.95, -0.75, z), (-0.87, 0.75, z + 0.26)), ((0.87, -0.75, z), (0.95, 0.75, z + 0.26))):
            p.box(cr + Vector(lo), cr + Vector(hi), (0.78, 0.58, 0.34))
    for i in range(14):
        a = cr + Vector((rnd.uniform(-0.65, 0.65), rnd.uniform(-0.45, 0.45), 0.95 + rnd.uniform(0, 0.2)))
        red = rnd.random() < 0.7
        p.sphere(a, (0.24, 0.24, 0.22), (0.85, 0.12, 0.1) if red else (0.55, 0.8, 0.2), segs=(14, 10))
        p.cyl(a + Vector((0, 0, 0.18)), a + Vector((0.03, 0, 0.3)), 0.02, 0.015, (0.35, 0.22, 0.1), segs=5)
    # wall shelf above the left counter: plates standing up, jars
    sh = Vector((-6.6, 10.35, 3.2))
    p.box(sh + Vector((-2.6, -0.55, 0)), sh + Vector((2.6, 0, 0.12)), (0.62, 0.4, 0.22))
    for sx in (-2.2, 2.2):
        p.box(sh + Vector((sx - 0.06, -0.45, -0.5)), sh + Vector((sx + 0.06, 0, 0.0)), (0.55, 0.35, 0.2))
    for i, col in enumerate(((0.2, 0.45, 0.8), (0.95, 0.95, 0.92), (0.85, 0.3, 0.25), (0.95, 0.95, 0.92))):
        c = sh + Vector((-2.0 + i * 0.5, -0.22, 0.62))
        p.cyl(c + Vector((0, -0.04, 0)), c + Vector((0, 0.04, 0)), 0.5, 0.5, col, segs=28)
        p.cyl(c + Vector((0, -0.05, 0)), c + Vector((0, -0.045, 0)), 0.32, 0.32, (0.98, 0.98, 0.96), segs=24)
    for i, col in enumerate(((0.95, 0.6, 0.2), (0.6, 0.15, 0.2), (0.95, 0.85, 0.4))):
        c = sh + Vector((0.4 + i * 0.7, -0.28, 0.12))
        p.lathe([(0.0, 0.0), (0.26, 0.0), (0.28, 0.5), (0.2, 0.58), (0.0, 0.58)], col, c, 20)
        p.lathe([(0.0, 0.58), (0.22, 0.58), (0.24, 0.7), (0.0, 0.72)], (0.9, 0.9, 0.88), c, 20)
    # clock above the right counter
    ck = Vector((6.6, 10.3, 4.2))
    p.cyl(ck + Vector((0, 0.15, 0)), ck + Vector((0, -0.05, 0)), 0.9, 0.9, (0.25, 0.5, 0.55), segs=36)
    p.cyl(ck + Vector((0, -0.05, 0)), ck + Vector((0, -0.07, 0)), 0.78, 0.78, (0.98, 0.96, 0.9), segs=36)
    for k in range(12):
        a = 2 * math.pi * k / 12
        d = Vector((math.sin(a), 0, math.cos(a)))
        p.box(ck + d * 0.66 + Vector((-0.03, -0.1, -0.03)), ck + d * 0.66 + Vector((0.03, -0.07, 0.03)), (0.2, 0.15, 0.12))
    p.box(ck + Vector((-0.03, -0.12, -0.02)), ck + Vector((0.03, -0.09, 0.5)), (0.15, 0.1, 0.08))
    p.box(ck + Vector((-0.02, -0.13, -0.02)), ck + Vector((0.38, -0.1, 0.03)), (0.15, 0.1, 0.08))
    p.obj("decor", [G.mat("vcol_glossy", vcol=True, rough=0.4)], parent=root)


# ====================================================================== table props, cat, plant
# Godot (x, z) positions; obstacles for the mice: [x, z, radius, height]
PROP_OBSTACLES = []


def gpos(x, z):
    return Vector((x, -z, 0))


def dots(base, dot, nu=8, nv=6, k=0.82):
    def f(co, nrm):
        u = math.atan2(co.y - f.c.y, co.x - f.c.x)
        v = co.z
        return dot if math.sin(u * nu) * math.sin(v * nv * 6.0) > k else base
    return f


def build_props():
    root = G.empty("props")
    p = G.Part()
    # teapot
    c = gpos(-4.3, -1.9)
    f = dots((0.12, 0.62, 0.62), (1, 1, 1), 7, 3, 0.7)
    f.c = c
    p.lathe([(0.0, 0.0), (0.42, 0.0), (0.6, 0.22), (0.66, 0.5), (0.58, 0.8), (0.36, 0.95), (0.3, 0.97)], f, c, 40)
    p.lathe([(0.32, 0.95), (0.33, 1.0), (0.22, 1.1), (0.08, 1.15), (0.0, 1.16)], (0.12, 0.62, 0.62), c, 32)
    p.sphere(c + Vector((0, 0, 1.22)), (0.09, 0.09, 0.08), (1, 1, 1), segs=(12, 8))
    sp = [c + Vector((0.5 + 0.45 * t, 0, 0.35 + 0.55 * t * t + 0.1 * t)) for t in [i / 8 for i in range(9)]]
    p.tube(sp, [0.13 - 0.07 * i / 8 for i in range(9)], (0.12, 0.62, 0.62), segs=10)
    hd = [c + Vector((-0.55 - 0.38 * math.sin(t * math.pi), 0, 0.82 - 0.5 * t)) for t in [i / 10 for i in range(11)]]
    p.tube(hd, [0.065] * 11, (0.12, 0.62, 0.62), segs=8)
    PROP_OBSTACLES.append([-4.3, -1.9, 0.72, 1.2])
    # cup and saucer
    c = gpos(4.6, 1.5)
    p.lathe([(0.0, 0.0), (0.42, 0.0), (0.62, 0.07), (0.64, 0.09), (0.6, 0.095), (0.42, 0.05), (0.0, 0.05)],
            lambda co, n: (0.16, 0.3, 0.75) if math.hypot(co.x - c.x, co.y - c.y) > 0.55 else (0.98, 0.97, 0.94), c, 40)
    cc = c + Vector((0, 0, 0.05))
    p.lathe([(0.0, 0.0), (0.22, 0.0), (0.32, 0.1), (0.36, 0.42), (0.35, 0.46), (0.32, 0.44), (0.29, 0.14), (0.0, 0.12)],
            lambda co, n: (0.16, 0.3, 0.75) if co.z > cc.z + 0.39 else (0.98, 0.97, 0.94), cc, 36)
    p.lathe([(0.0, 0.36), (0.31, 0.36)], (0.45, 0.22, 0.08), cc, 24)
    hd = [cc + Vector((0.34 + 0.2 * math.sin(t * math.pi), 0, 0.36 - 0.24 * t)) for t in [i / 10 for i in range(11)]]
    p.tube(hd, [0.035] * 11, (0.98, 0.97, 0.94), segs=8)
    PROP_OBSTACLES.append([4.6, 1.5, 0.6, 0.5])
    # jam jar with a cloth lid
    c = gpos(4.0, -2.3)
    p.lathe([(0.0, 0.0), (0.32, 0.0), (0.36, 0.08), (0.36, 0.62), (0.3, 0.7), (0.3, 0.78)],
            lambda co, n: (0.98, 0.92, 0.75) if 0.22 < co.z - c.z < 0.48 else (0.62, 0.04, 0.12), c, 36)
    f = dots((0.98, 0.78, 0.15), (1, 1, 1), 9, 4, 0.6)
    f.c = c
    p.lathe([(0.44, 0.66), (0.4, 0.74), (0.36, 0.82), (0.25, 0.86), (0.0, 0.87)], f, c, 36)
    p.lathe([(0.315, 0.74), (0.33, 0.76), (0.315, 0.78)], (0.85, 0.2, 0.2), c, 24)
    PROP_OBSTACLES.append([4.0, -2.3, 0.45, 0.85])
    # salt and pepper
    for (dx, col) in ((-0.22, (0.97, 0.97, 0.95)), (0.22, (0.22, 0.2, 0.2))):
        c = gpos(-5.0 + dx, 1.3)
        p.lathe([(0.0, 0.0), (0.16, 0.0), (0.18, 0.08), (0.17, 0.34), (0.145, 0.42)], col, c, 20)
        p.lathe([(0.145, 0.42), (0.15, 0.46), (0.12, 0.54), (0.0, 0.56)], (0.78, 0.8, 0.84), c, 20)
    PROP_OBSTACLES.append([-5.0, 1.3, 0.48, 0.55])
    # bread board with a loaf and slices
    c = gpos(0.9, -3.3)
    p.box(c + Vector((-0.85, -0.42, 0.0)), c + Vector((0.85, 0.42, 0.08)), (0.66, 0.42, 0.22))
    p.sphere(c + Vector((-0.12, 0, 0.27)), (0.55, 0.26, 0.21), lambda co, n: (0.72, 0.4, 0.13) if n.z > 0.2 else (0.85, 0.55, 0.22),
             segs=(28, 14), deform=lambda v: Vector((v.x, v.y, v.z + 0.035 * max(0, math.sin(v.x * 26)) * (v.z > 0))))
    for i in range(3):
        x = 0.48 + i * 0.1
        p.box(c + Vector((x, -0.22, 0.08)), c + Vector((x + 0.05, 0.22, 0.42 - i * 0.03)), (0.96, 0.87, 0.62))
    PROP_OBSTACLES.append([0.9, -3.3, 0.8, 0.5])
    # napkin with fork and knife (flat, no obstacle)
    c = gpos(-2.4, 3.4)
    R = Matrix.Rotation(0.25, 3, "Z")
    napkin = p.box(Vector((-0.5, -0.5, 0.0)), Vector((0.5, 0.5, 0.02)), (0.99, 0.8, 0.3))
    fork = p.box(Vector((-0.12, -0.45, 0.02)), Vector((-0.06, 0.45, 0.04)), (0.82, 0.84, 0.88))
    knife = p.box(Vector((0.08, -0.45, 0.02)), Vector((0.16, 0.45, 0.04)), (0.82, 0.84, 0.88))
    for fc in napkin | fork | knife:
        pass
    vs = {v for fc in napkin | fork | knife for v in fc.verts}
    for v in vs:
        v.co = R @ v.co + c
    p.bm.normal_update()
    p.obj("props_mesh", [G.mat("vcol_glossy", vcol=True, rough=0.3)], parent=root, sharp_angle=50)
    return root


def build_cat(root, pos, rot):
    """A ginger cat asleep on a cushion (it sleeps through the whole mouse invasion)."""
    c = Vector((pos[0], pos[1], FLOOR_Z))
    p = G.Part()
    p.lathe([(0.0, 0.0), (1.4, 0.0), (1.55, 0.15), (1.5, 0.32), (1.2, 0.4), (0.0, 0.36)], (0.55, 0.3, 0.7), c, 40)
    top = c + Vector((0, 0, 0.36))

    def tabby(co, n):
        a = math.atan2(co.y - top.y, co.x - top.x)
        light = n.z < -0.2
        if light:
            return (0.98, 0.9, 0.78)
        return (0.85, 0.42, 0.12) if math.sin(a * 11 + co.z * 6) > 0.3 else (0.98, 0.6, 0.22)
    p.sphere(top + Vector((0, 0, 0.42)), (1.0, 0.8, 0.48), tabby, segs=(32, 18))
    hc = top + Vector((0.75, -0.45, 0.45))
    p.sphere(hc, (0.42, 0.4, 0.36), (0.98, 0.6, 0.22), segs=(24, 14))
    p.sphere(hc + Vector((0.12, -0.28, -0.08)), (0.2, 0.14, 0.13), (0.99, 0.92, 0.82), segs=(14, 10))
    p.sphere(hc + Vector((0.12, -0.39, -0.03)), (0.045, 0.035, 0.035), (0.95, 0.45, 0.5), segs=(8, 6))
    for s in (-1, 1):
        base = hc + Vector((s * 0.22 + 0.05, 0.02, 0.26))
        p.cyl(base, base + Vector((s * 0.08, 0.02, 0.26)), 0.13, 0.01, (0.98, 0.6, 0.22), segs=10)
        e = hc + Vector((s * 0.15 + 0.08, -0.33, 0.07))
        p.box(e + Vector((-0.08, -0.01, -0.012)), e + Vector((0.08, 0.01, 0.012)), (0.15, 0.08, 0.05))
    tl = [top + Vector((0.95 * math.cos(t), 0.85 * math.sin(t), 0.15)) for t in [math.radians(-80 - i * 14) for i in range(14)]]
    p.tube(tl, [0.17 - 0.006 * i for i in range(14)], (0.9, 0.48, 0.15), segs=10)
    o = p.obj("cat", [G.mat("vcol_soft", vcol=True, rough=0.8)], parent=root)
    o.rotation_euler = (0, 0, 0)
    G.empty("cat_zzz", loc=hc + Vector((0.1, 0, 0.7)), parent=root)


def build_plant(root, pos):
    c = Vector((pos[0], pos[1], FLOOR_Z))
    p = G.Part()
    p.lathe([(0.0, 0.0), (0.7, 0.0), (0.95, 1.4), (1.05, 1.45), (1.05, 1.65), (0.9, 1.65), (0.0, 1.55)],
            lambda co, n: (0.32, 0.18, 0.1) if co.z - c.z > 1.58 else (0.78, 0.38, 0.22), c, 32)
    rnd = random.Random(5)
    for i in range(11):
        a = i * 2.4
        tilt = rnd.uniform(0.5, 1.1)
        L = rnd.uniform(1.4, 2.2)
        base = c + Vector((0, 0, 1.6))
        d = Vector((math.cos(a) * math.sin(tilt), math.sin(a) * math.sin(tilt), math.cos(tilt)))
        stem = [base + d * L * t + Vector((0, 0, -0.5 * t * t * math.sin(tilt))) for t in [k / 6 for k in range(7)]]
        p.tube(stem, [0.04] * 7, (0.25, 0.5, 0.2), segs=6, cap=False)
        tip = stem[-1]
        p.sphere(tip, (0.55, 0.28, 0.04), lambda co, n: (0.2, 0.62, 0.28) if n.z > 0 else (0.15, 0.45, 0.2),
                 segs=(16, 8), rot=(0.3 * math.cos(a), -0.6 * math.sin(tilt), a))
    p.obj("plant", [G.mat("vcol_soft", vcol=True, rough=0.8)], parent=root)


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
        if RENDER:
            render_preview([k], os.path.join(G.ROOT, "renders", "kitchen.png"), (0.0, -15.5, 12.5), (0, 1.8, -1.2),
                           res=(1280, 720), lens=30)
        G.delete_tree(k)
    PROP_OBSTACLES.clear()
    pr = build_props()
    if want("kitchen") or want("props"):
        G.export_glb(pr, "props")
        if RENDER:
            render_preview([pr], os.path.join(G.ROOT, "renders", "props.png"), (0.0, -9.0, 7.0), (0, 0, 0), lens=35)
    G.delete_tree(pr)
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
        "table": {"rx": TABLE_RX, "rz": TABLE_RY, "floor_y": FLOOR_Z},
        "plate": {"radius": 1.62, "top_y": 0.05},
        "cheese": {
            "wheel_center": [C.x, -C.y], "R": CHEESE["R"], "H": CHEESE["H"], "y0": CHEESE["z0"],
            # Godot angle theta: dir = (cos t, sin t) in (x, z); theta = -phi
            "theta0": -CHEESE["phi1"], "theta1": -CHEESE["phi0"],
        },
        "obstacles": PROP_OBSTACLES,
        "sun": {"dir_from": [-0.45, 0.8, -0.55], "color": [1.0, 0.92, 0.8]},
        "camera": {"target": [0, 0.2, 0.3]},
        "mouse_holes": [[-6.0, FLOOR_Z, -10.28], [5.0, FLOOR_Z, -10.28], [-10.78, FLOOR_Z, 3.0], [10.78, FLOOR_Z, -2.0]],
    }
    os.makedirs(os.path.join(G.ROOT, "assets", "levels"), exist_ok=True)
    with open(os.path.join(G.ROOT, "assets", "levels", "kitchen_layout.json"), "w") as f:
        json.dump(lay, f, indent=1)
    print("layout written")


main()
