#!/usr/bin/env python3
"""Draws the nine original opponent portraits, one SVG per expression."""
import pathlib

OUT = pathlib.Path(__file__).resolve().parent.parent / "assets" / "portraits"
EXPRESSIONS = ["idle", "blink", "happy", "laugh", "angry", "shock", "lose"]
LINE = "#120a0e"


def shape(d, fill, width=8, stroke=LINE):
    return f'<path d="{d}" fill="{fill}" stroke="{stroke}" stroke-width="{width}" stroke-linejoin="round" stroke-linecap="round"/>'


def oval(x, y, rx, ry, fill, width=0, stroke=LINE):
    return f'<ellipse cx="{x}" cy="{y}" rx="{rx}" ry="{ry}" fill="{fill}" stroke="{stroke}" stroke-width="{width}"/>'


def eyes(e, xs, y, r, iris, slit=False, white="#f4efe2"):
    out = ""
    for i, x in enumerate(xs):
        side = -1 if i == 0 else 1
        if e in ("blink", "laugh"):
            bend = -r * 0.7 if e == "laugh" else r * 0.35
            out += shape(f"M{x-r} {y} Q{x} {y+bend} {x+r} {y}", "none", 10)
            continue
        big = 1.25 if e == "shock" else 1.0
        out += oval(x, y, r * big, r * big, white, 7)
        pupil = r * {"shock": 0.28, "happy": 0.66}.get(e, 0.54)
        py = y + (r * 0.3 if e == "lose" else 0)
        colour = "#ff1d25" if e == "angry" else iris
        out += oval(x, py, pupil, pupil, colour)
        out += oval(x, py, pupil * (0.18 if slit else 0.45), pupil * (0.9 if slit else 0.45), LINE)
        out += oval(x - pupil * 0.35, py - pupil * 0.4, pupil * 0.22, pupil * 0.22, "#ffffff")
        if e in ("angry", "lose"):
            tilt = r * 0.75 * (side if e == "angry" else -side)
            out += shape(f"M{x-r-8} {y-r+tilt*0.5-6} L{x+r+8} {y-r-tilt*0.5-6}", "none", 16)
    return out


def mouth(e, x, y, w, teeth=False):
    if e in ("laugh", "shock"):
        h = w * (0.75 if e == "laugh" else 0.55)
        if e == "shock":
            return oval(x, y + 12, w * 0.4, h, "#35070d", 7)
        out = shape(f"M{x-w} {y-8} Q{x} {y+h*1.9} {x+w} {y-8} Z", "#35070d")
        return out + shape(f"M{x-w*0.75} {y} Q{x} {y+14} {x+w*0.75} {y} Z", "#f2ead0", 3)
    if e == "happy":
        return shape(f"M{x-w} {y-6} Q{x} {y+w*0.8} {x+w} {y-6}", "none", 10)
    if e == "lose":
        return shape(f"M{x-w*0.8} {y+22} Q{x} {y-22} {x+w*0.8} {y+22}", "none", 10)
    if e == "angry" or teeth:
        out = shape(f"M{x-w} {y} Q{x} {y-18} {x+w} {y} Q{x} {y+34} {x-w} {y} Z", "#35070d")
        zig = f"M{x-w*0.8} {y-3}" + "".join(f" l{w*0.16} {18 if i % 2 == 0 else -18}" for i in range(10))
        return out + shape(zig, "none", 6, "#f2ead0")
    return shape(f"M{x-w*0.7} {y} Q{x} {y+10} {x+w*0.7} {y}", "none", 9)


def grandmaster(e):
    s = shape("M70 504 Q90 370 200 350 L312 350 Q422 370 442 504 Z", "#17402f")
    s += shape("M204 352 L256 470 L308 352 Z", "#e8e2d0") + shape("M232 366 L280 366 L256 394 Z", "#2fbf82", 6)
    s += shape("M146 196 Q142 372 256 384 Q370 372 366 196 Q360 120 256 118 Q152 120 146 196 Z", "#d9d6c2")
    s += shape("M150 150 L362 150 L392 168 L120 168 Z", "#141018")
    s += shape("M172 152 L180 30 Q256 14 332 30 L340 152 Z", "#1c1722") + shape("M175 112 L337 112 L339 144 L173 144 Z", "#2fbf82", 5)
    s += eyes(e, (208, 304), 224, 27, "#2fbf82")
    for x in (208, 304):
        s += oval(x, 224, 42, 42, "none", 7, "#d5a534")
    s += shape("M250 224 L262 224", "none", 7, "#d5a534")
    s += shape("M256 248 L244 290 L264 292", "none", 7)
    s += shape("M256 298 Q214 290 176 318 Q214 330 256 312 Q298 330 336 318 Q298 290 256 298 Z", "#bfc0c4", 6)
    s += mouth(e, 256, 334, 34)
    return s + shape("M236 368 L256 430 L276 368 Z", "#bfc0c4", 6)


