"""Build the toothbrush, export its single textured mesh, and render the product view."""
from pathlib import Path
from math import cos, sin, tau, tan, radians, dist
import bpy
from mathutils import Vector

out = Path(__file__).resolve().parents[1]
bpy.ops.wm.read_factory_settings(use_empty=True)
verts, faces, cells, smooth = [], [], [], []


def loft(rings, cell, soft=True):
    """Connect successive cross sections, closing both ends."""
    start = len(verts)
    n = len(rings[0])
    for ring in rings:
        verts.extend(ring)
    indices = list(range(start, start + n))
    faces.append(indices[::-1])
    smooth.append(False)
    for step in range(1, len(rings)):
        for j in range(n):
            a, b = indices[j], indices[(j + 1) % n]
            faces.append((a, b, b + n, a + n))
            smooth.append(soft)
        indices = [i + n for i in indices]
    faces.append(indices)
    smooth.append(False)
    cells.extend([cell] * (len(faces) - len(cells)))


HANDLE_TILT_DEG = 0  # user wants a straight handle, parallel to the carpet


def body_height(x):
    return .49 + max(0, x - .42) * tan(radians(HANDLE_TILT_DEG))


def shell(sections, cell, offset=0):
    rings = []
    for x, width, height in sections:
        ring = []
        for j in range(16):
            c, s = cos(tau*j/16), sin(tau*j/16)
            y = abs(c)**.75 * (1 if c >= 0 else -1)
            z = abs(s)**.75 * (1 if s >= 0 else -1)
            ring.append((x, width*y, body_height(x) + offset + height*z))
        rings.append(ring)
    loft(rings, cell)


shell([(-.58,.04,.034),(-.555,.18,.09),(-.47,.28,.126),
       (-.30,.31,.135),(.27,.31,.135),(.41,.27,.12),(.52,.176,.098),
       (.68,.146,.094),(.92,.15,.10),(1.22,.19,.132),(1.62,.24,.17),
       (2.12,.275,.205),(2.62,.286,.22),(2.88,.27,.213),
       (3.02,.224,.183),(3.10,.145,.12),(3.135,.045,.04)], 0)
shell([(1.43,.032,.016),(1.51,.10,.040),(1.72,.146,.063),
       (2.12,.18,.10),(2.58,.182,.115),(2.78,.169,.114),
       (2.91,.132,.102),(2.98,.061,.083),(2.99,.018,.071)], 1, .123)

tufts = []
for i in range(6):
    for j in range(3):
        x, y = (i-2.5)*.155, (j-1)*.153
        rings = []
        for z, radius in [(0,.063),(.016,.067),(.375,.078)]:
            rings.append([(x + radius*cos(tau*k/8), y + radius*sin(tau*k/8), z)
                          for k in range(8)])
        tufts.extend(rings[0])
        loft(rings, 2 if (i+2*j)%5 in (1,3) else 1, False)

# Specify physical length as the straight-line distance between body ends.
scale = 4 / dist((-.58,0,body_height(-.58)), (3.135,0,body_height(3.135)))
mesh = bpy.data.meshes.new("Toothbrush")
mesh.from_pydata([tuple(a*scale for a in v) for v in verts], [], faces)
mesh.update()
obj = bpy.data.objects.new("Toothbrush", mesh)
scene = bpy.context.scene
scene.collection.objects.link(obj)
atlas = bpy.data.images.new("toothbrush_atlas", 64, 64, alpha=True)
palette = ["22BED2","F5F7FA","58D8E6","22BED2"]
colors = [[int(h[k:k+2],16)/255 for k in (0,2,4)] + [1] for h in palette]
atlas.pixels = [v for y in range(64) for x in range(64)
                for v in colors[x//32 + 2*(y//32)]]
atlas.filepath_raw = str(out/"toothbrush_atlas.png")
atlas.file_format = "PNG"
atlas.save()
atlas.pack()
uv = mesh.uv_layers.new()
for face, cell, soft in zip(mesh.polygons, cells, smooth):
    face.use_smooth = soft
    for loop in face.loop_indices:
        uv.data[loop].uv = (.25 + .5*(cell%2), .25 + .5*(cell//2))
mat = bpy.data.materials.new("Toothbrush atlas")
mat.use_nodes = True
shader = mat.node_tree.nodes.get("Principled BSDF")
shader.inputs["Roughness"].default_value = .33
tex = mat.node_tree.nodes.new("ShaderNodeTexImage")
tex.image = atlas
mat.node_tree.links.new(tex.outputs["Color"], shader.inputs["Base Color"])
mesh.materials.append(mat)
obj.select_set(True)
bpy.context.view_layer.objects.active = obj
bpy.ops.export_scene.fbx(filepath=str(out/"toothbrush.fbx"),use_selection=True,
    object_types={"MESH"},apply_unit_scale=False,apply_scale_options="FBX_SCALE_ALL",
    axis_forward="-Z",axis_up="Y",use_triangles=True,path_mode="COPY",
    embed_textures=True,bake_anim=False)

target = Vector((1.17,0,.98))
def aim(o):
    o.rotation_euler = (target-o.location).to_track_quat("-Z","Y").to_euler()

bpy.ops.object.camera_add(location=target+Vector((-4,-7,4.3)))
camera = bpy.context.object
aim(camera)
camera.data.type = "ORTHO"
camera.data.ortho_scale = 4.5
scene.camera = camera
for location, power, size in [((-3,-4,6),430,4),((4,2,6),550,4),((0,-1,4),70,2)]:
    bpy.ops.object.light_add(type="AREA",location=location)
    light = bpy.context.object
    light.data.energy = power
    light.data.shape = "DISK"
    light.data.size = size
    aim(light)
scene.world = bpy.data.worlds.new("Studio")
scene.world.color = (.55,.55,.55)
scene.render.engine = "CYCLES"
scene.cycles.samples = 12
scene.cycles.use_denoising = True
scene.render.resolution_x, scene.render.resolution_y = 840, 620
scene.render.resolution_percentage = 100
scene.render.filepath = "//preview_toothbrush.png"
bpy.ops.object.select_all(action="DESELECT")
obj.select_set(True)
bpy.context.view_layer.objects.active = obj
bpy.context.preferences.filepaths.save_version = 0
bpy.ops.wm.save_as_mainfile(filepath=str(out/"toothbrush.blend"))
bpy.ops.render.render(write_still=True)

mesh.calc_loop_triangles()
size = " × ".join(f"{n:.3f}" for n in obj.dimensions)
foot = [(max(p[i] for p in tufts)-min(p[i] for p in tufts))*scale for i in (1,0)]
(out/"REPORT.md").write_text(f"""# Toothbrush

- {len(mesh.loop_triangles):,} triangles in one mesh with one material and an embedded 64 × 64 atlas.
- End-to-end body length is 4.000 studs. Blender X × Y × Z bounding dimensions are {size} studs.
- The contact footprint is **{foot[0]:.3f} wide × {foot[1]:.3f} long** in studs, measured across the outer edges of the tuft tips.
- The origin sits at the center of the tuft tips on Z = 0. Bristles point down and the handle runs straight along Blender +X.

Rebuild with Blender 5.3 using `--background --python scripts/toothbrush.py`.
""", encoding="utf-8")
