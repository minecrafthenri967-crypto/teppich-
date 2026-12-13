# Toothbrush

- 1,616 triangles in one mesh with one material and an embedded 64 × 64 atlas.
- End-to-end body length is 4.000 studs. Blender X × Y × Z bounding dimensions are 4.000 × 0.668 × 0.784 studs.
- The contact footprint is **0.465 wide × 0.970 long** in studs, measured across the outer edges of the tuft tips.
- The origin sits at the center of the tuft tips on Z = 0. Bristles point down and the handle runs straight along Blender +X.

Rebuild with Blender 5.3 using `--background --python scripts/toothbrush.py`.

## Shop tools

| Model | Triangles | Contact width × length (studs) |
| --- | ---: | --- |
| Sponge | 952 | 0.940 × 1.504 |
| Premium sponge | 996 | 0.940 × 1.504 |
| Scrub brush | 1,792 | 0.793 × 1.675 |
| Carpet cleaner | 2,148 | 1.100 × 0.000 at the roller tangent |

The sponge measurements use the flat bottom face. Brush measurements span the outer bristle tips. The rigid cleaner roller touches a flat carpet along a line. Its full projected roller envelope is 1.100 wide × 0.520 long for gameplay coverage. Each tool's mesh origin is centered on contact at Blender Z = 0.

The pegboard has 1,148 triangles, a 14 × 5 × 0.3 stud panel with atlas-shaded holes, and five projecting hooks. Its origin is at the center of the rear mounting face.
