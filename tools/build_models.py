"""Builds every model in the game, from code: run it with

    blender --background --python tools/build_models.py

Each model is low-poly, colored by vertex with the shade between its parts baked in, and saved as one
file in game/models. What it's made of rides in the color's alpha.
Parts that move are separate objects with their origin where they turn. Everything faces +X, one
unit is one cardboard box, and Blender's up (Z) becomes Godot's (Y) on the way out.
"""

import colorsys
import math
import os
import random

import bmesh
import bpy
import numpy
from mathutils import Matrix, Vector, noise
from mathutils.bvhtree import BVHTree

OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "game", "models")

# These are strong and used as they are: the two sides, the boxes we fight over, and what we fight with.
# Everything else goes through pastel().
CATS, CATS_DARK, CREAM = "ee4a60", "c9354f", "fff3e2"
RAT, RAT_DARK, RAT_PALE = "3f86e0", "2f66b8", "bcd8fa"
CARD, CARD_DARK, CARD_EDGE, TAPE = "dc9a50", "bd7a38", "f0b670", "fff0c4"
INK, WHITE, NOSE, GEAR = "4a3a52", "fffaf2", "f2808c", "ff9b3d"
STRONG = {CATS, CATS_DARK, CREAM, RAT, RAT_DARK, RAT_PALE, CARD, CARD_DARK, CARD_EDGE, TAPE, INK, WHITE, NOSE, GEAR}
STEEL, STEEL_DARK = "a9adb5", "777c86"
WOOD, WOOD_DARK = "b08a5e", "8f6d47"


def pastel(code):
    """Turns a real thing's color into the soft one it has here. Strawberry and blue are the two sides',
    so whatever is red turns peach and whatever is blue turns mint. Grays turn a little lilac."""
    if code in STRONG:
        return code
    hue, light, strength = colorsys.rgb_to_hls(*(int(code[i : i + 2], 16) / 255 for i in (0, 2, 4)))
    hue *= 360
    if strength < 0.1:
        hue, strength = 268, 0.17
    else:
        if hue < 20 or hue > 330:
            hue = 24
        elif 150 < hue < 255:
            hue = 152
        strength = min(0.8, max(0.42, strength * 1.3 + 0.16))
    light = min(0.8, 0.4 + light * 0.48)
    return "".join("%02x" % round(255 * channel) for channel in colorsys.hls_to_rgb(hue / 360, light, strength))


def color(code):
    """Vertex colors are stored linear."""
    channels = [int(code[i : i + 2], 16) / 255 for i in (0, 2, 4)]
    return [c / 12.92 if c <= 0.04045 else ((c + 0.055) / 1.055) ** 2.4 for c in channels] + [1.0]


class Shape:
    """Faces with a color each, gathered into one object."""

    def __init__(self):
        self.points, self.faces, self.codes = [], [], []

    def add(self, points, faces, code, matrix=None):
        start = len(self.points)
        for point in points:
            self.points.append(matrix @ Vector(point) if matrix else Vector(point))
        codes = code if isinstance(code, list) else [code] * len(faces)
        for face, each in zip(faces, codes):
            self.faces.append([start + i for i in face])
            self.codes.append(each)
        return self

    def block(self, size, at=(0, 0, 0), code=CARD, turn=None, taper=1.0):
        x, y, z = (s / 2 for s in size)
        points = [(sx * x * t, sy * y * t, sz * z) for sz, t in ((-1, 1), (1, taper)) for sx, sy in ((-1, -1), (1, -1), (1, 1), (-1, 1))]
        faces = [(3, 2, 1, 0), (4, 5, 6, 7), (0, 1, 5, 4), (1, 2, 6, 5), (2, 3, 7, 6), (3, 0, 4, 7)]
        return self.add(points, faces, code, Matrix.Translation(at) @ (turn or Matrix()))

    def loft(self, rings, code, sides=8, caps=True):
        """Skins a run of rings, each (center, half width, half height), across the way they run."""
        # Round things are drawn smooth, so they get enough sides to look it.
        if sides >= 9:
            sides = max(sides, 18)
        points, faces, codes = [], [], []
        centers = [Vector(r[0]) for r in rings]
        for i, (center, wide, high) in enumerate(rings):
            way = (centers[min(i + 1, len(rings) - 1)] - centers[max(i - 1, 0)]).normalized()
            side = Vector((0, 1, 0)) if abs(way.y) < 0.9 else Vector((1, 0, 0))
            up = way.cross(side).normalized()
            side = up.cross(way).normalized()
            for s in range(sides):
                angle = math.tau * (s + 0.5) / sides
                points.append(centers[i] + side * math.cos(angle) * wide + up * math.sin(angle) * high)
        for i in range(len(rings) - 1):
            for s in range(sides):
                a, b = i * sides + s, i * sides + (s + 1) % sides
                faces.append((a, b, b + sides, a + sides))
                codes.append(code(i, s) if callable(code) else code)
        if caps:
            faces.append(tuple(reversed(range(sides))))
            codes.append(code(0, 0) if callable(code) else code)
            last = (len(rings) - 1) * sides
            faces.append(tuple(range(last, last + sides)))
            codes.append(code(len(rings) - 2, 0) if callable(code) else code)
        return self.add(points, faces, codes)

    def tube(self, start, end, radius, code, sides=8, end_radius=None):
        end_radius = radius if end_radius is None else end_radius
        return self.loft([(start, radius, radius), (end, end_radius, end_radius)], code, sides)


# What a surface is made of, which game/paint.gdshaderinc draws. It rides in the corner color's alpha.
FUR, TIMBER, METAL, CLOTH, STONE, PAPER, PLAIN = 0.1, 0.2, 0.3, 0.4, 0.5, 0.6, 1.0
MADE_OF = {
    TIMBER: "timber pad_cats pad_rats clock crate ladder rolling_pin spool chess_piece letter_blocks tea_box",
    METAL: "oil_can spray_can spray_cans pipes teapot toaster food_tin paint_can toolbox screw nut iron fork tin bottle_cap",
    CLOTH: "rag hull rope yarn slipper cement_sack",
    STONE: "bricks sponge crumbs butter cinder flower_pot plant_pot loaf baguette muffin cheese egg_cup",
    PAPER: "egg_box board_games box cereal pasta foil_box book note leaf puzzle_piece",
}
MATERIAL = {name: kind for kind, names in MADE_OF.items() for name in names.split()}
BY_CODE = {STEEL: METAL, STEEL_DARK: METAL, "c9ced6": METAL, "8b9098": METAL, WOOD: TIMBER, WOOD_DARK: TIMBER, INK: PLAIN, CARD: PAPER, CARD_DARK: PAPER, CARD_EDGE: PAPER, TAPE: PAPER, "e6dcc0": PAPER}
# Some pieces are drawn one unit long, and made at the size they're used at.
STRETCHED = {name: (5, 1) for name in ("level", "timber", "pasta", "foil_box", "remote", "dominoes")}
STRETCHED.update({name: (5, 2) for name in ("toolbox", "drill_case", "cereal", "toaster", "book", "speaker")})
STRETCHED.update({name: (2, 2) for name in ("bricks", "sponge", "toy_brick")})
# The same thing in other colors, saved as <name>_2 and on. Keep the numbers in game/scenery.gd's SKINS.
SKINS = {
    "paint_can": [{"9c8fb8": "b5653f", "b7abd1": "cf8258"}, {"9c8fb8": "5d8468", "b7abd1": "7da287"}],
    "toolbox": [{"6d7478": "8d4336", "858c90": "a3574a"}],
    "drill_case": [{"4f6b58": "3d3f42", "5f7f6c": "505357", "d3b85c": "d98a4e"}],
    "spray_can": [{"b5653f": "5d8468"}, {"b5653f": "d3b85c"}],
    "food_tin": [{"7f9a6a": "a8503f"}, {"7f9a6a": "c79a3f", "e6dcc0": "7a4a34"}],
    "cereal": [{"a2705f": "c08a3e", "c98a4a": "8d4336"}, {"a2705f": "5f7f6c"}],
    "pasta": [{"86698a": "a8503f", "6b5270": "85392c"}],
    "spice_jar": [{"a8503f": "7d8a4a"}, {"a8503f": "c79a3f"}],
    "mug": [{"d8d3c6": "4f5552", "5f8a80": "c79a3f"}, {"d8d3c6": "a8503f", "5f8a80": "e6dcc0"}],
    "book": [{"5f7f6c": "7a4438", "4c6858": "5e3229"}, {"5f7f6c": "a58b57", "4c6858": "5a4a35", "d3b85c": "e6dcc0"}],
    "toy_brick": [{"c08a3e": "a8503f", "5f8a80": "d0a640", "79a59b": "e0bb5c"}, {"c08a3e": "5f8a80", "5f8a80": "d8d3c6", "79a59b": "eae6da"}],
    "yarn": [{"a8653f": "6f7f55", "bd7b52": "8b9b6e"}],
    "spool": [{"a8503f": "6f7f55"}, {"a8503f": "d0a640"}],
    "candle": [{"e6dcc0": "8d4336"}],
}
LAST = {}


def islands(bm):
    seen, found = set(), []
    for start in bm.faces:
        if start in seen:
            continue
        seen.add(start)
        reach, island = [start], []
        while reach:
            face = reach.pop()
            island.append(face)
            for edge in face.edges:
                for other in edge.link_faces:
                    if other not in seen:
                        seen.add(other)
                        reach.append(other)
        found.append(island)
    return found


def spread(faces):
    points = [v.co for f in faces for v in f.verts]
    return [max(p[i] for p in points) - min(p[i] for p in points) for i in range(3)]


def rays(count):
    """Directions spread evenly over the half of a ball around +Z, more of them near the middle."""
    return [Vector((math.sqrt(u) * math.cos(i * 2.39996), math.sqrt(u) * math.sin(i * 2.39996), math.sqrt(1 - u))) for i, u in ((i, (i + 0.5) / count) for i in range(count))]


RAYS = rays(28)


def make(name, shape, at=(0, 0, 0), parent=None, organic=False, kind=None):
    """Turns a shape into a model: worn edges, the soft shade where things meet, and a surface."""
    if parent is None:
        LAST[name] = shape
    kind = kind or MATERIAL.get(name, PLAIN)
    wide, deep = STRETCHED.get(name, (1, 1))
    codes = sorted(set(shape.codes))
    bm = bmesh.new()
    which = bm.faces.layers.int.new("code")
    points = [bm.verts.new((p.x * wide, p.y * deep, p.z)) for p in shape.points]
    for face, code in zip(shape.faces, shape.codes):
        try:
            bm.faces.new([points[i] for i in face])[which] = codes.index(code)
        except ValueError:
            pass  # The same face twice, as in a flat bit with two sides.
    bmesh.ops.delete(bm, geom=[v for v in bm.verts if not v.link_faces], context="VERTS")
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:])
    if not organic:
        for island in islands(bm):
            thin = min(spread(island))
            if thin < 0.09:
                continue
            edges = {e for f in island for e in f.edges if len(e.link_faces) == 2 and e.calc_face_angle(0) > 0.75}
            size = max(spread(island))
            if edges:
                bmesh.ops.bevel(bm, geom=list(edges), offset=min(thin * 0.14, 0.03 + size * 0.008, 0.09), offset_type="OFFSET", segments=1, affect="EDGES", clamp_overlap=True, material=1)
    bm.normal_update()
    uv = bm.loops.layers.uv.new("UVMap")
    for island in islands(bm):
        size = spread(island)
        # The grain runs the long way.
        long = size.index(max(size))
        for face in island:
            up = max(range(3), key=lambda i: abs(face.normal[i]))
            first = long if long != up else (up + 1) % 3
            second = 3 - up - first
            for loop in face.loops:
                loop[uv].uv = (loop.vert.co[first] * 0.5, loop.vert.co[second] * 0.5)
    tree = BVHTree.FromBMesh(bm)
    low = min(v.co.z for v in bm.verts)
    grounded = parent is None and low > -0.02
    biggest = max(spread(bm.faces))
    reach = min(2.5, max(0.25, biggest * 0.4))
    paints = bm.loops.layers.float_color.new("Color")
    for face in bm.faces:
        code = codes[face[which]]
        base = color(code if organic else pastel(code))
        made_of = BY_CODE.get(code, kind) if not organic else (kind if code not in (INK, WHITE, NOSE) else PLAIN)
        middle, normal = face.calc_center_median(), face.normal
        turn = Vector((0, 0, 1)).rotation_difference(normal)
        for loop in face.loops:
            start = loop.vert.co.lerp(middle, 0.1) + normal * 0.004 * max(1.0, biggest)
            shut = 0.0
            for ray in RAYS:
                way = turn @ ray
                hit = tree.ray_cast(start, way, reach)[3]
                if grounded and way.z < -0.01:
                    fall = start.z / -way.z
                    hit = fall if hit is None else min(hit, fall)
                if hit is not None and hit < reach:
                    shut += 1.0 - 0.6 * hit / reach
            shade = 1.0 - 0.6 * shut / len(RAYS)
            if face.material_index == 1:
                shade *= 1.22  # Edges wear paler.
            loop[paints] = [min(1.0, base[0] * shade), min(1.0, base[1] * shade**1.08), min(1.0, base[2] * shade**0.8)] + [made_of]  # Shade leans to plum.
    for face in bm.faces:
        face.material_index = 0
        face.smooth = not organic
    mesh = bpy.data.meshes.new(name)
    bm.to_mesh(mesh)
    bm.free()
    if not organic:
        mesh.set_sharp_from_angle(angle=0.6)
    mesh.color_attributes.active_color = mesh.color_attributes["Color"]
    mesh.color_attributes.render_color_index = mesh.color_attributes.active_color_index
    made = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(made)
    mesh.materials.append(paint())
    made.location = at
    made.parent = parent
    return made


