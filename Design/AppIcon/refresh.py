"""Runa's icon and opening-screen letter, made from the original ribbon renders.

The ribbon R is the original artwork (source/ribbon-dark.png, source/ribbon-light.png),
unchanged in shape and lighting. Only two things change, to match the app:

  - The background becomes the app's default (Soft): #121110 at night, #EDEBE4 by day,
    the same as the launch screen, so icon, opening and app read as one surface.
  - The salmon tail becomes the app's salmon: #F0A08A at night, #A44E39 by day, so the
    icon and the app's buttons are one colour.

Since Dec 18 the bead is taken off the R (owner: "remove the ball from the icon"); see
unbead.py. The tinted icon (source/ribbon-tinted.png, white on black) changes only there.

Writes the iOS icons (light, dark, tinted), the Mac icons, the opening screen's letter (day
and night, 2x and 3x) and preview-sizes.png.

    python3 -m pip install numpy scipy pillow
    python3 Design/AppIcon/refresh.py          (from the repo root)

How: the two renders share their geometry (within 2 px), so the ribbon's matte comes
from comparing them (triangulation matting, Smith & Blinn, "Blue Screen Matting",
SIGGRAPH 1996). Each render's old background is fitted as a smooth surface from the
frame around the letter, then swapped for the flat new colour; the ribbon's glow and
shadows stay. The tail is recoloured in Oklab (Ottosson 2020), which keeps its shading
and its highlights white.
"""
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw
from scipy import ndimage

from unbead import remove_bead

HERE = Path(__file__).resolve().parent
ROOT = HERE.parent.parent
ASSETS = ROOT / "Runa/Runa/Assets.xcassets"
ICON_SETS = [ASSETS / "AppIcon.appiconset", HERE / "AppIcon.appiconset"]
LAUNCH_SET = ASSETS / "LaunchMark.imageset"

NIGHT_BG = np.array([0x12, 0x11, 0x10], float)      # Look.soft background, night
DAY_BG = np.array([0xED, 0xEB, 0xE4], float)        # Look.soft background, day
NIGHT_SALMON = np.array([0xF0, 0xA0, 0x8A], float)  # Accent.salmon, night
DAY_SALMON = np.array([0xA4, 0x4E, 0x39], float)    # Accent.salmon, day

LUMA = np.array([0.2126, 0.7152, 0.0722])


def load(path):
    return np.asarray(Image.open(path).convert("RGB")).astype(float)


def to_image(a):
    return Image.fromarray(np.clip(np.rint(a), 0, 255).astype(np.uint8), "RGB")


dark = load(HERE / "source/ribbon-dark.png")
light = load(HERE / "source/ribbon-light.png")
H, W = dark.shape[:2]
yy, xx = np.mgrid[0:H, 0:W]


# 1. The old backgrounds, as smooth surfaces (a degree-4 polynomial per channel),
# fitted only to the frame around the letter and carried in under it. Fitting near
# the ribbon would take its own shadows (the inside of the R is in shade) for
# background, and swapping the background would then erase them.
def old_background(img, deg=4):
    u, v = (xx - 512) / 512, (yy - 512) / 512
    X = np.stack([(u ** i) * (v ** j) for i in range(deg + 1) for j in range(deg + 1 - i)], -1)
    frame = ~((xx > 170) & (xx < 905) & (yy > 150) & (yy < 870))
    field = np.empty_like(img)
    for c in range(3):
        coef, *_ = np.linalg.lstsq(X[frame], img[..., c][frame], rcond=None)
        field[..., c] = X @ coef
    return field


dark_bg, light_bg = old_background(dark), old_background(light)

# 2. The ribbon's matte: where the background shows, the two renders differ by the
# whole difference between their backgrounds; where the ribbon is, they barely
# differ. The glow and shadow around the ribbon land in between and count as
# background (kept, on the new colour), not ribbon.
ratio = np.linalg.norm(light - dark, axis=-1) / np.maximum(np.linalg.norm(light_bg - dark_bg, axis=-1), 1)
matte = np.clip((1 - ratio - 0.35) / (0.58 - 0.35), 0, 1)
matte = matte * matte * (3 - 2 * matte)
letter = ndimage.binary_opening(((dark @ LUMA) > 62) & (xx > 190) & (xx < 900) & (yy > 160) & (yy < 860), iterations=2)
matte *= ndimage.gaussian_filter(ndimage.binary_dilation(letter, iterations=34).astype(float), 4)

