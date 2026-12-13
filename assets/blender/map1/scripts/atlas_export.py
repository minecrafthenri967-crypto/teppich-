# Roblox's importer keeps only one material per mesh, so multi-material objects
# arrive grey or single-coloured. This bakes every material of an object into one
# atlas texture (flat '#hex' colours become solid cells, image materials keep
# their image in a cell) and re-exports <name>.fbx with that single texture.
# Run: blender --background hall_library.blend --python scripts/atlas_export.py
import bpy, math, os
from pathlib import Path

R = Path(bpy.data.filepath).parent
NAMES = ["bucket", "hose_reel", "plant_pot_1", "plant_pot_2", "shelf_bottles", "tree_outside",
         "vacuum_robot", "wall_segment", "wall_window",
         "pile_stage1", "pile_stage2", "pile_stage3", "pile_stage4", "pile_stage5"]
CELL = 256
PAD = 4  # keeps bilinear filtering from bleeding neighbour cells


def mat_pixels(mat):
    """Return (w, h, flat RGBA list) for a material: its image, or a solid colour."""
    if mat.name.startswith("#"):
        h = mat.name[1:]
        c = [int(h[i:i + 2], 16) / 255 for i in (0, 2, 4)] + [1.0]
        return None, c
    for n in mat.node_tree.nodes:
        if n.type == "TEX_IMAGE" and n.image:
            return n.image, None
    bsdf = mat.node_tree.nodes.get("Principled BSDF")
    c = list(bsdf.inputs["Base Color"].default_value) if bsdf else [0.6, 0.6, 0.6, 1]
    return None, c


def build(name):
    o = bpy.data.objects[name]
    mats = [s.material for s in o.material_slots]
    n = len(mats)
    if n < 2:
        print(name, "single material, skipped")
        return
    global CELL
    CELL = 256 if any(mat_pixels(m)[0] is not None for m in mats) else 32
    cols = math.ceil(math.sqrt(n))
    rows = math.ceil(n / cols)
    W, H = cols * CELL, rows * CELL
    px = [0.0] * (W * H * 4)
    rects = []
    for i, m in enumerate(mats):
        cx, cy = (i % cols) * CELL, (i // cols) * CELL
        img, colour = mat_pixels(m)
        if img is not None:
            sw, sh = img.size
            src = list(img.pixels)
        for y in range(CELL):
            for x in range(CELL):
                if img is not None:
                    sx = min(sw - 1, int(x / CELL * sw)); sy = min(sh - 1, int(y / CELL * sh))
                    p = src[(sy * sw + sx) * 4:(sy * sw + sx) * 4 + 4]
                else:
                    p = colour
                k = ((cy + y) * W + cx + x) * 4
                px[k:k + 4] = p
        rects.append((cx, cy, img is not None))
    atlas = bpy.data.images.new(name + "_atlas", W, H, alpha=True)
    atlas.pixels = px
    atlas.filepath_raw = str(R / (name + "_atlas.png"))
    atlas.file_format = "PNG"
    atlas.save()

    uv = o.data.uv_layers.active.data
    for f in o.data.polygons:
        cx, cy, textured = rects[f.material_index]
        for li in f.loop_indices:
            if textured:
                u, v = uv[li].uv
                u = (cx + PAD + (u % 1.0) * (CELL - 2 * PAD)) / W
                v = (cy + PAD + (v % 1.0) * (CELL - 2 * PAD)) / H
            else:
                u, v = (cx + CELL / 2) / W, (cy + CELL / 2) / H
            uv[li].uv = (u, v)
        f.material_index = 0

    mat = bpy.data.materials.new(name + "_atlas")
    mat.use_nodes = True
    bsdf = mat.node_tree.nodes["Principled BSDF"]
    tex = mat.node_tree.nodes.new("ShaderNodeTexImage")
    tex.image = atlas
    mat.node_tree.links.new(tex.outputs["Color"], bsdf.inputs["Base Color"])
    o.data.materials.clear()
    o.data.materials.append(mat)

    bpy.ops.object.select_all(action="DESELECT")
    o.hide_set(False)
    o.select_set(True)
    bpy.context.view_layer.objects.active = o
    bpy.ops.export_scene.fbx(filepath=str(R / (name + ".fbx")), use_selection=True, object_types={"MESH"},
                             apply_unit_scale=False, apply_scale_options="FBX_SCALE_ALL", axis_forward="-Z",
                             axis_up="Y", use_triangles=True, path_mode="COPY", embed_textures=True,
                             bake_anim=False)
    print(name, "atlas", W, "x", H, "materials", n)


for nm in NAMES:
    build(nm)
