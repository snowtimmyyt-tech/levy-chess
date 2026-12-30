"""Draws the raised 3D button faces (assets/ui/btn_*.png), used as nine-patches."""
import os
from PIL import Image, ImageDraw, ImageFilter

OUT = os.path.join(os.path.dirname(__file__), "..", "assets", "ui")
S = 4  # draw big, shrink for smooth edges
W = H = 64


def face(name, top, bottom, side, rim, depth, down, glow=None):
    """depth: height of the visible edge. down: how far the face has been pushed."""
    img = Image.new("RGBA", (W * S, H * S), (0, 0, 0, 0))
    box = lambda y0, y1: [3 * S, y0 * S, (W - 3) * S, y1 * S]
    lower = 58  # where the button meets the table
    start = 2 + down
    end = lower - depth
    # soft shadow (or glow) under the whole thing
    halo = Image.new("RGBA", img.size, (0, 0, 0, 0))
    ImageDraw.Draw(halo).rounded_rectangle(box(start + 4, lower + 3), 12 * S, fill=glow or (0, 0, 0, 170))
    img.alpha_composite(halo.filter(ImageFilter.GaussianBlur(3 * S)))
    d = ImageDraw.Draw(img)
    d.rounded_rectangle(box(start + 4, lower), 12 * S, fill=side, outline=(0, 0, 0, 255), width=S)
    grad = Image.new("RGBA", img.size)
    g = ImageDraw.Draw(grad)
    for y in range(img.height):
        t = min(1.0, max(0.0, (y / S - start) / (end - start)))
        g.line([(0, y), (img.width, y)], fill=tuple(int(a + (b - a) * t) for a, b in zip(top, bottom)) + (255,))
    mask = Image.new("L", img.size, 0)
    ImageDraw.Draw(mask).rounded_rectangle(box(start, end), 12 * S, fill=255)
    img.paste(grad, (0, 0), mask)
    # lit rim along the top edge
    shine = Image.new("RGBA", img.size, (0, 0, 0, 0))
    ImageDraw.Draw(shine).rounded_rectangle(box(start, end), 12 * S, outline=rim, width=int(1.5 * S))
    fade = Image.new("L", img.size, 90)
    ImageDraw.Draw(fade).rectangle([0, 0, img.width, (start + 14) * S], fill=255)
    shine.putalpha(Image.composite(shine.getchannel("A"), Image.new("L", img.size, 0), fade))
    img.alpha_composite(shine)
    img.resize((W, H), Image.LANCZOS).save(os.path.join(OUT, f"btn_{name}.png"))


face("normal", (112, 34, 44), (50, 12, 22), (108, 22, 30, 255), (255, 165, 150, 255), 11, 0)
face("hover", (178, 38, 52), (92, 10, 26), (160, 20, 34, 255), (255, 215, 195, 255), 11, 0, (255, 20, 40, 190))
face("pressed", (112, 12, 24), (150, 22, 36), (96, 14, 24, 255), (255, 130, 110, 200), 3, 8)
face("disabled", (52, 42, 46), (32, 26, 30), (40, 30, 34, 255), (120, 100, 104, 160), 6, 2)
print("ok")
