"""Extract the HUD sheet at source resolution and package its RGBA for Rojo.

Requires Python 3.14+, Pillow, NumPy and SciPy. Pass the original 1344 x 756
attachment as the only argument. No external files are read at runtime.
"""
import base64
from compression import zstd
import hashlib
import json
from pathlib import Path
import sys

import numpy as np
from PIL import Image, ImageDraw, ImageFilter, ImageOps
from scipy.ndimage import distance_transform_edt, label

ROOT = Path(__file__).resolve().parents[1]
OUT = ROOT / "assets/ui/hud"
MODULES = ROOT / "src/round/client/Hud/SpritePixels"
RESAMPLING = Image.Resampling
sprites = {}

source_path = Path(sys.argv[1])
source = Image.open(source_path).convert("RGB")
if source.size != (1344, 756):
    raise ValueError(f"Expected the original 1344 × 756 sheet, got {source.size}")


def mask_for(size, contours=None, radius=None):
    """Trace in image coordinates at 4× and return a native-size edge mask."""
    w, h = size
    mask = Image.new("L", (w * 4, h * 4))
    draw = ImageDraw.Draw(mask)
    if contours is not None:
        for contour in contours:
            draw.polygon([(round(x * 4), round(y * 4)) for x, y in contour], fill=255)
    else:
        draw.rounded_rectangle((8, 8, (w - 3) * 4, (h - 3) * 4), radius=radius * 4, fill=255)
    return mask.resize(size, RESAMPLING.LANCZOS)


def emit(name, rgb, mask, clean=False):
    a = np.array(mask)
    # Discard subpixel ringing beyond the traced edge. Borrow only inner colours
    # at the fringe, where the flattened original blended with the sheet.
    a[a <= 5] = 0
    pixels = np.array(rgb.convert("RGB"))
    if clean:
        edge = (a > 0) & (a < 243)
        nearest = distance_transform_edt(a < 243, return_distances=False, return_indices=True)
        pixels[edge] = pixels[tuple(nearest[:, edge])]
    pixels[a == 0] = 0
    rgba = Image.fromarray(np.dstack((pixels, a)))
    if not rgba.getbbox():
        raise ValueError(f"Empty sprite: {name}")
    sprites[name] = rgba


def trace(name, box, *contours, bitmap=None, neutral_edge=False):
    left, top, _, _ = box
    rgb = bitmap or source.crop(box)
    local_paths = [[(x - left, y - top) for x, y in contour] for contour in contours]
    mask = mask_for(rgb.size, local_paths)
    if neutral_edge:
        pixels = np.array(rgb).astype(float)
        alpha = np.array(mask)
        edge = distance_transform_edt(alpha >= 252) <= 3.2
        # The sheet is warm grey. Remove that matte inside the narrow outline band.
        r, g, b = pixels.transpose(2, 0, 1)
        neutral = (r - b < 38) & (r - b > 1) & (np.abs(r - g) < 14) & (g > 156) & (g < 234)
        alpha[edge & neutral] = 0
        mask = Image.fromarray(alpha)
    if name != "Plus":
        # A trace through the flattened sheet can still contain a thin strip
        # of its matte. Rebuild the antialiasing inside the original silhouette.
        solid = np.array(mask) >= 128
        if name != "CleaningTool":
            components, count = label(solid, structure=np.ones((3, 3)))
            if count > 1:
                areas = np.bincount(components.ravel())
                solid = components == (np.argmax(areas[1:]) + 1)
        inset = {
            "BoostBackpack": 2.8, "ChallengeIcon": 2.6, "PayoutCash": 2.5,
            "CleaningTool": 1.4, "Gems": 1.6,
        }.get(name, 2.1)
        distance = distance_transform_edt(solid)
        alpha = (np.clip((distance - inset + 0.65) / 1.3, 0, 1) * 255).astype("uint8")
        mask = Image.fromarray(alpha)
    emit(name, rgb, mask, clean=True)


def preserve_mirrored(box, badge_box, axis):
    """Rebuild the round badge's occlusion from the same icon's other side."""
    rgb = source.crop(box)
    left, top, right, bottom = badge_box
    reflected = ImageOps.mirror(source.crop((2 * axis - right, top, 2 * axis - left, bottom)))
    mask = Image.new("L", reflected.size)
    ImageDraw.Draw(mask).ellipse((0, 0, reflected.width - 1, reflected.height - 1), fill=255)
    rgb.paste(reflected, (left - box[0], top - box[1]), mask)
    return rgb