def paint():
    if "Paint" in bpy.data.materials:
        return bpy.data.materials["Paint"]
    made = bpy.data.materials.new("Paint")
    made.use_nodes = True
    nodes = made.node_tree.nodes
    colors = nodes.new("ShaderNodeVertexColor")
    colors.layer_name = "Color"
    made.node_tree.links.new(colors.outputs["Color"], nodes["Principled BSDF"].inputs["Base Color"])
    # Alpha says what a surface is made of; linking it is what gets it exported.
    made.node_tree.links.new(colors.outputs["Alpha"], nodes["Principled BSDF"].inputs["Alpha"])
    return made


def empty(name, at, parent):
    made = bpy.data.objects.new(name, None)
    bpy.context.collection.objects.link(made)
    made.location = at
    made.parent = parent
    return made


def save(name):
    export(name)
    for number, colors in enumerate(SKINS.get(name, []), 2):
        skin = Shape()
        skin.points, skin.faces = LAST[name].points, LAST[name].faces
        skin.codes = [colors.get(code, code) for code in LAST[name].codes]
        make(name, skin)
        export("%s_%d" % (name, number))


def export(name):
    bpy.ops.export_scene.gltf(
        filepath=os.path.join(OUT, name + ".glb"), export_format="GLB", export_yup=True,
        export_vertex_color="ACTIVE", export_all_vertex_colors=False, export_animations=False, export_materials="EXPORT",
    )
    faces = sum(len(m.polygons) for m in bpy.data.meshes if m.users)
    print("built %s, %d faces" % (name, faces))
    clear()


def clear():
    for each in list(bpy.data.objects):
        bpy.data.objects.remove(each)
    for each in list(bpy.data.meshes):
        bpy.data.meshes.remove(each)


def flesh(chains, faces, grain=0.022, soft=6):
    """Skins runs of overlapping balls, each (center, (x, y, z) radii), into one low-poly body."""
    bm = bmesh.new()
    for chain in chains:
        for (start, wide), (end, wide_end) in zip(chain, chain[1:] or chain):
            steps = max(1, int((Vector(end) - Vector(start)).length / 0.02))
            for step in range(steps + 1):
                share = step / steps
                size = Vector(wide).lerp(Vector(wide_end), share)
                bmesh.ops.create_icosphere(bm, subdivisions=2, radius=1.0, matrix=Matrix.Translation(Vector(start).lerp(Vector(end), share)) @ Matrix.Diagonal((*size, 1)))
    mesh = bpy.data.meshes.new("flesh")
    bm.to_mesh(mesh)
    bm.free()
    made = bpy.data.objects.new("flesh", mesh)
    bpy.context.collection.objects.link(made)
    skin = made.modifiers.new("skin", "REMESH")
    skin.mode, skin.voxel_size = "VOXEL", grain
    even = made.modifiers.new("even", "SMOOTH")
    even.factor, even.iterations = 0.5, soft
    bpy.context.view_layer.update()
    before = len(made.evaluated_get(bpy.context.evaluated_depsgraph_get()).data.polygons) * 2
    fewer = made.modifiers.new("fewer", "DECIMATE")
    fewer.ratio, fewer.use_symmetry, fewer.symmetry_axis = min(1.0, faces / before), True, "Y"
    bpy.context.view_layer.update()
    result = made.evaluated_get(bpy.context.evaluated_depsgraph_get()).data
    points, sides = [v.co.copy() for v in result.vertices], [tuple(p.vertices) for p in result.polygons]
    bpy.data.objects.remove(made)
    bpy.data.meshes.remove(mesh)
    return points, sides


def ball(x, y, z, wide, across=None, high=None):
    return ((x, y, z), (wide, across or wide, high or wide))


def coated(points, faces, coat, part):
    """Fur, colored face by face by what coat(part, middle, normal) says."""
    codes = []
    for face in faces:
        a, b, c = (points[i] for i in face[:3])
        codes.append(coat(part, sum((points[i] for i in face), Vector()) / len(face), (b - a).cross(c - a).normalized()))
    return Shape().add(points, faces, codes)


def on_skin(points, faces, toward, start):
    """Where a ray meets the body, and which way it faces there."""
    tree = BVHTree.FromPolygons(points, faces)
    hit, normal, _, _ = tree.ray_cast(Vector(start), Vector(toward).normalized())
    return (hit, normal) if hit else (Vector(start), -Vector(toward).normalized())


def eye(shape, points, faces, at, side, wide, iris):
    """Almond, slanted, dark round the rim, with a slit that says it has seen you."""
    hit, normal = on_skin(points, faces, (-1, -0.45 * side, -0.05), (at[0] + 1, (at[1] + 0.45) * side, at[2] + 0.05))
    across = Vector((0, 0, 1)).cross(normal).normalized()
    up = normal.cross(across)
    slant = across * side * 0.35
    for size, lift, code in ((1.4, 0.002, INK), (1.0, 0.007, iris)):
        rim = [hit + normal * lift + (across * math.cos(a) * wide + (up + slant) * math.sin(a) * wide * 0.72) * size for a in (math.tau * i / 6 for i in range(6))]
        shape.add(rim + [hit + normal * (lift + 0.006)], [(i, (i + 1) % 6, 6) for i in range(6)], code)
    slit = [hit + normal * 0.015 + across * x * wide + up * z * wide for x, z in ((-0.28, 0), (0, -0.7), (0.28, 0), (0, 0.7))]
    shape.add(slit, [(0, 1, 2, 3)], INK)


def kerchief(shape, points, faces, neck, back, code, trim):
    """The side's color, knotted at the throat and spread over the shoulders, where it's seen from above."""
    tree = BVHTree.FromPolygons(points, faces)
    rows, columns, grid = 6, 8, []
    for row in range(rows + 1):
        share = row / rows
        x = neck[0] + (back - neck[0]) * share
        core = Vector((x, 0, neck[1] - 0.16 * share))
        half = 2.2 * (1 - share) ** 0.8 + 0.02
        for column in range(columns + 1):
            angle = half * (column / columns * 2 - 1)
            way = Vector((0, math.sin(angle), math.cos(angle)))
            hit = tree.ray_cast(core + way * 0.8, -way)[0] or core + way * 0.12
            grid.append(hit + way * 0.02)
    across = columns + 1
    cloth = [(r * across + c, r * across + c + 1, (r + 1) * across + c + 1, (r + 1) * across + c) for r in range(rows) for c in range(columns)]
    codes = [trim if c in (0, columns - 1) and r else code for r in range(rows) for c in range(columns)]
    shape.add(grid, cloth, codes)
    for way in (-1, 1):
        knot = Matrix.Translation((neck[0] + 0.05, 0.03 * way, neck[1] - 0.15)) @ Matrix.Rotation(0.5 * way, 4, "X")
        shape.block((0.035, 0.05, 0.12), (0, 0, 0), code, knot, 0.6)


def add_shape(whole, part, at=(0, 0, 0)):
    start = len(whole.points)
    whole.points += [p + Vector(at) for p in part.points]
    whole.faces += [[i + start for i in f] for f in part.faces]
    whole.codes += part.codes


CAT_COATS = {
    # base, marking, pale, eyes
    "ginger": ("f4a94c", "dd7f34", "fff0d6", "8fc45a"),
    "calico": ("fff3e0", "efa04a", "fffaf0", "e9b93c"),
    "silver": ("d6d0e2", "a199b8", "f8f5fc", "8fce7a"),
    "cream": ("fce0ae", "eebd80", "fff6e4", "62bfc0"),
}


def cat_coat(name):
    base, mark, pale, _ = CAT_COATS[name]

    def coat(part, at, normal):
        if name == "calico":
            patch = noise.noise(at * 5.5 + Vector((3.1, 1.7, 0.4 if part == "body" else 7.0)))
            if part != "paw" and normal.z > -0.3 and patch > 0.08:
                return mark if noise.noise(at * 4 + Vector((9, 2, 5))) > -0.05 else "6d5a6c"
            return base
        if part == "paw":
            return pale
        if part == "body":
            if normal.z < -0.45 or (at.x > 0.3 and normal.x > 0.3):
                return pale
            if name != "cream" and (abs(at.y) < 0.035 and normal.z > 0.6 or math.sin(at.x * 30 + abs(at.y) * 9) > 0.35 and normal.z > -0.2):
                return mark
        if part == "head":
            if at.x > 0.11 and at.z < -0.005 or normal.z < -0.5:
                return pale
            if name == "cream":
                return mark if at.x > 0.1 else base
            if at.z > 0.07 and math.sin(at.y * 70) > 0.3:
                return mark
        if part in ("tail", "leg") and name != "cream" and math.sin((at.x + at.z) * 38) > 0.25:
            return mark
        if part == "tail" and name == "cream":
            return mark
        return base

    return coat


def cat(name):
    coat, iris = cat_coat(name), CAT_COATS[name][3]
    root = empty("cat", (0, 0, 0), None)
    height = 0.36
    points, faces = flesh([
        [ball(-0.37, 0, 0.51, 0.1, 0.11, 0.13), ball(-0.27, 0, 0.52, 0.15, 0.145, 0.16), ball(-0.08, 0, 0.51, 0.14, 0.14, 0.15), ball(0.12, 0, 0.5, 0.15, 0.145, 0.17), ball(0.27, 0, 0.53, 0.12, 0.125, 0.16), ball(0.39, 0, 0.65, 0.09, 0.1, 0.11)],
        [ball(-0.31, 0.09, 0.46, 0.13, 0.075, 0.16), ball(-0.27, 0.115, 0.36, 0.09, 0.05, 0.09)], [ball(-0.31, -0.09, 0.46, 0.13, 0.075, 0.16), ball(-0.27, -0.115, 0.36, 0.09, 0.05, 0.09)],
        [ball(0.22, 0.09, 0.52, 0.09, 0.06, 0.13), ball(0.24, 0.1, 0.38, 0.06, 0.05, 0.08)], [ball(0.22, -0.09, 0.52, 0.09, 0.06, 0.13), ball(0.24, -0.1, 0.38, 0.06, 0.05, 0.08)],
    ], 520)
    body = coated(points, faces, coat, "body")
    kerchief(body, points, faces, (0.38, 0.62), 0.0, CATS, CATS_DARK)
    torso = make("body", body, parent=root, organic=True, kind=FUR)

    points, faces = flesh([
        [ball(-0.04, 0, 0.02, 0.135, 0.145, 0.13), ball(0.03, 0, 0.015, 0.125, 0.14, 0.12)],
        [ball(0.06, 0.07, -0.035, 0.075, 0.07, 0.07)], [ball(0.06, -0.07, -0.035, 0.075, 0.07, 0.07)],
        [ball(0.09, 0, 0.01, 0.07, 0.05, 0.055), ball(0.165, 0, -0.03, 0.045, 0.045, 0.035)],
        [ball(0.155, 0.028, -0.055, 0.045, 0.036, 0.034)], [ball(0.155, -0.028, -0.055, 0.045, 0.036, 0.034)], [ball(0.12, 0, -0.095, 0.055, 0.045, 0.03)],
    ], 420, 0.016, 4)
    head = coated(points, faces, coat, "head")
    hit, _ = on_skin(points, faces, (-1, 0, 0), (1, 0, -0.025))
    head.add([hit + Vector(p) for p in ((0.006, -0.026, 0.014), (0.006, 0.026, 0.014), (0.012, 0, -0.018), (-0.012, 0, 0.022))], [(0, 1, 2), (1, 0, 3)], NOSE)
    base, mark, _, _ = CAT_COATS[name]
    for side in (-1, 1):
        # Cupped, open to the front.
        ear = [(-0.06, 0.045 * side, 0.125), (-0.055, 0.15 * side, 0.06), (0.015, 0.1 * side, 0.115), (-0.035, 0.145 * side, 0.265), (-0.03, 0.105 * side, 0.12)]
        head.add(ear, [(0, 1, 3), (0, 3, 4), (4, 3, 1), (2, 3, 0), (1, 3, 2)], [mark, "f5b0a8", "f5b0a8", base, base])
        eye(head, points, faces, (0.1, 0.066, 0.028), side, 0.032, iris)
        for lift in (-0.012, 0.012):
            whisker = Matrix.Translation((0.15, 0.13 * side, -0.06 + lift)) @ Matrix.Rotation(0.45 * side, 4, "Z") @ Matrix.Rotation(lift * 9 * side, 4, "X")
            head.block((0.005, 0.17, 0.005), (0, 0, 0), WHITE, whisker)
    # A cap folded from the lid of a box, with the side's color round it.
    cap = Matrix.Translation((-0.03, 0, 0.0)) @ Matrix.Rotation(0.08, 4, "Y")
    head.add([(-0.11, -0.085, 0.135), (0.1, -0.075, 0.13), (0.1, 0.075, 0.13), (-0.11, 0.085, 0.135), (-0.1, 0, 0.235), (0.07, 0, 0.225)],
             [(0, 1, 5, 4), (2, 3, 4, 5), (1, 2, 5), (3, 0, 4), (3, 2, 1, 0)], [CARD, CARD_EDGE, CARD_DARK, CARD_DARK, CARD_DARK], cap)
    head.block((0.235, 0.19, 0.03), (-0.005, 0, 0.14), CATS, cap)
    skull = make("head", head, (0.47, 0, 0.77), torso, organic=True, kind=FUR)
    empty("mouth", (0.2, 0, -0.08), skull)

    points, faces = flesh([[ball(0, 0, 0, 0.05), ball(-0.12, 0, 0.03, 0.045), ball(-0.22, 0, 0.13, 0.043), ball(-0.25, 0, 0.29, 0.042), ball(-0.2, 0, 0.42, 0.038), ball(-0.13, 0, 0.48, 0.026)]], 130)
    make("tail", coated(points, faces, coat, "tail"), (-0.43, 0, 0.56), torso, organic=True, kind=FUR)
    fore = [ball(0, 0, 0.05, 0.062, 0.05, 0.07), ball(-0.02, 0, -0.1, 0.05, 0.042, 0.05), ball(0.008, 0, -0.26, 0.034)]
    hind = [ball(0.02, 0, 0.04, 0.09, 0.055, 0.08), ball(0.055, 0, -0.08, 0.058, 0.045, 0.055), ball(-0.055, 0, -0.19, 0.035), ball(-0.02, 0, -0.29, 0.034)]
    for leg_name, x, y, bones, foot in (("leg_0", 0.24, -0.1, fore, 0.03), ("leg_1", -0.29, 0.115, hind, 0.02), ("leg_2", 0.24, 0.1, fore, 0.03), ("leg_3", -0.29, -0.115, hind, 0.02)):
        points, faces = flesh([bones, [ball(foot - 0.025, 0, -0.322, 0.042, 0.042, 0.035), ball(foot + 0.025, 0, -0.33, 0.042, 0.043, 0.028)]], 110, 0.018, 3)
        limb = coated(points, faces, lambda part, at, normal: coat("paw" if at.z < -0.23 else "leg", at, normal), "leg")
        make(leg_name, limb, (x, y, height), root, organic=True, kind=FUR)
    empty("load", (-0.12, 0, 0.7), torso)
    save("cat_" + name)


