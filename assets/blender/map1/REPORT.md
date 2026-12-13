# Map 1 · Blender quality probe

| Asset | Blender dimensions (X × Y × Z) | Exported triangles | Material |
|---|---|---:|---|
| rug.fbx | 8 × 6 × 0.15 | 28 | Red woven field, cream floral border, gold and blue central medallion |
| stand_mat.fbx | 3 × 1.8 × 0.2 | 1,388 | Teal rubber with two darker raised shoeprints |

Both meshes have a bottom-center pivot. FBX export uses identity object transforms, scale 1.0, forward −Z, up Y, Apply Unit off, triangulation on, one mesh and one textured material per file. Textures are embedded. The rug top is one planar quad in map1.blend, mapped across UV 0–1, and becomes two triangles in FBX. Box collision is sufficient for the rug. A simple box trigger is suitable for the standing mat.

## Files

- map1.blend contains both editable meshes with packed textures.
- rug_clean.png is the 1024 × 768 RGB pattern. rug_dirt.png is the independent 1024 × 768 RGBA dirt layer. The half-width wipe is a preview effect.
- mat_palette.png supplies the two rubber colors.
- scripts/build.py builds both meshes, exports the FBXs and renders the previews. Run with Blender 5.3 in background mode. It calls scripts/textures.py via the Windows py launcher and requires Pillow.
- Eevee previews: [clean rug](preview_rug.png), [half-cleaned rug](preview_rug_dirty.png), [standing mat](preview_mat.png).

## Import review

The intended Roblox sizes in X × Y × Z are 8 × 0.15 × 6 and 3 × 0.2 × 1.8 studs. Final imported dimensions, collision, and runtime mask behavior await the manager’s Roblox Studio review.

## Fix round 1

Dirt is nearly opaque brown-grey grime; shoeprints are connected mirrored soles. Rebuilt exports and previews with Blender 5.3.1; standing mat is 1,012 triangles.

## Map 1 hall library

`hall_library.blend` contains the 17 editable models. Rebuild with Blender 5.3 using `scripts/build_hall.py`, which calls `scripts/hall_textures.py` with Pillow. All meshes use bottom-center pivots. Dimensions below follow Blender X × Y × Z in studs, with height last.

| FBX | Triangles | Dimensions |
|---|---:|---|
| carpet_roll.fbx | 44 | 0.60x3.00x0.60 |
| pile_stage1.fbx | 132 | 2.64x3.15x2.42 |
| pile_stage2.fbx | 264 | 4.71x4.03x4.24 |
| pile_stage3.fbx | 440 | 7.97x4.06x7.02 |
| pile_stage4.fbx | 1848 | 13.11x7.94x11.45 |
| pile_stage5.fbx | 4620 | 17.99x11.82x13.80 |
| vacuum_robot.fbx | 848 | 2.00x2.00x0.63 |
| helper_rug.fbx | 12 | 4.00x3.00x0.08 |
| floor_tile.fbx | 12 | 16.00x16.00x0.22 |
| wall_segment.fbx | 48 | 16.00x0.45x14.00 |
| wall_window.fbx | 168 | 16.00x0.70x14.00 |
| plant_pot_1.fbx | 344 | 1.89x1.85x3.13 |
| plant_pot_2.fbx | 344 | 1.89x1.85x3.25 |
| tree_outside.fbx | 152 | 5.05x4.38x7.60 |
| shelf_bottles.fbx | 1128 | 5.00x1.35x3.23 |
| hose_reel.fbx | 1136 | 1.90x1.29x2.13 |
| bucket.fbx | 728 | 1.36x1.36x1.78 |

Procedural textures are wool_0.png through wool_4.png (patterned cloth and spiral caps), helper_0.png through helper_3.png (interchangeable rug colors), and hall_planks.png. The default helper rug uses helper_0.png. Previews are preview_pile_stages.png, preview_robot.png and preview_hall_kit.png. Studio import and physics were outside this Blender pass.
