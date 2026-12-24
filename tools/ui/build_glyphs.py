# Draws the white line symbols of the HUD (Hud/Juice GLYPHS) as one sheet of 4 x 4 cells of 256 px.
# Run: uv run --with resvg-py python tools/ui/build_glyphs.py    Paths: Lucide icons (ISC licence), wiper and rug are our own.
import resvg_py, pathlib
I = [
 '<path d="m17 11-5-5-5 5"/><path d="m17 18-5-5-5 5"/>',  # upgrades
 '<path d="M6 2 3 6v14a2 2 0 0 0 2 2h14a2 2 0 0 0 2-2V6l-3-4Z"/><path d="M3 6h18"/><path d="M16 10a4 4 0 0 1-8 0"/>',  # shop
 '<rect width="8" height="4" x="8" y="2" rx="1"/><path d="M16 4h2a2 2 0 0 1 2 2v14a2 2 0 0 1-2 2H6a2 2 0 0 1-2-2V6a2 2 0 0 1 2-2h2"/><path d="M12 11h4M12 16h4M8 11h.01M8 16h.01"/>',  # missions
 '<rect width="7" height="7" x="3" y="3" rx="1"/><rect width="7" height="7" x="14" y="3" rx="1"/><rect width="7" height="7" x="14" y="14" rx="1"/><rect width="7" height="7" x="3" y="14" rx="1"/>',  # collection
 '<path d="M6 3h12l4 6-10 13L2 9Z"/><path d="M11 3 8 9l4 13 4-13-3-6"/><path d="M2 9h20"/>',  # gem
 '<path d="M7 16.3c2.2 0 4-1.83 4-4.05 0-1.16-.57-2.26-1.71-3.19S7.29 6.75 7 5.3c-.29 1.45-1.14 2.84-2.29 3.76S3 11.1 3 12.25c0 2.22 1.8 4.05 4 4.05z"/><path d="M12.56 6.6A10.97 10.97 0 0 0 14 3.02c.5 2.5 2 4.9 4 6.5s3 3.5 3 5.5a6.98 6.98 0 0 1-11.91 4.97"/>',  # hose
 '<rect width="4" height="4" x="15" y="5"/><path d="m19 9 2 2v10c0 .6-.4 1-1 1h-6c-.6 0-1-.4-1-1V11l2-2"/><path d="M7 5h.01M11 7h.01M3 7h.01M7 9h.01"/><path d="m13 14 8-2"/>',  # shampoo
 '<path d="m9.06 11.9 8.07-8.06a2.85 2.85 0 1 1 4.03 4.03l-8.06 8.08"/><path d="M7.07 14.94c-1.66 0-3 1.35-3 3.02 0 1.33-2.5 1.52-2 2.02 1.08 1.1 2.49 2.02 4 2.02 2.2 0 4-1.8 4-4.04a3.01 3.01 0 0 0-3-3.02z"/>',  # scrub
 '<path d="M3 5h18v4H3z"/><path d="M12 9v12"/>',  # squeegee
 '<path d="M20 6 9 17l-5-5"/>',  # check
 '<rect width="18" height="11" x="3" y="11" rx="2"/><path d="M7 11V7a5 5 0 0 1 10 0v4"/>',  # lock
 '<path d="M18 6 6 18M6 6l12 12"/>',  # close
 '<path d="M4 9c3-3 5 3 8 0s5 3 8 0v5c-3 3-5-3-8 0s-5-3-8 0z"/><path d="M7 20h10"/>',  # ride
 '<path d="M9 18V5l12-2v13"/><circle cx="6" cy="18" r="3"/><circle cx="18" cy="16" r="3"/>',  # music
 '<path d="M12 5v14M5 12h14"/>',  # plus
 '<path d="M4 14a1 1 0 0 1-.78-1.63l9.9-10.2a.5.5 0 0 1 .86.46l-1.92 6.02A1 1 0 0 0 13 10h7a1 1 0 0 1 .78 1.63l-9.9 10.2a.5.5 0 0 1-.86-.46l1.92-6.02A1 1 0 0 0 11 14z"/>',  # bolt
]
cells = "".join(f'<g transform="translate({i%4*256+24} {i//4*256+24}) scale({208/24})">{d}</g>' for i, d in enumerate(I))
svg = f'<svg xmlns="http://www.w3.org/2000/svg" width="1024" height="1024" fill="none" stroke="#fff" stroke-width="2.2" stroke-linecap="round" stroke-linejoin="round">{cells}</svg>'
pathlib.Path("assets/ui/glyphs/glyphs.png").write_bytes(bytes(resvg_py.svg_to_bytes(svg_string=svg)))