RAT_COATS = {"slate": ("625c84", "4b4569", "b9b1d0"), "umber": ("745a6c", "594353", "c6b0b8")}
SKIN = "f0ada6"


def rat_coat(name):
    base, dark, pale = RAT_COATS[name]
    return lambda part, at, normal: SKIN if part == "paw" else (pale if normal.z < -0.45 else (dark if normal.z > 0.7 and abs(at.y) < 0.09 else base))


def rat_head(coat, faces_wanted, size=1.0):
    points, faces = flesh([
        [ball(-0.06, 0, 0.02, 0.13, 0.115, 0.115), ball(0.05, 0, 0.005, 0.1, 0.092, 0.092), ball(0.16, 0, -0.035, 0.065, 0.058, 0.056), ball(0.26, 0, -0.065, 0.034, 0.034, 0.03)],
        [ball(0.05, 0.05, -0.035, 0.07, 0.055, 0.055)], [ball(0.05, -0.05, -0.035, 0.07, 0.055, 0.055)],
    ], faces_wanted, 0.018, 4)
    head = coated(points, faces, coat, "head")
    head.block((0.035, 0.04, 0.032), (0.285, 0, -0.058), NOSE)
    head.block((0.012, 0.03, 0.045), (0.235, 0, -0.115), "e3d6b4")
    for side in (-1, 1):
        hit, normal = on_skin(points, faces, (-0.45, -1 * side, -0.35), (0.09 + 0.45, 1.05 * side, 0.4))
        head.add([hit + normal * 0.004 + Vector(p) * 0.03 for p in ((1, 0, 0), (0, 0, 1), (-1, 0, 0), (0, 0, -1))] + [hit + normal * 0.024], [(0, 1, 4), (1, 2, 4), (2, 3, 4), (3, 0, 4)], INK)
        ear = Matrix.Translation((-0.06, 0.115 * side, 0.12)) @ Matrix.Rotation(-0.55 * side, 4, "X") @ Matrix.Rotation(-0.35, 4, "Y")
        rim = [(0, math.cos(a) * 0.09, math.sin(a) * 0.1 + 0.03) for a in (math.tau * i / 8 for i in range(8))]
        # Thin cups, open to the front.
        head.add([(-0.02, y, z) for _, y, z in rim] + [(0.012, y, z) for _, y, z in rim] + [(-0.008, 0, 0.03)],
                 [tuple(range(8))] + [(i, (i + 1) % 8, (i + 1) % 8 + 8, i + 8) for i in range(8)] + [(i + 8, (i + 1) % 8 + 8, 16) for i in range(8)], ["94788c"] * 9 + [SKIN] * 8, ear)
    return head


def rat_body(coat, faces_wanted):
    points, faces = flesh([
        [ball(-0.38, 0, 0.33, 0.1, 0.11, 0.1), ball(-0.25, 0, 0.37, 0.18, 0.17, 0.16), ball(-0.06, 0, 0.4, 0.18, 0.165, 0.165), ball(0.14, 0, 0.38, 0.14, 0.13, 0.14), ball(0.32, 0, 0.43, 0.1, 0.095, 0.1)],
        [ball(-0.25, 0.11, 0.3, 0.13, 0.07, 0.1)], [ball(-0.25, -0.11, 0.3, 0.13, 0.07, 0.1)], [ball(0.17, 0.085, 0.33, 0.08, 0.05, 0.1)], [ball(0.17, -0.085, 0.33, 0.08, 0.05, 0.1)],
    ], faces_wanted)
    body = coated(points, faces, coat, "body")
    kerchief(body, points, faces, (0.31, 0.43), -0.08, RAT, RAT_DARK)
    return body


def rat_tail(whole=None):
    tail = whole or Shape()
    tail.loft([((0, 0, 0), 0.04, 0.04), ((-0.2, 0.02, -0.09), 0.032, 0.032), ((-0.42, 0.05, -0.15), 0.025, 0.025), ((-0.62, 0.02, -0.13), 0.018, 0.018), ((-0.82, -0.03, -0.03), 0.007, 0.007)], lambda ring, side: SKIN if ring % 2 else "d9938f", 6)
    return tail


def rat(name):
    coat = rat_coat(name)
    root = empty("rat", (0, 0, 0), None)
    height = 0.26
    torso = make("body", rat_body(coat, 420), parent=root, organic=True, kind=FUR)
    head = rat_head(coat, 260)
    # The gang's headband, which is the side's color from above.
    head.loft([((-0.06, 0, 0.025), 0.142, 0.13), ((0.0, 0, 0.02), 0.13, 0.12)], RAT, 8)
    skull = make("head", head, (0.42, 0, 0.52), torso, organic=True, kind=FUR)
    empty("mouth", (0.25, 0, -0.09), skull)
    make("tail", rat_tail(), (-0.45, 0, 0.32), torso, organic=True, kind=FUR)
    for leg_name, x, y, thigh in (("leg_0", 0.2, -0.1, 0.05), ("leg_1", -0.25, 0.14, 0.075), ("leg_2", 0.2, 0.1, 0.05), ("leg_3", -0.25, -0.14, 0.075)):
        points, faces = flesh([[ball(0, 0, 0.03, thigh, 0.045, thigh), ball(0.02, 0, -0.1, 0.042, 0.036, 0.04), ball(-0.01, 0, -0.2, 0.026)], [ball(0, 0, -0.235, 0.032, 0.032, 0.022), ball(0.05, 0, -0.24, 0.03, 0.034, 0.018)]], 90, 0.017, 3)
        make(leg_name, coated(points, faces, lambda part, at, normal: coat("paw" if at.z < -0.17 else "leg", at, normal), "leg"), (x, y, height), root, organic=True, kind=FUR)
    empty("load", (-0.12, 0, 0.6), torso)
    save("rat_" + name)


def box():
    size, half = 0.88, 0.44
    shape = Shape().block((size, size, size), (0, 0, half), [CARD_DARK, CARD_EDGE, CARD, CARD, CARD, CARD])
    # Two flaps that don't quite meet, tape along the gap and down both ends.
    for side in (-1, 1):
        shape.block((size, half - 0.015, 0.03), (0, side * (half / 2 + 0.008), size + 0.012), CARD_EDGE)
        shape.block((0.02, 0.17, 0.26), (side * (half + 0.004), 0, size - 0.12), TAPE)
    shape.block((size + 0.03, 0.17, 0.02), (0, 0, size + 0.035), TAPE)
    for side in (-1, 1):
        # "This way up", which nobody has ever obeyed.
        for x in (-0.12, 0.12):
            y = side * (half + 0.004)
            shape.block((0.035, 0.012, 0.16), (x, y, 0.34), INK)
            shape.add([(x - 0.075, y, 0.4), (x + 0.075, y, 0.4), (x, y, 0.52), (x, y + side * 0.008, 0.44)], [(0, 1, 2), (0, 1, 3), (1, 2, 3), (2, 0, 3)], INK)
        shape.block((0.36, 0.012, 0.03), (0, side * (half + 0.004), 0.22), INK)
    make("box", shape)
    save("box")


def weapons():
    straw = Shape()
    for i in range(6):
        straw.tube((i * 0.12 - 0.08, 0, 0), (i * 0.12 + 0.04, 0, 0), 0.045, GEAR if i % 2 else WHITE, 8)
    make("pea_shooter", straw)
    save("pea_shooter")

    stapler = Shape()
    stapler.block((0.72, 0.15, 0.05), (0.24, 0, -0.09), STEEL_DARK)
    stapler.block((0.66, 0.13, 0.05), (0.24, 0, 0.0), STEEL, Matrix.Rotation(-0.06, 4, "Y"))
    stapler.block((0.7, 0.17, 0.09), (0.25, 0, 0.07), GEAR, Matrix.Rotation(-0.06, 4, "Y"), 0.85)
    stapler.block((0.1, 0.17, 0.2), (-0.08, 0, 0), INK)
    make("stapler", stapler)
    save("stapler")

    rocket = Shape().loft([
        ((-0.2, 0, 0), 0.13, 0.13), ((0.3, 0, 0), 0.13, 0.13), ((0.42, 0, 0), 0.06, 0.06), ((0.56, 0, 0), 0.06, 0.06),
    ], "8cc79a", 8)
    rocket.tube((0, 0, 0), (0.2, 0, 0), 0.135, CREAM, 8)
    rocket.loft([((0.5, 0, 0), 0.075, 0.075), ((0.72, 0, 0), 0.075, 0.075), ((0.86, 0, 0), 0.005, 0.005)], lambda ring, side: GEAR if ring else GEAR, 6)
    make("bottle_rocket", rocket)
    save("bottle_rocket")

    dryer = Shape().loft([((-0.2, 0, 0.04), 0.13, 0.13), ((-0.1, 0, 0.04), 0.18, 0.18), ((0.16, 0, 0.04), 0.17, 0.17), ((0.3, 0, 0.04), 0.1, 0.1)], "5f9a8f", 9)
    dryer.loft([((0.28, 0, 0.04), 0.1, 0.11), ((0.52, 0, 0.04), 0.17, 0.09)], INK, 8)
    dryer.loft([((-0.215, 0, 0.04), 0.1, 0.1), ((-0.2, 0, 0.04), 0.1, 0.1)], STEEL, 9)
    dryer.block((0.13, 0.11, 0.34), (-0.02, 0, -0.22), "4b7d74", Matrix.Rotation(0.2, 4, "Y"))
    dryer.block((0.05, 0.03, 0.09), (0.06, 0, -0.14), GEAR)
    make("hair_dryer", dryer)
    save("hair_dryer")

    flying = Shape().loft([((-0.2, 0, 0), 0.08, 0.08), ((0.14, 0, 0), 0.08, 0.08), ((0.3, 0, 0), 0.005, 0.005)], lambda ring, side: GEAR if ring else GEAR, 6)
    flying.tube((-0.55, 0, 0), (-0.1, 0, -0.03), 0.015, WOOD, 4)
    make("rocket", flying)
    save("rocket")


def tank(name, main, dark):
    root = empty(name, (0, 0, 0), None)
    shoe = Shape()
    # The boot of a roller skate, its toe forward.
    shoe.loft([
        ((-0.82, 0, 0.66), 0.32, 0.2), ((-0.72, 0, 0.72), 0.42, 0.28), ((-0.1, 0, 0.7), 0.42, 0.26), ((0.45, 0, 0.62), 0.42, 0.19), ((0.78, 0, 0.58), 0.34, 0.14), ((0.9, 0, 0.56), 0.18, 0.08),
    ], main, 8)
    shoe.loft([((-0.42, 0, 0.8), 0.3, 0.34), ((-0.42, 0, 1.12), 0.31, 0.36), ((-0.42, 0, 1.2), 0.35, 0.4)], lambda ring, side: WHITE if ring else main, 8)
    shoe.block((1.78, 0.62, 0.08), (0.02, 0, 0.43), INK)
    shoe.block((0.16, 0.7, 0.1), (0.86, 0, 0.42), dark)
    for i in range(4):
        shoe.block((0.05, 0.44, 0.04), (0.02 + i * 0.13, 0, 0.955 - i * 0.03), WHITE, Matrix.Rotation(0.2, 4, "Y"))
    hull = make("hull", shoe, parent=root)
    for x in (-0.55, 0.55):
        for y in (-0.36, 0.36):
            wheel = Shape().tube((0, -0.12, 0), (0, 0.12, 0), 0.22, WHITE, 10)
            wheel.tube((0, -0.13, 0), (0, 0.13, 0), 0.08, dark, 6)
            make("wheel_%d%d" % (x > 0, y > 0), wheel, (x, y, 0.22), root)
    gun = Shape().tube((-0.1, 0, 0), (0.95, 0, 0), 0.13, STEEL_DARK, 8)
    gun.tube((0.85, 0, 0), (1.05, 0, 0), 0.17, STEEL, 8)
    gun.tube((-0.16, 0, 0), (0.1, 0, 0), 0.2, dark, 8)
    make("gun", gun, (0.02, 0, 1.12), root)
    save(name)


