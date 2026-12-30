#!/usr/bin/env python3
"""Synthesises every sound and the icon. All output is original. Needs numpy + Pillow."""
import wave, pathlib
import numpy as np
from PIL import Image, ImageDraw

ROOT = pathlib.Path(__file__).resolve().parent.parent / "assets"
SR = 22050
rng = np.random.default_rng(13)

def t(d): return np.arange(int(SR * d)) / SR
def sine(f, d): return np.sin(2 * np.pi * f * t(d))
def noise(d): return rng.uniform(-1, 1, int(SR * d))
def decay(x, k): return x * np.exp(-k * np.arange(len(x)) / SR)
def sweep(a, b, d):
    f = np.linspace(a, b, int(SR * d))
    return np.sin(2 * np.pi * np.cumsum(f) / SR)
def lowpass(x, n): return np.convolve(x, np.ones(n) / n, mode="same")
def fade(x, a=0.01, r=0.05):
    x = x.copy(); na, nr = int(SR * a), int(SR * r)
    x[:na] *= np.linspace(0, 1, na); x[-nr:] *= np.linspace(1, 0, nr); return x
def mix(buf, x, at):
    i = int(at * SR) % len(buf)
    idx = (i + np.arange(len(x))) % len(buf)   # wrap so loops are seamless
    np.add.at(buf, idx, x)

def save(name, x, peak=0.8):
    x = x / (np.max(np.abs(x)) + 1e-9) * peak
    with wave.open(str(ROOT / "audio" / f"{name}.wav"), "wb") as w:
        w.setnchannels(1); w.setsampwidth(2); w.setframerate(SR)
        w.writeframes((x * 32767).astype("<i2").tobytes())

def hz(n): return 440 * 2 ** ((n - 69) / 12)

def bell(n, d=2.5):
    f = hz(n)
    return fade(decay(sine(f, d) + .5 * sine(f * 2.76, d) + .2 * sine(f * 5.4, d), 2.2))

def pad(n, d):
    f = hz(n)
    x = sine(f, d) + sine(f * 1.006, d) + .3 * sine(f * 2.003, d)
    return x * np.sin(np.pi * np.arange(len(x)) / len(x)) ** 2

def music_menu():
    d = 16.0; b = np.zeros(int(SR * d))
    for i, root in enumerate([38, 34, 36, 33]):
        for n in (root, root + 7, root + 15):
            mix(b, pad(n, 6.0) * .5, i * 4 - 1)
    for i, n in enumerate([74, 77, 76, 69, 70, 74, 73, 69]):
        mix(b, bell(n) * .35, i * 2 + .5)
    save("music_menu", b, .6)

def music_game():
    d = 16.0; b = np.zeros(int(SR * d))
    for i in range(4):
        for n in (26, 33, 38 if i % 2 == 0 else 39):
            mix(b, pad(n, 6.0), i * 4 - 1)
    for i in range(16):
        mix(b, decay(sine(52, .5), 9) * 1.4, i)
        mix(b, decay(sine(48, .5), 9), i + .28)
    for i, n in enumerate([62, 63, 69, 68]):
        mix(b, bell(n, 3.0) * .2, i * 4 + 2)
    save("music_game", b, .45)

def music_laser():
    d = 8.0; b = np.zeros(int(SR * d))
    seq = [38, 38, 50, 38, 39, 38, 45, 44]
    for i in range(64):
        f = hz(seq[i % 8])
        saw = 2 * ((t(.12) * f) % 1) - 1
        mix(b, fade(decay(lowpass(saw, 6), 14), .002, .02), i * .125)
    for i in range(16):
        mix(b, decay(sweep(120, 35, .3), 8) * 2, i * .5)
        mix(b, decay(noise(.08), 50) * .4, i * .5 + .25)
    save("music_laser", b, .6)

def ambient():
    d = 12.0; n = int(SR * d)
    wind = lowpass(noise(d + 1), 90)[:n]
    wind *= .6 + .4 * np.sin(2 * np.pi * 2 * np.arange(n) / n)
    b = wind * 3 + sine(41, d) * .25
    b[:2000] *= np.linspace(0, 1, 2000); b[-2000:] *= np.linspace(1, 0, 2000)
    for at in (2.3, 7.9):
        mix(b, decay(sweep(900, 620, 1.5), 3) * .06, at)
    save("ambient", b, .4)

