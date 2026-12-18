"""Builds the Unlimited Box cabinet in Blender, in a scene of its own ("UnlimitedBox").

Run inside Blender (Blender MCP, or headless):
    blender --background --factory-startup --python tools/make_cabinet.py -- UnlimitedBox/models

Coordinates are the game's, in metres: X is the cabinet's front at yaw 0, Y its long side, Z up. The origin is the
middle of the floor, like a module's. The seven modules stand in a tower 20 cm apart; each has 13 sockets: six on
each long side at x = +-0.215, y = -0.625 ... 0.625, and one at the +Y end, (-0.125, 0.75), all 7 cm above the
layer's floor. The input (-0.125, -0.75) is fed by the mod. The body stays inside the socket line so the game's own
sockets stand out of the bezels.

Every object is one group of the model; materials named glow_* become the game's LED material in the ModKit.
"""

import math

import bmesh
import bpy

SCENE = "UnlimitedBox"
LAYER = 0.20
LAYERS = [  # bottom to top, as layout.lua
    ("power", (1.00, 0.78, 0.05)),
    ("network", (0.10, 0.80, 0.35)),
    ("air", (0.20, 0.45, 1.00)),
    ("tap", (0.60, 0.80, 0.92)),
    ("filtered", (0.15, 0.80, 0.78)),
    ("soft", (0.10, 0.60, 1.00)),
    ("pure", (0.96, 0.97, 1.00)),
]
HEIGHT = LAYER * len(LAYERS)          # 1.40
BX, BY = 0.18, 0.72                   # half sizes of the body
SOCKET_X, SOCKET_Z = 0.215, 0.07
SIDE_Y = [-0.625 + 0.25 * k for k in range(6)]
END = (-0.125, 0.75)
INPUT = (-0.125, -0.75)

COLOURS = {
    "body": ((0.075, 0.08, 0.095), 0.55, 0.35),
    "panel": ((0.13, 0.14, 0.16), 0.6, 0.2),
    "frame": ((0.55, 0.58, 0.62), 0.35, 0.9),
    "bezel": ((0.03, 0.03, 0.035), 0.7, 0.0),
    "plinth": ((0.95, 0.70, 0.05), 0.5, 0.1),
    "stripe": ((0.02, 0.02, 0.02), 0.6, 0.0),
    "vent": ((0.02, 0.02, 0.025), 0.8, 0.0),
    "fan": ((0.30, 0.32, 0.35), 0.4, 0.8),
    "screen": ((0.01, 0.03, 0.05), 0.2, 0.0),
}
GLOW = {"glow_" + name: col for name, col in LAYERS}
GLOW.update({"glow_logo": (0.25, 0.85, 1.0), "glow_screen": (0.15, 0.9, 0.55), "glow_led": (0.2, 1.0, 0.3),
             "glow_beacon": (1.0, 0.55, 0.05)})


def material(name):
    mat = bpy.data.materials.get(name) or bpy.data.materials.new(name)
    mat.use_nodes = True
    bsdf = mat.node_tree.nodes.get("Principled BSDF")
    if name in GLOW:
        c = GLOW[name]
        bsdf.inputs["Base Color"].default_value = (*c, 1)
        bsdf.inputs["Emission Color"].default_value = (*c, 1)
        bsdf.inputs["Emission Strength"].default_value = 1.2
        mat.diffuse_color = (*c, 1)
    else:
        c, rough, metal = COLOURS[name]
        bsdf.inputs["Base Color"].default_value = (*c, 1)
        bsdf.inputs["Roughness"].default_value = rough
        bsdf.inputs["Metallic"].default_value = metal
        mat.diffuse_color = (*c, 1)
    return mat