# The bead is a sphere, so its outline against the background is a circle: fitted to
# its upper edge in both renders (centre 499.1, 477.0, radius 25.9, within 0.4 px)
# and drawn exactly, where reading it from the renders left a faint ring.
BX, BY, BR = 499.1, 477.0, 25.9
bead_d = np.hypot(xx - BX, yy - BY)
blend = np.clip((BR + 9 - bead_d) / 4, 0, 1) * np.clip((BY + 16 - yy) / 4, 0, 1)
matte = blend * np.clip(BR + 0.5 - bead_d, 0, 1) + (1 - blend) * matte
solid = matte > 0.98


# 3. The tail: the salmon part of the ribbon, out to its edge but never into the cream.
def tail_mask(img):
    r, b = img[..., 0], img[..., 2]
    warmth = (r - b) / np.maximum(r, 1)            # cream about 0.25, salmon about 0.5
    t = (warmth > 0.38) & solid & (xx > 440) & (yy > 496)
    t = ndimage.binary_closing(ndimage.binary_opening(t, iterations=2), iterations=3)
    t |= ndimage.binary_dilation(t, iterations=3) & ~solid
    t = ndimage.gaussian_filter(t.astype(float), 0.7)
    # Fades in at the crossing, where the tail comes out from under the ribbon.
    t *= np.clip((xx - 440) / 24, 0, 1) * np.clip((yy - 496) / 12, 0, 1)
    return np.clip(t, 0, 1)


def to_oklab(rgb):
    c = np.clip(rgb / 255.0, 0, 1)
    lin = np.where(c <= 0.04045, c / 12.92, ((c + 0.055) / 1.055) ** 2.4)
    m1 = np.array([[0.4122214708, 0.5363325363, 0.0514459929],
                   [0.2119034982, 0.6806995451, 0.1073969566],
                   [0.0883024619, 0.2817188376, 0.6299787005]])
    m2 = np.array([[0.2104542553, 0.7936177850, -0.0040720468],
                   [1.9779984951, -2.4285922050, 0.4505937099],
                   [0.0259040371, 0.7827717662, -0.8086757660]])
    return np.cbrt(lin @ m1.T) @ m2.T


def from_oklab(lab):
    m2 = np.array([[1.0, 0.3963377774, 0.2158037573],
                   [1.0, -0.1055613458, -0.0638541728],
                   [1.0, -0.0894841775, -1.2914855480]])
    m1 = np.array([[4.0767416621, -3.3077115913, 0.2309699292],
                   [-1.2684380046, 2.6097574011, -0.3413193965],
                   [-0.0041960863, -0.7034186147, 1.7076147010]])
    lin = np.clip((lab @ m2.T) ** 3 @ m1.T, 0, 1)
    return np.where(lin <= 0.0031308, lin * 12.92, 1.055 * lin ** (1 / 2.4) - 0.055) * 255.0