trace("Cash", (38, 77, 162, 181),
      [(42,128),(89,96),(100,92),(119,80),(158,108),(158,136),(87,177),(81,177),(43,156)], neutral_edge=True)
trace("Gems", (478, 78, 585, 178),
      [(480,115),(503,91),(515,86),(550,88),(558,82),(561,90),(583,117),(533,175),
       (527,175),(504,149),(495,153),(496,147),(491,142),(496,141)], neutral_edge=True)
trace("Plus", (378, 95, 445, 163),
      [(381,112),(385,103),(393,98),(429,98),(438,103),(442,112),(442,145),
       (437,155),(429,159),(392,159),(384,154),(380,145)])
trace("CleaningTool", (822, 72, 951, 186),
      [(826,121),(837,108),(844,101),(842,95),(850,87),(860,84),(890,84),
       (893,82),(899,85),(900,91),(913,86),(919,77),(923,75),(926,78),(923,83),
       (914,92),(931,91),(941,95),(947,99),(946,102),(941,104),(928,99),
       (909,99),(920,105),(929,110),(934,119),(931,124),(925,122),(910,109),
       (900,106),(889,106),(886,113),(880,117),(876,126),(876,136),(870,139),
       (865,136),(865,124),(870,108),(861,109),(856,119),(853,132),(846,140),
       (842,141),(838,151),(838,162),(845,172),(839,178),(832,171),(828,160),
       (829,151),(832,142),(835,139),(835,133),(839,127),(844,115),(837,119),
       (831,127),(826,126)],
      [(929,82),(934,78),(940,78),(942,81),(939,85),(930,87)],
      [(880,137),(890,125),(895,122),(899,125),(929,174),(927,177),(916,182),
       (912,180),(897,160),(891,160),(886,164),(869,178),(864,183),(860,182),
       (856,178),(857,173),(860,168),(876,158),(884,151),(885,146)])
trace("Shop", (60, 250, 240, 413),
      [(81,392),(92,307),(93,299),(98,285),(111,277),(123,280),(126,271),
       (151,261),(176,274),(184,257),(195,254),(211,257),(226,272),(224,283),
       (207,314),(211,353),(221,395),(207,404),(184,410),(133,408),(86,400)],
      [(62,288),(71,284),(75,272),(79,283),(90,289),(80,294),(75,307),(71,294)],
      [(97,262),(103,257),(106,252),(110,259),(117,263),(110,267),(107,276),(103,269)],
      [(217,312),(224,307),(228,301),(232,309),(238,314),(232,318),(229,327),(225,319)])
box = (346, 254, 480, 413)
trace("Missions", box,
      [(349,289),(354,278),(363,273),(380,271),(398,271),(401,263),(407,257),
       (416,257),(424,262),(426,270),(455,271),(471,278),(476,290),(476,396),
       (470,405),(461,409),(362,409),(354,405),(349,396)],
      bitmap=preserve_mirrored(box, (446,249,499,304), 412))
box = (590, 254, 754, 413)
trace("Achievements", box,
      [(593,314),(596,299),(603,291),(614,289),(621,290),(626,282),(640,276),
       (660,273),(684,273),(706,276),(719,284),(725,290),(736,289),(745,294),
       (751,306),(751,323),(744,339),(731,351),(714,356),(703,366),(691,372),
       (693,379),(707,386),(712,398),(708,405),(692,409),(649,409),(632,404),
       (632,396),(636,389),(651,381),(653,373),(642,367),(629,357),(616,352),
       (604,343),(597,333)],
      [(602,325),(610,341),(625,349),(617,331),(614,308),(607,308)],
      [(600,270),(607,264),(611,257),(615,265),(622,271),(615,275),(611,282),(607,276)],
      [(601,369),(609,362),(614,353),(619,362),(627,370),(619,376),(614,385),(609,377)],
      [(725,363),(732,357),(736,350),(740,357),(746,363),(740,369),(736,375),(732,369)],
      bitmap=preserve_mirrored(box, (706,249,760,304), 672))
