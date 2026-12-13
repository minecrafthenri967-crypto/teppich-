"""Cut UI elements out of a reference sheet on a white background.

Usage: py tools/cutout.py <sheet> <out_dir> [min_area]
Finds connected non-white regions, removes the white background (flood fill from
the crop border, so white parts inside an element stay), trims and saves each
element as a transparent PNG named element_<n>.png, left-to-right, top-to-bottom.
"""
import sys
from collections import deque
from pathlib import Path
from PIL import Image

WHITE = 238  # channel value above which a pixel counts as background


def is_bg(p):
    return p[0] >= WHITE and p[1] >= WHITE and p[2] >= WHITE


def main():
    sheet, out = Path(sys.argv[1]), Path(sys.argv[2])
    min_area = int(sys.argv[3]) if len(sys.argv) > 3 else 400
    out.mkdir(parents=True, exist_ok=True)
    im = Image.open(sheet).convert("RGBA")
    w, h = im.size
    px = im.load()
    seen = bytearray(w * h)
    boxes = []
    for y in range(h):
        for x in range(w):
            i = y * w + x
            if seen[i] or is_bg(px[x, y]):
                continue
            q = deque([(x, y)]); seen[i] = 1
            x0 = x1 = x; y0 = y1 = y; n = 0
            while q:
                cx, cy = q.popleft(); n += 1
                x0, x1, y0, y1 = min(x0, cx), max(x1, cx), min(y0, cy), max(y1, cy)
                for nx, ny in ((cx + 1, cy), (cx - 1, cy), (cx, cy + 1), (cx, cy - 1)):
                    if 0 <= nx < w and 0 <= ny < h:
                        j = ny * w + nx
                        if not seen[j] and not is_bg(px[nx, ny]):
                            seen[j] = 1; q.append((nx, ny))
            if n >= min_area:
                boxes.append((x0, y0, x1, y1))
    # merge boxes that overlap or nearly touch (sparkles next to an element)
    merged = True
    while merged:
        merged = False
        for a in range(len(boxes)):
            for b in range(a + 1, len(boxes)):
                A, B = boxes[a], boxes[b]
                if A[0] - 12 <= B[2] and B[0] - 12 <= A[2] and A[1] - 12 <= B[3] and B[1] - 12 <= A[3]:
                    boxes[a] = (min(A[0], B[0]), min(A[1], B[1]), max(A[2], B[2]), max(A[3], B[3]))
                    boxes.pop(b); merged = True; break
            if merged:
                break
    boxes.sort(key=lambda b: (b[1] // 150, b[0]))
    for n, (x0, y0, x1, y1) in enumerate(boxes, 1):
        crop = im.crop((max(0, x0 - 4), max(0, y0 - 4), min(w, x1 + 5), min(h, y1 + 5)))
        cw, ch = crop.size
        cp = crop.load()
        q = deque((x, y) for x in range(cw) for y in (0, ch - 1))
        q.extend((x, y) for y in range(ch) for x in (0, cw - 1))
        while q:
            x, y = q.popleft()
            p = cp[x, y]
            if p[3] and is_bg(p):
                cp[x, y] = (255, 255, 255, 0)
                for nx, ny in ((x + 1, y), (x - 1, y), (x, y + 1), (x, y - 1)):
                    if 0 <= nx < cw and 0 <= ny < ch:
                        q.append((nx, ny))
        crop.save(out / f"element_{n}.png")
        print(f"element_{n}.png {crop.size} at {x0},{y0}")


if __name__ == "__main__":
    main()
