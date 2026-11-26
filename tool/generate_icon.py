"""Generate AurumX launcher icons (no external image assets required).

Run:  python tool/generate_icon.py
Outputs:
  assets/icon/aurumx_icon.png        (1024x1024, opaque dark background)
  assets/icon/aurumx_foreground.png  (1024x1024, transparent adaptive foreground)
"""

from __future__ import annotations

import math
from pathlib import Path

from PIL import Image, ImageChops, ImageDraw, ImageFilter

ROOT = Path(__file__).resolve().parents[1]
OUT = ROOT / "assets" / "icon"
SS = 4  # supersampling factor
SIZE = 1024
S = SIZE * SS


def lerp(a: float, b: float, t: float) -> float:
    return a + (b - a) * t


def make_gradient(width: int, height: int, stops: list[tuple[float, tuple[int, int, int]]]) -> Image.Image:
    img = Image.new("RGB", (1, height))
    px = img.load()
    for y in range(height):
        t = y / max(1, height - 1)
        for i in range(len(stops) - 1):
            p0, c0 = stops[i]
            p1, c1 = stops[i + 1]
            if p0 <= t <= p1:
                f = (t - p0) / max(1e-6, p1 - p0)
                px[0, y] = tuple(int(lerp(c0[k], c1[k], f)) for k in range(3))
                break
        else:
            px[0, y] = stops[-1][1]
    return img.resize((width, height))


def tapered_bar(
    p0: tuple[float, float],
    p1: tuple[float, float],
    w_max: float,
    w_min: float,
    steps: int = 80,
) -> list[tuple[float, float]]:
    """Polygon for a ribbon that is wide at the ends and narrow in the middle."""
    dx, dy = p1[0] - p0[0], p1[1] - p0[1]
    length = math.hypot(dx, dy)
    nx, ny = -dy / length, dx / length
    left: list[tuple[float, float]] = []
    right: list[tuple[float, float]] = []
    for i in range(steps + 1):
        t = i / steps
        x = p0[0] + dx * t
        y = p0[1] + dy * t
        taper = abs(2 * t - 1) ** 1.15
        w = (w_min + (w_max - w_min) * taper) / 2
        left.append((x + nx * w, y + ny * w))
        right.append((x - nx * w, y - ny * w))
    return left + right[::-1]


