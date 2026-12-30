#!/usr/bin/env python3
"""Makes the sounds of the starter kit from noise and waves, in ../sfx. The cursor, select and cancel ones are older, and
come from elsewhere.

    apt install ffmpeg
    pip install numpy
    python3 make_sounds.py            # everything
    python3 make_sounds.py hit miss   # only these
"""
import subprocess
import sys
import wave
from pathlib import Path

import numpy as np

OUT = Path(__file__).resolve().parent.parent / "sfx"
RATE = 32000
rng = np.random.default_rng(1)


# --- Pieces ---
def time(seconds):
    return np.arange(round(seconds * RATE)) / RATE


def noise(seconds):
    return rng.uniform(-1, 1, round(seconds * RATE))


def fall(seconds, speed=5.0, rise=0.002):
    """Loud at once, and then weaker."""
    t = time(seconds)
    return np.minimum(t / rise, 1) * np.exp(-speed * t / seconds) * np.minimum((seconds - t) / 0.01, 1)


def arch(seconds, top=0.5):
    """From nothing to nothing, with the top at a part of the time."""
    x = time(seconds) / seconds
    return np.where(x < top, np.sin(np.pi / 2 * x / top), np.cos(np.pi / 2 * (x - top) / (1 - top))) ** 2


def tone(seconds, start, end=None, shape="sine"):
    """A wave that goes from a pitch to another."""
    x = time(seconds) / seconds
    end = start if end is None else end
    phase = np.cumsum(start * (end / start) ** x) / RATE
    if shape == "square":
        return np.sign(np.sin(2 * np.pi * phase)) * 0.6
    if shape == "saw":
        return 2 * (phase % 1) - 1
    return np.sin(2 * np.pi * phase)