def refresh(img, field, new_bg, salmon):
    t = tail_mask(img)
    lab = to_oklab(img)
    tail = lab[(t > 0.95) & solid]
    # The lit part of the tail (82nd percentile of lightness) lands on the salmon's
    # lightness; the tail's typical colour is turned and scaled onto the salmon's.
    goal = to_oklab(salmon[None])[0]
    k = goal[0] / np.percentile(tail[:, 0], 82)
    typical = np.median(tail[:, 1:], axis=0)
    turn = np.arctan2(goal[2], goal[1]) - np.arctan2(typical[1], typical[0])
    rot = np.array([[np.cos(turn), -np.sin(turn)], [np.sin(turn), np.cos(turn)]])
    rot *= np.hypot(*goal[1:]) / np.hypot(*typical)

    def recolour(c):
        o = to_oklab(c)
        return from_oklab(np.concatenate([np.clip(o[..., :1] * k, 0, 1), o[..., 1:] @ rot.T], -1))

    # Inside the tail every pixel is recoloured. On its edge a pixel is part tail,
    # part background: only the tail's part changes, by as much as the tail just
    # inside does, so the background's part isn't darkened into a halo. A pixel
    # that's off the line between the two (the crease beside the tail) is left alone;
    # one that's nearly all ribbon (a light rim) is recoloured as it is.
    inside = ndimage.binary_erosion(solid, iterations=1)
    _, (iy, ix) = ndimage.distance_transform_edt(~inside, return_indices=True)
    weight = ndimage.gaussian_filter(inside.astype(float), 1.5)[..., None]
    near = np.stack([ndimage.gaussian_filter(img[..., c] * inside, 1.5) for c in range(3)], -1)
    front = (near / np.maximum(weight, 1e-6))[iy, ix]
    span = front - field
    share = np.clip(np.sum((img - field) * span, -1) / np.maximum(np.sum(span * span, -1), 1), 0, 1)
    off = np.linalg.norm(img - (field + share[..., None] * span), axis=-1)
    share *= np.clip(1 - (off - 8) / 32, 0, 1)
    rim = np.clip((matte - 0.7) / 0.25, 0, 1)[..., None]
    edge = rim * (recolour(img) - img) + (1 - rim) * share[..., None] * (recolour(front) - front)
    out = img + t[..., None] * np.where(inside[..., None], recolour(img) - img, edge)

    # The background swapped. Light on it (the glow) carries over as added light;
    # shade on it (a shadow, a crease) as a share of the new colour, so a crease stays
    # a darker shade of the background instead of turning grey.
    m = matte[..., None]
    added = out + (1 - m) * (new_bg - field)
    scaled = out * (1 + (1 - m) * (new_bg / field - 1))
    shade = np.clip(((field - img) @ LUMA) / 12, 0, 1)[..., None]
    return shade * scaled + (1 - shade) * added, t


night, night_tail = refresh(dark, dark_bg, NIGHT_BG, NIGHT_SALMON)
day, day_tail = refresh(light, light_bg, DAY_BG, DAY_SALMON)

# The bead comes off. By day its glow is fainter and the edge is found by colour; the
# hidden stretch is read wider there, where its contact shadow sits on the ribbon.
night = remove_bead(night, glow=125, grain=0.5)
day = remove_bead(day, glow=110, colour=True, span=(465.0, 533.0), grain=0.55)
tinted = remove_bead(load(HERE / "source/ribbon-tinted.png"), glow=34, grain=0.45)
night_icon, day_icon, tinted_icon = to_image(night), to_image(day), to_image(tinted)


# 4. Icons. iOS: 1024 px, square, no transparency (the system rounds the corners).
# Mac: the same art in the Mac icon shape, 824 px on a 1024 canvas.
def mac_icon(art, size=1024, inset=100, radius=185.4, ss=4):
    side = size - 2 * inset
    mask = Image.new("L", (size * ss, size * ss), 0)
    ImageDraw.Draw(mask).rounded_rectangle(
        [inset * ss, inset * ss, (size - inset) * ss - 1, (size - inset) * ss - 1],
        radius=int(radius * ss), fill=255)
    mask = mask.resize((size, size), Image.LANCZOS)
    canvas = Image.new("RGBA", (size, size), (0, 0, 0, 0))
    canvas.paste(art.resize((side, side), Image.LANCZOS), (inset, inset))
    canvas.putalpha(mask)
    return canvas


mac = mac_icon(night_icon)
for folder in ICON_SETS:
    day_icon.save(folder / "icon-light.png")
    night_icon.save(folder / "icon-dark.png")
    tinted_icon.save(folder / "icon-tinted.png")
    for px in (16, 32, 64, 128, 256, 512, 1024):
        mac.resize((px, px), Image.LANCZOS).save(folder / f"mac-{px}.png")
