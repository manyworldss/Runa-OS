"""Turns the raw screens from take.sh and film.sh into the pictures on GitHub.

    python3 make.py <raw folder> <finished folder> <fonts folder> stills
    python3 make.py <raw folder> <finished folder> <fonts folder> films plan:20:28-50 say:12:15-22,27-30

A film is its name, its pictures a second, and the stretches to keep, in seconds. Waits are cut out.

Needs Pillow and imageio-ffmpeg (pip, in a folder of its own). The screens are Runa as it is;
this only adds a phone's edge around them, a background, and the themes' names.
"""
import math
import subprocess
import sys
from pathlib import Path

from PIL import Image, ImageChops, ImageDraw, ImageFont

raw, out, fonts = (Path(p) for p in sys.argv[1:4])
part = sys.argv[4] if len(sys.argv) > 4 else "all"
out.mkdir(parents=True, exist_ok=True)

THEMES = [("slate", "Nightfall"), ("tide", "Blue Hour"), ("grove", "Daybreak"), ("ember", "Golden Hour"), ("midnight", "Eclipse")]
W, H = 1206, 2622
EDGE = 30          # the phone's edge, in screen pixels
CORNER = 176


def screen(name):
    return Image.open(raw / f"{name}.png").convert("RGB")


def page_colour(image):
    """The page behind Runa's cards."""
    return image.getpixel((8, 1200))


def ink_colour(image):
    """The darkest (or, by night, lightest) thing on it: what Runa writes in."""
    page = sum(page_colour(image))
    small = image.crop((60, 200, 700, 380)).resize((160, 45))
    return max(small.getdata(), key=lambda c: abs(sum(c) - page))


def rounded(size, radius):
    mask = Image.new("L", (size[0] * 2, size[1] * 2), 0)
    ImageDraw.Draw(mask).rounded_rectangle((0, 0, size[0] * 2 - 1, size[1] * 2 - 1), radius * 2, fill=255)
    return mask.resize(size, Image.LANCZOS)


GLASS = rounded((W, H), CORNER)
BODY = rounded((W + 2 * EDGE, H + 2 * EDGE), CORNER + EDGE)


def phone(image, width):
    """A screen in a plain black phone, `width` pixels wide, on nothing."""
    whole = Image.new("RGBA", BODY.size, (0, 0, 0, 0))
    whole.paste(Image.new("RGBA", BODY.size, (74, 72, 80, 255)), (0, 0), BODY)
    inner = rounded((BODY.width - 8, BODY.height - 8), CORNER + EDGE - 4)
    whole.paste(Image.new("RGBA", inner.size, (12, 11, 15, 255)), (4, 4), inner)
    lit = image.convert("RGBA")
    ImageDraw.Draw(lit).rounded_rectangle((W / 2 - 188, 42, W / 2 + 188, 153), 56, fill=(0, 0, 0, 255))
    whole.paste(lit, (EDGE, EDGE), GLASS)
    return whole.resize((width, round(width * BODY.height / BODY.width)), Image.LANCZOS)


def mix(a, b, share):
    return tuple(round(x + (y - x) * share) for x, y in zip(a, b))


