#!/usr/bin/env python3
"""Rasterise the Forma Radar mark into the launcher, adaptive and splash PNGs.

The mark is the artwork at assets/branding/forma-radar-mark.png, a PNG on
transparency. This script is the single source for every raster size, so no
generated PNG has to live in git.

    python3 tool/generate_icons.py <output-dir>

Needs Pillow (`pip install pillow`). The mark is trimmed to its own ink and
scaled per surface, so a replacement artwork needs no geometry edits here.
"""
import os
import sys

from PIL import Image, ImageDraw

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
SOURCE = os.path.join(ROOT, "assets", "branding", "forma-radar-mark.png")

# The app's own navy, not black: the icon sits next to the app's screens, and
# #00101E is the background they are drawn on.
NAVY = (0, 16, 30, 255)
WHITE = (255, 255, 255, 255)

LEGACY = [("mdpi", 48), ("hdpi", 72), ("xhdpi", 96), ("xxhdpi", 144), ("xxxhdpi", 192)]
ADAPTIVE = [("mdpi", 108), ("hdpi", 162), ("xhdpi", 216), ("xxhdpi", 324), ("xxxhdpi", 432)]
SPLASH = [("mdpi", 96), ("hdpi", 144), ("xhdpi", 192), ("xxhdpi", 288), ("xxxhdpi", 384)]


def trimmed() -> Image.Image:
    """The mark with its transparent border cut away, so scaling means ink."""
    src = Image.open(SOURCE).convert("RGBA")
    box = src.getbbox()
    if box is None:
        raise SystemExit(f"{SOURCE} is empty")
    return src.crop(box)


def mark(w: int, h: int, fraction: float, colour=None, ss: int = 4) -> Image.Image:
    """The mark centred, its trimmed width spanning `fraction` of w."""
    src = trimmed()
    W, H = w * ss, h * ss
    target_w = max(1, int(round(fraction * W)))
    target_h = max(1, int(round(src.height * (target_w / src.width))))
    if target_h > H:
        target_h = H
        target_w = max(1, int(round(src.width * (target_h / src.height))))
    scaled = src.resize((target_w, target_h), Image.LANCZOS)
    canvas = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    canvas.alpha_composite(scaled, ((W - scaled.width) // 2, (H - scaled.height) // 2))
    if colour is not None:
        # A flat silhouette in `colour`, keeping the artwork's own alpha: the
        # themed-icon layer and the monochrome layer want one ink, not the
        # artwork's greens.
        flat = Image.new("RGBA", canvas.size, colour)
        flat.putalpha(canvas.getchannel("A"))
        canvas = flat
    return canvas.resize((w, h), Image.LANCZOS)


def on_background(w: int, h: int, fraction: float) -> Image.Image:
    base = Image.new("RGBA", (w, h), NAVY)
    base.alpha_composite(mark(w, h, fraction))
    return base


def round_icon(w: int, h: int, fraction: float) -> Image.Image:
    """Pre-API-26 round icon: the mark on a navy disc."""
    ss = 4
    big = Image.new("RGBA", (w * ss, h * ss), (0, 0, 0, 0))
    ImageDraw.Draw(big).ellipse([0, 0, w * ss - 1, h * ss - 1], fill=NAVY)
    big.alpha_composite(mark(w * ss, h * ss, fraction, ss=1))
    return big.resize((w, h), Image.LANCZOS)


def main() -> None:
    out = sys.argv[1] if len(sys.argv) > 1 else "build/icon"
    os.makedirs(out, exist_ok=True)
    for dpi, px in LEGACY:
        # 74% of the width: the artwork is a circle with a tail, so it reads
        # smaller than a square mark at the same fraction.
        on_background(px, px, 0.74).save(f"{out}/ic_launcher_{dpi}_{px}.png")
        round_icon(px, px, 0.64).save(f"{out}/ic_launcher_round_{dpi}_{px}.png")
    for _, px in ADAPTIVE:
        # 56% keeps the furthest pixel inside the 33dp safe circle of the
        # 108dp adaptive canvas, tail included.
        mark(px, px, 0.56).save(f"{out}/ic_launcher_foreground_{px}.png")
        mark(px, px, 0.56, colour=WHITE).save(f"{out}/ic_launcher_monochrome_{px}.png")
    for dpi, px in SPLASH:
        mark(px, px, 0.92).save(f"{out}/splash_mark_{dpi}_{px}.png")
    on_background(512, 512, 0.74).convert("RGB").save(f"{out}/play_store_512.png")
    print(f"generated {len(os.listdir(out))} images in {out}")


if __name__ == "__main__":
    main()