def build_logo(canvas: int, scale: float) -> Image.Image:
    """Return an RGBA logo layer (ring + layered X + glow) on transparency."""
    logo = Image.new("RGBA", (canvas, canvas), (0, 0, 0, 0))
    cx = cy = canvas / 2
    unit = canvas * scale

    ring_r = unit * 0.40
    ring_w = unit * 0.036
    bbox = (cx - ring_r, cy - ring_r, cx + ring_r, cy + ring_r)

    # --- ring mask -------------------------------------------------------
    ring_mask = Image.new("L", (canvas, canvas), 0)
    rd = ImageDraw.Draw(ring_mask)
    rd.ellipse(bbox, outline=255, width=int(ring_w))
    inner_r = ring_r * 0.865
    rd.ellipse(
        (cx - inner_r, cy - inner_r, cx + inner_r, cy + inner_r),
        outline=150,
        width=max(2, int(unit * 0.004)),
    )

    # --- X ribbons -------------------------------------------------------
    w_max, w_min = unit * 0.102, unit * 0.074
    inner = unit * 0.250
    p_a = ((cx - inner, cy - inner), (cx + inner, cy + inner))
    p_b = ((cx + inner, cy - inner), (cx - inner, cy + inner))

    def bar_mask(p0, p1, grow: float) -> Image.Image:
        m = Image.new("L", (canvas, canvas), 0)
        d = ImageDraw.Draw(m)
        pts = tapered_bar(p0, p1, w_max * grow, w_min * grow)
        d.polygon(pts, fill=255)
        return m

    mask_a = bar_mask(*p_a, 1.0)
    mask_b = bar_mask(*p_b, 1.0)
    mask_b_gap = bar_mask(*p_b, 1.42)

    # B passes over A with a dark separation, like an inlaid metal monogram.
    x_mask = ImageChops.add(ImageChops.subtract(mask_a, mask_b_gap), mask_b)

    logo_mask = ImageChops.add(ring_mask, x_mask)

    # --- metallic gold fill ---------------------------------------------
    gold = make_gradient(
        canvas,
        canvas,
        [
            (0.0, (255, 240, 184)),
            (0.18, (245, 215, 110)),
            (0.48, (212, 175, 55)),
            (0.78, (156, 116, 25)),
            (1.0, (92, 64, 10)),
        ],
    )

    # Diagonal sheen across the metal.
    sheen = make_gradient(
        canvas,
        canvas,
        [
            (0.0, (255, 255, 255)),
            (0.35, (255, 250, 220)),
            (0.55, (255, 255, 255)),
            (1.0, (255, 245, 200)),
        ],
    ).rotate(35, resample=Image.BICUBIC, expand=False)

    logo_rgba = Image.merge(
        "RGBA",
        (
            gold.split()[0],
            gold.split()[1],
            gold.split()[2],
            logo_mask,
        ),
    )
    sheen_layer = Image.merge(
        "RGBA",
        (
            sheen.split()[0],
            sheen.split()[1],
            sheen.split()[2],
            logo_mask.point(lambda v: int(v * 0.22)),
        ),
    )
    logo_rgba = Image.alpha_composite(logo_rgba, sheen_layer)

    # Warm bloom around the metal.
    glow_mask = logo_mask.filter(ImageFilter.GaussianBlur(canvas * 0.014))
    glow = Image.new("RGBA", (canvas, canvas), (212, 175, 55, 0))
    glow.putalpha(glow_mask.point(lambda v: int(v * 0.28)))
    logo = Image.alpha_composite(logo, glow)
    logo = Image.alpha_composite(logo, logo_rgba)

    # --- silver satellite accent ---------------------------------------
    dot_r = unit * 0.020
    angle = math.radians(-38)
    dx = cx + math.cos(angle) * ring_r
    dy = cy + math.sin(angle) * ring_r
    dot = Image.new("RGBA", (canvas, canvas), (0, 0, 0, 0))
    dd = ImageDraw.Draw(dot)
    dd.ellipse((dx - dot_r, dy - dot_r, dx + dot_r, dy + dot_r), fill=(232, 237, 244, 255))
    dd.ellipse(
        (dx - dot_r * 0.45, dy - dot_r * 0.45, dx + dot_r * 0.45, dy + dot_r * 0.45),
        fill=(255, 255, 255, 255),
    )
    logo = Image.alpha_composite(logo, dot)
    return logo


def build_icon() -> Image.Image:
    bg = Image.new("RGBA", (S, S), (8, 10, 14, 255))

    # Soft radial centre glow.
    glow = Image.new("L", (S, S), 0)
    gd = ImageDraw.Draw(glow)
    r = S * 0.42
    gd.ellipse((S / 2 - r, S / 2 - r, S / 2 + r, S / 2 + r), fill=42)
    glow = glow.filter(ImageFilter.GaussianBlur(S * 0.12))
    warm = Image.new("RGBA", (S, S), (212, 175, 55, 0))
    warm.putalpha(glow)
    bg = Image.alpha_composite(bg, warm)

    # Vignette.
    vig = Image.new("L", (S, S), 0)
    vd = ImageDraw.Draw(vig)
    vd.ellipse((-S * 0.15, -S * 0.15, S * 1.15, S * 1.15), fill=255)
    vig = vig.filter(ImageFilter.GaussianBlur(S * 0.05))
    dark = Image.new("RGBA", (S, S), (3, 4, 6, 150))
    dark.putalpha(ImageChops.invert(vig).point(lambda v: int(v * 0.75)))
    bg = Image.alpha_composite(bg, dark)

    logo = build_logo(S, scale=0.78)
    return Image.alpha_composite(bg, logo).resize((SIZE, SIZE), Image.LANCZOS)


def build_foreground() -> Image.Image:
    layer = Image.new("RGBA", (S, S), (0, 0, 0, 0))
    logo = build_logo(S, scale=0.56)
    layer = Image.alpha_composite(layer, logo)
    return layer.resize((SIZE, SIZE), Image.LANCZOS)


def main() -> None:
    OUT.mkdir(parents=True, exist_ok=True)
    icon = build_icon()
    fg = build_foreground()
    icon.save(OUT / "aurumx_icon.png")
    fg.save(OUT / "aurumx_foreground.png")
    print(f"Wrote {OUT / 'aurumx_icon.png'} ({icon.size[0]}x{icon.size[1]})")
    print(f"Wrote {OUT / 'aurumx_foreground.png'} ({fg.size[0]}x{fg.size[1]})")


if __name__ == "__main__":
    main()