def pallet(name, main):
    shape = Shape()
    for y in (-0.95, 0, 0.95):
        shape.block((2.2, 0.22, 0.08), (0, y, 0.04), WOOD_DARK)
    for i in range(5):
        shape.block((0.36, 2.2, 0.05), (-0.92 + i * 0.46, 0, 0.105), WOOD if i % 2 else "bd966a")
    # The side's color, painted on the corners.
    for x in (-1, 1):
        for y in (-1, 1):
            shape.block((0.44, 0.1, 0.06), (x * 0.9, y * 1.08, 0.11), main)
            shape.block((0.1, 0.44, 0.06), (x * 1.08, y * 0.9, 0.11), main)
    make(name, shape)
    save(name)


def props():
    """What stands in the arena. Each fills its footprint exactly, so what's drawn is what's solid."""
    can = Shape()
    ring = lambda i, s: "8d98a8" if i in (0, 2) else "c9ced6"
    can.loft([((0, 0, 0), 1.0, 1.0), ((0, 0, 0.12), 1.0, 1.0), ((0, 0, 1.2), 1.0, 1.0), ((0, 0, 1.32), 1.0, 1.0)], ring, 12)
    can.tube((0, 0, 1.32), (0, 0, 1.36), 0.86, "9c8fb8", 12)
    can.add([(math.cos(a) * r, math.sin(a) * r, 1.37) for r, a in ((0.0, 0), (0.6, 0.3), (0.7, 1.1), (0.4, 1.8), (0.65, 2.7), (0.5, 3.6), (0.72, 4.4), (0.45, 5.4))],
            [(0, i, i % 7 + 1) for i in range(1, 8)], "b7abd1")
    # It stands on a square of plywood, so the corners that stop a cat are there to see.
    can.block((2.0, 2.0, 0.12), (0, 0, 0.06), WOOD)
    make("paint_can", can)
    save("paint_can")

    # Lengths are drawn one unit long and stretched, so nothing with a round end can be among them.
    level = Shape().block((1, 0.96, 1.1), (0, 0, 0.55), "b9a64f")
    level.block((0.9, 1.0, 0.36), (0, 0, 0.6), "9a893c")
    level.block((0.16, 0.5, 0.06), (0, 0, 1.1), "a8e0b0")
    level.block((1.0, 1.0, 0.1), (0, 0, 0.05), INK)
    make("level", level)
    save("level")

    rng = random.Random(4)
    bricks = Shape()
    for row in range(3):
        for i in range(2):
            for j in range(2):
                shade = rng.choice(["a8786b", "b38475", "9d6d61"])
                shift = 0.25 if row % 2 else 0.0
                bricks.block((0.485, 0.485, 0.41), (-0.25 + i * 0.5, -0.25 + j * 0.5, 0.21 + row * 0.43), shade, taper=0.99)
    bricks.block((0.96, 0.96, 1.2), (0, 0, 0.6), "85807d")
    make("bricks", bricks)
    save("bricks")

    toolbox = Shape().block((1.0, 1.0, 0.95), (0, 0, 0.475), "6d7478")
    toolbox.block((1.0, 1.0, 0.3), (0, 0, 1.12), "858c90", taper=0.9)
    toolbox.block((0.98, 1.01, 0.05), (0, 0, 0.95), INK)
    toolbox.block((0.4, 0.12, 0.08), (0, 0, 1.36), INK)
    for x in (-0.3, 0.3):
        toolbox.block((0.08, 1.03, 0.22), (x, 0, 0.92), STEEL)
    make("toolbox", toolbox)
    save("toolbox")


def kitchen():
    """The kitchen's pieces, on the same footprints as the garage's."""
    tin = Shape().loft([((0, 0, 0), 1.0, 1.0), ((0, 0, 0.1), 1.0, 1.0)], STEEL, 12)
    tin.loft([((0, 0, 0.1), 0.95, 0.95), ((0, 0, 1.25), 0.95, 0.95)], "7f9a6a", 12)
    tin.loft([((0, 0, 0.5), 0.965, 0.965), ((0, 0, 0.85), 0.965, 0.965)], "e6dcc0", 12)
    tin.loft([((0, 0, 1.25), 1.0, 1.0), ((0, 0, 1.35), 1.0, 1.0)], STEEL, 12)
    tin.tube((0, 0, 1.35), (0, 0, 1.37), 0.86, "c9ced6", 12)
    # The ring pull, which nobody here has thumbs for.
    tin.block((0.5, 0.2, 0.05), (0.35, 0, 1.4), STEEL_DARK)
    tin.block((2.0, 2.0, 0.1), (0, 0, 0.05), "8c9a94")
    make("food_tin", tin)
    save("food_tin")

    pasta = Shape().block((1.0, 0.98, 1.15), (0, 0, 0.575), "86698a")
    pasta.block((0.56, 1.0, 0.5), (0, 0, 0.62), "e8cf8e")
    pasta.block((0.6, 0.6, 0.02), (0, 0, 1.155), "e8cf8e")
    pasta.block((0.07, 1.0, 1.17), (0.43, 0, 0.585), "6b5270")
    make("pasta", pasta)
    save("pasta")

    sponge = Shape().block((0.96, 0.96, 0.85), (0, 0, 0.425), "d3b85c")
    sponge.block((0.97, 0.97, 0.3), (0, 0, 1.0), "6e8f62")
    rng = random.Random(7)
    for hole in range(7):
        sponge.block((0.05, 0.97, 0.09), (rng.uniform(-0.4, 0.4), 0, rng.uniform(0.12, 0.7)), "a8913f")
        sponge.block((0.97, 0.05, 0.09), (0, rng.uniform(-0.4, 0.4), rng.uniform(0.12, 0.7)), "a8913f")
    make("sponge", sponge)
    save("sponge")

    cereal = Shape().block((1.0, 1.0, 1.2), (0, 0, 0.6), "a2705f")
    cereal.block((0.62, 1.01, 0.7), (-0.1, 0, 0.62), "e6dcc0")
    cereal.block((0.7, 0.7, 0.02), (-0.08, 0, 1.205), "e6dcc0")
    cereal.block((0.3, 0.42, 0.03), (-0.08, 0, 1.215), "c98a4a")
    cereal.block((0.03, 0.9, 0.9), (0.5, 0, 0.6), CARD)
    make("cereal", cereal)
    save("cereal")


def living_room():
    """The living room's pieces, on the same footprints again."""
    mug = Shape().block((2.0, 2.0, 0.1), (0, 0, 0.05), "6f5a4c")
    mug.block((1.8, 1.8, 0.02), (0, 0, 0.11), "8a7361")
    mug.loft([((-0.12, 0, 0.1), 0.8, 0.8), ((-0.12, 0, 0.22), 0.86, 0.86), ((-0.12, 0, 1.4), 0.86, 0.86)], "d8d3c6", 12)
    mug.loft([((-0.12, 0, 0.55), 0.875, 0.875), ((-0.12, 0, 0.85), 0.875, 0.875)], "5f8a80", 12)
    mug.loft([((-0.12, 0, 1.4), 0.74, 0.74), ((-0.12, 0, 1.41), 0.74, 0.74)], "4b372c", 12)
    for at, size in (((0.83, 0, 1.1), (0.32, 0.2, 0.16)), ((0.92, 0, 0.8), (0.16, 0.2, 0.6)), ((0.83, 0, 0.5), (0.32, 0.2, 0.16))):
        mug.block(size, at, "d8d3c6")
    make("mug", mug)
    save("mug")

    remote = Shape().block((1.0, 1.0, 0.8), (0, 0, 0.4), "4a4a4f")
    remote.block((0.98, 0.9, 0.3), (0, 0, 0.95), "5c5c62", taper=0.95)
    for i in range(3):
        for j in (-0.24, 0.0, 0.24):
            remote.block((0.09, 0.15, 0.05), (-0.1 + i * 0.18, j, 1.12), "c9c5c7")
    remote.block((0.1, 0.34, 0.05), (-0.33, 0, 1.12), "d98a4e")
    make("remote", remote)
    save("remote")

    book = Shape().block((0.97, 0.96, 0.9), (0.01, 0, 0.6), "e6dcc0")
    for z in (0.08, 1.12):
        book.block((1.0, 1.0, 0.16), (0, 0, z), "5f7f6c")
    book.block((0.05, 1.0, 1.2), (-0.475, 0, 0.6), "4c6858")
    book.block((0.5, 0.5, 0.02), (0.05, 0, 1.205), "d3b85c")
    book.block((0.4, 0.4, 0.02), (0.05, 0, 1.215), "4c6858")
    for z in (0.35, 0.6, 0.85):
        book.block((0.98, 0.97, 0.025), (0.01, 0, z), "c9bd9d")
    make("book", book)
    save("book")

    # Toy bricks, for stepping on in the dark.
    toy = Shape().block((0.98, 0.98, 0.56), (0, 0, 0.28), "c08a3e")
    toy.block((0.98, 0.98, 0.54), (0, 0, 0.85), "5f8a80")
    for x in (-0.25, 0.25):
        for y in (-0.25, 0.25):
            toy.block((0.24, 0.24, 0.12), (x, y, 1.18), "79a59b")
    make("toy_brick", toy)
    save("toy_brick")


def build(name, shape):
    make(name, shape)
    save(name)


def turned(degrees, axis="Z"):
    return Matrix.Rotation(math.radians(degrees), 4, axis)


def more_pieces():
    """A second thing for most footprints, so no arena is a row of the same object."""
    battery = Shape().block((1.96, 1.8, 1.1), (0, 0, 0.55), "3f4144")
    battery.block((2.0, 1.86, 0.2), (0, 0, 1.15), "55585c")
    battery.block((1.2, 1.84, 0.5), (0, 0, 0.55), "b9a64f")
    for y, code in ((-0.55, "a2584a"), (0.55, STEEL_DARK)):
        battery.block((0.36, 0.36, 0.08), (0.6, y, 1.28), code)
        battery.tube((0.6, y, 1.3), (0.6, y, 1.5), 0.13, STEEL, 8)
    build("battery", battery)

    timber = Shape()
    for z, y, code in ((0.2, -0.25, "837d74"), (0.2, 0.25, "8e887e"), (0.6, -0.22, "979187"), (0.6, 0.26, "7c766d"), (1.0, 0.02, "8e887e")):
        timber.block((1.0, 0.47, 0.38), (0, y, z), code)
    build("timber", timber)

    case = Shape().block((1.0, 1.0, 0.55), (0, 0, 0.3), "4f6b58", taper=1.0)
    case.block((1.0, 1.0, 0.5), (0, 0, 0.85), "5f7f6c", taper=0.95)
    case.block((0.99, 1.01, 0.05), (0, 0, 0.58), INK)
    case.block((0.34, 0.5, 0.02), (0, 0, 1.11), "d3b85c")
    for x in (-0.25, 0.25):
        case.block((0.07, 1.04, 0.2), (x, 0, 0.6), "d98a4e")
    build("drill_case", case)

    butter = Shape().block((2.0, 1.7, 0.16), (0, 0, 0.08), "d8d3c6")
    butter.block((1.7, 1.4, 0.9), (0, 0, 0.6), "e3cf86")
    butter.block((0.5, 1.4, 0.5), (0.62, 0, 1.08), "e3cf86", turned(16, "Y"))
    butter.block((1.0, 1.44, 0.94), (-0.38, 0, 0.6), "c9ced6")
    build("butter", butter)

    foil = Shape().block((1.0, 0.98, 1.0), (0, 0, 0.5), "6f8f8a")
    foil.block((1.0, 0.7, 0.02), (0, 0, 1.01), "8fa9a4")
    foil.block((0.5, 1.0, 0.4), (0.05, 0, 0.5), "e6dcc0")
    foil.block((1.0, 0.06, 0.12), (0, 0.46, 1.03), STEEL)
    build("foil_box", foil)

    toaster = Shape().block((0.96, 0.9, 0.2), (0, 0, 0.1), INK)
    toaster.block((1.0, 1.0, 1.05), (0, 0, 0.72), "b4bab8", taper=0.93)
    for y in (-0.2, 0.2):
        toaster.block((0.7, 0.13, 0.03), (0, y, 1.25), INK)
        toaster.block((0.52, 0.09, 0.3), (0, y, 1.33), "a97d4b")
    toaster.block((0.04, 0.3, 0.12), (0.5, 0, 0.8), INK)
    build("toaster", toaster)

    clock = Shape().block((1.3, 1.9, 0.14), (0, 0, 0.07), "6f5a4c")
    clock.block((0.9, 1.9, 1.3), (0, 0, 0.75), "7a6552", taper=0.96)
    clock.block((0.04, 1.4, 0.9), (0.45, 0, 0.8), "f1ead8")
    clock.block((0.05, 0.08, 0.36), (0.47, 0, 0.94), INK)
    clock.block((0.05, 0.3, 0.08), (0.47, 0.13, 0.78), INK)
    for y in (-0.5, 0.5):
        clock.tube((0, y, 1.4), (0, y, 1.58), 0.26, "d3b85c", 8, 0.14)
    clock.block((2.0, 2.0, 0.05), (0, 0, 0.025), "4c6858")
    build("clock", clock)

    dominoes = Shape()
    for i in range(3):
        dominoes.block((0.25, 0.94, 1.15), (-0.33 + i * 0.33, 0, 0.58), "f1ead8" if i != 1 else "e0d6bf")
        dominoes.block((0.26, 0.96, 0.05), (-0.33 + i * 0.33, 0, 0.58), INK)
        # Thin, because the whole piece is stretched to its length.
        dominoes.block((0.24, 0.05, 0.02), (-0.33 + i * 0.33, 0, 1.16), INK)
        for x, y in (((-0.06, -0.3), (0.06, -0.16), (0.0, 0.23)), ((-0.06, 0.32), (0.06, 0.14), (0.0, -0.23)), ((-0.06, -0.32), (0.06, -0.32), (-0.06, -0.14), (0.06, -0.14), (0.0, 0.23)))[i]:
            dominoes.block((0.026, 0.1, 0.02), (-0.33 + i * 0.33 + x, y, 1.165), INK)
    dominoes.block((1.0, 0.9, 0.7), (0, 0, 0.35), "c9bd9d")
    build("dominoes", dominoes)

    speaker = Shape().block((1.0, 1.0, 1.1), (0, 0, 0.55), "57534e")
    speaker.block((0.94, 0.9, 0.06), (0, 0, 1.12), "413e3b")
    for x, wide in ((-0.27, 0.34), (0.05, 0.22), (0.31, 0.2)):
        speaker.block((wide, 0.7, 0.05), (x, 0, 1.16), "77716a")
        speaker.block((wide * 0.5, 0.36, 0.05), (x, 0, 1.19), INK)
    build("speaker", speaker)


