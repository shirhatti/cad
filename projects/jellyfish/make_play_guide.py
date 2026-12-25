#!/usr/bin/env python3
"""Draw the wordless play guide, jellyfish_attack_play_guide.pdf.

Renders the scenes in jellyfish_attack_play_guide_reference.scad, turns them
into line art and lays them out as numbered A4 pages. Run it again after
changing the model:

    uv run --with pillow python projects/jellyfish/make_play_guide.py

Pass a folder to also save each page there as a PNG.
"""

import math
import subprocess
import sys
import tempfile
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw, ImageFilter, ImageFont

from scripts.scad_tools import find_openscad

HERE = Path(__file__).resolve().parent
SCAD = HERE / "jellyfish_attack_play_guide_reference.scad"
PDF = HERE / "jellyfish_attack_play_guide.pdf"
TMP = None                   # folder of rendered panels, set by main()

# scene, width, height, camera (distance 0 = fit the view), orthographic
SCENES = [
    ("layout", 1600, 1200, "0,0,0,58,0,-38,0", False),
    ("spacing_ok", 1600, 700, "0,0,0,90,0,90,0", True),
    ("spacing_bad", 1600, 700, "0,0,0,90,0,90,0", True),
    ("coins", 1000, 900, "0,0,0,58,0,-35,0", False),
    ("cock", 1000, 900, "0,0,0,80,0,-78,0", False),
    ("trigger", 1400, 900, "0,0,0,70,0,-60,0", False),
    ("slam", 1400, 900, "0,0,0,70,0,-60,0", False),
    ("tunnel", 1200, 1000, "0,0,0,72,0,-22,0", False),
    ("lean_in", 700, 800, "0,0,0,90,0,90,0", True),
    ("lean_out", 700, 800, "0,0,0,90,0,90,0", True),
    ("tune_in", 900, 900, "23.5,32,96,62,0,-145,150", False),
    ("tune_out", 900, 900, "23.5,32,96,62,0,-145,150", False),
    ("car_icon", 600, 400, "0,0,0,80,0,90,0", True),
]

BG = np.array([29, 31, 33])  # the "Tomorrow Night" background
# In hue order, 30 degrees apart: must match HUE in the .scad file.
CLASSES = ["ink", "car", "track", "base", "arm", "coins", "ghost", "tower",
           "bell", "gate", "tent", "metal"]

PW, PH = 2339, 1654          # A4 landscape at 200 dpi
M = 90                       # page margin


def render(scene, mode, w, h, camera, ortho, out):
    cmd = [find_openscad(), str(SCAD), "-o", out, "-D", f'scene="{scene}"', "-D", f'mode="{mode}"',
           f"--imgsize={w},{h}", f"--camera={camera}", "--colorscheme=Tomorrow Night",
           "--projection=" + ("o" if ortho else "p"), "--render"]
    if camera.count(",") == 6 and camera.endswith(",0"):
        cmd += ["--autocenter", "--viewall"]
    r = subprocess.run(cmd, capture_output=True, text=True)
    errs = [l for l in r.stderr.splitlines() if "ERROR" in l or "WARNING" in l]
    if r.returncode or errs:
        sys.exit(f"{scene}/{mode}: {r.returncode} {errs}")


def lineart(tmp, scene, w, h, camera, ortho=False):
    """Draw one scene as line art and save it as p_<scene>.png in `tmp`."""
    out = f"{tmp}/p_{scene}.png"
    W, H = 2 * w, 2 * h
    tmp_id, tmp_sh = out + ".id.png", out + ".sh.png"
    render(scene, "id", W, H, camera, ortho, tmp_id)
    render(scene, "shade", W, H, camera, ortho, tmp_sh)
    idi = np.asarray(Image.open(tmp_id).convert("RGB")).astype(int)
    sh = np.asarray(Image.open(tmp_sh).convert("L")).astype(float)

    bg = np.abs(idi - BG).sum(-1) < 18
    hsv = np.asarray(Image.fromarray(idi.astype(np.uint8)).convert("HSV")).astype(int)
    cls = np.rint(hsv[..., 0] * 360 / 255 / 30).astype(int) % 12
    cls[bg] = -1

    def diff(a):
        e = np.zeros(a.shape, bool)
        e[1:, :] |= a[1:, :] != a[:-1, :]
        e[:, 1:] |= a[:, 1:] != a[:, :-1]
        return e

    # Crease lines: big jumps in the white render's shading.
    gy = np.zeros_like(sh); gx = np.zeros_like(sh)
    gy[1:, :] = np.abs(sh[1:, :] - sh[:-1, :])
    gx[:, 1:] = np.abs(sh[:, 1:] - sh[:, :-1])
    crease = (np.maximum(gx, gy) > 22) & ~bg
    edges = diff(cls) | crease

    ink, ghost = cls == CLASSES.index("ink"), cls == CLASSES.index("ghost")
    # Two-tone fill from the shading, like a printed manual.
    tone = np.where(sh > 150, 255, np.where(sh > 95, 238, 222)).astype(np.uint8)
    img = np.where(bg, 255, tone).astype(np.uint8)
    img[ghost] = 246
    img[ink] = 0

    e = Image.fromarray((edges * 255).astype(np.uint8)).filter(ImageFilter.MaxFilter(3))
    e = np.asarray(e) > 0
    eg = e & ghost  # ghost outlines lighter
    img[e] = 0
    img[eg] = 165
    im = Image.fromarray(img).resize((w, h), Image.LANCZOS)
    im.save(out)


