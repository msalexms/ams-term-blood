"""Makes the icons of the program from assets/icon-1024.png: python tools/icon.py

The picture has blood running over the glass. Below 100 pixels that hides the prompt, so the small
sizes are drawn here: the same frame, glass and prompt, without it.
"""
import base64, io, os
from PIL import Image, ImageDraw, ImageFilter

HERE = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
S = 1024


def mask(box, r):
    m = Image.new("L", (S, S), 0)
    ImageDraw.Draw(m).rounded_rectangle(box, r, fill=255)
    return m


def small(size):
    out = Image.new("RGBA", (S, S))
    ramp = Image.linear_gradient("L").resize((S, S))
    frame = Image.composite(Image.new("RGB", (S, S), (142, 0, 6)), Image.new("RGB", (S, S), (240, 14, 20)), ramp)
    out.paste(frame, (0, 0), mask((24, 24, 1000, 1000), 236))
    edge = 118 if size > 24 else 104
    glass = Image.composite(Image.new("RGB", (S, S), (6, 3, 4)), Image.new("RGB", (S, S), (34, 10, 12)), ramp)
    out.paste(glass, (0, 0), mask((edge, edge, S - edge, S - edge), 160))
    lines = Image.new("RGBA", (S, S))
    d = ImageDraw.Draw(lines)
    w = 84 if size > 32 else 100
    ink = (255, 74, 62, 255)
    points = [(296, 330), (490, 512), (296, 694)]
    d.line(points, fill=ink, width=w, joint="curve")
    d.line([(560, 700), (748, 700)], fill=ink, width=w)
    for x, y in points + [(560, 700), (748, 700)]:
        d.ellipse((x - w / 2, y - w / 2, x + w / 2, y + w / 2), fill=ink)
    if size >= 48:
        out.alpha_composite(lines.filter(ImageFilter.GaussianBlur(34)))
    out.alpha_composite(lines)
    return out.resize((size, size), Image.LANCZOS)


def large(size):
    im = Image.open(os.path.join(HERE, "assets", "icon-1024.png")).convert("RGBA")
    return im.crop((94, 94, 930, 930)).resize((size, size), Image.LANCZOS)


def at(size):
    return large(size) if size >= 100 else small(size)


def png(size):
    b = io.BytesIO()
    at(size).save(b, "PNG", optimize=True)
    return b.getvalue()


def main():
    sizes = [16, 20, 24, 32, 40, 48, 64, 128, 256]
    ims = [at(s) for s in sizes]
    ims[-1].save(os.path.join(HERE, "icon.ico"), sizes=[(s, s) for s in sizes], append_images=ims[:-1])
    large(256).save(os.path.join(HERE, "assets", "icon-256.png"), optimize=True)
    with open(os.path.join(HERE, "app", "logo_art.blood"), "w", encoding="utf8", newline="\n") as f:
        f.write("/// The logo of the program, a PNG of 160 pixels that tools/icon.py writes: don't edit it.\nnamespace amsterm\n\n")
        f.write('priv const BT_LOGO: str = "%s"\n' % base64.b64encode(png(160)).decode())
    with open(os.path.join(HERE, "linux", "ams-term-blood.svg"), "w", encoding="utf8", newline="\n") as f:
        f.write('<svg xmlns="http://www.w3.org/2000/svg" xmlns:xlink="http://www.w3.org/1999/xlink" viewBox="0 0 256 256" width="256" height="256">\n'
                '  <!-- Written by tools/icon.py. -->\n'
                '  <image width="256" height="256" xlink:href="data:image/png;base64,%s"/>\n</svg>\n' % base64.b64encode(png(256)).decode())


if __name__ == "__main__":
    main()