def turned_on_lathe(shape, at, rings, sides=16):
    """Round things standing up: rings of (height, radius, color of the band above it)."""
    for (low, wide, code), (high, wide_end, _) in zip(rings, rings[1:]):
        shape.loft([((at[0], at[1], low), wide, wide), ((at[0], at[1], high), wide_end, wide_end)], code, sides)
    return shape


def leaves(shape, at, count, long, rise, code, other, seed):
    rng = random.Random(seed)
    for i in range(count):
        turn = Matrix.Translation(at) @ Matrix.Rotation(math.tau * i / count + rng.uniform(-0.3, 0.3), 4, "Z")
        out, up = long * rng.uniform(0.75, 1.0), rise * rng.uniform(0.6, 1.1)
        shape.add([(0, 0, 0), (out * 0.5, 0.2 * long, up), (out, 0, up * 0.65), (out * 0.5, -0.2 * long, up), (out * 0.5, 0, up * 0.85)],
                  [(0, 4, 1), (1, 4, 2), (2, 4, 3), (3, 4, 0)], code if i % 2 else other, turn)
    return shape


def garage_things():
    pot = turned_on_lathe(Shape(), (0, 0), [(0, 0.95, "a5623f"), (0.12, 0.98, "b06e4a"), (0.13, 0.68, "a5623f"), (1.0, 0.9, "b06e4a"), (1.02, 0.99, "b06e4a"), (1.32, 0.99, "4a3a2c"), (1.33, 0.85, "4a3a2c")])
    leaves(pot, (0, 0, 1.3), 7, 0.7, 0.75, "6b8a4a", "587540", 3)
    build("flower_pot", pot)

    cans = Shape().block((1.96, 1.96, 0.16), (0, 0, 0.08), "5a5c5f")
    for (x, y), code in zip(((-0.48, -0.48), (0.48, -0.48), (-0.48, 0.48), (0.48, 0.48)), ("b5653f", "5d8468", "d3b85c", "8c8f92")):
        turned_on_lathe(cans, (x, y), [(0.16, 0.43, STEEL), (0.24, 0.43, code), (1.25, 0.43, STEEL), (1.42, 0.24, WHITE), (1.7, 0.2, WHITE)], 12)
    build("spray_cans", cans)

    rope = Shape()
    for turn in range(5):
        wide = 0.97 - 0.05 * (turn % 2) - 0.03 * turn
        ring = [(math.cos(math.tau * i / 18) * (wide - 0.14), math.sin(math.tau * i / 18) * (wide - 0.14), 0.14 + turn * 0.25) for i in range(18)]
        for i in range(18):
            rope.tube(ring[i], ring[(i + 1) % 18], 0.145, "b59f74" if (i + turn) % 2 else "a58f66", 6)
    rope.tube((0.6, 0, 1.24), (-0.5, -0.5, 1.3), 0.13, "b59f74", 6)
    build("rope", rope)

    oil = Shape().block((1.9, 1.3, 1.25), (0, 0, 0.63), "4f6b4f", taper=0.96).block((1.98, 1.72, 0.12), (0, 0, 0.06), INK)
    oil.block((1.2, 1.33, 0.6), (-0.15, 0, 0.65), "dccb8a").block((0.35, 1.35, 0.35), (-0.15, 0, 0.65), INK, turned(45, "Y"))
    turned_on_lathe(oil, (0.62, 0), [(1.24, 0.24, STEEL), (1.4, 0.2, GEAR), (1.6, 0.2, GEAR)], 10)
    oil.block((0.85, 0.16, 0.12), (-0.35, 0, 1.55), INK).block((0.12, 0.16, 0.3), (-0.72, 0, 1.38), INK).block((0.12, 0.16, 0.3), (0.02, 0, 1.38), INK)
    build("oil_can", oil)

    cinder = Shape()
    for z in (0.0, 0.68):
        for y in (-0.88, 0.0, 0.88):
            cinder.block((1.94, 0.2, 0.64), (0, y, z + 0.33), "97978f" if z else "8a8a84")
        for x in (-0.87, 0.0, 0.87):
            cinder.block((0.2, 1.94, 0.62), (x, 0, z + 0.33), "97978f" if z else "8a8a84")
    cinder.block((1.8, 1.8, 0.9), (0, 0, 0.46), "4b4b48")
    build("cinder", cinder)

    crate = Shape().block((1.7, 1.7, 0.9), (0, 0, 0.5), "2f2a25")
    for side in (-1, 1):
        for i in range(3):
            crate.block((1.96, 0.1, 0.34), (0, 0.93 * side, 0.2 + i * 0.42), "9c8260" if i % 2 else "8a7050")
            crate.block((0.1, 1.8, 0.34), (0.93 * side, 0, 0.2 + i * 0.42), "8a7050" if i % 2 else "9c8260")
    # Full of what every garage is full of.
    crate.tube((-0.6, -0.5, 0.95), (0.5, 0.4, 1.35), 0.2, STEEL_DARK, 9).block((0.7, 0.5, 0.5), (0.35, -0.4, 1.1), "5d8468", turned(25)).block((0.5, 0.6, 0.45), (-0.4, 0.4, 1.1), "a5623f", turned(-15))
    build("crate", crate)

    pipes = Shape()
    for y, z in ((-0.25, 0.27), (0.25, 0.27), (0.0, 0.7), (0.0, 1.08)):
        wide = 0.25 if z < 1 else 0.17
        pipes.tube((-2.48, y, z), (2.48, y, z), wide, "c9c5b8" if z < 0.6 else "a3745a", 10)
        for end in (-2.49, 2.49):
            pipes.tube((end - 0.005, y, z), (end + 0.005, y, z), wide * 0.75, INK, 10)
    for x in (-1.5, 1.5):
        pipes.block((0.14, 1.0, 0.1), (x, 0, 0.05), INK).block((0.12, 0.07, 0.6), (x, 0.32, 0.7), INK, turned(28, "X")).block((0.12, 0.07, 0.6), (x, -0.32, 0.7), INK, turned(-28, "X"))
    build("pipes", pipes)

    ladder = Shape()
    for z in (0.16, 1.18):
        for y in (-0.36, 0.36):
            ladder.block((4.96, 0.24, 0.28), (0, y, z), "b39a6b" if y > 0 else "a38a5d")
    for i in range(7):
        for y in (-0.36, 0.36):
            ladder.block((0.2, 0.16, 0.8), (-2.1 + i * 0.7, y, 0.67), "9c8260")
    build("ladder", ladder)

    sack = Shape().block((4.8, 1.9, 0.62), (0, 0, 0.32), "a8a294", taper=0.95).block((4.6, 1.8, 0.6), (0.1, 0, 0.93), "b5afa1", turned(2), taper=0.93)
    sack.block((2.4, 1.5, 0.03), (0.1, 0, 1.235), "5d8468", turned(2)).block((1.7, 0.5, 0.03), (0.1, 0, 1.25), "e6e1d2", turned(2))
    for end in (-1, 1):
        sack.block((0.12, 1.7, 0.7), (2.42 * end, 0, 0.55), "8f897b")
    build("cement_sack", sack)

    can = turned_on_lathe(Shape(), (0, 0), [(0, 0.46, STEEL), (0.08, 0.46, "b5653f"), (1.1, 0.46, STEEL), (1.26, 0.26, WHITE), (1.55, 0.22, WHITE)], 14)
    build("spray_can", can)
    jar = turned_on_lathe(Shape(), (0, 0), [(0, 0.45, "9aa39a"), (0.55, 0.47, "bcc4ba"), (1.0, 0.45, "4f5254"), (1.02, 0.48, "4f5254"), (1.22, 0.48, "4f5254")], 14)
    for i in range(7):
        jar.block((0.09, 0.09, 0.3), (math.cos(i * 0.9) * 0.4, math.sin(i * 0.9) * 0.4, 0.18 + 0.08 * (i % 3)), STEEL_DARK)
    build("screw_jar", jar)