# Apply punch-outs for open trophy handles.
punch = mask_for(sprites["Achievements"].size, [
    [(x-590,y-254) for x,y in contour] for contour in [
        [(610,311),(614,308),(616,315),(617,330),(625,346),(618,342),(611,335),(606,324)],
        [(733,308),(738,311),(738,320),(734,333),(726,341),(719,346),(724,332),(727,314)],
    ]
])
cup = np.array(sprites["Achievements"])
cup[..., 3] = np.round(cup[..., 3].astype(float) * (1 - np.array(punch) / 255))
cup[cup[..., 3] == 0] = 0
sprites["Achievements"] = Image.fromarray(cup)
box = (865, 263, 995, 416)
trace("Upgrades", box,
      [(871,280),(875,272),(885,266),(976,266),(985,271),(990,282),(990,392),
       (984,400),(920,401),(914,413),(905,405),(892,411),(892,400),(880,399),
       (872,392),(868,382)],
      bitmap=preserve_mirrored(box, (963,249,1016,303), 929))
trace("Collection", (1110, 256, 1273, 415),
      [(1114,369),(1144,271),(1149,261),(1162,259),(1225,267),(1240,270),
       (1252,270),(1260,275),(1259,289),(1268,297),(1269,307),(1241,402),
       (1234,410),(1207,410),(1153,398),(1148,411),(1142,403),(1133,407),
       (1134,396),(1123,394),(1115,388),(1112,380)])
trace("Backpack", (42, 537, 164, 688),
      [(45,652),(51,617),(59,593),(51,578),(53,568),(66,554),(81,550),
       (90,554),(91,544),(100,540),(111,540),(121,544),(122,552),(142,554),
       (152,557),(160,565),(156,582),(151,597),(150,612),(157,617),(160,629),
       (156,637),(161,651),(156,667),(144,677),(120,682),(82,684),
       (57,678),(48,669)], neutral_edge=True)
trace("BoostCash", (377, 547, 510, 657),
      [(381,602),(400,590),(423,573),(442,562),(473,551),(506,578),
       (505,604),(424,654),(419,654),(382,630)])
trace("BoostBackpack", (593, 534, 709, 662),
      [(597,630),(599,616),(603,605),(607,593),(609,580),(612,573),
       (610,569),(606,565),(610,558),(617,552),(626,549),(632,550),
       (633,544),(638,539),(644,536),(653,537),(666,540),(679,542),(690,541),
       (696,543),(699,549),(698,557),(693,566),(687,572),(686,581),(687,590),
       (690,595),(696,598),(699,603),(698,608),(696,612),(698,624),(698,634),
       (696,639),(691,642),(688,649),(681,653),(665,656),(644,657),(626,655),
       (614,653),(606,648),(601,642)])
trace("ChallengeIcon", (857, 541, 979, 655),
      [(872,630),(874,622),(888,615),(888,611),(899,607),(901,603),(900,598),
       (900,592),(904,581),(912,571),(919,567),(925,568),(929,562),(923,562),
       (920,558),(924,557),(920,554),(921,548),(925,545),(938,547),(944,550),
       (951,552),(960,555),(962,559),(960,563),(953,562),(949,561),(949,566),
       (944,567),(941,564),(937,571),(940,577),(937,586),(928,603),(921,611),
       (929,611),(934,615),(946,603),(951,597),(955,593),(955,588),(962,582),
       (967,575),(970,579),(967,588),(964,597),(958,601),(956,611),(954,617),
       (963,616),(970,619),(969,623),(963,626),(963,630),(966,635),(965,640),
       (960,642),(944,643),(934,647),(922,648),(909,653),(897,652),
       (879,644),(869,637)],
      [(875,590),(881,586),(884,580),(886,588),(892,591),(889,594),(885,597),(883,602),(880,596),(875,594)],
      [(861,609),(865,607),(871,609),(876,613),(867,613),(862,612)],
      [(961,612),(965,609),(970,608),(973,609),(971,612)])