def band(sound, low, high):
    """Keeps the part between two pitches. Each of them can be a list, one value for each moment, to move."""
    if np.isscalar(low) and np.isscalar(high):
        spectrum = np.fft.rfft(sound)
        pitches = np.fft.rfftfreq(len(sound), 1 / RATE)
        spectrum *= 1 / (1 + (low / np.maximum(pitches, 1)) ** 4) / (1 + (pitches / high) ** 4)
        return np.fft.irfft(spectrum, len(sound))
    size = 512
    window = np.hanning(size + 1)[:-1]
    padded = np.concatenate([np.zeros(size), sound, np.zeros(size)])
    result = np.zeros(len(padded))
    low, high = np.broadcast_to(low, len(sound)), np.broadcast_to(high, len(sound))
    for at in range(0, len(padded) - size, size // 2):
        i = min(max(at - size // 2, 0), len(sound) - 1)
        result[at:at + size] += band(padded[at:at + size] * window, float(low[i]), float(high[i]))
    return result[size:size + len(sound)]


def sweep(seconds, *points):
    return np.interp(np.linspace(0, 1, round(seconds * RATE)), np.linspace(0, 1, len(points)), points)


def metal(seconds, pitch, speed=6.0, parts=(1, 2.76, 5.4, 8.93, 11.34, 4.07)):
    """A struck bar: its parts aren't in tune, and the high ones end first."""
    return sum(tone(seconds, pitch * part) * fall(seconds, speed * (1 + i * 0.5)) / (1 + i * 0.6) for i, part in enumerate(parts) if pitch * part < RATE / 2.2)


def bell(seconds, pitch, speed=5.0):
    return tone(seconds, pitch) * fall(seconds, speed) + 0.35 * tone(seconds, pitch * 2.01) * fall(seconds, speed * 1.6) + 0.12 * tone(seconds, pitch * 4.2) * fall(seconds, speed * 3)


def mix(seconds, *layers):
    """Puts together layers of (start, volume, sound)."""
    result = np.zeros(round(seconds * RATE))
    for start, volume, sound in layers:
        at = round(start * RATE)
        part = sound[:len(result) - at]
        result[at:at + len(part)] += part * volume
    return result


def echo(sound, seconds=0.5, amount=0.25):
    """A small room."""
    tail = noise(seconds) * np.exp(-6 * time(seconds) / seconds)
    tail = band(tail, 200, 5000)
    size = len(sound) + len(tail)
    wet = np.fft.irfft(np.fft.rfft(sound, size) * np.fft.rfft(tail, size), size)
    dry = np.concatenate([sound, np.zeros(len(tail))])
    return dry + wet / max(np.abs(wet).max(), 1e-6) * amount * np.abs(sound).max()


def crackle(seconds, amount, low=800, high=7000):
    """Sparks, `amount` of them each second."""
    sound = np.zeros(round(seconds * RATE))
    for at in rng.integers(0, len(sound) - 400, round(amount * seconds)):
        size = rng.integers(40, 300)
        sound[at:at + size] += rng.uniform(-1, 1, size) * np.exp(-6 * np.arange(size) / size) * rng.uniform(0.2, 1) ** 2
    return band(sound, low, high)


def close(sound, seconds):
    """Makes it repeat: what is left at the end goes over the start."""
    size = round(seconds * RATE)
    fade = len(sound) - size
    amount = np.sqrt(np.linspace(0, 1, fade))
    result = sound[:size].copy()
    result[:fade] = result[:fade] * amount + sound[size:] * amount[::-1]
    return result


# --- Menus ---
def denied(): return mix(0.24, (0, 1, band(tone(0.09, 165, shape="square"), 100, 1500) * fall(0.09, 2)), (0.12, 1, band(tone(0.11, 147, shape="square"), 100, 1500) * fall(0.11, 2.5)))
def text(): return mix(0.04, (0, 1, band(tone(0.035, 520, 480, "square"), 200, 2200) * fall(0.035, 4)))
def equip(): return echo(mix(0.35, (0, 0.6, band(noise(0.08), 700, 5000) * fall(0.08)), (0.05, 0.7, metal(0.28, 1150, 7)), (0.03, 0.5, tone(0.06, 200, 120) * fall(0.06))), 0.25, 0.15)
def buy(): return mix(0.5, *[(at, volume, metal(0.3, pitch, 6, (1, 1.52, 2.43, 3.1))) for at, volume, pitch in ((0, 0.8, 3100), (0.07, 0.7, 3650), (0.13, 1, 3300), (0.22, 0.5, 4100))])


def save():
    return echo(mix(1.3, *[(i * 0.075, 0.6 + i * 0.04, bell(0.8, pitch, 4)) for i, pitch in enumerate((784, 988, 1175, 1568, 1976, 2349))]), 0.9, 0.4)


# --- Map ---
def steps(low, high, thump, grit):
    def make():
        seconds = 0.16
        return mix(seconds, (0, 0.9, tone(0.07, thump, thump * 0.55) * fall(0.07, 4)), (0, 0.8, band(noise(0.05), low, high) * fall(0.05, 5)),
                   (0.03, grit, band(noise(0.12), low, high * 1.3) * arch(0.12, 0.3)))
    return make


step_grass = steps(1500, 6000, 95, 0.75)
step_dirt = steps(500, 2600, 110, 0.4)
step_stone = steps(1300, 5200, 170, 0.15)


def step_water():
    """A splash, and the drops that fall back."""
    drops = [(at, volume, tone(0.035, pitch, pitch * 1.7) * fall(0.035)) for at, volume, pitch in ((0.07, 0.3, 620), (0.12, 0.22, 900), (0.17, 0.16, 760))]
    return mix(0.32, (0, 0.5, tone(0.09, 120, 60) * fall(0.09, 4)), (0, 0.9, band(noise(0.26), 500, np.linspace(5200, 1100, round(0.26 * RATE))) * arch(0.26, 0.18)), *drops)


def hoof():
    """Two knocks of wood on the ground, so close that they are one."""
    knock = lambda pitch: tone(0.05, pitch, pitch * 0.6) * fall(0.05, 5)
    return mix(0.14, (0, 1, knock(330)), (0.012, 0.6, knock(210)), (0, 0.8, tone(0.08, 95, 55) * fall(0.08, 4)), (0.004, 0.35, band(noise(0.07), 700, 3200) * fall(0.07, 5)))


def horse_call():
    """A whistle, and the horse answers."""
    whistle = lambda seconds, start, end: tone(seconds, start, end) * arch(seconds, 0.3)
    seconds = 0.75
    t = time(seconds)
    pitch = np.interp(t / seconds, [0, 0.12, 0.45, 1], [700, 1150, 900, 420]) * (1 + 0.07 * np.sin(2 * np.pi * 13 * t))
    phase = 2 * np.pi * np.cumsum(pitch) / RATE
    neigh = sum(np.sin(phase * k) / k ** 1.1 for k in range(1, 7)) * (0.65 + 0.35 * np.sin(2 * np.pi * 13 * t + 1)) * arch(seconds, 0.2)
    breath = band(noise(seconds), 900, 4200) * arch(seconds, 0.3)
    return echo(mix(1.5, (0, 0.4, whistle(0.16, 1500, 2300)), (0.17, 0.45, whistle(0.24, 2350, 1900)), (0.55, 0.55, neigh), (0.55, 0.25, breath)), 0.5, 0.2)


def chest():
    creak = tone(0.45, 210, 330, "saw") * (0.4 + 0.6 * np.sin(2 * np.pi * np.cumsum(sweep(0.45, 22, 48)) / RATE) ** 2)
    return echo(mix(0.8, (0, 0.7, metal(0.12, 900, 7)), (0, 0.8, tone(0.08, 150, 80) * fall(0.08)), (0.07, 0.4, band(creak, 300, 2600) * arch(0.45, 0.4)), (0.5, 0.9, tone(0.12, 120, 60) * fall(0.12)), (0.5, 0.4, band(noise(0.08), 300, 2500) * fall(0.08))), 0.4, 0.2)


def door():
    return echo(mix(0.7, (0, 0.8, metal(0.1, 620, 8)), (0.06, 0.5, band(noise(0.4), sweep(0.4, 250, 500, 300), sweep(0.4, 900, 1600, 800)) * arch(0.4)), (0.45, 1, tone(0.2, 95, 48) * fall(0.2)), (0.45, 0.5, band(noise(0.1), 200, 1800) * fall(0.1))), 0.5, 0.25)


def unlock():
    return echo(mix(0.6, (0, 0.5, metal(0.06, 1900, 8)), (0.09, 0.5, metal(0.06, 2200, 8)), (0.2, 0.6, metal(0.07, 1700, 8)), (0.32, 1, metal(0.18, 760, 7)), (0.32, 0.9, tone(0.08, 170, 90) * fall(0.08))), 0.3, 0.2)


def stolen():
    return mix(0.45, (0, 0.8, swing(0.13, 1500, 7500)), (0.1, 0.6, band(noise(0.07), 500, 3500) * fall(0.07)), (0.15, 0.5, bell(0.26, 1568, 6)), (0.2, 0.5, bell(0.24, 2093, 6)))


def gift():
    notes = [(0.07 * i, 0.55, bell(0.7, f, 4)) for i, f in enumerate((784, 988, 1175, 1568))]
    return echo(mix(1.0, *notes, (0.0, 0.25, tone(0.5, 392, 392) * fall(0.5))), 0.3, 0.25)


def hammer(): return echo(mix(0.6, (0, 1, metal(0.45, 980, 6)), (0, 0.7, tone(0.08, 260, 120) * fall(0.08)), (0, 0.4, band(noise(0.05), 1500, 8000) * fall(0.05))), 0.4, 0.2)
def hammer_perfect(): return echo(mix(1.0, (0, 0.8, metal(0.6, 1180, 5)), (0, 0.6, tone(0.1, 260, 120) * fall(0.1)), (0.05, 0.6, bell(0.7, 1568, 4)), (0.11, 0.5, bell(0.7, 2349, 4))), 0.5, 0.25)
def splash(): return mix(0.7, (0, 0.9, tone(0.12, 480, 170) * fall(0.12)), (0.02, 1, band(noise(0.45), 700, 5200) * fall(0.45, 6)), (0.12, 0.35, tone(0.09, 700, 1100) * arch(0.09)), (0.24, 0.25, tone(0.07, 900, 1400) * arch(0.07)))
def bite(): return mix(0.55, (0, 0.9, tone(0.1, 420, 150) * fall(0.1)), (0, 0.6, band(noise(0.2), 600, 4000) * fall(0.2)), (0.07, 0.7, bell(0.22, 1319, 6)), (0.2, 0.8, bell(0.3, 1760, 6)))
def reel(): return mix(0.22, *[(i * 0.045, 0.8, metal(0.03, 2300 + 150 * (i % 2), 9)) for i in range(4)])
def sizzle(): return mix(1.6, (0, 1, band(noise(1.5), 2500, 9000) * arch(1.5, 0.12) * 0.5), (0, 1.4, crackle(1.5, 60, 1500, 8000) * arch(1.5, 0.2)))


def reels():
    """The lever, and the wheels turn."""
    ticks = [(0.12 + i * 0.055, 0.35 + 0.1 * (i % 3 == 0), metal(0.04, 1500 + 120 * (i % 4), 9)) for i in range(18)]
    return echo(mix(1.3, (0, 0.8, metal(0.12, 420, 8)), (0.05, 0.6, tone(0.1, 180, 90) * fall(0.1)), (0.1, 0.3, band(noise(1.1), 400, 2200) * arch(1.1, 0.2)), *ticks), 0.2, 0.1)


def reel_stop(): return echo(mix(0.3, (0, 1, metal(0.1, 620, 9)), (0, 0.9, tone(0.09, 190, 80) * fall(0.09)), (0, 0.3, band(noise(0.05), 1200, 6000) * fall(0.05))), 0.15, 0.1)


def tokens():
    """A handful falls on the others."""
    coins = [(0.055 * i + 0.02 * rng.uniform(), rng.uniform(0.4, 0.8), metal(0.28, rng.uniform(2300, 4300), 6)) for i in range(9)]
    return echo(mix(0.95, *coins), 0.3, 0.15)


def jackpot():
    """The bells, and then all the tokens."""
    bells = [(0.11 * i, 0.8, bell(0.8, pitch, 4)) for i, pitch in enumerate((784, 988, 1175, 1568, 1175, 1568, 1976, 2349))]
    coins = [(0.7 + 0.045 * i + 0.02 * rng.uniform(), rng.uniform(0.3, 0.6), metal(0.28, rng.uniform(2300, 4600), 6)) for i in range(26)]
    return echo(mix(2.4, *bells, *coins), 0.5, 0.2)


def card(): return mix(0.12, (0, 1, band(noise(0.07), 1800, 7500) * fall(0.07, 5)), (0.03, 0.6, tone(0.03, 900, 500) * fall(0.03)))


def fly():
    """Bells that climb, and then the wind."""
    bells = [(0.09 * i, 0.4 + 0.05 * i, bell(0.6, pitch, 4)) for i, pitch in enumerate((784, 988, 1175, 1568, 1976, 2349))]
    return echo(mix(1.9, *bells, (0.6, 1.3, band(noise(1.2), sweep(1.2, 300, 1800), sweep(1.2, 1400, 8000)) * arch(1.2, 0.55)), (0.6, 0.5, tone(1.0, 220, 1250) * arch(1.0, 0.6))), 0.6, 0.25)


def land():
    """The wind comes down, and the feet touch the ground."""
    return echo(mix(1.3, (0, 1.2, band(noise(0.75), sweep(0.75, 1800, 260), sweep(0.75, 8000, 1300)) * arch(0.75, 0.7)), (0.66, 1.2, tone(0.2, 110, 45) * fall(0.2, 4)), (0.66, 0.7, band(noise(0.25), 150, 1600) * fall(0.25)), (0.7, 0.4, bell(0.5, 1568, 5))), 0.4, 0.15)


def encounter():
    seconds = 0.95
    whirl = band(noise(seconds), sweep(seconds, 300, 1200, 5000), sweep(seconds, 900, 3200, 9000)) * (0.55 + 0.45 * np.sin(2 * np.pi * np.cumsum(sweep(seconds, 6, 26)) / RATE))
    return echo(mix(1.2, (0, 1.6, whirl * arch(seconds, 0.8)), (0, 0.4, tone(seconds, 130, 780, "saw") * arch(seconds, 0.85)), (0, 1, tone(0.35, 160, 45) * fall(0.35, 4)), (0.82, 0.9, metal(0.35, 520, 5))), 0.6, 0.3)


# --- Battles ---
def glass_crack():
    """The screen gets a blow, and the cracks run."""
    ticks = [(0.05 + 0.5 * i / 14 + 0.02 * rng.uniform(), 0.5 * (1 - i / 20), metal(0.05, rng.uniform(2600, 5200), 9)) for i in range(14)]
    return echo(mix(0.9, (0, 1.2, tone(0.3, 150, 40) * fall(0.3, 4)), (0, 0.9, band(noise(0.12), 1500, 9000) * fall(0.12, 6)), *ticks), 0.4, 0.2)


def glass_break():
    """Everything falls."""
    bits = [(0.9 * rng.uniform() ** 1.6, rng.uniform(0.15, 0.5), metal(rng.uniform(0.12, 0.35), rng.uniform(1800, 6500), 6)) for _ in range(46)]
    return echo(mix(1.3, (0, 1, band(noise(0.5), 2500, 12000) * fall(0.5, 5)), (0, 0.8, tone(0.25, 120, 45) * fall(0.25, 4)), *bits), 0.6, 0.25)


def blow(weight, crack):
    return mix(0.35, (0, 1, tone(0.2, 190 * weight, 45 * weight) * fall(0.2, 4)), (0, crack, band(noise(0.09), 500, 5200) * fall(0.09, 5)), (0.012, 0.4, band(noise(0.2), 150, 900) * fall(0.2, 5)))


def swing(seconds, low, high):
    return band(noise(seconds), sweep(seconds, low * 0.5, low, low * 0.4), sweep(seconds, high * 0.4, high, high * 0.35)) * arch(seconds, 0.45)


def hit(): return blow(1, 0.8)
def hit_blade(): return echo(mix(0.45, (0, 0.8, swing(0.12, 1800, 8000)), (0.05, 0.9, blow(1.1, 0.9)), (0.05, 0.45, metal(0.35, 1450, 7))), 0.25, 0.12)
def hit_axe(): return echo(mix(0.5, (0, 0.7, swing(0.14, 700, 4000)), (0.06, 1.2, blow(0.75, 1)), (0.06, 0.35, metal(0.4, 720, 7)), (0.07, 0.4, crackle(0.12, 120, 500, 3000))), 0.3, 0.15)
def hit_blunt(): return mix(0.35, (0, 0.5, swing(0.12, 400, 2200)), (0.05, 1, tone(0.12, 420, 210) * fall(0.12, 6)), (0.05, 0.9, blow(1.2, 0.5)))
def hit_dagger(): return mix(0.3, (0, 0.8, swing(0.07, 2600, 9500)), (0.07, 0.7, swing(0.07, 3000, 10000)), (0.03, 0.6, blow(1.6, 0.8)), (0.1, 0.5, blow(1.8, 0.8)))
def critical(): return echo(mix(0.8, (0, 1.3, blow(0.7, 1.2)), (0.02, 0.6, metal(0.7, 880, 4)), (0, 0.6, tone(0.5, 90, 32) * fall(0.5, 3)), (0.05, 0.4, band(noise(0.5), 400, 6000) * fall(0.5, 5))), 0.6, 0.3)
def miss(): return swing(0.28, 900, 5200)
def block(): return echo(mix(0.45, (0, 0.9, metal(0.42, 640, 5)), (0, 0.8, blow(1.3, 0.6)), (0.004, 0.4, metal(0.3, 1530, 6))), 0.3, 0.2)
def fall_down(): return mix(0.75, (0, 0.5, tone(0.3, 330, 90, "saw") * arch(0.3, 0.2) * 0.5), (0.24, 1, tone(0.2, 100, 40) * fall(0.2, 4)), (0.24, 0.6, band(noise(0.16), 150, 1400) * fall(0.16)), (0.42, 0.5, tone(0.14, 85, 45) * fall(0.14)))
def enemy_down(): return echo(mix(1.0, (0, 1.0, crackle(0.55, 90, 700, 5000)), (0, 0.5, tone(0.6, 420, 60, "saw") * arch(0.6, 0.15) * 0.5), (0.1, 0.7, band(noise(0.8), sweep(0.8, 1500, 300), sweep(0.8, 5000, 900)) * arch(0.8, 0.25))), 0.5, 0.3)
def turn(): return mix(0.3, (0, 0.7, bell(0.2, 1175, 5)), (0.07, 0.8, bell(0.23, 1760, 5)))
def escape(): return mix(0.75, *[(i * 0.095, 1 - i * 0.12, step_dirt()) for i in range(7)], (0, 0.5, swing(0.6, 500, 3000)))
def defend(): return mix(0.3, (0, 0.6, metal(0.25, 820, 7)), (0, 0.7, tone(0.09, 230, 140) * fall(0.09)), (0, 0.4, band(noise(0.07), 600, 4000) * fall(0.07)))
def swap(): return mix(0.4, (0, 0.8, swing(0.2, 700, 4200)), (0.14, 0.8, swing(0.22, 1100, 6000)))


def cast():
    seconds = 0.7
    return echo(mix(0.8, (0, 0.5, (tone(seconds, 440, 880) + tone(seconds, 443, 1330) * 0.6) * arch(seconds, 0.7)), (0, 0.7, band(noise(seconds), sweep(seconds, 1500, 5000), sweep(seconds, 3000, 9000)) * arch(seconds, 0.8))), 0.6, 0.35)


def fire():
    seconds = 0.95
    roar = band(noise(seconds), 70, sweep(seconds, 700, 3200, 900, 400)) * fall(seconds, 3.2, 0.03)
    return echo(mix(1.1, (0, 1.5, roar), (0, 0.8, tone(0.4, 120, 38) * fall(0.4, 3)), (0.05, 1.1, crackle(0.95, 70) * fall(0.95, 3, 0.05))), 0.4, 0.2)


def light():
    return echo(mix(1.0, *[(i * 0.03, 0.4, bell(0.7, pitch, 4)) for i, pitch in enumerate((1319, 1661, 1976, 2637, 3322))], (0, 0.8, band(noise(0.6), sweep(0.6, 6000, 2500), 11000) * fall(0.6, 4)), (0, 0.5, tone(0.3, 880, 220) * fall(0.3))), 0.8, 0.4)


def dark():
    seconds = 1.1
    voices = sum(tone(seconds, pitch, pitch * 0.55, "saw") for pitch in (110, 116.5, 155, 233))
    return echo(mix(1.2, (0, 0.5, band(voices, 60, sweep(seconds, 400, 1500, 300)) * arch(seconds, 0.35)), (0, 0.8, band(noise(seconds), sweep(seconds, 200, 700, 150), sweep(seconds, 500, 1600, 400)) * arch(seconds, 0.3)), (0.05, 0.8, tone(0.7, 70, 34) * fall(0.7, 3))), 0.9, 0.4)


def bone():
    return mix(0.4, *[(at, volume, band(tone(0.06, pitch, pitch * 0.9), 300, 6000) * fall(0.06, 6)) for at, volume, pitch in ((0, 1, 1250), (0.045, 0.6, 1680), (0.1, 0.5, 990), (0.17, 0.35, 1430), (0.23, 0.2, 1120))], (0, 0.7, blow(1.4, 0.7)))


def heal():
    return echo(mix(1.1, *[(i * 0.07, 0.6, bell(0.7, pitch, 4)) for i, pitch in enumerate((659, 831, 988, 1319, 1661))], (0, 0.3, band(noise(0.9), 5000, 11000) * arch(0.9, 0.4))), 0.8, 0.4)


def boost(): return echo(mix(0.6, *[(i * 0.06, 0.6, bell(0.3, 520 * 1.19 ** i, 4)) for i in range(5)]), 0.4, 0.25)
def weaken(): return echo(mix(0.65, *[(i * 0.07, 0.6, band(tone(0.25, 620 * 0.84 ** i, 560 * 0.84 ** i, "square"), 150, 2500) * fall(0.25, 4)) for i in range(5)]), 0.4, 0.25)


def focus():
    seconds = 0.8
    hum = sum(tone(seconds, pitch, pitch * 1.6, "saw") for pitch in (98, 147, 196))
    return echo(mix(0.9, (0, 0.4, band(hum, 80, sweep(seconds, 300, 2600)) * arch(seconds, 0.75)), (0, 0.6, band(noise(seconds), sweep(seconds, 400, 3000), sweep(seconds, 1200, 7000)) * arch(seconds, 0.8)), (0.55, 0.5, bell(0.3, 988, 4))), 0.4, 0.25)


def strong_move():
    seconds = 0.8
    hum = sum(tone(seconds, pitch, pitch * 2, "saw") for pitch in (73, 110, 147, 220))
    return echo(mix(1.3, (0, 0.5, band(hum, 60, sweep(seconds, 400, 4500)) * arch(seconds, 0.85)), (0, 0.7, band(noise(seconds), sweep(seconds, 300, 4000), sweep(seconds, 1000, 9000)) * arch(seconds, 0.9)), (0.7, 1.2, blow(0.6, 0.8)), *[(0.7, 0.4, bell(0.6, pitch, 4)) for pitch in (587, 880, 1175)]), 0.8, 0.35)


# --- Places. They repeat. ---
def birds():
    seconds, extra = 24.0, 2.0
    total = seconds + extra
    gusts = np.interp(time(total), np.linspace(0, total, 14), rng.uniform(0.35, 1, 14))
    sound = band(noise(total), 150, 900) * gusts * 0.5 + band(noise(total), 2200, 6000) * gusts ** 2 * 0.12
    for at in np.sort(rng.uniform(0.5, seconds - 2, 13)):
        pitch, voice = rng.uniform(2300, 4300), rng.integers(3)
        for i in range(rng.integers(2, 6)):
            size = rng.uniform(0.06, 0.16)
            whistle = tone(size, pitch * rng.uniform(0.92, 1.05), pitch * (1.25, 0.8, 1.02)[voice]) * arch(size) * rng.uniform(0.05, 0.13)
            start = round((at + i * rng.uniform(0.13, 0.2)) * RATE)
            sound[start:start + len(whistle)] += whistle
    return close(sound, seconds)


def crickets():
    seconds, extra = 24.0, 2.0
    total = seconds + extra
    gusts = np.interp(time(total), np.linspace(0, total, 14), rng.uniform(0.35, 1, 14))
    sound = band(noise(total), 120, 600) * gusts * 0.35
    # Each one sings alone, always at its own pace and pitch.
    for pitch, pace, volume, chirps in ((4150, 0.83, 0.075, 3), (4520, 1.13, 0.045, 4), (3780, 1.61, 0.035, 3)):
        at = rng.uniform(0, 1)
        while at < total - 0.5:
            for i in range(chirps):
                start = round((at + i * 0.042) * RATE)
                chirp = tone(0.03, pitch, pitch * 0.985) * arch(0.03) * volume * rng.uniform(0.8, 1)
                sound[start:start + len(chirp)] += chirp
            at += pace * rng.uniform(0.94, 1.06) + (rng.random() < 0.08) * 2.5
    for at in rng.uniform(3, seconds - 3, 3):  # an owl, far away
        for wait, size in ((0, 0.3), (0.55, 0.14), (0.75, 0.42)):
            hoot = echo(tone(size, 395, 370) * arch(size, 0.3), 0.7, 0.4) * 0.07
            start = round((at + wait) * RATE)
            sound[start:start + len(hoot)] += hoot[:len(sound) - start]
    return close(sound, seconds)


def cave():
    seconds, extra = 24.0, 3.0
    total = seconds + extra
    slow = np.interp(time(total), np.linspace(0, total, 11), rng.uniform(0.4, 1, 11))
    sound = band(noise(total), 40, 180) * slow * 1.6 + band(noise(total), 260, 520) * slow ** 2 * 0.35
    for at in rng.uniform(1, seconds - 2, 7):
        drop = echo(tone(0.05, 1500, 2300) * fall(0.05), 1.2, 0.6) * rng.uniform(0.06, 0.15)
        start = round(at * RATE)
        sound[start:start + len(drop)] += drop[:len(sound) - start]
    return close(sound, seconds)


def torch():
    seconds, extra = 6.0, 1.0
    total = seconds + extra
    flicker = np.interp(time(total), np.linspace(0, total, 50), rng.uniform(0.5, 1, 50))
    return close(band(noise(total), 90, 700) * flicker * 0.6 + crackle(total, 16) * 0.9, seconds)


# The folder, and how loud the loudest moment is.
SOUNDS = {
    "ui": (0.4, [denied, text, equip, buy, save]),
    "map": (0.6, [step_grass, step_dirt, step_stone, chest, door, encounter, step_water, hoof, horse_call, unlock, gift, hammer, hammer_perfect, splash, bite, reel, sizzle, fly, land, reels, reel_stop, tokens, jackpot, card]),
    "battle": (0.75, [hit, hit_blade, hit_axe, hit_blunt, hit_dagger, critical, miss, block, defend, fall_down, enemy_down, turn, escape, swap,
                      cast, fire, light, dark, bone, heal, boost, weaken, focus, strong_move, glass_crack, glass_break, stolen]),
    "ambience": (0.5, [birds, cave, torch, crickets]),
}
NAMES = {step_grass: "step_grass", step_dirt: "step_dirt", step_stone: "step_stone"}

if __name__ == "__main__":
    for folder, (peak, sounds) in SOUNDS.items():
        (OUT / folder).mkdir(parents=True, exist_ok=True)
        for i, make in enumerate(sounds):
            name = NAMES.get(make, make.__name__)
            if sys.argv[1:] and name not in sys.argv[1:]:
                continue
            rng = np.random.default_rng([len(folder), i])
            sound = make()
            if folder != "ambience":
                sound = sound[:np.flatnonzero(np.abs(sound) > np.abs(sound).max() * 0.004)[-1] + 1]
                sound[-64:] *= np.linspace(1, 0, 64)[:len(sound)]
            sound = sound / np.abs(sound).max() * peak
            if folder == "ambience":
                subprocess.run(["ffmpeg", "-y", "-loglevel", "error", "-f", "f32le", "-ar", str(RATE), "-ac", "1", "-i", "-", "-map_metadata", "-1", "-fflags", "+bitexact",
                                "-flags:a", "+bitexact", "-c:a", "libvorbis", "-q:a", "3", str(OUT / folder / f"{name}.ogg")], input=sound.astype(np.float32).tobytes(), check=True)
                continue
            with wave.open(str(OUT / folder / f"{name}.wav"), "wb") as file:
                file.setparams((1, 2, RATE, 0, "NONE", ""))
                file.writeframes((sound * 32767).astype("<i2").tobytes())
            print(f"{folder}/{name}: {len(sound) / RATE:.2f} s")