class Group:
    """One object of the model: boxes and shapes in one material."""

    def __init__(self, name, mat):
        self.name, self.mat, self.layers = name, mat, {}

    def box(self, x0, x1, y0, y1, z0, z1, bevel=0.0):
        tmp = bmesh.new()
        bmesh.ops.create_cube(tmp, size=1.0)
        for v in tmp.verts:
            v.co.x = x0 if v.co.x < 0 else x1
            v.co.y = y0 if v.co.y < 0 else y1
            v.co.z = z0 if v.co.z < 0 else z1
        if bevel > 0:
            bmesh.ops.bevel(tmp, geom=list(tmp.edges), offset=bevel, segments=1, affect="EDGES",
                            profile=0.5, clamp_overlap=True)
        self._merge(tmp)

    def cylinder(self, x, y, z0, z1, r, n=12):
        tmp = bmesh.new()
        bmesh.ops.create_cone(tmp, cap_ends=True, segments=n, radius1=r, radius2=r, depth=z1 - z0)
        bmesh.ops.translate(tmp, verts=tmp.verts, vec=(x, y, (z0 + z1) / 2))
        self._merge(tmp)

    def quad_prism(self, pts, axis_out, d0, d1):
        """A flat shape (4 points in the plane across axis_out) pushed from d0 to d1 along axis_out."""
        tmp = bmesh.new()
        lo, hi = [], []
        for p in pts:
            a = list(p)
            a.insert(axis_out, d0)
            b = list(p)
            b.insert(axis_out, d1)
            lo.append(tmp.verts.new(a))
            hi.append(tmp.verts.new(b))
        tmp.faces.new(lo)
        tmp.faces.new(list(reversed(hi)))
        for i in range(4):
            j = (i + 1) % 4
            tmp.faces.new((lo[i], hi[i], hi[j], lo[j]))
        bmesh.ops.recalc_face_normals(tmp, faces=tmp.faces)
        self._merge(tmp)

    def _merge(self, tmp):
        # A shape belongs to the module whose layer it starts in (the lid on top belongs to the top one).
        z0 = min(v.co.z for v in tmp.verts)
        layer = max(0, min(len(LAYERS) - 1, math.floor((z0 + 0.001) / LAYER)))
        mesh = bpy.data.meshes.new("_tmp")
        tmp.to_mesh(mesh)
        tmp.free()
        self.layers.setdefault(layer, bmesh.new()).from_mesh(mesh)
        bpy.data.meshes.remove(mesh)

    def build(self, collection):
        objs = []
        for layer, bm in sorted(self.layers.items()):
            name = "L{}_{}".format(layer, self.name)
            mesh = bpy.data.meshes.new(name)
            bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
            bm.to_mesh(mesh)
            bm.free()
            mesh.materials.append(material(self.mat))
            for poly in mesh.polygons:
                poly.use_smooth = False
            obj = bpy.data.objects.new(name, mesh)
            obj["layer"], obj["group"] = layer, self.name
            collection.objects.link(obj)
            objs.append(obj)
        return objs