machine = np.array(sprites["ChallengeIcon"])
r, g, b = machine[..., :3].astype(int).transpose(2, 0, 1)
y, x = np.indices(r.shape)
x, y = x + 857, y + 541
trim = (r > 175) & (g > 135) & (r - b > 54)
trim &= ~((x >= 874) & (x <= 928) & (y >= 616) & (y <= 642))
trim &= ~((x >= 914) & (x <= 926) & (y >= 570) & (y <= 583))
machine[trim] = 0
sprites["ChallengeIcon"] = Image.fromarray(machine)
trace("SoldCarpet", (1070, 555, 1156, 630),
      [(1073,596),(1078,585),(1091,573),(1107,562),(1118,558),(1125,559),
       (1131,568),(1130,579),(1153,588),(1113,626),(1091,618),(1080,614),(1073,608)])
trace("SaleArrow", (1157, 575, 1203, 611),
      [(1160,585),(1179,585),(1179,577),(1184,578),(1200,592),(1200,596),
       (1183,608),(1179,608),(1179,601),(1160,601)])
trace("PayoutCash", (1203, 557, 1283, 627),
      [(1207,600),(1227,583),(1240,573),(1256,561),(1276,578),
       (1276,587),(1280,590),(1279,618),(1256,618),(1234,624),(1210,612)])
trace("PremiumToken", (402, 693, 440, 733),
      [(405,706),(410,701),(421,695),(435,703),(438,708),(438,722),
       (431,727),(421,731),(409,725),(405,720)])


def horizontal_splice(name, box, sample, radius, cap=None):
    """Keep the original endcaps and rebuild obscured centre pixels from clean columns."""
    im = source.crop(box)
    w, h = im.size
    x, _, right, _ = box
    left_end, right_start = 25, w - 24
    stripe = source.crop((sample, box[1], sample + 3, box[3])).resize((right_start-left_end, h), RESAMPLING.BILINEAR)
    im.paste(stripe, (left_end, 0))
    right_cap = source.crop(cap or (right - left_end, box[1], right, box[3]))
    right_cap = right_cap.resize((left_end, h), RESAMPLING.BILINEAR)
    im.paste(right_cap, (w-left_end, 0))
    im.paste(ImageOps.mirror(right_cap), (0, 0))
    emit(name, im, mask_for(im.size, radius=radius), clean=True)


horizontal_splice("Wallet", (94, 85, 456, 175), 368, 19, (1277,89,1302,173))
horizontal_splice("CleanTrack", (873, 89, 1302, 173), 1212, 17)
horizontal_splice("CapacityTrack", (173, 630, 321, 663), 278, 7)

# Keep the highlights and bubbles. Replace the sample numerals with neighbouring water.
cyan = source.crop((898,104,1180,154))
clear_water = source.crop((953,104,1032,154))
cyan.paste(clear_water, (0,0))
cyan.paste(ImageOps.mirror(clear_water).resize((82,50), RESAMPLING.BILINEAR), (79,0))
cyan.paste(clear_water, (161,0))
emit("CleanFill", cyan, mask_for(cyan.size, radius=10), clean=True)
amber = source.crop((176,633,247,660))
emit("CapacityFill", amber, mask_for(amber.size, radius=6), clean=True)

# The coloured circle and gloss are sampled from the original badge. Fit a clean
# colour per scanline only where the numeral occludes the red.
badge = source.crop((446,250,499,303))
badge_pixels = np.array(badge)
for row in range(10, 43):
    shade = np.median(badge_pixels[row, [10,11,12,39,40,41]], axis=0)
    for x in range(12, 41):
        pixel = badge_pixels[row, x].astype(int)
        if pixel[0] - pixel[1] < 48 or pixel[0] < 155:
            badge_pixels[row, x] = shade
badge = Image.fromarray(badge_pixels).filter(ImageFilter.MedianFilter(3))
badge_mask = Image.new("L", (53*4,53*4))
ImageDraw.Draw(badge_mask).ellipse((8, 8, 202, 202), fill=255)
emit("Badge", badge, badge_mask.resize(badge.size, RESAMPLING.LANCZOS), clean=True)

# Recreate missing rays behind the boost cards using the source ray colours,
# alternating their opacity and fading them outward into the game.
w, h = 225, 210
y, x = np.indices((h, w), dtype=float)
radius = np.hypot((x - 112) / 110, (y - 105) / 103)
angle = (np.arctan2(y - 112, x - 110) / (2 * np.pi) + 1) % 1
colours = np.array([(255,219,38),(185,231,53),(97,221,90),(55,187,190),
                    (60,152,229),(120,93,217),(183,106,223),(242,123,105),
                    (249,164,50),(255,219,38)])