def kitchen_things():
    apple = turned_on_lathe(Shape(), (0, 0), [(0, 0.95, "e6e1d2"), (0.12, 0.98, "e6e1d2"), (0.14, 0.4, "a8503f"), (0.4, 0.8, "a8503f"), (0.85, 0.9, "b25a45"), (1.25, 0.72, "c08a4a"), (1.42, 0.35, "7d5a34"), (1.36, 0.05, "7d5a34")], 18)
    apple.tube((0, 0, 1.3), (0.12, 0.05, 1.75), 0.05, "4a3a2c", 6)
    leaves(apple, (0.1, 0.05, 1.6), 1, 0.55, 0.15, "6b8a4a", "6b8a4a", 1)
    build("apple", apple)

    pot = turned_on_lathe(Shape(), (-0.1, 0), [(0, 0.55, "5b7a6d"), (0.3, 0.82, "668878"), (0.8, 0.84, "668878"), (1.15, 0.55, "4d695d"), (1.25, 0.5, "5b7a6d"), (1.4, 0.15, "c79a3f"), (1.58, 0.15, "c79a3f")], 18)
    pot.tube((0.55, 0, 0.55), (0.98, 0, 1.15), 0.17, "668878", 8, 0.1)
    for a, b in (((-0.8, 0, 1.0), (-0.98, 0, 0.8)), ((-0.98, 0, 0.8), (-0.95, 0, 0.45)), ((-0.95, 0, 0.45), (-0.78, 0, 0.35))):
        pot.tube(a, b, 0.09, "4d695d", 6)
    pot.block((1.98, 1.98, 0.08), (0, 0, 0.04), "b9a98a")
    build("teapot", pot)

    muffin = turned_on_lathe(Shape(), (0, 0), [(0, 0.72, "cdb98f"), (0.72, 0.93, "8f6238"), (0.8, 0.99, "9c6d40"), (1.1, 0.9, "a87848"), (1.4, 0.5, "a87848"), (1.5, 0.1, "a87848")], 18)
    for i in range(16):
        muffin.block((0.06, 0.05, 0.72), (math.cos(math.tau * i / 16) * 0.86, math.sin(math.tau * i / 16) * 0.86, 0.36), "b9a479", turned(360 * i / 16) @ turned(16, "Y"))
    rng = random.Random(5)
    for i in range(9):
        a, d = rng.uniform(0, math.tau), rng.uniform(0.1, 0.7)
        muffin.block((0.17, 0.17, 0.14), (math.cos(a) * d, math.sin(a) * d, 1.46 - d * d * 0.55), "3d2a20", turned(40 * i))
    build("muffin", muffin)

    cheese = Shape().add([(-0.98, -0.95, 0), (0.98, -0.95, 0), (0.98, 0.95, 0), (-0.98, 0.95, 0), (-0.98, -0.95, 1.35), (0.98, -0.95, 1.1), (0.98, 0.95, 1.1), (-0.98, 0.95, 1.35)],
                         [(3, 2, 1, 0), (4, 5, 6, 7), (0, 1, 5, 4), (1, 2, 6, 5), (2, 3, 7, 6), (3, 0, 4, 7)], ["d9b455", "a8503f", "d9b455", "d9b455", "d9b455", "d9b455"])
    for x, z, y in ((-0.5, 0.4, -0.95), (0.2, 0.7, -0.95), (0.6, 0.3, -0.95), (-0.2, 0.35, 0.95), (0.5, 0.75, 0.95)):
        cheese.tube((x, y - 0.012, z), (x, y + 0.012, z), 0.16, "a8842f", 10)
    build("cheese", cheese)

    tea = Shape().block((1.92, 1.92, 0.95), (0, 0, 0.48), "6f5338").block((1.98, 1.98, 0.3), (0, 0, 1.1), "7d6044").block((0.3, 0.06, 0.3), (0, -1.0, 0.98), "c79a3f")
    tea.block((1.1, 1.1, 0.02), (0, 0, 1.26), "d8cba8").block((0.7, 0.7, 0.02), (0, 0, 1.275), "6b8a4a", turned(45))
    build("tea_box", tea)

    jar = turned_on_lathe(Shape(), (0, 0), [(0, 0.92, "b98b3a"), (0.75, 0.96, "d3b877"), (0.95, 0.96, "c9cdbf"), (1.1, 0.8, "8a7050"), (1.12, 0.88, "8a7050"), (1.4, 0.88, "8a7050")], 18)
    jar.block((0.9, 0.05, 0.5), (0, -0.96, 0.5), "f1ead8").block((1.94, 1.94, 0.05), (0, 0, 0.025), "a8553f")
    build("honey_jar", jar)

    loaf = Shape()
    for i in range(9):
        thick, crust = 0.5, "9c6a38" if i in (0, 8) else "b07c46"
        at = -2.2 + i * 0.55
        loaf.block((thick, 1.7, 0.95), (at, 0, 0.48), crust, turned((i % 3 - 1) * 2)).block((thick, 1.9, 0.5), (at, 0, 1.08), crust, turned((i % 3 - 1) * 2), taper=0.72)
        loaf.block((thick + 0.04, 1.5, 0.95), (at, 0, 0.62), "e3cfa0", turned((i % 3 - 1) * 2))
    build("loaf", loaf)

    eggs = Shape().block((4.96, 1.96, 0.5), (0, 0, 0.25), "8f8d80")
    for i in range(6):
        for y in (-0.47, 0.47):
            if (i, y) == (4, 0.47):
                continue
            turned_on_lathe(eggs, (-2.03 + i * 0.81, y), [(0.45, 0.33, "d9b48c" if (i + (y > 0)) % 3 else "e8dcc4"), (0.75, 0.34, "d9b48c" if (i + (y > 0)) % 3 else "e8dcc4"), (1.05, 0.22, "d9b48c" if (i + (y > 0)) % 3 else "e8dcc4"), (1.18, 0.05, INK)], 9)
    eggs.block((4.96, 0.12, 1.1), (0, 0.98, 0.75), "9b998b", turned(-6, "X"))
    build("egg_box", eggs)

    stick = Shape().loft([((-2.48, 0, 0.35), 0.15, 0.12), ((-2.2, 0, 0.45), 0.4, 0.38), ((-1, 0, 0.55), 0.49, 0.52), ((1, 0, 0.55), 0.49, 0.52), ((2.2, 0, 0.45), 0.4, 0.38), ((2.48, 0, 0.35), 0.15, 0.12)], "b98347", 12)
    for i in range(6):
        stick.block((0.14, 0.7, 0.08), (-1.75 + i * 0.7, 0, 1.03 if 0 < i < 5 else 0.98), "e3cfa0", turned(35))
    build("baguette", stick)

    pin = Shape().tube((-1.75, 0, 0.55), (1.75, 0, 0.55), 0.49, "b39468", 14)
    for way in (-1, 1):
        pin.tube((1.75 * way, 0, 0.55), (2.45 * way, 0, 0.55), 0.17, "8d4336", 10, 0.24)
    build("rolling_pin", pin)

    mill = turned_on_lathe(Shape(), (0, 0), [(0, 0.46, "6a4a30"), (0.25, 0.32, "6a4a30"), (0.75, 0.3, "7d5a3c"), (1.0, 0.42, "7d5a3c"), (1.35, 0.4, STEEL), (1.45, 0.14, STEEL), (1.6, 0.1, STEEL)], 14)
    build("pepper_mill", mill)
    spice = turned_on_lathe(Shape(), (0, 0), [(0, 0.45, "a8503f"), (0.8, 0.45, "c9cdbf"), (0.95, 0.4, "3f4142"), (0.97, 0.46, "3f4142"), (1.25, 0.46, "3f4142")], 14)
    spice.block((0.5, 0.04, 0.4), (0, -0.45, 0.42), "f1ead8")
    build("spice_jar", spice)
    cup = turned_on_lathe(Shape(), (0, 0), [(0, 0.46, "8fa39c"), (0.1, 0.2, "8fa39c"), (0.35, 0.4, "a3b5ae"), (0.7, 0.44, "e0c49c"), (0.95, 0.36, "e0c49c"), (1.18, 0.16, "e0c49c"), (1.22, 0.03, "e0c49c")], 14)
    build("egg_cup", cup)


def living_room_things():
    wool = Shape().block((1.98, 1.98, 0.06), (0, 0, 0.03), "7d6044")
    turned_on_lathe(wool, (0, 0), [(0.06, 0.3, "a8653f"), (0.3, 0.75, "a8653f"), (0.85, 0.96, "a8653f"), (1.35, 0.75, "a8653f"), (1.65, 0.3, "a8653f"), (1.7, 0.05, "a8653f")], 14)
    for i in range(12):
        tilt = turned(47 * i) @ turned(35 + 13 * (i % 4), "X")
        ring = [Matrix.Translation((0, 0, 0.88)) @ tilt @ Vector((math.cos(math.tau * k / 14) * 0.9, math.sin(math.tau * k / 14) * 0.9, 0.12 * (i % 3 - 1))) for k in range(14)]
        for k in range(14):
            wool.tube(ring[k], ring[(k + 1) % 14], 0.05, "bd7b52", 4)
    build("yarn", wool)

    plant = turned_on_lathe(Shape(), (0, 0), [(0, 0.95, "d8d3c6"), (0.1, 0.95, "d8d3c6"), (0.12, 0.62, "6d7f78"), (0.95, 0.88, "7d8f88"), (1.0, 0.92, "7d8f88"), (1.15, 0.92, "4a3a2c"), (1.16, 0.8, "4a3a2c")], 16)
    leaves(plant, (0, 0, 1.1), 9, 0.95, 0.9, "5f7f4a", "76945a", 8)
    leaves(plant, (0, 0, 1.15), 5, 0.5, 1.2, "76945a", "8aa86a", 2)
    build("plant_pot", plant)

    candle = turned_on_lathe(Shape(), (0, 0), [(0, 0.97, "c79a3f"), (0.14, 0.97, "c79a3f"), (0.15, 0.72, "e6dcc0"), (1.3, 0.7, "e6dcc0"), (1.42, 0.6, "f4ecd4"), (1.36, 0.5, "f4ecd4"), (1.37, 0.05, "f4ecd4")], 16)
    candle.tube((0, 0, 1.35), (0.03, 0, 1.6), 0.035, INK, 5)
    for a, z in ((0.4, 0.75), (2.1, 0.9), (4.0, 0.65), (5.2, 0.85)):
        candle.block((0.2, 0.2, 1.3 - z), (math.cos(a) * 0.68, math.sin(a) * 0.68, (z + 1.3) / 2), "f4ecd4")
    build("candle", candle)

    cube = Shape().block((1.84, 1.84, 1.84), (0, 0, 0.93), INK)
    rng = random.Random(11)
    codes = ["d0a640", "a8503f", "5d8468", "e6e1d2", "c9783c"]
    for i in range(3):
        for j in range(3):
            u, v = (i - 1) * 0.61, (j - 1) * 0.61
            cube.block((0.54, 0.54, 0.05), (u, v, 1.86), rng.choice(codes))
            for side in (-1, 1):
                cube.block((0.54, 0.05, 0.54), (u, 0.93 * side, 0.93 + v), rng.choice(codes)).block((0.05, 0.54, 0.54), (0.93 * side, u, 0.93 + v), rng.choice(codes))
    build("puzzle_cube", cube)

    row = Shape()
    for x, y, z, turn, code in ((-0.48, -0.48, 0.47, 3, "c08a3e"), (0.48, -0.48, 0.47, -4, "5f8a80"), (-0.48, 0.48, 0.47, -3, "a8503f"), (0.48, 0.48, 0.47, 5, "d8d3c6"), (-0.1, 0.05, 1.41, 24, "7f9a6a")):
        row.block((0.92, 0.92, 0.92), (x, y, z), code, turned(turn))
        for side in (0, 90, 180, 270):
            row.block((0.55, 0.03, 0.55), (0, 0, 0), "f1ead8", Matrix.Translation((x, y, z)) @ turned(turn + side) @ Matrix.Translation((0, 0.465, 0)))
        row.block((0.55, 0.55, 0.03), (x, y, z + 0.465), "f1ead8", turned(turn))
    build("letter_blocks", row)

    camera = Shape().block((1.96, 1.2, 1.15), (0, 0.3, 0.58), "4b4b4d").block((1.98, 1.22, 0.3), (0, 0.3, 1.2), "a7a59c").block((0.7, 0.7, 0.24), (0, 0.3, 1.45), "a7a59c", taper=0.8)
    for y, wide, code in ((-0.25, 0.52, INK), (-0.6, 0.46, "a7a59c"), (-0.85, 0.42, INK)):
        camera.tube((0, y + 0.18, 0.62), (0, y - 0.12, 0.62), wide, code, 14)
    camera.tube((0, -0.94, 0.62), (0, -0.98, 0.62), 0.32, "5d6e68", 14).tube((0.7, 0.3, 1.35), (0.7, 0.3, 1.5), 0.17, GEAR, 9)
    build("camera", camera)

    games = Shape()
    for i, (code, top) in enumerate((("8d4336", "c79a3f"), ("5d7a5f", "e6dcc0"), ("c79a3f", "7a4438"), ("5a4a5c", "d8cba8"))):
        z = 0.17 + i * 0.35
        turn = turned((i * 53) % 7 - 3)
        games.block((4.8 - 0.25 * i, 1.86 - 0.05 * i, 0.33), (0.08 * (i % 2), 0, z), code, turn).block((3.0 - 0.3 * i, 1.0, 0.02), (0.08 * (i % 2), 0, z + 0.17), top, turn)
        games.block((3.0 - 0.3 * i, 1.88 - 0.05 * i, 0.16), (0.08 * (i % 2), 0, z), top, turn)
    build("board_games", games)

    slipper = Shape().block((4.7, 1.6, 0.26), (0, 0, 0.13), "4a3a2c").loft([((-2.35, 0, 0.13), 0.7, 0.13), ((-1.6, 0, 0.13), 0.93, 0.13), ((1.6, 0, 0.13), 0.95, 0.13), ((2.45, 0, 0.13), 0.6, 0.13)], "4a3a2c", 10)
    slipper.block((3.2, 1.4, 0.12), (-0.7, 0, 0.32), "d8cba8")
    slipper.loft([((-0.2, 0, 0.45), 0.98, 0.95), ((0.8, 0, 0.45), 0.98, 0.85), ((1.7, 0, 0.35), 0.9, 0.6), ((2.4, 0, 0.25), 0.5, 0.3)], "7a6a4c", 12)
    slipper.loft([((-0.32, 0, 0.45), 1.0, 1.0), ((-0.1, 0, 0.45), 1.0, 1.0)], "e0d6bf", 12).loft([((-0.36, 0, 0.45), 0.8, 0.78), ((-0.33, 0, 0.45), 0.8, 0.78)], INK, 12)
    # The half of it that's under the floor isn't there.
    slipper.points = [Vector((p.x, p.y, max(0.0, p.z))) for p in slipper.points]
    build("slipper", slipper)

    pencils = Shape()
    for y, z, code, shift in ((-0.25, 0.25, "c9a03c", 0.0), (0.25, 0.25, "8d4336", 0.15), (0.0, 0.67, "5d8468", -0.1), (0.0, 1.08, "d08a45", 0.1)):
        wide = 0.245
        pencils.tube((-2.1 + shift, y, z), (1.75 + shift, y, z), wide, code, 6).tube((1.75 + shift, y, z), (2.25 + shift, y, z), wide, "d9c39b", 6, 0.07).tube((2.22 + shift, y, z), (2.35 + shift, y, z), 0.08, INK, 6, 0.01)
        pencils.tube((-2.25 + shift, y, z), (-2.1 + shift, y, z), wide, STEEL, 6)
    for x in (-1.2, 1.1):
        pencils.block((0.18, 1.0, 1.3), (x, 0, 0.66), "7d6a55", taper=0.5)
    build("pencils", pencils)

    tapes = Shape()
    for i, (code, lean) in enumerate((("3f4142", 0), ("4a4a4d", 2), ("5a4a35", -2), ("3f4142", 0), ("4a4a4d", 3), ("35383a", -3), ("4a4a4d", 0))):
        x = -2.13 + i * 0.71
        tapes.block((0.6, 0.94, 1.3), (x, 0, 0.67), code, turned(lean, "Y")).block((0.4, 0.96, 0.9), (x, 0, 0.7), ("e6dcc0", "d0a640", "c9783c", "a3b09e")[i % 4], turned(lean, "Y")).block((0.4, 0.6, 0.02), (x, 0, 1.33), ("e6dcc0", "d0a640", "c9783c", "a3b09e")[i % 4])
    tapes.block((4.9, 0.9, 0.1), (0, 0, 0.05), "4a3a2c")
    build("tapes", tapes)

    piece = turned_on_lathe(Shape(), (0, 0), [(0, 0.46, "d9c7a0"), (0.18, 0.44, "d9c7a0"), (0.3, 0.24, "d9c7a0"), (0.9, 0.18, "d9c7a0"), (0.95, 0.32, "d9c7a0"), (1.05, 0.3, "d9c7a0"), (1.12, 0.26, "d9c7a0"), (1.35, 0.27, "d9c7a0"), (1.55, 0.1, "d9c7a0")], 14)
    build("chess_piece", piece)
    spool = turned_on_lathe(Shape(), (0, 0), [(0, 0.47, "a58560"), (0.16, 0.45, "a58560"), (0.17, 0.38, "a8503f"), (0.95, 0.38, "a8503f"), (0.96, 0.45, "a58560"), (1.12, 0.47, "a58560")], 14)
    spool.tube((0, 0, 1.12), (0, 0, 1.125), 0.13, INK, 8)
    build("spool", spool)
    die = Shape().block((0.92, 0.92, 0.92), (0, 0, 0.46), "ece6d8")
    for x, y in ((-0.22, -0.22), (0.22, 0.22), (0, 0), (-0.22, 0.22), (0.22, -0.22)):
        die.tube((x, y, 0.92), (x, y, 0.93), 0.08, INK, 8)
    for x in (-0.2, 0.2):
        for side in (-1, 1):
            die.tube((x, 0.46 * side, 0.46 + x), (x, 0.47 * side, 0.46 + x), 0.08, INK, 8).tube((0.46 * side, x, 0.46), (0.47 * side, x, 0.46), 0.08, INK, 8)
    build("die", die)
    bottle = turned_on_lathe(Shape(), (0, 0), [(0, 0.45, "5a7352"), (0.75, 0.46, "5a7352"), (1.0, 0.18, "5a7352"), (1.3, 0.16, "a58560"), (1.5, 0.17, "a58560")], 14)
    bottle.block((0.55, 0.04, 0.4), (0, -0.45, 0.4), "e6dcc0")
    build("bottle", bottle)