def nightmare(e):
    s = shape("M60 504 Q80 360 256 350 Q432 360 452 504 Z", "#22060c")
    for f in (1, -1):
        s += f'<g transform="translate(256 0) scale({f} 1)">' + shape("M70 160 Q170 130 168 28 Q228 96 138 214 Z", "#d8cdb0") + "</g>"
    s += shape("M126 236 Q126 110 256 112 Q386 110 386 236 Q390 330 330 372 L256 414 L182 372 Q122 330 126 236 Z", "#6e0f1d")
    s += eyes(e, (198, 314), 228, 34, "#ff5a1f", True, "#ffd9a0")
    s += shape("M240 268 L256 290 L272 268", "none", 7)
    return s + mouth(e, 256, 326, 70, True)


def watcher(e):
    s = shape("M80 504 L150 330 L256 372 L362 330 L432 504 Z", "#241446")
    for i, (x, y) in enumerate([(62, 210), (90, 100), (190, 42), (322, 42), (422, 100), (450, 210)]):
        s += oval(x, y, 24, 17 if e != "blink" else 4, "#f4efe2", 6) + oval(x, y, 8, 8 if e != "blink" else 3, "#8b4dff")
    s += oval(256, 228, 142, 142, "#35235c", 9)
    s += oval(256, 228, 118, 118, "#4a3380")
    s += eyes(e, (256,), 210, 72, "#8b4dff", True)
    return s + mouth(e, 256, 322, 36)


def cat(e):
    s = shape("M112 504 Q116 358 256 344 Q396 358 400 504 Z", "#17131a")
    s += shape("M118 190 L104 36 L218 122 Z", "#17131a") + shape("M394 190 L408 36 L294 122 Z", "#17131a")
    s += shape("M128 150 L124 76 L184 122 Z", "#7a2638", 4) + shape("M384 150 L388 76 L328 122 Z", "#7a2638", 4)
    s += oval(256, 242, 164, 138, "#1f1a23", 8)
    s += eyes(e, (192, 320), 222, 42, "#ff9d14", True, "#ffe08a")
    s += shape("M240 280 L272 280 L256 298 Z", "#c4566a", 5)
    for f in (1, -1):
        for dy in (-22, 0, 22):
            s += shape(f"M{256+f*68} {304+dy*0.4} L{256+f*222} {296+dy*1.6}", "none", 4, "#d9d2c0")
    s += mouth(e, 256, 320, 36)
    if e in ("idle", "blink"):
        s += shape("M236 325 L243 346 L250 328 Z", "#f2ead0", 3)
    return s


def executioner(e):
    s = shape("M424 504 L446 60 L470 62 L452 504 Z", "#5a331b", 6)
    s += shape("M448 66 Q372 40 362 128 Q372 204 448 172 Z", "#9a9aa6")
    s += shape("M40 504 Q62 372 160 350 L352 350 Q426 372 446 504 Z", "#3a0907")
    s += shape("M256 18 Q120 116 116 300 Q114 372 150 406 L362 406 Q398 372 396 300 Q392 116 256 18 Z", "#4a0b09")
    s += shape("M160 236 Q166 140 256 130 Q346 140 352 236 Q350 340 256 380 Q162 340 160 236 Z", "#0b0507")
    glow = "#ff2a12"
    for f in (1, -1):
        x = 256 + f * 48
        if e in ("blink", "laugh", "lose"):
            s += shape(f"M{x-26} {236+(14 if e == 'lose' else 0)} L{x+26} 236", "none", 9, glow)
        else:
            h = 30 if e == "shock" else 16
            s += shape(f"M{x-f*30} {232+(14 if e == 'angry' else 4)} L{x+f*30} {226-h/2} L{x+f*22} {232+h} Z", glow, 4, "#7a0b05")
    if e != "idle" and e != "blink":
        s += mouth(e, 256, 304, 40, e == "angry")
    return s


def gambit(e):
    s = shape("M72 504 Q96 372 196 352 L316 352 Q416 372 440 504 Z", "#f2c230")
    s += shape("M222 356 L256 416 L290 356 Z", "#14b8a6")
    s += oval(256, 236, 118, 130, "#c98d64", 8)
    s += shape("M150 190 L170 86 L204 126 L226 40 L258 108 L300 34 L310 114 L362 88 L360 196 Q256 132 150 190 Z", "#14b8a6")
    s += shape("M134 236 Q134 96 256 100 Q378 96 378 236", "none", 18, "#2b2b35")
    for x in (134, 378):
        s += shape(f"M{x-24} 214 h48 v76 h-48 Z", "#2b2b35")
    s += shape("M134 290 Q144 354 214 350", "none", 9, "#2b2b35") + oval(220, 348, 18, 13, "#e0413a", 5)
    s += eyes(e, (210, 302), 224, 27, "#5a3413")
    s += shape("M256 248 Q242 280 264 280", "none", 7)
    return s + mouth("laugh" if e == "happy" else e, 256, 310, 40)