ROOT.joinpath("audio").mkdir(parents=True, exist_ok=True)
music_menu(); music_game(); music_laser(); ambient()
save("click", decay(sine(520, .08) + noise(.08) * .3, 60), .5)
def knock(f, d, k):  # a wooden piece set down: body, two overtones and a click
    body = sine(f, d) + .5 * sine(f * 2.31, d) + .25 * sine(f * 3.89, d)
    return fade(decay(body, k) + decay(noise(d), 220) * .6, .001, .02)
save("move", knock(170, .18, 32))
save("capture", decay(sweep(220, 60, .35) + lowpass(noise(.35), 3) * .8, 12))
save("check", np.concatenate([decay(sine(hz(81), .18), 8), decay(sine(hz(87), .5), 6)]))
save("castle", np.concatenate([knock(170, .12, 38), knock(150, .16, 34)]))
save("charge", fade(sweep(120, 1400, .9) * np.linspace(.1, 1, int(SR * .9))))
save("laser", fade(decay(sweep(1800, 180, .45) + np.sign(sweep(900, 90, .45)) * .4 + noise(.45) * .2, 5), .002, .05))
save("hit", decay(sweep(160, 30, .6) * 2 + noise(.6), 7))
scream = (np.sign(sweep(700, 1150, .9)) * .5 + np.sign(sweep(733, 1010, .9)) * .5 + noise(.9))
save("jumpscare", fade(decay(scream, 2.0), .001, .2), .9)
save("glitch", fade(np.repeat(rng.uniform(-1, 1, 160), 40) * np.sign(sine(60, 6400 / SR)), .002, .01), .4)
save("brilliant", sum(np.pad(bell(n, 1.2), (int(SR * .09 * i), int(SR * .09 * (3 - i)))) for i, n in enumerate([74, 78, 81, 86])))
save("blunder", fade(np.sign(sweep(160, 70, .6)) * .5, .01, .2), .5)
save("win", sum(np.pad(bell(n, 2.0), (int(SR * .18 * i), int(SR * .18 * (3 - i)))) for i, n in enumerate([62, 66, 69, 74])))
save("lose", fade(decay(sweep(220, 40, 2.5) + sweep(233, 43, 2.5) + lowpass(noise(2.5), 30), 1.2), .01, .5))
# Opponent voices: a short wordless sound for each reaction.
for name, a, b_, d in [("voice_grandmaster", 150, 120, .4), ("voice_nightmare", 95, 60, .7),
                       ("voice_watcher", 420, 520, .6), ("voice_cat", 650, 420, .5), ("voice_executioner", 70, 48, .9)]:
    f = np.linspace(a, b_, int(SR * d)) * (1 + .04 * np.sin(2 * np.pi * 9 * t(d)))
    ph = np.cumsum(f) / SR
    v = sum(np.sin(2 * np.pi * h * ph) / h for h in (1, 2, 3, 5))
    save(name, fade(v, .05, .15), .5)

save("splat", decay(lowpass(noise(.4), 14) * 3 + sweep(140, 45, .4), 11), .7)

beat = decay(sine(55, .3), 16)
save("heartbeat", np.concatenate([beat, np.zeros(int(SR * .06)), beat * .7, np.zeros(int(SR * .2))]), .9)

# Icon: a black crowned king with red eyes.
S = 256
im = Image.new("RGBA", (S, S), (0, 0, 0, 0)); g = ImageDraw.Draw(im)
g.rounded_rectangle((4, 4, 252, 252), 44, fill=(24, 6, 10, 255), outline=(190, 20, 35, 255), width=8)
ink = (222, 214, 196, 255)
g.rectangle((119, 26, 137, 74), fill=ink); g.rectangle((103, 40, 153, 56), fill=ink)
g.polygon([(70, 80), (186, 80), (164, 190), (92, 190)], fill=ink)
g.rounded_rectangle((60, 188, 196, 224), 10, fill=ink)
for x in (104, 152):
    g.polygon([(x - 18, 112), (x + 18, 122 if x < 128 else 102), (x + 12, 134), (x - 12, 134)] if x < 128 else
              [(x - 18, 122), (x + 18, 112), (x + 12, 134), (x - 12, 134)], fill=(235, 25, 35, 255))
g.line([(96, 164), (108, 154), (118, 168), (128, 154), (138, 168), (148, 154), (160, 164)], fill=(24, 6, 10, 255), width=6)
im.save(ROOT / "icon.png")
im.save(ROOT / "icon.ico", sizes=[(s, s) for s in (16, 32, 48, 64, 128, 256)])
print("assets written")