phase = angle * (len(colours)-1)
i = phase.astype(int)
pixels = (colours[i] * (1-(phase-i)[...,None]) + colours[i+1] * (phase-i)[...,None]).astype("uint8")
rays = np.where(np.sin(angle * 2 * np.pi * 24) > 0, 1, .6)
opacity = np.uint8(np.clip((1-radius)*1.58,0,1)*200*rays)
emit("Burst", Image.fromarray(pixels), Image.fromarray(opacity))

# Restore popup backgrounds below their captions from the same cards' endcaps.
challenge = source.crop((804,528,1034,697))
payout = source.crop((1052,528,1301,696))
for name, card, rgb in [
    ("ChallengeCard", challenge, (237,150,44)),
    ("PayoutCard", payout, (124,105,78)),
]:
    data = np.array(card)
    y, x = np.indices(data.shape[:2], dtype=float)
    a = np.arctan2(y - 78, x - 115)
    glow = np.clip(1 - np.hypot((x-115)/135, (y-78)/120), 0, 1)
    strength = glow * (0.45 + 0.30 * (np.sin(a*14) > 0)) if name == "ChallengeCard" else glow*.21
    replacement = np.array(rgb) + strength[..., None] * np.array([22,87,105])
    mask = mask_for(card.size, radius=22)
    core = np.array(mask_for((card.width-16,card.height-16), radius=12))
    section = data[8:-8,8:-8]
    section[core > 0] = replacement[8:-8,8:-8][core > 0]
    emit(name, Image.fromarray(data), mask, clean=True)

# Original pointer glyph for the game's existing cursor toggle.
pointer = Image.new("RGBA", (384, 384))
pen = ImageDraw.Draw(pointer)
outline = [(23, 16), (79, 45), (57, 48), (73, 72), (61, 81), (45, 59), (36, 79)]
inside = [(30, 25), (65, 43), (49, 45), (65, 71), (62, 74), (44, 49), (38, 63)]
pen.polygon([(x*4, y*4) for x,y in outline], fill="#2b2026")
pen.polygon([(x*4, y*4) for x,y in inside], fill="#fdf9f1")
pen.polygon([(x*4, y*4) for x,y in [(38,63),(44,49),(62,74),(65,71),(49,45),(53,44),(70,72),(61,79),(44,55),(36,72)]], fill="#b9bbcc")
for x0,y0,x1,y1 in [(19,8,16,5),(16,19,10,19),(23,11,23,5)]:
    pen.line((x0*4,y0*4,x1*4,y1*4), fill="#332620", width=18)
    pen.line((x0*4,y0*4,x1*4,y1*4), fill="#ffe36a", width=8)
pointer = pointer.resize((96, 96), RESAMPLING.LANCZOS)
emit("Cursor", pointer.convert("RGB"), pointer.getchannel("A"))

OUT.mkdir(parents=True, exist_ok=True)
MODULES.mkdir(parents=True, exist_ok=True)
manifest = {}
for name, img in sorted(sprites.items()):
    pixels = np.array(img)
    alpha = pixels[..., 3]
    assert len(set(alpha.flatten())) > 2, name
    assert alpha.max() == 255 or name == "Burst", name
    assert not np.any(pixels[alpha == 0]), name
    assert not np.any(alpha[[0,-1], :]) and not np.any(alpha[:,[0,-1]]), name
    img.save(OUT / f"{name}.png", optimize=True)
    rgba = img.tobytes()
    compressed = zstd.compress(rgba, level=15)
    assert zstd.decompress(compressed) == rgba
    encoded = base64.b64encode(compressed).decode("ascii")
    assert len(encoded) < 190_000, name
    (MODULES / f"{name}.luau").write_text(
        "-- Generated by tools/extract_hud.py\n"
        f"return {{ width = {img.width}, height = {img.height}, rgba = [[{encoded}]] }}\n",
        encoding="utf-8",
    )
    manifest[name] = {
        "width": img.width, "height": img.height,
        "rgba_sha256": hashlib.sha256(rgba).hexdigest(),
    }
(OUT / "manifest.json").write_text(
    json.dumps({"source_sha256": hashlib.sha256(source_path.read_bytes()).hexdigest(),
                "sprites": manifest}, indent=2) + "\n", encoding="utf-8")

