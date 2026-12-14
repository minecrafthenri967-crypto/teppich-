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

## Spray gun and squeegee

Both exports use one mesh and one embedded colour atlas. Dimensions are Blender world bounds in studs at scale 1, in X × Y × Z order.

| Model | Triangles | World size (studs) | FootprintLength (studs) |
| --- | ---: | --- | ---: |
| Spray gun | 1,796 | 0.622 × 3.410 × 3.226 | 0.160 across the nozzle slot |
| Squeegee | 1,796 | 3.800 × 1.848 × 1.848 | 3.800 along the rubber lip |

The spray gun origin is the centre of the outlet slot. HoverHeight = 0 studs. The nozzle points 30° from downward vertical toward −Y. The bottle is opaque pale blue-white, and the green hose ends in a short stub. The squeegee origin is the midpoint of the rubber contact edge along X. Its handle rises 45° toward +Y; its grip has simplified ribs and a through-hole.

Rebuild both with Blender 5.3 using `--background --python-exit-code 1 --python scripts/contact_tools.py` from this directory.