def clutter():
    """Small things on the floor. Nobody bumps into them, so none is taller than a paw."""
    screw = Shape().tube((-0.3, 0, 0.07), (0.28, 0, 0.05), 0.05, STEEL, 6, 0.02)
    screw.tube((-0.38, 0, 0.09), (-0.3, 0, 0.09), 0.11, STEEL_DARK, 6)
    build("screw", screw)
    nut = Shape().loft([((0, 0, 0), 0.24, 0.24), ((0, 0, 0.12), 0.24, 0.24)], STEEL_DARK, 6)
    nut.loft([((0, 0, 0.12), 0.12, 0.12), ((0, 0, 0.125), 0.12, 0.12)], INK, 6)
    build("nut", nut)
    leaf = Shape().add([(-0.5, 0, 0.02), (-0.1, 0.24, 0.05), (0.25, 0.2, 0.03), (0.5, 0, 0.03), (0.25, -0.2, 0.03), (-0.1, -0.24, 0.05), (0, 0, 0.02)],
                       [(6, i, (i + 1) % 6) for i in range(6)], ["7d7056", "867a5e", "7d7056", "6c614b", "746850", "6c614b"])
    build("leaf", leaf)
    rag = Shape().block((1.7, 1.2, 0.05), (0, 0, 0.03), "6c6d5c", turned(8))
    rag.block((1.0, 0.8, 0.09), (0.3, 0.2, 0.06), "7b7c69", turned(-20), taper=0.8)
    build("rag", rag)
    rng = random.Random(12)
    crumbs = Shape()
    for i in range(11):
        size = rng.uniform(0.07, 0.2)
        crumbs.block((size, size * 0.8, size * 0.7), (rng.gauss(0, 0.45), rng.gauss(0, 0.4), size * 0.3), rng.choice(["b08d55", "c7a56b", "937243"]), turned(rng.uniform(0, 90)), taper=0.7)
    build("crumbs", crumbs)
    cap = Shape().loft([((0, 0, 0), 0.32, 0.32), ((0, 0, 0.12), 0.27, 0.27)], "a2584a", 10)
    cap.loft([((0, 0, 0.12), 0.2, 0.2), ((0, 0, 0.125), 0.2, 0.2)], "e6dcc0", 10)
    build("bottle_cap", cap)
    note = Shape().block((0.9, 0.9, 0.02), (0, 0, 0.012), "cfc9ad")
    for y in (-0.22, 0.0, 0.22):
        note.block((0.55, 0.04, 0.01), (-0.05, y, 0.026), "8b8672")
    note.block((0.9, 0.2, 0.05), (0, 0.38, 0.04), "d8d2b8", turned(-14, "X"))
    build("note", note)
    crayon = Shape().tube((-0.4, 0, 0.09), (0.3, 0, 0.09), 0.09, "c08a3e", 7)
    crayon.tube((0.3, 0, 0.09), (0.48, 0, 0.09), 0.08, "a8742e", 7, 0.03)
    crayon.tube((-0.25, 0, 0.09), (0.12, 0, 0.09), 0.095, "e6dcc0", 7)
    build("crayon", crayon)
    coin = Shape().loft([((0, 0, 0), 0.26, 0.26), ((0, 0, 0.05), 0.26, 0.26)], "6e7a70", 12)
    coin.loft([((0, 0, 0.05), 0.18, 0.18), ((0, 0, 0.055), 0.18, 0.18)], "7f8b81", 12)
    for x, y in ((-0.06, 0), (0.06, 0)):
        coin.block((0.05, 0.05, 0.01), (x, y, 0.057), INK)
    build("button", coin)
    puzzle = Shape().block((0.5, 0.5, 0.05), (0, 0, 0.03), "7f9a6a")
    puzzle.block((0.18, 0.16, 0.05), (0.32, 0, 0.03), "7f9a6a")
    puzzle.block((0.16, 0.18, 0.05), (0, 0.32, 0.03), "8fae74")
    build("puzzle_piece", puzzle)


def horde():
    """The many in an Endless wave: one object each, so a whole wave is drawn at once. The legs are
    whatever is under 0.2, and swing in the game's shader."""
    RAT_COATS.update({"runner": ("665f8a", "4e476d", "b9b1d0"), "thief": ("856a78", "664f5e", "cdb8be"), "bruiser": ("514a70", "3e3858", "9d95b8")})
    for name, wide in (("runner", 1.0), ("thief", 0.88), ("bruiser", 1.25)):
        coat = rat_coat(name)
        shape = rat_body(coat, 150)
        add_shape(shape, rat_head(coat, 90), (0.42, 0, 0.49))
        tail = rat_tail()
        add_shape(shape, tail, (-0.45, 0, 0.32))
        for side in (-1, 1):
            for x in (-0.24, 0.2):
                shape.loft([((x, 0.115 * side, 0.24), 0.045, 0.05), ((x, 0.12 * side, 0.02), 0.024, 0.026)], SKIN, 5)
                shape.block((0.11, 0.06, 0.03), (x + 0.03, 0.12 * side, 0.015), SKIN)
        if name == "thief":
            shape.loft([((-0.26, 0, 0.55), 0.12, 0.05), ((-0.2, 0, 0.67), 0.16, 0.15), ((-0.08, 0, 0.72), 0.05, 0.05)], TAPE, 7)
        if name == "bruiser":
            # A tin worn as armor.
            shape.loft([((-0.36, 0, 0.4), 0.27, 0.23), ((0.08, 0, 0.42), 0.26, 0.22)], STEEL, 12)
            shape.loft([((-0.27, 0, 0.405), 0.277, 0.237), ((-0.04, 0, 0.415), 0.272, 0.232)], RAT, 12)
        shape.points = [Vector((p.x, p.y * wide, p.z)) for p in shape.points]
        make(name, shape, organic=True, kind=FUR)
        save(name)

    crown = Shape()
    # A bottle cap, which is a crown if everybody agrees that it is.
    around = 14
    low = [(math.cos(math.tau * i / around) * (0.26 if i % 2 else 0.22), math.sin(math.tau * i / around) * (0.26 if i % 2 else 0.22), 0) for i in range(around)]
    high = [(math.cos(math.tau * i / around) * 0.2, math.sin(math.tau * i / around) * 0.2, 0.12) for i in range(around)]
    crown.add(low + high, [(i, (i + 1) % around, (i + 1) % around + around, i + around) for i in range(around)] + [tuple(range(around, around * 2))], ["d9b54a"] * around + [GEAR])
    make("crown", crown)
    save("crown")

    # What the bosses carry says what they'll do. Both sit with their middle on the back.
    iron = Shape().loft([((-0.42, 0, 0.05), 0.3, 0.05), ((0.05, 0, 0.05), 0.3, 0.05), ((0.45, 0, 0.05), 0.04, 0.05)], STEEL, 8)
    iron.loft([((-0.4, 0, 0.17), 0.27, 0.12), ((0.05, 0, 0.17), 0.25, 0.1), ((0.4, 0, 0.12), 0.03, 0.04)], "c4b04f", 8)
    for x in (-0.3, 0.12):
        iron.block((0.07, 0.09, 0.24), (x, 0, 0.36), INK)
    iron.block((0.56, 0.12, 0.09), (-0.08, 0, 0.5), INK)
    make("iron", iron)
    save("iron")

    fork = Shape().loft([((-0.8, 0, 0.05), 0.07, 0.03), ((-0.3, 0, 0.06), 0.045, 0.03), ((0.35, 0, 0.08), 0.035, 0.03)], STEEL, 6)
    fork.block((0.16, 0.3, 0.05), (0.42, 0, 0.09), STEEL)
    for y in (-0.12, -0.04, 0.04, 0.12):
        fork.block((0.42, 0.04, 0.045), (0.68, y, 0.1), WHITE)
    fork.block((0.09, 0.2, 0.14), (-0.1, 0, 0.05), GEAR)
    make("fork", fork)
    save("fork")

    dispenser = empty("turret", (0, 0, 0), None)
    make("tin", Shape().loft([((0, 0, 0), 0.32, 0.32), ((0, 0, 0.4), 0.32, 0.32)], STEEL, 10).loft([((0, 0, 0.08), 0.33, 0.33), ((0, 0, 0.32), 0.33, 0.33)], CATS, 10), parent=dispenser)
    top = Shape().block((0.75, 0.26, 0.1), (0.05, 0, 0.05), CATS_DARK)
    top.block((0.16, 0.26, 0.2), (0.38, 0, 0.18), CATS_DARK)
    top.block((0.03, 0.28, 0.06), (0.47, 0, 0.3), STEEL)
    top.tube((-0.08, -0.1, 0.3), (-0.08, 0.1, 0.3), 0.24, TAPE, 12)
    top.tube((-0.08, -0.105, 0.3), (-0.08, 0.105, 0.3), 0.1, INK, 8)
    make("top", top, (0, 0, 0.42), dispenser)
    save("turret")


BLOCKWORK, MORTAR, DOOR, DOOR_LIGHT = "8d8f8c", "6d6f6d", "c4c1b6", "d3d0c6"
CUPBOARD, CUPBOARD_LIGHT, WALL_TILE, GROUT = "93a08f", "a3b09e", "cfcdc2", "a5a398"
WALLPAPER, WALLPAPER_STRIPE, PAINTED, SHELF, SHELF_DARK = "8f9681", "868d78", "ddd8cb", "8a6a4a", "4a3a2c"
HEARTH, SOFA, SOFA_LIGHT = "94675a", "7d766c", "8c857a"
BY_CODE.update({BLOCKWORK: STONE, MORTAR: STONE, DOOR: METAL, DOOR_LIGHT: METAL, HEARTH: STONE, WALLPAPER: PAPER, WALLPAPER_STRIPE: PAPER, SHELF: TIMBER, SHELF_DARK: TIMBER, SOFA: CLOTH, SOFA_LIGHT: CLOTH, "8a7f55": CLOTH, "9a8f62": CLOTH})
HIGH = 13.0


class Wall(Shape):
    """A wall seen from inside the room: x runs along it, its face is at y = 0, and past that is behind."""

    def slab(self, left, right, low, high, code, front=0.0, deep=0.6):
        return self.block((right - left, deep, high - low), ((left + right) / 2, front + deep / 2, (low + high) / 2), code)

    def courses(self, left, right, high, long, tall, code, joint, offset=0.5):
        """Rows of the same thing, blocks or bricks or tiles, each row shifted from the last."""
        self.slab(left, right, 0, high, joint, 0.16)
        row, low = 0, 0.0
        while low < high - 0.1:
            x = left - (long * offset if row % 2 else 0)
            while x < right - 0.05:
                start, end = max(x, left), min(x + long, right)
                if end - start > 0.2:
                    self.slab(start + 0.04, end - 0.04, low + 0.04, min(low + tall, high) - 0.04, code, 0.04, 0.4)
                x += long
            low += tall
            row += 1
        return self

    def skirting(self, left, right, code=PAINTED, high=1.7):
        self.slab(left, right, 0, high, code, -0.12, 0.4)
        return self.slab(left, right, high, high + 0.18, code, -0.04, 0.3)

    def socket(self, x, z):
        self.slab(x - 0.8, x + 0.8, z, z + 1.6, "e6e3da", -0.1, 0.2)
        for side in (-0.28, 0.28):
            self.slab(x + side - 0.08, x + side + 0.08, z + 0.65, z + 0.95, INK, -0.12, 0.1)
        return self

    def panel_door(self, left, right, frame, code, light):
        self.slab(left - 1.1, left, 0, HIGH, frame, -0.16, 0.8)
        self.slab(right, right + 1.1, 0, HIGH, frame, -0.16, 0.8)
        self.slab(left, right, 0.12, HIGH, code, 0.25)
        middle = (left + right) / 2
        for start, end in ((left + 0.9, middle - 0.4), (middle + 0.4, right - 0.9)):
            self.slab(start, end, 6.4, HIGH - 0.5, light, 0.14, 0.3)
        return self.slab(left, right, 0, 0.12, INK, 0.3)