def build():
    old = bpy.data.scenes.get(SCENE)
    if old:
        for o in list(old.objects):
            bpy.data.objects.remove(o, do_unlink=True)
        bpy.data.scenes.remove(old)
    scene = bpy.data.scenes.new(SCENE)
    scene.unit_settings.system = "METRIC"
    bpy.context.window.scene = scene
    col = bpy.data.collections.new("Cabinet")
    scene.collection.children.link(col)

    g = {name: Group(name, mat) for name, mat in [
        ("body", "body"), ("panels", "panel"), ("frame", "frame"), ("bezels", "bezel"), ("plinth", "plinth"),
        ("stripes", "stripe"), ("vents", "vent"), ("fans", "fan"), ("screen", "screen"), ("logo", "glow_logo"),
        ("screen_glow", "glow_screen"), ("leds", "glow_led"), ("beacon", "glow_beacon")]}
    for name, _ in LAYERS:
        g["band_" + name] = Group("band_" + name, "glow_" + name)

    # Plinth: yellow with black hazard stripes on both ends; low, so the bottom sockets (7 cm) stay clear.
    g["plinth"].box(-BX - 0.02, BX + 0.02, -BY - 0.02, BY + 0.02, 0.0, 0.03, bevel=0.004)
    for end in (-1, 1):
        y_face = end * (BY + 0.02)
        for k in range(-4, 5):
            x = k * 0.05
            pts = [(x - 0.012, 0.0), (x + 0.012, 0.0), (x + 0.042, 0.03), (x + 0.018, 0.03)]
            pts = [(max(-BX - 0.02, min(BX + 0.02, px)), pz) for px, pz in pts]
            g["stripes"].quad_prism(pts, 1, y_face, y_face + end * 0.002)

    # Body and the four corner posts, cut at every layer: each module carries its own part.
    for i in range(len(LAYERS)):
        z0, z1 = max(0.03, i * LAYER), (i + 1) * LAYER
        g["body"].box(-BX, BX, -BY, BY, z0, z1, bevel=0.004)
        for sx in (-1, 1):
            for sy in (-1, 1):
                cx, cy = sx * (BX + 0.005), sy * (BY + 0.005)
                g["frame"].box(cx - 0.022, cx + 0.022, cy - 0.022, cy + 0.022, i * LAYER,
                               z1 + (0.01 if i == len(LAYERS) - 1 else 0))

    for i, (name, _) in enumerate(LAYERS):
        z = i * LAYER
        sz = z + SOCKET_Z
        # Divider rail under each layer (not under the first: the plinth is there).
        if i > 0:
            for sx in (-1, 1):
                g["frame"].box(sx * BX - 0.006, sx * BX + 0.006, -BY, BY, z - 0.006, z + 0.006)
            for sy in (-1, 1):
                g["frame"].box(-BX, BX, sy * BY - 0.006, sy * BY + 0.006, z - 0.006, z + 0.006)
        # Recessed-look panel on each long side, a shade lighter than the body.
        for sx in (-1, 1):
            g["panels"].box(sx * BX - 0.003, sx * BX + 0.003, -BY + 0.03, BY - 0.03, z + 0.02, z + 0.125)
        # Glowing band of the layer's colour above the sockets, all the way round.
        bz0, bz1 = z + 0.140, z + 0.156
        band = g["band_" + name]
        for sx in (-1, 1):
            band.box(sx * BX - 0.004, sx * BX + 0.004, -BY + 0.03, BY - 0.03, bz0, bz1)
        for sy in (-1, 1):
            band.box(-BX + 0.03, BX - 0.03, sy * BY - 0.004, sy * BY + 0.004, bz0, bz1)
        # Socket bezels with a status LED above each: 6 per long side and one at the +Y end.
        for sx in (-1, 1):
            face = sx * BX
            for y in SIDE_Y:
                g["bezels"].box(min(face, face + sx * 0.014), max(face, face + sx * 0.014),
                                y - 0.04, y + 0.04, sz - 0.04, sz + 0.04, bevel=0.003)
                g["leds"].box(min(face, face + sx * 0.016), max(face, face + sx * 0.016),
                              y + 0.05, y + 0.065, sz + 0.03, sz + 0.042)
        ex, ey = END
        g["bezels"].box(ex - 0.04, ex + 0.04, BY, BY + 0.014, sz - 0.04, sz + 0.04, bevel=0.003)
        g["leds"].box(ex + 0.05, ex + 0.065, BY, BY + 0.016, sz + 0.03, sz + 0.042)

    # Lid with an overhang, vent slats and two fans.
    top = HEIGHT + 0.01
    g["frame"].box(-BX - 0.035, BX + 0.035, -BY - 0.035, BY + 0.035, top, top + 0.035, bevel=0.008)
    lid = top + 0.035
    for k in range(-9, 10):
        if abs(k) in (5, 6, 7) or k in (-1, 0, 1):
            continue
        y = k * 0.07
        g["vents"].box(-BX + 0.03, BX - 0.03, y - 0.012, y + 0.012, lid, lid + 0.004)
    for fy in (-0.42, 0.42):
        g["vents"].cylinder(0.0, fy, lid, lid + 0.006, 0.12, n=24)
        g["fans"].cylinder(0.0, fy, lid + 0.006, lid + 0.014, 0.03, n=12)
        for b in range(5):
            a = b * 2 * math.pi / 5
            c, s = math.cos(a), math.sin(a)
            p = lambda u, v: (u * c - v * s, fy + u * s + v * c)
            g["fans"].quad_prism([p(0.03, -0.012), p(0.105, -0.03), p(0.105, 0.03), p(0.03, 0.012)], 2,
                                 lid + 0.008, lid + 0.012)
    # Beacon on the -Y end of the lid.
    g["frame"].cylinder(0.0, 0.0, lid, lid + 0.02, 0.04, n=12)
    g["beacon"].cylinder(0.0, 0.0, lid + 0.02, lid + 0.07, 0.03, n=12)

    # The -Y end (behind the input): status screen and the logo.
    fy = -BY
    g["screen"].box(-0.16, 0.16, fy - 0.016, fy, 0.86, 1.22, bevel=0.004)
    for r in range(4):
        w = (0.20, 0.14, 0.17, 0.09)[r]
        zz = 1.15 - r * 0.07
        g["screen_glow"].box(-0.10, -0.10 + w, fy - 0.018, fy - 0.016, zz, zz + 0.025)
    logo = g["logo"]
    n, r_in, r_out = 10, 0.026, 0.040     # infinity sign: two rings of n segments that touch in the middle
    for cx in (-0.038, 0.038):
        for a in range(n):
            a0, a1 = 2 * math.pi * a / n, 2 * math.pi * (a + 1) / n
            pts = [(cx + r_in * math.cos(a0), 0.67 + r_in * math.sin(a0)),
                   (cx + r_out * math.cos(a0), 0.67 + r_out * math.sin(a0)),
                   (cx + r_out * math.cos(a1), 0.67 + r_out * math.sin(a1)),
                   (cx + r_in * math.cos(a1), 0.67 + r_in * math.sin(a1))]
            logo.quad_prism(pts, 1, fy - 0.006, fy)

    objs = [o for grp in g.values() for o in grp.build(col)]
    return scene, objs


# The modules bottom to top, as layout.lua, and the files their buildables use.
MODULES = ["UnlimitedPower", "UnlimitedNetwork", "UnlimitedAir", "UnlimitedWaterTap", "UnlimitedWaterFiltered",
           "UnlimitedWaterSoft", "UnlimitedWaterPure"]


