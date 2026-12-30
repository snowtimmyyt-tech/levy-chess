"""Draws the power button icons and the small captured-piece icons (assets/ui)."""
import os, math
OUT = os.path.join(os.path.dirname(__file__), "..", "assets", "ui")
os.makedirs(OUT, exist_ok=True)
W, R, G, Y, B, P = "#f1e6df", "#ff2a35", "#56e06a", "#ffc83d", "#48c8ff", "#c56bff"

def save(name, body, size=48):
    with open(os.path.join(OUT, name + ".svg"), "w") as f:
        f.write(f'<svg xmlns="http://www.w3.org/2000/svg" width="{size}" height="{size}" viewBox="0 0 48 48" '
                f'fill="none" stroke-linecap="round" stroke-linejoin="round">{body}</svg>\n')

def path(d, stroke=W, width=3.4, fill="none"):
    return f'<path d="{d}" stroke="{stroke}" stroke-width="{width}" fill="{fill}"/>'

def circle(x, y, r, stroke=W, fill="none", width=3.4):
    return f'<circle cx="{x}" cy="{y}" r="{r}" stroke="{stroke}" stroke-width="{width}" fill="{fill}"/>'

def pawn(x, y, s=1.0, col=W):
    return (f'<g transform="translate({x} {y}) scale({s})" fill="{col}">'
            '<circle cx="0" cy="-9" r="5.5"/><path d="M-4 -5 L4 -5 L7 8 L-7 8 Z"/>'
            '<rect x="-10" y="7" width="20" height="5" rx="2"/></g>')

def queen(x, y, s=1.0, col=W):
    return (f'<g transform="translate({x} {y}) scale({s})" fill="{col}">'
            '<path d="M-13 -10 L-7 0 L-4 -13 L0 -1 L4 -13 L7 0 L13 -10 L9 9 L-9 9 Z"/>'
            '<rect x="-11" y="9" width="22" height="5" rx="2"/></g>')

KNIGHT = "M14 42 L36 42 L35 33 C38 22 33 10 22 9 L20 4 L17 11 C13 15 9 23 8 27 L12 31 L19 26 L23 26 C22 33 15 34 14 42 Z"

save("illegal", path("M8 38 C10 12 30 8 40 14", R) + path("M32 7 L41 15 L31 21", R) + pawn(16, 33, .8))
save("twice", path("M9 12 L23 24 L9 36", G, 5) + path("M25 12 L39 24 L25 36", G, 5))
save("queens", queen(13, 29, .72, Y) + queen(35, 29, .72, Y) + queen(24, 17, .8, W))
save("zap", path("M28 4 L12 27 L23 27 L19 44 L36 19 L25 19 Z", R, 2.5, R))
save("laser_all", "".join(path(f"M24 6 L{x} 43", R, 3) for x in (6, 15, 24, 33, 42)) + circle(24, 7, 5, W, R, 2))
save("bomb", circle(21, 29, 13, W, "#555055") + path("M30 20 L36 14", W) + path("M36 14 C38 8 42 8 43 6", Y) + circle(43, 6, 3, R, Y, 2))
save("steal", path("M10 18 C15 7 33 7 38 18", P) + path("M39 9 L38 19 L29 17", P) + path("M38 32 C33 43 15 43 10 32", P) + path("M9 41 L10 31 L19 33", P) + circle(24, 25, 5, P, P))
save("raise", path("M8 42 L40 42", W) + path("M14 42 L14 22 C14 8 34 8 34 22 L34 42", G) + path("M24 18 L24 34 M18 24 L30 24", G))
save("curse", queen(14, 17, .62, P) + path("M24 20 L33 29 M33 22 L33 29 L26 29", P) + pawn(36, 36, .72))
save("crown", path("M7 36 L5 12 L16 22 L24 7 L32 22 L43 12 L41 36 Z", Y, 3, "#8a6410") + path("M9 43 L39 43", Y))
save("clone", pawn(18, 25, 1.0, "#8aa6b8") + pawn(31, 30, 1.0, B))
save("meteor", circle(31, 31, 10, Y, R) + path("M6 8 L22 22 M15 5 L29 19 M5 19 L19 31", Y))
save("quake", path("M4 14 L12 8 L20 18 L28 6 L36 16 L44 10", Y) + path("M24 20 L19 29 L28 33 L22 44", R) + path("M5 40 L14 36 M34 36 L43 40", W))
save("shove", path("M24 34 L24 8 M14 18 L24 7 L34 18", B, 5) + path("M10 42 L38 42", W, 4))
save("delete", "".join(f'<rect x="{8+i*8}" y="{8+j*8}" width="8" height="8" fill="{W if (i+j)%2==0 else "#554a4a"}"/>' for i in range(4) for j in range(4)) + path("M6 6 L42 42 M42 6 L6 42", R, 5))
save("knights", path(KNIGHT, W, 2, "#d9cfc8") + circle(19, 18, 2, "#222", "#222", 1) + path("M38 6 L38 18 M32 12 L44 12", G))
save("swap", pawn(12, 33, .85) + pawn(36, 33, .85, R) + path("M11 12 C18 4 30 4 37 12 M37 5 L37 12 L30 12", Y))
save("wall", "".join(f'<rect x="{x}" y="{y}" width="12" height="9" rx="1.5" fill="#b9543f" stroke="{W}" stroke-width="1.5"/>'
                     for y, xs in ((14, (5, 18, 31)), (24, (11, 24)), (34, (5, 18, 31))) for x in xs))

# captured pieces, in both colours
SHAPES = {
    "1": '<circle cx="24" cy="15" r="8"/><path d="M18 21 L30 21 L34 36 L14 36 Z"/>',
    "2": f'<path d="{KNIGHT}"/>',
    "3": '<circle cx="24" cy="7" r="3.5"/><path d="M24 10 C36 18 34 28 29 33 L19 33 C14 28 12 18 24 10 Z"/>',
    "4": '<path d="M11 8 L18 8 L18 13 L21 13 L21 8 L27 8 L27 13 L30 13 L30 8 L37 8 L37 18 L32 20 L33 36 L15 36 L16 20 L11 18 Z"/>',
    "5": '<path d="M7 11 L15 24 L19 7 L24 22 L29 7 L33 24 L41 11 L34 36 L14 36 Z"/>',
}
for kind, shape in SHAPES.items():
    for colour, fill, edge in (("w", "#f4ece2", "#5a4a44"), ("b", "#17100f", "#b48a86")):
        save(colour + kind, f'<g fill="{fill}" stroke="{edge}" stroke-width="2.5">{shape}<rect x="10" y="37" width="28" height="7" rx="2"/></g>', 26)
print("wrote", len(os.listdir(OUT)), "files")