def pudding(e):
    s = shape("M128 504 Q132 372 256 362 Q380 372 384 504 Z", "#8e9aaf")
    s += shape("M110 214 Q92 88 128 74 Q190 98 214 142 Z", "#8e9aaf") + shape("M402 214 Q420 88 384 74 Q322 98 298 142 Z", "#8e9aaf")
    s += oval(256, 250, 176, 132, "#a7b2c6", 8)
    s += oval(256, 312, 88, 60, "#f4ede2")
    s += eyes(e, (186, 326), 232, 48, "#0b0507" if e in ("laugh", "angry", "shock") else "#3c7a5e", False, "#0b0507" if e == "angry" else "#f4efe2")
    s += shape("M244 280 L268 280 L256 294 Z", "#e8708a", 4) + mouth(e, 256, 320, 30)
    for f in (1, -1):
        s += oval(256 + f * 116, 296, 26, 15, "#f29bb0")
    s += shape("M330 120 L390 86 L396 152 Z", "#f06292") + shape("M330 120 L272 92 L276 156 Z", "#f06292") + oval(332, 120, 17, 17, "#d81b60", 6)
    return s


def frostbite(e):
    s = shape("M80 504 Q100 366 256 352 Q412 366 432 504 Z", "#cfd8e3")
    s += oval(132, 130, 46, 46, "#dbe2ea", 8) + oval(380, 130, 46, 46, "#dbe2ea", 8)
    s += oval(132, 132, 22, 22, "#40485a") + oval(380, 132, 22, 22, "#40485a")
    s += oval(256, 236, 156, 136, "#e6ebf1", 8)
    for x, y, r in [(214, 134, 15), (256, 118, 11), (300, 136, 16), (134, 224, 13), (380, 228, 14), (152, 274, 10), (362, 278, 11), (150, 448, 20), (368, 456, 18)]:
        s += oval(x, y, r, r * 0.8, "none", 9, "#3d4352")
    s += oval(256, 312, 76, 52, "#ffffff")
    s += eyes(e, (196, 316), 214, 31, "#38bdf8", True)
    s += shape("M234 278 L278 278 L256 300 Z", "#46404e", 5) + mouth(e, 256, 328, 34)
    for f in (1, -1):
        for dy in (-12, 12):
            s += shape(f"M{256+f*62} {312+dy*0.4} L{256+f*190} {306+dy*2}", "none", 4, "#8b93a3")
    return s + shape("M130 366 Q256 420 382 366 L392 410 Q256 468 120 410 Z", "#1d4e79") + shape("M330 424 L378 414 L398 504 L346 504 Z", "#1d4e79")


def champion(e):
    s = shape("M76 504 Q96 370 200 350 L312 350 Q416 370 436 504 Z", "#1b2a4a")
    s += shape("M214 352 L256 424 L298 352 Z", "#e9e4d6")
    s += shape("M124 340 Q104 100 256 96 Q408 100 388 340 L332 346 L332 190 L180 190 L180 346 Z", "#c9ccd4")
    s += shape("M170 196 Q170 130 256 130 Q342 130 342 196 Q346 330 256 366 Q166 330 170 196 Z", "#e8b896")
    s += shape("M168 204 Q180 118 300 126 Q344 144 346 204 Q270 196 236 154 Q216 192 168 204 Z", "#dfe2e8")
    s += eyes(e, (214, 298), 228, 24, "#4a5a78")
    if e in ("idle", "blink"):
        for x in (214, 298):
            s += shape(f"M{x-32} 224 Q{x} 196 {x+32} 224 Z", "#e8b896", 7)
    s += shape("M256 248 L246 282 L262 284", "none", 6) + mouth("lose" if e == "idle" else e, 256, 316, 28)
    return s + shape("M322 420 L330 386 L348 406 L364 380 L378 406 L398 388 L400 424 Z", "#e0b43c", 6)


OUT.mkdir(parents=True, exist_ok=True)
for draw in (gambit, pudding, frostbite, champion, grandmaster, nightmare, watcher, cat, executioner):
    for e in EXPRESSIONS:
        svg = f'<svg xmlns="http://www.w3.org/2000/svg" width="512" height="512" viewBox="0 0 504 512">{draw(e)}</svg>'
        (OUT / f"{draw.__name__}_{e}.svg").write_text(svg)
print("portraits written")