def export(objs, folder):
    """Writes one OBJ per module (cm, Z up, from the module's own floor: "up": "z", "scale": 1) and cabinet.mtl."""
    mats = {}
    for i, module in enumerate(MODULES):
        lines = ["# Unlimited Box cabinet, layer {} ({}). Made by tools/make_cabinet.py".format(i, module),
                 "mtllib cabinet.mtl"]
        base = 0
        for obj in sorted((o for o in objs if o["layer"] == i), key=lambda o: o.name):
            mesh = obj.data
            mesh.calc_loop_triangles()
            mat = mesh.materials[0]
            mats[mat.name] = mat
            lines += ["o " + obj["group"], "usemtl " + mat.name]
            for v in mesh.vertices:
                lines.append("v {:.2f} {:.2f} {:.2f}".format(v.co.x * 100, v.co.y * 100, (v.co.z - i * LAYER) * 100))
            for t in mesh.loop_triangles:
                a, b, c = (base + k + 1 for k in t.vertices)
                lines.append("f {} {} {}".format(a, b, c))
            base += len(mesh.vertices)
        with open("{}/{}.obj".format(folder, module), "w", newline="\n") as f:
            f.write("\n".join(lines) + "\n")
    lines = ["# Unlimited Box cabinet colours. Made by tools/make_cabinet.py"]
    for name in sorted(mats):
        r, g, b, _ = mats[name].diffuse_color
        lines += ["newmtl " + name, "Kd {:.3f} {:.3f} {:.3f}".format(r, g, b)]
    with open(folder + "/cabinet.mtl", "w", newline="\n") as f:
        f.write("\n".join(lines) + "\n")
    return len(MODULES)


def stage(scene):
    """Camera, lights and world for a look at the asset."""
    world = bpy.data.worlds.get("UnlimitedBoxWorld") or bpy.data.worlds.new("UnlimitedBoxWorld")
    world.use_nodes = True
    world.node_tree.nodes["Background"].inputs["Color"].default_value = (0.035, 0.04, 0.05, 1)
    world.node_tree.nodes["Background"].inputs["Strength"].default_value = 1.0
    scene.world = world

    floor = bpy.data.meshes.new("stage_floor")
    bm = bmesh.new()
    bmesh.ops.create_grid(bm, x_segments=1, y_segments=1, size=4)
    bm.to_mesh(floor)
    bm.free()
    fmat = bpy.data.materials.get("stage_floor") or bpy.data.materials.new("stage_floor")
    fmat.use_nodes = True
    fmat.node_tree.nodes["Principled BSDF"].inputs["Base Color"].default_value = (0.18, 0.19, 0.2, 1)
    fmat.node_tree.nodes["Principled BSDF"].inputs["Roughness"].default_value = 0.45
    floor.materials.append(fmat)
    stage_col = bpy.data.collections.new("Stage")
    scene.collection.children.link(stage_col)
    stage_col.objects.link(bpy.data.objects.new("stage_floor", floor))

    def light(name, kind, energy, loc, rot, size=1.0, colour=(1, 1, 1)):
        data = bpy.data.lights.new(name, kind)
        data.energy, data.color = energy, colour
        if kind == "AREA":
            data.size = size
        obj = bpy.data.objects.new(name, data)
        obj.location, obj.rotation_euler = loc, [math.radians(a) for a in rot]
        stage_col.objects.link(obj)

    light("key", "AREA", 160, (2.2, -1.6, 2.6), (50, 0, 55), size=2.0)
    light("rim", "AREA", 140, (-2.0, 1.8, 2.2), (-50, 0, 220), size=1.5, colour=(0.6, 0.8, 1.0))
    light("fill", "AREA", 35, (-1.5, -2.5, 1.0), (75, 0, -30), size=2.0)

    cam_data = bpy.data.cameras.new("cam")
    cam_data.lens = 50
    cam = bpy.data.objects.new("cam", cam_data)
    cam.location = (2.6, -2.9, 1.75)
    stage_col.objects.link(cam)
    target = bpy.data.objects.new("cam_target", None)
    target.location = (0, 0, 0.68)
    stage_col.objects.link(target)
    track = cam.constraints.new("TRACK_TO")
    track.target, track.track_axis, track.up_axis = target, "TRACK_NEGATIVE_Z", "UP_Y"
    scene.camera = cam

    scene.render.engine = "BLENDER_EEVEE"
    scene.render.resolution_x, scene.render.resolution_y = 1200, 1400
    scene.view_settings.view_transform = "Standard"
    try:
        scene.eevee.use_bloom = True
    except AttributeError:
        pass


if __name__ == "__main__":
    import os
    import sys
    s, built = build()
    stage(s)
    args = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
    if args:
        export(built, os.path.abspath(args[0]))
