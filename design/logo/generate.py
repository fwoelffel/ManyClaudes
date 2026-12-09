"""Writes the logo SVGs: two avatars, the front one carrying an asterisk.

Run `python3 design/logo/generate.py`; see README.md in this folder for the PNG and .icns step.
"""
import math
import pathlib

OUT = pathlib.Path(__file__).parent

BACK_COLOR = "#2A9F94"
FRONT_COLOR = "#7C83F7"
TILE_TOP, TILE_BOTTOM = "#33365A", "#15162B"


def n(value):
    return f"{value:.2f}".rstrip("0").rstrip(".")


def circle(cx, cy, r):
    return f"M{n(cx)} {n(cy - r)}A{n(r)} {n(r)} 0 1 1 {n(cx)} {n(cy + r)}A{n(r)} {n(r)} 0 1 1 {n(cx)} {n(cy - r)}Z"


def crescent(back_center, back_radius, front_center, exclusion_radius):
    """The back circle minus the front circle grown by the gap: the visible sliver of the second avatar."""
    dx, dy = back_center[0] - front_center[0], back_center[1] - front_center[1]
    d = math.hypot(dx, dy)
    a = (exclusion_radius**2 - back_radius**2 + d**2) / (2 * d)
    h = math.sqrt(exclusion_radius**2 - a**2)
    ux, uy = dx / d, dy / d
    px, py = front_center[0] + a * ux, front_center[1] + a * uy
    p1 = (px + h * uy, py - h * ux)
    p2 = (px - h * uy, py + h * ux)
    angle = lambda p: math.atan2(p[1] - back_center[1], p[0] - back_center[0])
    large = 1 if (angle(p2) - angle(p1)) % (2 * math.pi) > math.pi else 0
    return (f"M{n(p1[0])} {n(p1[1])}A{n(back_radius)} {n(back_radius)} 0 {large} 1 {n(p2[0])} {n(p2[1])}"
            f"A{n(exclusion_radius)} {n(exclusion_radius)} 0 0 0 {n(p1[0])} {n(p1[1])}Z")


def asterisk(cx, cy, arm, half_width):
    """Six round-ended arms as one outline, so it cuts cleanly out of the circle with even-odd fill."""
    inner = half_width / math.sin(math.radians(30))
    parts = []
    for k in range(6):
        theta = math.radians(-90 + 60 * k)
        d = (math.cos(theta), math.sin(theta))
        p = (-d[1], d[0])
        tip_a = (cx + arm * d[0] - half_width * p[0], cy + arm * d[1] - half_width * p[1])
        tip_b = (cx + arm * d[0] + half_width * p[0], cy + arm * d[1] + half_width * p[1])
        bisector = theta + math.radians(30)
        notch = (cx + inner * math.cos(bisector), cy + inner * math.sin(bisector))
        parts.append(f"{'M' if k == 0 else 'L'}{n(tip_a[0])} {n(tip_a[1])}"
                     f"A{n(half_width)} {n(half_width)} 0 0 1 {n(tip_b[0])} {n(tip_b[1])}"
                     f"L{n(notch[0])} {n(notch[1])}")
    return "".join(parts) + "Z"


# Front avatar centred on the canvas; the back one smaller and closer, so only a sliver shows.
REGULAR = dict(front=(128, 128), radius=72, back=(164, 92), back_radius=66, gap=12, arm=28, half_width=7)
# 16–32 px: wider gap and longer arms, so neither fills in; thicker arms blur into a blot.
SMALL = dict(front=(128, 128), radius=72, back=(164, 92), back_radius=66, gap=16, arm=34, half_width=8)


def shapes(spec):
    back = crescent(spec["back"], spec["back_radius"], spec["front"], spec["radius"] + spec["gap"])
    front = circle(*spec["front"], spec["radius"]) + asterisk(*spec["front"], spec["arm"], spec["half_width"])
    return back, front


def symbol(spec, title):
    back, front = shapes(spec)
    return (f'<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 256 256"><title>{title}</title>\n'
            f'<path fill="#000" d="{back}"/>\n'
            f'<path fill="#000" fill-rule="evenodd" d="{front}"/>\n</svg>\n')


def app_icon(spec, title):
    """macOS icon grid: 824 px rounded tile on a 1024 canvas, symbol scaled 3.2× into it."""
    back, front = shapes(spec)
    return (f'<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 1024 1024"><title>{title}</title>\n'
            f'<defs><linearGradient id="tile" x1="0" y1="0" x2="0" y2="1">'
            f'<stop offset="0" stop-color="{TILE_TOP}"/><stop offset="1" stop-color="{TILE_BOTTOM}"/></linearGradient></defs>\n'
            f'<rect x="100" y="100" width="824" height="824" rx="185" fill="url(#tile)"/>\n'
            f'<g transform="translate(102.4 102.4) scale(3.2)">\n'
            f'<path fill="{BACK_COLOR}" d="{back}"/>\n'
            f'<path fill="{FRONT_COLOR}" fill-rule="evenodd" d="{front}"/>\n</g>\n</svg>\n')


FILES = {
    "symbol.svg": symbol(REGULAR, "ManyClaudes — symbol"),
    "symbol-small.svg": symbol(SMALL, "ManyClaudes — symbol, 16–32 px"),
    "app-icon.svg": app_icon(REGULAR, "ManyClaudes — app icon"),
    "app-icon-small.svg": app_icon(SMALL, "ManyClaudes — app icon, 16–32 px"),
}

if __name__ == "__main__":
    for name, svg in FILES.items():
        (OUT / name).write_text(svg)
        print(f"wrote {OUT / name}")