def walls():
    """Where each room ends. The fourth side of each is cut low, as in a dollhouse, or nobody would see in."""
    north = Wall().courses(-21, -13.6, HIGH, 4.0, 2.0, BLOCKWORK, MORTAR).courses(13.6, 21, HIGH, 4.0, 2.0, BLOCKWORK, MORTAR)
    for side in (-1, 1):
        north.slab(13.3 * side - 0.4, 13.3 * side + 0.4, 0, HIGH, STEEL_DARK, -0.1, 0.8)
    # The garage door, in sections, with daylight getting in under it.
    north.slab(-13, 13, 0, 0.1, "fff0c4", 0.3)
    north.slab(-13, 13, 0.1, 0.45, INK, 0.2, 0.5)
    for section in range(4):
        low = 0.5 + section * 3.2
        north.slab(-13, 13, low, low + 3.12, DOOR, 0.3)
        for panel in range(6):
            north.slab(-12.6 + panel * 4.25, -8.9 + panel * 4.25, low + 0.5, low + 2.6, DOOR_LIGHT, 0.2, 0.2)
    north.slab(-1.2, 1.2, 1.5, 1.8, INK, 0.0, 0.3)
    build("garage_north", north)

    west = Wall().courses(-13, 13, HIGH, 4.0, 2.0, BLOCKWORK, MORTAR)
    # Plywood cupboards under a workbench.
    west.slab(-6, 8.2, 0, 0.7, INK, -0.02, 0.5)
    for door in range(3):
        west.slab(-6 + door * 4.75, -1.4 + door * 4.75, 0.8, 7.6, "a98d68", -0.14, 0.5)
        west.slab(-2.3 + door * 4.75, -2.0 + door * 4.75, 5.0, 6.6, STEEL_DARK, -0.26, 0.2)
    west.slab(-6.4, 8.6, 7.7, 8.5, SHELF, -0.2, 1.0)
    west.tube((10.6, 0.0, 0), (10.6, 0.0, HIGH), 0.28, "b9b6ab", 10)
    for z in (2.2, 8.2):
        west.slab(10.1, 11.1, z, z + 0.3, STEEL_DARK, -0.3, 0.6)
    build("garage_west", west)

    east = Wall().courses(-13, -5.1, HIGH, 4.0, 2.0, BLOCKWORK, MORTAR).courses(7.1, 13, HIGH, 4.0, 2.0, BLOCKWORK, MORTAR)
    east.panel_door(-4, 6, PAINTED, "6f7d6a", "7b8975").socket(10, 3.2)
    east.slab(-3.2, 5.2, 0.5, 2.4, STEEL, 0.14, 0.2)
    build("garage_east", east)

    north = Wall().slab(-21, 21, 0, 1.5, "5a5b56", 0.45)
    north.slab(-21, 21, 1.5, HIGH, SHELF_DARK, 0.3)
    left = -21.0
    for wide, thing in ((6, "door"), (6, "door"), (7, "drawers"), (8, "oven"), (5, "door"), (10, "fridge")):
        right = left + wide
        a, b = left + 0.08, right - 0.08
        if thing == "door":
            north.slab(a, b, 1.6, HIGH, CUPBOARD, 0.02, 0.5).slab(a + 0.9, b - 0.9, 2.6, HIGH, CUPBOARD_LIGHT, -0.03, 0.2)
            north.slab(b - 0.55, b - 0.3, 6.5, 8.6, STEEL, -0.22, 0.25)
        elif thing == "drawers":
            for low, high in ((1.6, 5.4), (5.5, 9.2), (9.3, HIGH)):
                north.slab(a, b, low, high, CUPBOARD, 0.02, 0.5).slab(a + 2.2, b - 2.2, high - 1.0, high - 0.75, STEEL, -0.22, 0.25)
        elif thing == "oven":
            north.slab(a, b, 1.6, HIGH, STEEL_DARK, 0.02, 0.5).slab(a + 0.7, b - 0.7, 3.0, 8.6, "26282b", -0.05, 0.2)
            north.tube((a + 0.8, -0.1, 9.5), (b - 0.8, -0.1, 9.5), 0.17, STEEL, 10)
        else:
            north.slab(a, b, 0.2, HIGH, "c4c9c6", -0.05, 0.6).slab(a, b, 0.1, 1.1, "3a3b3a", -0.1, 0.3)
            north.slab(a + 0.5, a + 0.8, 5.5, HIGH, STEEL_DARK, -0.26, 0.25)
        left = right
    build("kitchen_north", north)

    west = Wall().courses(-13, 13, HIGH, 3.2, 3.2, WALL_TILE, GROUT, 0.0).skirting(-13, 13, "b9b3a3", 1.4)
    # A radiator, the best seat in the house.
    for fin in range(11):
        west.slab(-7.4 + fin * 1.05, -6.6 + fin * 1.05, 2.4, 9.4, "e9e6dd", -0.22, 0.5)
    west.slab(-7.4, 3.9, 2.8, 3.3, "d9d6cc", -0.14, 0.3).slab(-7.4, 3.9, 8.5, 9.0, "d9d6cc", -0.14, 0.3)
    west.socket(8.4, 3.4)
    build("kitchen_west", west)

    east = Wall().courses(-13, -6.1, HIGH, 3.2, 3.2, WALL_TILE, GROUT, 0.0).courses(6.1, 13, HIGH, 3.2, 3.2, WALL_TILE, GROUT, 0.0)
    east.panel_door(-5, 5, PAINTED, "7a8c86", "889a94")
    # The cat flap: how everybody got in.
    east.slab(-1.8, 1.8, 0.9, 4.9, "e9e6dd", 0.0, 0.3).slab(-1.35, 1.35, 1.3, 4.4, "4d5653", -0.06, 0.2)
    east.slab(-1.35, 1.35, 1.3, 1.5, INK, -0.1, 0.2)
    build("kitchen_east", east)

    north = Wall().slab(-21, 21, 0, HIGH, SHELF_DARK, 0.75)
    rng = random.Random(21)
    for left, right in ((-21, -11.6), (11.6, 21)):
        north.slab(left, right, 0, 1.2, SHELF, -0.05, 0.9).slab(left, right, 9.0, 9.6, SHELF, -0.05, 0.9)
        for x in (left, right - 0.5):
            north.slab(x, x + 0.5, 1.2, HIGH, SHELF, -0.05, 0.9)
        x = left + 0.6
        while x < right - 1.6:
            wide, high = rng.uniform(0.6, 1.3), rng.uniform(5.2, 7.2)
            code = rng.choice(["7a4f42", "5f7360", "a58b57", "6a5a4b", "8f8574", "4f5d55", "93683f"])
            north.slab(x, x + wide - 0.05, 1.22, 1.2 + high, code, rng.uniform(0.0, 0.2), 0.5)
            north.slab(x + 0.02, x + wide - 0.07, 1.2 + high * 0.72, 1.2 + high * 0.78, "c9bd9d", -0.02, 0.2)
            x += wide
    # The sofa, from down here.
    north.slab(-11.4, 11.4, 1.0, 5.2, SOFA, 0.05, 0.6)
    for x in (-8.7, -8.7 + 5.85, -8.7 + 11.7):
        north.slab(x, x + 5.75, 5.3, 7.9, SOFA_LIGHT, -0.12, 0.8)
    for side in (-1, 1):
        north.slab(min(9.0 * side, 11.5 * side), max(9.0 * side, 11.5 * side), 0.9, 10.5, SOFA, -0.14, 0.8)
        north.slab(10.2 * side - 0.5, 10.2 * side + 0.5, 0, 0.9, SHELF_DARK, 0.1, 0.5)
    # Somebody has been sharpening something.
    for scratch in range(4):
        north.slab(-10.9 + scratch * 0.42, -10.82 + scratch * 0.42, 2.6 + 0.3 * (scratch % 2), 6.4, "b3aca2", -0.16, 0.1)
    build("living_room_north", north)

    west = Wall().slab(-13, 13, 0, HIGH, WALLPAPER, 0.1)
    for stripe in range(13):
        west.slab(-12.6 + stripe * 2, -11.8 + stripe * 2, 0, HIGH, WALLPAPER_STRIPE, 0.08, 0.1)
    west.skirting(-13, 2.4).skirting(10.3, 13).socket(-8, 3.2)
    # A curtain down to the floor.
    for fold in range(8):
        west.tube((3.0 + fold * 0.95, 0.25, 0.25), (3.0 + fold * 0.95, 0.25, HIGH), 0.52, "9a8f62" if fold % 2 else "8a7f55", 9)
    build("living_room_west", west)

    east = Wall().slab(-13, -7, 0, HIGH, WALLPAPER, 0.1).slab(7, 13, 0, HIGH, WALLPAPER, 0.1).skirting(-13, -7).skirting(7, 13)
    east.courses(-7, -3.6, HIGH, 2.2, 1.0, HEARTH, MORTAR).courses(3.6, 7, HIGH, 2.2, 1.0, HEARTH, MORTAR)
    east.slab(-3.6, 3.6, 0, 8, "242323", 0.7).slab(-3.6, 3.6, 8, HIGH, HEARTH, 0.05)
    east.slab(-7.2, 7.2, 0, 0.35, "77746e", -0.22, 0.6)
    for log in range(3):
        east.tube((-2.4 + log * 0.3, 0.35, 0.8 + 0.55 * (log % 2)), (2.2 - log * 0.4, 0.35, 0.8 + 0.4 * (log % 2)), 0.36, SHELF_DARK, 9)
    build("living_room_east", east)

    south = Wall().slab(-24, 24, 0, 0.75, PAINTED, 0.0, 0.3).slab(-24, 24, 0, 0.95, "4b4a49", 0.3, 5.0)
    build("cut_wall", south)


def grain():
    """One small picture that repeats, with a kind of roughness in each channel: wood grain, scuffs,
    weave and grit. The shader picks by what a surface is made of."""
    size = 256
    rng = numpy.random.default_rng(5)
    along, across = numpy.meshgrid(numpy.fft.fftfreq(size) * size, numpy.fft.fftfreq(size) * size)

    def rough(slope, squeeze=1.0, lowest=1.0):
        """Noise that wraps round, larger patches stronger; squeeze draws it out along the picture."""
        far = numpy.sqrt((along * squeeze) ** 2 + across**2)
        weight = numpy.where(far >= lowest, 1 / numpy.maximum(far, 1) ** slope, 0)
        made = numpy.fft.ifft2(numpy.fft.fft2(rng.standard_normal((size, size))) * weight).real
        return made / made.std()

    y, x = numpy.mgrid[0:size, 0:size] / size
    wood = 0.75 * rough(0.9, 14, 3) + 0.6 * numpy.sin(math.tau * (y * 9 + 0.35 * rough(2.2, 5)))
    scuffs = 0.7 * rough(1.6) + 0.25 * rough(0.2)
    for scratch in range(46):
        px, py, angle, long = *rng.uniform(0, size, 2), rng.uniform(0, math.tau), rng.uniform(8, 50)
        for step in range(int(long)):
            scuffs[int(py + math.sin(angle) * step) % size, int(px + math.cos(angle) * step) % size] += 2.2
    weave = numpy.sin(math.tau * x * 40) * numpy.sign(numpy.sin(math.tau * y * 20)) + 0.7 * rough(0.6)
    grit = 0.8 * rough(1.1) + 0.5 * rough(0.3)
    grit[rng.random((size, size)) < 0.006] -= 3
    channels = [numpy.clip(0.5 + 0.17 * (c - c.mean()) / c.std(), 0, 1) for c in (wood, scuffs, weave, grit)]
    picture = bpy.data.images.new("grain", size, size, alpha=True)
    picture.colorspace_settings.name = "Non-Color"
    picture.alpha_mode = "CHANNEL_PACKED"
    picture.pixels = numpy.stack(channels, axis=-1).astype(numpy.float32).ravel()
    picture.filepath_raw = os.path.join(OUT, "..", "textures", "grain.png")
    picture.file_format = "PNG"
    os.makedirs(os.path.dirname(picture.filepath_raw), exist_ok=True)
    picture.save()


clear()
os.makedirs(OUT, exist_ok=True)
grain()
for coat_name in CAT_COATS:
    cat(coat_name)
for coat_name in ("slate", "umber"):
    rat(coat_name)
box()
weapons()
tank("tank_cats", CATS, CATS_DARK)
tank("tank_rats", RAT, RAT_DARK)
pallet("pad_cats", CATS)
pallet("pad_rats", RAT)
props()
kitchen()
living_room()
more_pieces()
garage_things()
kitchen_things()
living_room_things()
clutter()
walls()
horde()