def land(size, paper, ink, horizon):
    """The almanac's sky and hills, the way Runa draws them, faint enough to sit behind phones."""
    scale = 2
    w, h = size[0] * scale, size[1] * scale
    canvas = Image.new("RGB", (w, h), paper)
    pen = ImageDraw.Draw(canvas)
    line = lambda share: mix(paper, ink, share)
    top = horizon * scale

    def hill(x):
        t = x / w
        return top + h * 0.045 * (math.sin(t * 5.2 + 0.6) * 0.7 + math.sin(t * 11.3 + 2.1) * 0.3)

    for y in range(0, h, 13 * scale):
        near = y / max(top, 1)
        if near < 1.1:
            pen.line((0, y, w, y), fill=line(0.03 + 0.10 * near ** 2), width=scale)
    pen.polygon([(x, hill(x)) for x in range(0, w + 8, 8)] + [(w, h), (0, h)], fill=paper)
    for x in range(-w // 6, w, 17 * scale):
        y = hill(max(0, min(w, x)))
        long = (90 + 46 * math.sin(x * 0.011)) * scale
        pen.line((x, y, x + long * 0.55, y + long), fill=line(0.20), width=scale)
    pen.line([(x, hill(x)) for x in range(0, w + 8, 8)], fill=line(0.55), width=3 * scale)
    return canvas.resize(size, Image.LANCZOS)


def place(canvas, image, x, y):
    canvas.paste(image, (round(x), round(y)), image)


def save(image, name):
    # In every colour it has. Cut down to 256, the small bright things went first: the sun
    # came out brown and Nightfall's button grey.
    image.save(out / name, optimize=True)
    print(name, image.size, f"{(out / name).stat().st_size // 1024} KB")


def hero(name, left, middle, right):
    today = screen(middle)
    paper, ink = page_colour(today), ink_colour(today)
    canvas = land((2400, 1560), paper, ink, 1010)
    small = [phone(screen(s), 590) for s in (left, right)]
    big = phone(today, 676)
    place(canvas, small[0], 1200 - 338 - 120 - 590, 170)
    place(canvas, small[1], 1200 + 338 + 120, 170)
    place(canvas, big, 1200 - 338, 48)
    save(canvas, name)


def themes(name):
    column, rows = 480, (1040, 960)
    canvas = Image.new("RGB", (column * 5, sum(rows)))
    face = ImageFont.truetype(str(fonts / "Besley-SemiBold.ttf"), 44)
    for n, (look, title) in enumerate(THEMES):
        for m, light in enumerate(("light", "dark")):
            shot = screen(f"today-{look}-{light}")
            panel = Image.new("RGB", (column, rows[m]), page_colour(shot))
            if m == 0:
                pen = ImageDraw.Draw(panel)
                pen.text((column / 2, 74), title, font=face, fill=ink_colour(shot), anchor="mm")
            place(panel, phone(shot, 392), 44, 145 if m == 0 else 65)
            canvas.paste(panel, (n * column, m * rows[0]))
    save(canvas, name)


def talking(name):
    """Every theme's picture while it listens, at night."""
    column = 480
    canvas = Image.new("RGB", (column * 5, 1040))
    face = ImageFont.truetype(str(fonts / "Besley-SemiBold.ttf"), 44)
    for n, (look, title) in enumerate(THEMES):
        shot = screen(f"listening-{look}")
        panel = Image.new("RGB", (column, 1040), page_colour(shot))
        ImageDraw.Draw(panel).text((column / 2, 74), title, font=face, fill="#FFFFFF", anchor="mm")
        place(panel, phone(shot, 392), 44, 145)
        canvas.paste(panel, (n * column, 0))
    save(canvas, name)


def stills():
    hero("hero-day.png", "week", "today-slate-light", "voice")
    hero("hero-night.png", "week-dark", "today-slate-dark", "voice-dark")
    themes("themes.png")
    for name in ("not-now", "week", "runway", "list"):
        save(phone(screen(name), 720), f"{name}.png")


def palette(frames, size=254):
    """The colours for a whole film: the ones seen most, but the bright ones first, or the sun
    and the buttons lose theirs to forty shades of paper."""
    seen = {}
    step = max(1, len(frames) // 16)
    for flat, _ in frames[::step]:
        for count, colour in flat.getcolors(1 << 24):
            seen[colour] = seen.get(colour, 0) + count
    weighed = sorted(((n ** 0.5) * (1 + (max(c) - min(c)) / 40), c) for c, n in seen.items() if n > 3)[::-1][:6000]
    total = sum(w for w, _ in weighed)
    pixels = [c for w, c in weighed for _ in range(max(1, round(w / total * 60000)))]
    strip = Image.new("RGB", (len(pixels), 1))
    strip.putdata(pixels)
    return strip.quantize(size, method=Image.Quantize.MEDIANCUT, dither=Image.Dither.NONE)


def film(name, rate, stretches, longest=1.7, width=440):
    """A moving picture: the still stretches cut short, on a clear background."""
    import imageio_ffmpeg
    folder = raw / f"{name}-frames"
    folder.mkdir(exist_ok=True)
    for old in folder.glob("*.png"):
        old.unlink()
    inside = round(W * width / BODY.width)
    # Read straight through, then picked from: jumping into a recording lands in the wrong place.
    subprocess.run([imageio_ffmpeg.get_ffmpeg_exe(), "-loglevel", "error", "-y", "-i", str(raw / f"{name}.mov"),
                    "-vf", f"fps={rate},scale={inside * 2}:-2:flags=lanczos", str(folder / "%04d.png")], check=True)
    every = sorted(folder.glob("*.png"))
    shots = [Image.open(p).convert("RGB") for start, end in stretches for p in every[int(start * rate):int(end * rate)]]
    kept, stay = [], []
    for shot in shots:
        if kept:
            moved = ImageChops.difference(shot, kept[-1]).convert("L").point(lambda v: 255 if v > 14 else 0).getbbox()
            if moved is None:
                stay[-1] += 1
                continue
        kept.append(shot)
        stay.append(1)
    times = [round(min(n / rate, longest) * 1000 / 10) * 10 for n in stay]
    times[-1] = 2200
    frames = []
    for shot in kept:
        framed = phone(shot.resize((W, H), Image.LANCZOS), width)
        solid = framed.getchannel("A").point(lambda v: 255 if v > 127 else 0)
        flat = Image.new("RGB", framed.size, (12, 11, 15))
        flat.paste(framed.convert("RGB"), (0, 0), solid)
        frames.append((flat, solid))
    colours = palette(frames)
    done = []
    for flat, solid in frames:
        page = flat.quantize(palette=colours, dither=Image.Dither.NONE)
        page.paste(255, (0, 0), ImageChops.invert(solid))
        done.append(page)
    done[0].save(out / f"{name}.gif", save_all=True, append_images=done[1:], duration=times, loop=0, transparency=255,
                 disposal=1, optimize=False)
    print(f"{name}.gif", done[0].size, len(done), "frames", sum(times) / 1000, "s", (out / f"{name}.gif").stat().st_size // 1024, "KB")


if part in ("all", "stills"):
    stills()
if part == "themes":    # after a change to the themes: only the two pictures that show them all
    themes("themes.png")
    talking("themes-talking.png")
if part in ("all", "films"):
    for entry in sys.argv[5:]:
        name, rate, kept = entry.split(":")
        film(name, int(rate), [tuple(map(float, part.split("-"))) for part in kept.split(",")])