day_icon.save(HERE / "runa-icon-light-1024.png")
night_icon.save(HERE / "runa-icon-dark-1024.png")
tinted_icon.save(HERE / "runa-icon-tinted-1024.png")


# 5. The opening screen's letter: a square around the letter, its edges fading to the
# background so it sits on the launch screen with no seam. Stored as the least alpha
# that reproduces the icon exactly on that background; it only looks right there,
# which is the only place it's used (the launch screen and OpeningCover).
CX, CY, SIDE, POINTS = 541, 507, 760, 180       # letter about 156 pt wide on screen


def launch_mark(icon, bg, name):
    x0, y0 = CX - SIDE // 2, CY - SIDE // 2
    crop = icon[y0:y0 + SIDE, x0:x0 + SIDE]
    gy, gx = np.mgrid[0:SIDE, 0:SIDE]
    edge = np.minimum.reduce([gx, gy, SIDE - 1 - gx, SIDE - 1 - gy]).astype(float)
    fade = np.clip(edge / (SIDE * 0.12), 0, 1)
    fade = (fade * fade * (3 - 2 * fade))[..., None]
    shown = crop * fade + bg * (1 - fade)
    up = np.max(np.where(shown > bg, (shown - bg) / np.maximum(255 - bg, 1), 0), -1)
    down = np.max(np.where(shown < bg, (bg - shown) / np.maximum(bg, 1), 0), -1)
    a = np.clip(np.maximum(up, down), 0, 1)[..., None]
    colour = np.where(a > 1e-4, bg + (shown - bg) / np.maximum(a, 1e-4), bg)
    rgba = Image.fromarray(np.dstack([np.clip(np.rint(colour), 0, 255),
                                      np.rint(a * 255)]).astype(np.uint8), "RGBA")
    for scale in (2, 3):
        rgba.resize((POINTS * scale,) * 2, Image.LANCZOS).save(LAUNCH_SET / f"{name}@{scale}x.png")


LAUNCH_SET.mkdir(exist_ok=True)
launch_mark(night, NIGHT_BG, "launch-night")
launch_mark(day, DAY_BG, "launch-day")


# 6. preview-sizes.png: light, dark and tinted at Home Screen sizes, each on its own
# background, as the icon will be seen.
def preview():
    tinted = tinted_icon
    rows = [("light", day_icon, (0xED, 0xEB, 0xE4), (90, 90, 90)),
            ("dark", night_icon, (0x12, 0x11, 0x10), (150, 150, 150)),
            ("tinted", tinted, (0x12, 0x11, 0x10), (150, 150, 150))]
    sizes = (180, 120, 80, 58)
    sheet = Image.new("RGB", (40 + sum(s + 40 for s in sizes) + 80, 240 * len(rows)))
    draw = ImageDraw.Draw(sheet)
    for r, (label, art, bg, ink) in enumerate(rows):
        y0 = r * 240
        draw.rectangle([0, y0, sheet.width, y0 + 240], fill=bg)
        x = 40
        for s in sizes:
            mask = Image.new("L", (s * 4, s * 4), 0)
            ImageDraw.Draw(mask).rounded_rectangle([0, 0, s * 4 - 1, s * 4 - 1], radius=int(s * 4 * 0.2237), fill=255)
            sheet.paste(art.resize((s, s), Image.LANCZOS), (x, y0 + 30 + (180 - s) // 2), mask.resize((s, s), Image.LANCZOS))
            x += s + 40
        draw.text((x, y0 + 20), label, fill=ink)
    sheet.save(HERE / "preview-sizes.png")


preview()


# 7. Check: the tail's lit part is the app's salmon.
def lit(img, t, mask):
    sel = (t > 0.95) & mask
    lab = to_oklab(img[sel])
    near = np.abs(lab[:, 0] - np.percentile(lab[:, 0], 82)) < 0.01
    return "#%02X%02X%02X" % tuple(np.rint(img[sel][near].mean(0)).astype(int))


print("tail, lit part: night", lit(night, night_tail, solid), "(target #F0A08A),",
      "day", lit(day, day_tail, solid), "(target #A44E39)")
