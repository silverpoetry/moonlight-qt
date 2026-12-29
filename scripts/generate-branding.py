"""Export launcher formats from the same foreground master used by Android.

Requires Pillow and numpy. Generated assets are checked in; normal builds do
not need Python. This is asset conversion, with no redraw of the brand artwork.
"""
import base64
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw

ROOT = Path(__file__).resolve().parents[1]
MASTER = ROOT / "branding" / "moonlight-icon-foreground.png"
SIZE = 1024
STOPS = ((23, 20, 43), (68, 54, 110), (119, 88, 166))


def main():
    foreground = Image.open(MASTER).convert("RGBA").resize((SIZE, SIZE), Image.Resampling.LANCZOS)
    yy, xx = np.mgrid[0:SIZE, 0:SIZE]
    t = (xx + yy) / (2.0 * (SIZE - 1))
    start, middle, end = (np.array(color) for color in STOPS)
    colors = np.where((t <= 0.5)[..., None],
                      start + (middle - start) * (2 * t)[..., None],
                      middle + (end - middle) * (2 * t - 1)[..., None])
    background = Image.fromarray(np.rint(colors).astype(np.uint8)).convert("RGBA")
    mask = Image.new("L", (SIZE * 4, SIZE * 4))
    ImageDraw.Draw(mask).rounded_rectangle((0, 0, SIZE * 4 - 1, SIZE * 4 - 1),
                                          radius=SIZE * 4 * 0.23, fill=255)
    background.putalpha(mask.resize((SIZE, SIZE), Image.Resampling.LANCZOS))
    background.alpha_composite(foreground)
    background.save(ROOT / "app" / "res" / "moonlight.png", optimize=True)
    background.save(ROOT / "app" / "moonlight.ico",
                    sizes=[(size, size) for size in (16, 20, 24, 32, 40, 48, 64, 128, 256)])
    background.save(ROOT / "app" / "moonlight.icns")
    encoded = base64.b64encode(MASTER.read_bytes()).decode("ascii")
    svg = f'''<svg xmlns="http://www.w3.org/2000/svg" xmlns:xlink="http://www.w3.org/1999/xlink" width="1024" height="1024" viewBox="0 0 1024 1024">
  <defs><linearGradient id="background" x1="0" y1="0" x2="1" y2="1">
    <stop offset="0" stop-color="#17142b"/><stop offset="0.5" stop-color="#44366e"/><stop offset="1" stop-color="#7758a6"/>
  </linearGradient></defs>
  <rect width="1024" height="1024" rx="235.52" fill="url(#background)"/>
  <image width="1024" height="1024" xlink:href="data:image/png;base64,{encoded}"/>
</svg>
'''
    (ROOT / "app" / "res" / "moonlight.svg").write_text(svg, encoding="utf-8")
    icon = Image.open(ROOT / "app" / "moonlight.ico")
    assert icon.ico.sizes() == {(size, size) for size in (16, 20, 24, 32, 40, 48, 64, 128, 256)}
    assert background.getpixel((0, 0))[3] == 0
    print("Exported shared Android brand: SVG, PNG, nine Windows ICO sizes, and ICNS")


if __name__ == "__main__":
    main()