def font(sz):
    for f in ["/System/Library/Fonts/Supplemental/Arial Bold.ttf", "/System/Library/Fonts/Helvetica.ttc"]:
        try:
            return ImageFont.truetype(f, sz)
        except Exception:
            pass


NUM = font(110)
SMALL = font(46)
PAGENO = font(34)


def load(name, crop_top=None):
    im = Image.open(f"{TMP}/p_{name}.png").convert("L")
    bb = Image.eval(im, lambda v: 255 if v < 250 else 0).getbbox()
    im = im.crop(bb)
    if crop_top:
        im = im.crop((0, 0, im.width, int(im.height * crop_top)))
    return im


def fit(im, w, h):
    s = min(w / im.width, h / im.height)
    return im.resize((max(1, int(im.width * s)), max(1, int(im.height * s))), Image.LANCZOS), s


def paste_center(page, im, box):
    x0, y0, x1, y1 = box
    im2, _ = fit(im, x1 - x0, y1 - y0)
    page.paste(im2, (x0 + (x1 - x0 - im2.width) // 2, y0 + (y1 - y0 - im2.height) // 2))
    return im2


def new_page(n):
    p = Image.new("L", (PW, PH), 255)
    d = ImageDraw.Draw(p)
    d.text((PW - M, PH - 50), str(n), font=PAGENO, fill=0, anchor="rs")
    return p, d


def step(d, n, x, y):
    d.text((x, y), str(n), font=NUM, fill=0)


def check(d, cx, cy, r=46):
    d.ellipse((cx - r, cy - r, cx + r, cy + r), outline=0, width=8)
    d.line([(cx - r * .45, cy + r * .02), (cx - r * .1, cy + r * .38), (cx + r * .5, cy - r * .4)], fill=0, width=12, joint="curve")


def cross(d, cx, cy, r=46):
    d.ellipse((cx - r, cy - r, cx + r, cy + r), outline=0, width=8)
    k = r * .42
    d.line([(cx - k, cy - k), (cx + k, cy + k)], fill=0, width=12)
    d.line([(cx - k, cy + k), (cx + k, cy - k)], fill=0, width=12)


def arrow(d, x0, y0, x1, y1, w=16, head=46):
    ang = math.atan2(y1 - y0, x1 - x0)
    bx, by = x1 - head * math.cos(ang), y1 - head * math.sin(ang)
    d.line([(x0, y0), (bx, by)], fill=0, width=w)
    px, py = -math.sin(ang), math.cos(ang)
    d.polygon([(x1, y1), (bx + px * head * .6, by + py * head * .6), (bx - px * head * .6, by - py * head * .6)], fill=0)


def loop_badge(d, cx, cy, n, r=70):
    d.arc((cx - r, cy - r, cx + r, cy + r), 40, 330, fill=0, width=14)
    a = math.radians(40)
    tx, ty = cx + r * math.cos(a), cy + r * math.sin(a)
    # arrow head at the arc's start, pointing along the counter-clockwise tangent
    t = (math.sin(a), -math.cos(a))
    n_ = (math.cos(a), math.sin(a))
    h = 34
    d.polygon([(tx - t[0] * h, ty - t[1] * h),
               (tx + n_[0] * h * .7, ty + n_[1] * h * .7),
               (tx - n_[0] * h * .7, ty - n_[1] * h * .7)], fill=0)
    d.text((cx, cy), str(n), font=SMALL, fill=0, anchor="mm")


def coin_callout(d, x, y, count):
    w, h = 330, 170
    d.rounded_rectangle((x, y, x + w, y + h), 24, outline=0, width=5)
    cx, cy = x + 95, y + h // 2
    for i in range(4):   # a little stack of coins
        yy = cy + 30 - i * 16
        d.ellipse((cx - 55, yy - 20, cx + 55, yy + 20), fill=255, outline=0, width=4)
    d.text((x + 175, cy), f"{count}×", font=SMALL, fill=0, anchor="lm")


def compose():
    """Lay the panels out and return the pages."""
    pages = []

    # ---- 1: cover -----------------------------------------------------------------
    p, d = new_page(1)
    paste_center(p, load("layout"), (M, M, PW - M, PH - M - 40))
    pages.append(p)

    # ---- 2: placement and weight ----------------------------------------------------
    p, d = new_page(2)
    half = PW // 2
    d.line([(half, M), (half, PH - M)], fill=200, width=3)
    step(d, 1, M, M - 20)
    ok, bad = load("spacing_ok"), load("spacing_bad")
    s = min((half - M - 220) / max(ok.width, bad.width), 480 / max(ok.height, bad.height))
    for im, y, mark in [(ok, 330, check), (bad, 940, cross)]:
        im2 = im.resize((int(im.width * s), int(im.height * s)), Image.LANCZOS)
        p.paste(im2, (M + 170, y + (480 - im2.height) // 2))
        mark(d, M + 70, y + 240)
    step(d, 2, half + 60, M - 20)
    paste_center(p, load("coins"), (half + 80, 230, PW - M, PH - M - 230))
    coin_callout(d, PW - M - 340, PH - M - 200, 24)
    pages.append(p)

    # ---- 3: play ------------------------------------------------------------------
    p, d = new_page(3)
    cw, ch = (PW - 2 * M) // 2, (PH - 2 * M) // 2
    d.line([(M + cw, M), (M + cw, PH - M)], fill=200, width=3)
    d.line([(M, M + ch), (PW - M, M + ch)], fill=200, width=3)
    for i, name in enumerate(["cock", "trigger", "slam", "tunnel"]):
        x, y = M + (i % 2) * cw, M + (i // 2) * ch
        step(d, 3 + i, x + 20, y + 5)
        paste_center(p, load(name), (x + 150, y + 30, x + cw - 30, y + ch - 30))
    loop_badge(d, PW - M - 90, PH - M - 95, 3)
    pages.append(p)

    # ---- 4: tuning ----------------------------------------------------------------
    p, d = new_page(4)
    step(d, 7, M, M - 20)
    car = load("car_icon")
    rows = [("tune_in", "lean_in", 1), ("tune_out", "lean_out", 3)]
    rh = (PH - 2 * M - 80) // 2
    for r, (tune, lean, strength) in enumerate(rows):
        y0 = M + 80 + r * rh
        if r:
            d.line([(M, y0 - 10), (PW - M, y0 - 10)], fill=200, width=3)
        paste_center(p, load(tune), (M + 150, y0 + 20, M + 720, y0 + rh - 20))
        arrow(d, M + 760, y0 + rh // 2, M + 900, y0 + rh // 2)
        paste_center(p, load(lean, crop_top=0.45), (M + 940, y0 + 20, M + 1420, y0 + rh - 20))
        arrow(d, M + 1460, y0 + rh // 2, M + 1600, y0 + rh // 2)
        # trigger strength, boxed: a car with one short push, or three long ones
        bx0, by0, bx1, by1 = M + 1650, y0 + rh // 2 - 150, PW - M, y0 + rh // 2 + 150
        d.rounded_rectangle((bx0, by0, bx1, by1), 28, outline=0, width=5)
        c2 = paste_center(p, car, (bx0 + 300, by0 + 60, bx1 - 30, by1 - 60))
        cx0 = bx0 + 300 + (bx1 - 30 - (bx0 + 300) - c2.width) // 2
        for k in range(strength):
            yy = y0 + rh // 2 + (k - (strength - 1) / 2) * 50
            ln = 90 if strength == 1 else 160
            arrow(d, cx0 - 30 - ln - 40, yy, cx0 - 30, yy, w=12, head=34)
    pages.append(p)

    return pages


def main():
    global TMP
    with tempfile.TemporaryDirectory() as TMP:
        with ThreadPoolExecutor(4) as pool:
            list(pool.map(lambda s: lineart(TMP, *s), SCENES))
        pages = [p.convert("RGB") for p in compose()]
    pages[0].save(PDF, save_all=True, append_images=pages[1:], resolution=200)
    if len(sys.argv) > 1:
        out = Path(sys.argv[1])
        out.mkdir(parents=True, exist_ok=True)
        for i, page in enumerate(pages, 1):
            page.save(out / f"page{i}.png")
    print(f"{PDF.name}: {len(pages)} pages")


if __name__ == "__main__":
    main()
