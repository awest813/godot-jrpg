#!/usr/bin/env python3
"""Plays the music of the starter kit and saves it as Ogg files, in ../music.

    apt install fluidsynth fluid-soundfont-gm ffmpeg
    pip install numpy
    python3 make_music.py            # everything
    python3 make_music.py town boss  # only these

The notes are original and are below, so a tune can be changed here. The instruments are the ones of the
FluidR3 sound bank (MIT licence, by Frank Wen).

A melody is a text: "d5:1.5 e5:.5 r:2" is a D for a beat and a half, an E for half a beat and a rest. A bar line does nothing.
"""
import re
import struct
import subprocess
import sys
import tempfile
from pathlib import Path

import numpy as np

OUT = Path(__file__).resolve().parent.parent / "music"
SOUND_BANK = "/usr/share/sounds/sf2/FluidR3_GM.sf2"
RATE = 44100
TICKS = 480
# How much of the start is played again after the end. The jump back lands there, where the echo of the first
# notes is already the same as after the last ones.
OVERLAP = 4.0
LOUDNESS = -18.0

PIANO, CELESTA, GLOCKENSPIEL, MUSIC_BOX, BELLS, ORGAN, ACCORDION = 0, 8, 9, 10, 14, 19, 21
NYLON, STEEL, DISTORTION, BASS, PICK_BASS, VIOLIN, CELLO, CONTRABASS = 24, 25, 30, 33, 34, 40, 42, 43
TREMOLO, PIZZICATO, HARP, TIMPANI, STRINGS, SLOW_STRINGS, CHOIR = 44, 45, 46, 47, 48, 49, 52
TRUMPET, TROMBONE, HORN, BRASS, OBOE, CLARINET, FLUTE, RECORDER = 56, 57, 60, 61, 68, 71, 73, 74
DRUMS = -1
KICK, SNARE, RIM, HAT, OPEN_HAT, CRASH, RIDE, LOW_TOM, MID_TOM, HIGH_TOM, TAMBOURINE, SHAKER, TRIANGLE = 36, 38, 37, 42, 46, 49, 51, 41, 45, 48, 54, 70, 81

STEPS = {"c": 0, "d": 2, "e": 4, "f": 5, "g": 7, "a": 9, "b": 11}
QUALITIES = {"": (0, 4, 7), "m": (0, 3, 7), "7": (0, 4, 7, 10)}


def pitch(name):
    match = re.fullmatch(r"([a-g])([#b]?)(-?\d)", name)
    return STEPS[match[1]] + {"": 0, "#": 1, "b": -1}[match[2]] + 12 * (int(match[3]) + 1)


def read(text):
    """The notes of a melody: (start, length, pitch)."""
    notes, at = [], 0.0
    for token in text.replace("|", " ").split():
        name, length = token.split(":")
        if name != "r":
            notes.append((at, float(length), pitch(name)))
        at += float(length)
    return notes, at


def chord(name):
    match = re.fullmatch(r"([A-G][#b]?)(m|7)?", name)
    root = pitch(match[1].lower() + "0") % 12
    return [root + step for step in QUALITIES[match[2] or ""]]


def voicing(name, low):
    """The notes of a chord from `low` up, close together."""
    return sorted(low + (note - low) % 12 for note in chord(name))


class Song:
    def __init__(self, tempo, beats=4, seed=1):
        self.tempo, self.beats, self.tracks = tempo, beats, []
        self.rng = np.random.default_rng(seed)
        self.end = 0.0

    def track(self, instrument, volume=90, pan=64, echo=50):
        track = Track(self, instrument, volume, pan, echo)
        self.tracks.append(track)
        return track

    def seconds(self, beats):
        return beats * 60.0 / self.tempo

    def write(self, path, repeat_from=None, length=None):
        """`repeat_from` plays the notes after that beat again at the end."""
        chunks = [b"\xff\x51\x03" + struct.pack(">I", round(60e6 / self.tempo))[1:]]
        parts = [[(0, 0, chunks[0])]]
        free = [c for c in range(16) if c != 9]
        for track in self.tracks:
            channel = 9 if track.instrument == DRUMS else free.pop(0)
            events = [(0, 0, bytes([0xB0 | channel, 7, track.volume])), (0, 0, bytes([0xB0 | channel, 10, track.pan])),
                      (0, 0, bytes([0xB0 | channel, 91, track.echo])), (0, 0, bytes([0xB0 | channel, 93, 12]))]
            if track.instrument != DRUMS:
                events.append((0, 0, bytes([0xC0 | channel, track.instrument])))
            notes = list(track.notes)
            if repeat_from is not None:
                notes += [(at + length - repeat_from, size, note, power) for at, size, note, power in track.notes if at >= repeat_from - 0.05]
            for at, size, note, power in notes:
                start = max(round(at * TICKS), 0)
                events.append((start, 2, bytes([0x90 | channel, note, int(np.clip(power, 1, 127))])))
                events.append((start + max(round(size * TICKS), 10), 1, bytes([0x80 | channel, note, 0])))
            parts.append(events)
        with open(path, "wb") as file:
            file.write(b"MThd" + struct.pack(">IHHH", 6, 1, len(parts), TICKS))
            for events in parts:
                data, last = b"", 0
                for at, _, message in sorted(events, key=lambda e: e[:2]):
                    data += variable_length(at - last) + message
                    last = at
                data += b"\x00\xff\x2f\x00"
                file.write(b"MTrk" + struct.pack(">I", len(data)) + data)


def variable_length(value):
    data = bytes([value & 0x7F])
    while value := value >> 7:
        data = bytes([value & 0x7F | 0x80]) + data
    return data


class Track:
    def __init__(self, song, instrument, volume, pan, echo):
        self.song, self.instrument, self.volume, self.pan, self.echo = song, instrument, volume, pan, echo
        self.notes = []

    def add(self, at, size, note, power=80, loose=0.012):
        """Nobody plays exactly on time, nor always with the same strength."""
        rng = self.song.rng
        self.notes.append((max(at + rng.normal(0, loose), 0), size, note, power + rng.normal(0, 4)))
        self.song.end = max(self.song.end, at + size)

    def melody(self, bar, text, power=88, up=0, hold=0.95):
        notes, _ = read(text)
        for at, size, note in notes:
            accent = 6 if at % self.song.beats == 0 else 0
            self.add(bar * self.song.beats + at, size * hold, note + up, power + accent)
        return self

    def each(self, bar, chords, play):
        """Calls `play(start, chord)` for each bar."""
        for i, name in enumerate(chords.split()):
            play((bar + i) * self.song.beats, name)
        return self

    def pad(self, bar, chords, low=55, power=60):
        def play(at, name):
            for note in voicing(name, low):
                self.add(at, self.song.beats * 1.02, note, power, 0.02)
        return self.each(bar, chords, play)

    def arpeggio(self, bar, chords, low=50, step=0.5, order=(0, 1, 2, 3, 4, 3, 2, 1), power=66, hold=1.8):
        def play(at, name):
            tones = voicing(name, low)[:3]
            tones += [note + 12 for note in tones]
            for i in range(round(self.song.beats / step)):
                self.add(at + i * step, step * hold, tones[order[i % len(order)]], power + (8 if i == 0 else 0))
        return self.each(bar, chords, play)

    def bass(self, bar, chords, rhythm, low=28, power=84):
        """`rhythm` has (beat, length, step): 0 is the root, 7 the fifth and 12 the octave."""
        def play(at, name):
            root = low + (chord(name)[0] - low) % 12
            for beat, size, step in rhythm:
                self.add(at + beat, size, root + step, power)
        return self.each(bar, chords, play)

    def strum(self, bar, chords, rhythm, low=52, power=62):
        def play(at, name):
            tones = voicing(name, low)[:3]
            tones.append(tones[0] + 12)
            for beat, size, strength in rhythm:
                for i, note in enumerate(tones):
                    self.add(at + beat + i * 0.025, size, note, power * strength, 0.004)
        return self.each(bar, chords, play)

    def beat(self, bar, bars, pattern, power=88):
        """`pattern` has a text for each drum, with a letter for each part of the bar: x is normal, X is strong, o is soft."""
        for b in range(bar, bar + bars):
            for drum, text in pattern.items():
                text = text.replace(" ", "")
                for i, letter in enumerate(text):
                    if letter != ".":
                        self.add((b + i / len(text)) * self.song.beats, 0.2, drum, power * {"X": 1.25, "x": 1.0, "o": 0.6}[letter], 0.006)
        return self

    def swell(self, at, size, note, start=30, end=100, step=0.125):
        """A roll that grows, for drums and timpani."""
        count = round(size / step)
        for i in range(count):
            self.add(at + i * step, step, note, start + (end - start) * i / count, 0.004)
        return self


# --- The tunes ---
# The theme of the road. The title has it in minor, the game over is its shadow, and the ending turns it to major.
THEME_A = "d5:2 a4:1 d5:1 | f5:1.5 e5:.5 d5:2 | c5:1.5 a4:.5 c5:1 f5:1 | e5:2.5 d5:.5 c5:1 | d5:1.5 c5:.5 bb4:1 d5:1 | a4:2 d5:1 e5:1 | f5:1 g5:1 f5:1 d5:1 | e5:3 r:1"
THEME_B = "f5:1.5 g5:.5 a5:2 | g5:1.5 f5:.5 e5:2 | f5:1 e5:.5 d5:.5 a4:2 | c5:1 d5:1 e5:2 | d5:1 f5:1 bb5:1.5 a5:.5 | g5:1 e5:1 c5:1 e5:1 | d5:4 | r:1 a4:1 c#5:1 e5:1"


def title():
    song = Song(74)
    a, b = "Dm Bb F C Gm Dm Bb A", "Bb C Dm Am Bb C Dm A"
    song.track(HARP, 92, 50, 80).arpeggio(0, a + " " + b)
    song.track(SLOW_STRINGS, 66, 74, 80).pad(0, a, 53, 52).pad(8, b, 53, 66)
    song.track(CONTRABASS, 82, 64, 60).bass(0, a + " " + b, [(0, 3.9, 0)], 28, 72)
    song.track(FLUTE, 96, 58, 80).melody(0, THEME_A)
    song.track(OBOE, 84, 70, 80).melody(8, THEME_B)
    song.track(FLUTE, 78, 58, 80).melody(8, THEME_B, 74, 12)
    song.track(HORN, 74, 40, 80).melody(8, "d4:4 | e4:4 | f4:2 a4:2 | e4:4 | f4:2 d4:2 | g4:2 e4:2 | f4:2 a4:2 | e4:4", 66)
    song.track(CHOIR, 62, 80, 90).pad(8, b, 60, 48)
    song.track(TIMPANI, 72, 64, 70).swell(30, 2, 45, 14, 62).add(32, 1, 46, 74)
    return song


def town():
    song = Song(116, 3)
    a = "G D Em C G Am D D G D Em C G D G G"
    b = "C G Am Em C G A D C D Bm Em C D G D"
    tune_a = ("b4:1 d5:1 g5:1 | f#5:1.5 e5:.5 d5:1 | e5:1 g5:1 b4:1 | c5:1.5 d5:.5 e5:1 | d5:1 b4:1 g4:1 | a4:1 c5:1 e5:1 | d5:2 c5:1 | a4:3 |"
              "b4:1 d5:1 g5:1 | a5:1.5 g5:.5 f#5:1 | g5:1 e5:1 b4:1 | e5:1.5 d5:.5 c5:1 | b4:1 d5:1 g5:1 | f#5:1 e5:.5 f#5:.5 a5:1 | g5:3 | g5:1 r:2")
    tune_b = ("e5:1 g5:1 c6:1 | b5:1.5 a5:.5 g5:1 | a5:1 e5:1 c5:1 | b4:2 e5:1 | g5:1 e5:1 c5:1 | d5:1 g5:1 b5:1 | a5:1.5 g5:.5 e5:1 | f#5:2 a5:1 |"
              "g5:1 e5:1 g5:1 | f#5:1 d5:1 a5:1 | f#5:1.5 e5:.5 d5:1 | g5:2 e5:1 | e5:1 d5:1 c5:1 | a4:1 d5:1 f#5:1 | g5:3 | r:1 d5:1 a4:1")
    song.track(NYLON, 96, 46, 45).bass(0, a + " " + b, [(0, 2.8, 0)], 43, 72).strum(0, a + " " + b, [(1, 0.9, 0.9), (2, 0.9, 0.8)], 55)
    song.track(CONTRABASS, 78, 64, 40).bass(0, a + " " + b, [(0, 1.6, 0), (2, 0.8, 7)], 31, 66)
    song.track(PIZZICATO, 70, 84, 55).arpeggio(16, b, 62, 0.5, (0, 1, 2, 3, 2, 1), 54, 0.6)
    song.track(RECORDER, 86, 60, 60).melody(0, tune_a, 82)
    song.track(CLARINET, 86, 74, 60).melody(16, tune_b, 82)
    song.track(RECORDER, 60, 60, 60).melody(24, tune_b.split("|", 8)[8], 66, 12)
    song.track(ACCORDION, 42, 90, 50).pad(8, "G D Em C G D G G " + b, 55, 50)
    song.track(DRUMS, 74, 64, 40).beat(0, 32, {SHAKER: "o.ox.o"}, 46).beat(0, 32, {TRIANGLE: "x....."}, 32).beat(16, 16, {TAMBOURINE: "..x.x."}, 40)
    return song


def hall():
    """For the games: it swings, and nobody is in a hurry to leave."""
    song = Song(132)
    a, b = "C A7 Dm G7 C A7 Dm G7", "F Fm C A7 D7 D7 G7 G7"
    whole = " ".join((a, a, b, a))
    tune_a = ("g4:1.33 e5:.67 r:.33 g4:.67 e5:1 | c#5:1.33 e5:.67 a5:2 | f5:.67 e5:.33 d5:1 a4:1.33 d5:.67 | b4:1 d5:.67 f5:.33 g5:2 |"
              "e5:1.33 g5:.67 r:.33 e5:.67 c5:1 | a4:1 c#5:.67 e5:.33 g5:2 | f5:.67 d5:.33 a4:1 b4:.67 d5:.33 f5:1 | e5:.67 d5:.33 b4:1 g4:2")
    tune_b = ("a5:2 f5:.67 a5:.33 c6:1 | ab5:2 f5:1 c5:1 | g5:1.33 e5:.67 c5:1 e5:1 | c#5:1 e5:1 a5:2 | f#5:1.33 a5:.67 d5:2 | c5:.67 d5:.33 f#5:1 a5:2 |"
              "g5:1 f5:1 d5:1 b4:1 | g4:.67 a4:.33 b4:.67 d5:.33 f5:1 r:1")
    song.track(CLARINET, 92, 52, 50).melody(0, tune_a, 82).melody(16, tune_b, 84).melody(24, tune_a, 82)
    song.track(ACCORDION, 66, 80, 50).melody(8, tune_a, 72)
    song.track(PIZZICATO, 72, 90, 50).melody(24, tune_a, 60, 12)
    song.track(PIANO, 84, 40, 40).strum(0, whole, [(1, .5, .9), (3, .5, 1)], 55, 58)
    song.track(BASS, 96, 64, 25).bass(0, whole, [(0, .9, 0), (1, .9, 4), (2, .9, 7), (3, .6, 4)], 30, 82)
    song.track(PIANO, 70, 92, 50).arpeggio(16, b, 67, 1, (0, 2, 3, 2), 50, 0.4)
    song.track(DRUMS, 74, 64, 35).beat(0, 32, {RIDE: "x..x.xx..x.x", HAT: "...x.....x.."}, 46).beat(8, 24, {KICK: "x.....o....."}, 52).beat(16, 8, {RIM: "...x.....x.."}, 50).beat(15, 1, {SNARE: "......x.xx.x"}, 50)
    return song


def field():
    song = Song(126)
    a, b, c = "Am F C G Am F G Am", "F G Em Am F G C E", "Am G F G Am G F E"
    whole = " ".join((a, a, b, c))
    tune_a = "a4:1.5 b4:.5 c5:1 e5:1 | f5:1.5 e5:.5 c5:2 | e5:1.5 d5:.5 c5:1 g4:1 | b4:1 d5:1 g5:2 | a5:1.5 g5:.5 e5:1 c5:1 | f5:1 e5:.5 f5:.5 a5:2 | g5:1 f5:.5 e5:.5 d5:1 b4:1 | a4:3 r:1"
    tune_b = "a5:2 g5:1 f5:1 | g5:2 d5:1 g5:1 | b5:2 g5:1 e5:1 | a5:3 e5:1 | f5:1 g5:1 a5:1 c6:1 | b5:1.5 a5:.5 g5:2 | c6:2 g5:1 e5:1 | e5:1 g#5:1 b5:2"
    tune_c = "e5:2 a5:1 b5:1 | d5:2 g5:1 a5:1 | c5:2 f5:1 g5:1 | d5:1 e5:1 g5:2 | c6:1.5 b5:.5 a5:2 | b5:1.5 a5:.5 g5:2 | a5:1 g5:1 f5:1 c5:1 | e5:2 g#4:1 b4:1"
    song.track(HORN, 104, 52, 60).melody(0, tune_a, 92).melody(8, tune_a, 86)
    song.track(TRUMPET, 72, 72, 60).melody(8, tune_a, 82)
    song.track(STRINGS, 88, 58, 60).melody(16, tune_b, 92).melody(16, tune_b, 74, -12).pad(24, c, 55, 54)
    song.track(FLUTE, 96, 66, 70).melody(24, tune_c, 86)
    song.track(HARP, 80, 88, 70).arpeggio(24, c, 57, 0.5, (0, 1, 2, 3, 4, 5, 4, 3), 62)
    # The gallop that keeps it walking.
    gallop = [(0, .4, 1.1), (1, .2, .8), (1.5, .2, .7), (2, .4, 1), (3, .2, .8), (3.5, .2, .7)]
    song.track(STEEL, 74, 34, 40).strum(0, whole, gallop, 52, 66)
    song.track(PIZZICATO, 72, 94, 50).arpeggio(0, " ".join((a, a, b)), 57, 0.5, (0, 2, 1, 2, 3, 2, 1, 2), 60, 0.5)
    song.track(CONTRABASS, 90, 64, 40).bass(0, whole, [(0, .9, 0), (1.5, .4, 0), (2, .9, 7), (3, .4, 0), (3.5, .4, 7)], 28, 84)
    drums = song.track(DRUMS, 84, 64, 45)
    march = {SNARE: "x..o x.oo x..o x.xx", KICK: "X....... X......."}
    drums.beat(0, 7, march, 58).beat(8, 15, march, 66).beat(24, 7, {TAMBOURINE: "..x...x."}, 44).beat(0, 1, {CRASH: "x..."}, 62).beat(16, 1, {CRASH: "x..."}, 70)
    drums.beat(7, 1, {SNARE: "x.x.x.x.xxxxxxxx"}, 62).beat(23, 1, {SNARE: "x...x...x..xx.xx"}, 60).swell(124, 4, SNARE, 18, 70, 0.25)
    song.track(TIMPANI, 76, 64, 60).bass(0, " ".join((a, a, b)), [(0, .8, 0)], 40, 66)
    return song


def ruins():
    song = Song(60)
    chords = "Cm Cm Ab Ab Fm Cm Db G"
    tune = "r:1 g5:1 eb5:1 d5:1 | c5:4 | r:1 eb5:1 c5:1 ab4:1 | c5:4 | r:1 ab4:1 c5:1 f5:1 | eb5:3 d5:1 | db5:2 f5:1 ab5:1 | g5:4"
    song.track(CELESTA, 92, 78, 110).melody(0, tune, 66)
    song.track(MUSIC_BOX, 50, 40, 120).melody(8, tune, 50, 12)
    song.track(CELLO, 88, 52, 90).melody(8, "c4:3 d4:1 | eb4:2 g4:2 | ab4:3 g4:1 | eb4:4 | f4:2 ab4:2 | g4:3 eb4:1 | f4:2 db4:2 | d4:2 b3:2", 74)
    song.track(SLOW_STRINGS, 66, 64, 100).pad(0, chords, 48, 42).pad(8, chords, 48, 56)
    song.track(CHOIR, 72, 88, 110).pad(4, "Fm Cm Db G", 60, 42).pad(8, chords, 60, 56)
    song.track(CONTRABASS, 92, 64, 70).bass(0, chords + " " + chords, [(0, 4, 0)], 24, 66)
    bells = song.track(BELLS, 66, 30, 120)
    for bar, note in ((0, 60), (8, 60), (12, 65), (15, 55)):
        bells.add(bar * 4, 4, note, 60)
    timpani = song.track(TIMPANI, 84, 64, 90)
    for bar in range(0, 16, 2):
        note = 37 if bar % 8 == 6 else 36
        timpani.add(bar * 4, 1, note, 52)
        timpani.add(bar * 4 + 0.5, 1, note, 34)
    timpani.swell(61, 3, 43, 12, 50)
    return song


RIFF = [(0, .4, 0), (.5, .4, 0), (1, .4, 12), (1.5, .4, 0), (2, .4, 0), (2.5, .4, 7), (3, .4, 12), (3.5, .4, 7)]
ROCK = {KICK: "X..x..x.X..x....", SNARE: "....X.......X..o", HAT: "x.x.x.x.x.x.x.x."}
FILL = {KICK: "X.......X.......", SNARE: "X.xx....X.......", HIGH_TOM: "....xx..........", MID_TOM: "......xx..xx....", LOW_TOM: "............xxxx"}


def drive(song, bars, start=0):
    """A drum kit that fills the last bar of each eight."""
    drums = song.track(DRUMS, 92, 64, 35)
    for bar in range(start, bars, 8):
        size = min(8, bars - bar)
        drums.beat(bar, size - 1, ROCK, 88).beat(bar + size - 1, 1, FILL, 88).beat(bar, 1, {CRASH: "X..."}, 84)
    return drums


def battle():
    song = Song(160)
    intro, a, b, c = "Em Em C B", "Em Em C D Em G A B", "C D Em Em C D B B", "Am Em F C Am Em D B"
    whole = " ".join((intro, a, a, b, c))
    tune_a = "e5:1 b4:.5 e5:.5 g5:1 f#5:1 | e5:1.5 d5:.5 b4:2 | c5:1 g4:.5 c5:.5 e5:1 g5:1 | f#5:1.5 e5:.5 d5:2 | e5:1 b4:.5 e5:.5 g5:1 b5:1 | b5:1.5 a5:.5 g5:1 d5:1 | a5:1 g5:.5 a5:.5 c#6:1 a5:1 | b5:2 f#5:1 d#5:1"
    tune_b = "g5:2 e5:1 g5:1 | a5:2 f#5:1 a5:1 | b5:1.5 a5:.5 g5:1 e5:1 | b5:3 r:1 | c6:1.5 b5:.5 g5:1 e5:1 | d6:1.5 c6:.5 a5:1 f#5:1 | b5:1 a5:.5 b5:.5 d#6:1 b5:1 | f#5:1 a5:1 b5:1 d#5:1"
    tune_c = "a4:1 c5:1 e5:2 | g4:1 b4:1 e5:2 | a4:1 c5:1 f5:1.5 e5:.5 | e5:2 g5:2 | c5:1 e5:1 a5:2 | b4:1 e5:1 g5:2 | a5:1 f#5:1 d5:1 a4:1 | b4:2 d#5:1 f#5:1"
    song.track(PICK_BASS, 100, 64, 20).bass(0, whole, RIFF, 28, 92)
    song.track(STRINGS, 74, 84, 45).arpeggio(0, whole, 57, 0.25, (0, 2, 1, 2, 3, 2, 1, 2), 60, 0.7)
    stabs = [(0, .3, 1.1), (1.5, .3, 1), (3, .3, .9)]
    song.track(BRASS, 78, 40, 45).strum(0, intro, stabs, 55, 88).strum(12, a, stabs, 55, 66).strum(20, b, stabs, 55, 72)
    song.track(DISTORTION, 50, 30, 30).strum(4, " ".join((a, a, b)), [(0, .8, 1), (1, .3, .8), (1.5, .4, .8), (2, .8, 1), (3, .3, .8), (3.5, .4, .8)], 40, 66)
    song.track(VIOLIN, 100, 56, 55).melody(4, tune_a, 96).melody(20, tune_b, 96)
    song.track(TRUMPET, 90, 72, 55).melody(12, tune_a, 96).melody(20, tune_b, 84)
    song.track(HORN, 104, 48, 55).melody(28, tune_c, 96)
    song.track(FLUTE, 64, 80, 60).melody(28, tune_c, 74, 12)
    drums = drive(song, 36, 4)
    drums.beat(0, 3, {KICK: "X..X..X.", CRASH: "X......."}, 84).beat(3, 1, FILL, 90)
    song.track(TIMPANI, 80, 64, 50).bass(0, intro, [(0, .5, 0), (1.5, .5, 0), (3, .5, 0)], 40, 84)
    return song


def boss():
    song = Song(142)
    intro, a, b, c = "Cm Db Cm G", "Cm Ab Fm G Cm Eb Db G", "Ab Bb Cm Cm Fm Cm Db G", "Cm Cm Db Db Cm Cm Ab G"
    whole = " ".join((intro, a, b, c))
    tune_a = "c5:1.5 g4:.5 c5:1 d5:1 | eb5:1.5 d5:.5 c5:2 | f5:1 eb5:.5 f5:.5 ab5:1 f5:1 | g5:3 b4:1 | c5:.5 d5:.5 eb5:1 g5:2 | bb5:1.5 ab5:.5 g5:1 eb5:1 | f5:1 ab5:1 db6:1 c6:1 | b5:2 g5:1 d5:1"
    tune_b = "c6:2 ab5:1 eb5:1 | d6:2 bb5:1 f5:1 | eb6:1.5 d6:.5 c6:2 | g5:4 | ab5:1.5 g5:.5 f5:1 c5:1 | g5:1.5 f5:.5 eb5:1 c5:1 | f5:1 ab5:1 db6:2 | d6:1 b5:1 g5:1 f5:1"
    tune_c = "c4:1 eb4:.5 c4:.5 g4:2 | f#4:1 f4:.5 eb4:.5 c4:2 | db4:1 f4:.5 db4:.5 ab4:2 | ab4:1 f4:.5 db4:.5 ab4:2 | c5:1 eb5:.5 c5:.5 g5:2 | f#5:1 f5:.5 eb5:.5 c5:2 | ab5:1 g5:1 eb5:1 c5:1 | b4:1 d5:1 g5:2"
    song.track(ORGAN, 82, 64, 80).pad(0, intro, 48, 86).pad(4, a, 48, 54).melody(12, tune_b, 84, -12).pad(20, c, 48, 48)
    song.track(CHOIR, 104, 74, 90).pad(0, intro, 60, 92).pad(4, a, 60, 60).melody(12, tune_b, 92).pad(20, c, 60, 66)
    song.track(BRASS, 96, 46, 55).melody(4, tune_a, 94)
    song.track(STRINGS, 82, 84, 50).melody(4, tune_a, 78).arpeggio(12, b + " " + c, 60, 0.25, (0, 1, 2, 1), 64, 0.7)
    song.track(TROMBONE, 106, 40, 55).melody(20, tune_c, 100)
    song.track(PICK_BASS, 100, 64, 20).bass(4, " ".join((a, b, c)), [(0, .4, 0), (.5, .2, 0), (.75, .2, 0), (1, .4, 0), (1.5, .4, 1), (2, .4, 0), (2.5, .2, 0), (2.75, .2, 0), (3, .4, 7), (3.5, .4, 6)], 24, 94)
    song.track(DISTORTION, 54, 90, 30).strum(4, " ".join((a, b, c)), [(0, .4, 1), (.5, .2, .8), (.75, .2, .8), (1, .8, 1), (2, .4, 1), (2.5, .2, .8), (2.75, .2, .8), (3, .8, 1)], 36, 70)
    song.track(TIMPANI, 98, 64, 60).bass(0, whole, [(0, .5, 0), (.75, .5, 0), (1, .5, 0), (2.5, .5, 0), (3, .5, 0)], 36, 88)
    bells = song.track(BELLS, 78, 24, 90)
    for bar in (0, 2, 4, 12, 20):
        bells.add(bar * 4, 4, 60, 88)
    drive(song, 28, 4).swell(8, 8, SNARE, 20, 105, 0.25).beat(0, 1, {CRASH: "X..."}, 90)
    return song


def victory():
    song = Song(132)
    loop = "G Em C D G Em C D"
    call = "d5:.5 d5:.25 d5:.25 g5:1 b5:1.5 a5:.5 | g5:.5 a5:.5 b5:.5 c6:.5 d6:2"
    tune = "b5:1 a5:.5 g5:.5 d5:2 | e5:1 g5:1 b5:2 | c6:1 b5:.5 a5:.5 g5:1 e5:1 | f#5:1.5 g5:.5 a5:2 | b5:1 a5:.5 g5:.5 d5:2 | g5:1 b5:1 e6:2 | e6:1 d6:.5 c6:.5 g5:1 c6:1 | a5:2 f#5:1 d5:1"
    song.track(TRUMPET, 104, 56, 60).melody(0, call, 104)
    song.track(BRASS, 92, 74, 60).melody(0, call, 92, -12).strum(0, "G D", [(1, .8, 1), (2, 1.5, 1)], 55, 84)
    song.track(FLUTE, 96, 58, 60).melody(2, tune, 84)
    song.track(NYLON, 86, 44, 45).strum(2, loop, [(.5, .3, .8), (1, .3, 1), (2.5, .3, .8), (3, .3, 1)], 55, 72)
    song.track(PIZZICATO, 80, 86, 50).arpeggio(2, loop, 62, 0.5, (0, 1, 2, 3, 2, 1, 2, 1), 60, 0.5)
    song.track(BASS, 92, 64, 25).bass(0, "G D", [(0, .9, 0), (1, 2, 0)], 31, 88).bass(2, loop, [(0, .8, 0), (1.5, .4, 0), (2, .8, 7), (3, .8, 12)], 31, 80)
    song.track(TIMPANI, 92, 64, 60).swell(6, 2, 43, 40, 90).add(1, 1, 43, 96)
    song.track(DRUMS, 84, 64, 35).beat(0, 1, {CRASH: "..X.....", SNARE: "x.xx X... x... x..."}, 84).beat(2, 8, {KICK: "X..x..x.", SNARE: "..x...x.", SHAKER: "oxoxoxox"}, 56)
    return song


def game_over():
    song = Song(58)
    chords = "Dm Bb Gm Dm"
    song.track(PIANO, 92, 60, 90).melody(0, "d5:2 a4:1 d5:1 | f5:1.5 e5:.5 d5:2 | bb4:2 d5:1 g4:1 | a4:1 f4:1 d4:2", 66).arpeggio(0, chords, 38, 0.5, (0, 1, 2, 3, 2, 1, 2, 1), 44)
    song.track(SLOW_STRINGS, 78, 74, 100).pad(0, chords, 50, 46)
    song.track(CONTRABASS, 82, 64, 80).bass(0, chords, [(0, 4, 0)], 26, 60)
    return song


def ending():
    song = Song(82)
    a, b = "D G D A Em D G A", "G A Bm F#m G A D D"
    tune_a = "d5:2 a4:1 d5:1 | f#5:1.5 e5:.5 d5:2 | f#5:1 d5:1 f#5:1 a5:1 | e5:2.5 d5:.5 c#5:1 | e5:1.5 d5:.5 b4:1 e5:1 | a4:2 d5:1 e5:1 | g5:1 a5:1 b5:1 g5:1 | a5:3 r:1"
    tune_b = "b5:1.5 a5:.5 g5:2 | a5:1.5 g5:.5 e5:2 | f#5:1 e5:.5 d5:.5 b4:2 | c#5:1 f#5:1 a5:2 | b5:1 d6:1 g5:1.5 a5:.5 | e5:1 a5:1 c#6:1 e5:1 | d5:4 | r:4"
    song.track(PIANO, 86, 54, 70).arpeggio(0, a + " " + b, 50, 0.5, (0, 1, 2, 3, 4, 3, 2, 1), 58)
    song.track(OBOE, 92, 66, 70).melody(0, tune_a, 84)
    song.track(STRINGS, 90, 58, 80).melody(8, tune_b, 92).melody(8, tune_b, 74, -12)
    song.track(SLOW_STRINGS, 66, 78, 80).pad(0, a + " " + b, 54, 54)
    song.track(HORN, 84, 40, 80).melody(8, "d4:4 | c#4:2 e4:2 | f#4:4 | a4:2 f#4:2 | g4:2 b4:2 | a4:2 e4:2 | f#4:2 a4:2 | d4:4", 74)
    song.track(CHOIR, 60, 84, 90).pad(8, b, 60, 54)
    song.track(HARP, 78, 90, 80).arpeggio(4, "Em D G A", 62, 0.25, (0, 1, 2, 3, 4, 5, 4, 3, 2, 1, 2, 3, 4, 5, 4, 3), 46).arpeggio(14, "D D", 50, 0.25, (0, 1, 2, 3, 4, 5, 4, 3), 48)
    song.track(CONTRABASS, 86, 64, 60).bass(0, a + " " + b, [(0, 2, 0), (2, 2, 7)], 28, 72)
    song.track(TIMPANI, 80, 64, 70).swell(30, 2, 45, 16, 78).add(32, 1, 43, 84)
    return song


def inn():
    song = Song(108)
    song.track(MUSIC_BOX, 100, 64, 90).melody(0, "e5:.5 g5:.5 c6:1 b5:.5 g5:.5 a5:1 | g5:.5 e5:.5 d5:1 c5:2", 78)
    song.track(HARP, 86, 50, 90).arpeggio(0, "C G", 48, 0.5, (0, 1, 2, 3, 0, 1, 2, 3), 56)
    song.track(SLOW_STRINGS, 62, 76, 90).pad(0, "C C", 55, 40)
    return song


def item_found():
    song = Song(150)
    song.track(GLOCKENSPIEL, 100, 64, 70).melody(0, "g5:.5 c6:.5 e6:.5 g6:2", 84)
    song.track(TRUMPET, 76, 56, 60).melody(0, "g4:.5 c5:.5 e5:.5 g5:1.6", 82)
    song.track(HARP, 84, 74, 70).strum(0, "C", [(1.5, 2, 1)], 60, 76)
    return song


def level_up():
    song = Song(168)
    song.track(TRUMPET, 92, 54, 60).melody(0, "c5:.5 c5:.25 c5:.25 f5:.5 g5:.5 c6:2", 96)
    song.track(HORN, 92, 74, 60).melody(0, "e4:.5 e4:.25 e4:.25 a4:.5 b4:.5 e5:2", 90)
    song.track(GLOCKENSPIEL, 80, 84, 70).melody(0, "r:2 c6:.25 e6:.25 g6:.25 c7:1.5", 72)
    song.track(DRUMS, 78, 64, 50).swell(0, 2, SNARE, 30, 84, 0.25).add(2, 1, CRASH, 74)
    return song


def quest_done():
    song = Song(126)
    song.track(HORN, 100, 50, 70).melody(0, "g4:.5 c5:.5 e5:1 d5:.5 f5:.5 a5:1 | g5:3", 90)
    song.track(STRINGS, 80, 74, 70).strum(0, "C", [(0, 1.9, 1)], 55, 72).strum(0, "F", [(2, 1.9, 1)], 53, 74).strum(1, "C", [(0, 3, 1.1)], 55, 78)
    song.track(HARP, 84, 88, 80).melody(0, "r:4 c5:.25 e5:.25 g5:.25 c6:.25 e6:.25 g6:.25 c7:1", 74)
    song.track(TIMPANI, 86, 64, 70).swell(3, 1, 43, 30, 80).add(4, 2, 48, 88)
    return song


# The function, the beats before the part that repeats (None if nothing does), and the beats until its end.
TUNES = {
    "title": (title, 0, 64), "town": (town, 0, 96), "hall": (hall, 0, 128), "field": (field, 0, 128), "ruins": (ruins, 0, 64),
    "battle": (battle, 16, 144), "boss": (boss, 16, 112), "victory": (victory, 8, 40),
    "game_over": (game_over, None, 16), "ending": (ending, 0, 64),
    "inn": (inn, None, 8), "item_found": (item_found, None, 3.5), "level_up": (level_up, None, 4), "quest_done": (quest_done, None, 7),
}


def render(name):
    make, start, length = TUNES[name]
    song = make()
    with tempfile.TemporaryDirectory() as folder:
        midi, raw = Path(folder) / "song.mid", Path(folder) / "song.raw"
        song.write(midi, start, length)
        subprocess.run(["fluidsynth", "-ni", "-q", "-g", "0.35", "-r", str(RATE), "-O", "float", "-T", "raw", "-F", str(raw), SOUND_BANK, str(midi)],
                       check=True, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
        sound = np.fromfile(raw, np.float32).reshape(-1, 2).astype(float)
    if start is None:
        # The echo ends alone.
        sound = sound[:round((song.seconds(length) + 2.0) * RATE)]
        fade = round(1.2 * RATE)
        sound[-fade:] *= (np.linspace(1, 0, fade) ** 2)[:, None]
    else:
        sound = close_loop(sound, round((song.seconds(start) + OVERLAP) * RATE), round((song.seconds(length) + OVERLAP) * RATE))
    sound = normalize(sound)
    OUT.mkdir(exist_ok=True)
    subprocess.run(["ffmpeg", "-y", "-loglevel", "error", "-f", "f32le", "-ar", str(RATE), "-ac", "2", "-i", "-", "-map_metadata", "-1", "-fflags", "+bitexact",
                    "-flags:a", "+bitexact", "-c:a", "libvorbis", "-q:a", "3", str(OUT / f"{name}.ogg")], input=sound.astype(np.float32).tobytes(), check=True)
    loop = f"loop from {song.seconds(start) + OVERLAP:.4f}" if start is not None else "no loop"
    print(f"{name}: {len(sound) / RATE:.1f} s, {loop}, peak {np.abs(sound).max():.2f}")


def close_loop(sound, start, end):
    """Cuts the sound where it is most like the place it jumps back to, and blends the last moment with what comes
    before that place, so the jump can't be heard."""
    size, reach = round(0.3 * RATE), round(0.004 * RATE)
    before = sound[start - size:start].sum(1)
    shift = max(range(-reach, reach + 1), key=lambda k: np.dot(before, sound[end + k - size:end + k].sum(1)))
    sound = sound[:end + shift].copy()
    blend = round(0.12 * RATE)
    amount = np.linspace(0, 1, blend)[:, None]
    sound[-blend:] = sound[-blend:] * (1 - amount) + sound[start - blend:start] * amount
    return sound


def normalize(sound):
    """The same loudness for all of them. What is too loud for the file is rounded off."""
    measured = subprocess.run(["ffmpeg", "-hide_banner", "-f", "f32le", "-ar", str(RATE), "-ac", "2", "-i", "-", "-af", "ebur128", "-f", "null", "-"],
                              input=sound.astype(np.float32).tobytes(), capture_output=True).stderr.decode()
    loudness = float(re.findall(r"I:\s+(-?[\d.]+) LUFS", measured)[-1])
    sound = sound * 10 ** ((LOUDNESS - loudness) / 20)
    knee = 0.7
    over = np.abs(sound) > knee
    sound[over] = np.sign(sound[over]) * (knee + (0.95 - knee) * np.tanh((np.abs(sound[over]) - knee) / (0.95 - knee)))
    return sound


def check():
    """Every bar of a melody must have the beats of its bar."""
    source = Path(__file__).read_text()
    for text in re.findall(r'"((?:[a-gr][#b]?\d?:[\d.]+[ |]*)+)"', source):
        for bar in filter(str.strip, text.split("|")):
            beats = read(bar)[1]
            if "|" in text and round(beats, 2) not in (3.0, 4.0):
                raise SystemExit(f"{beats} beats in: {bar}")


if __name__ == "__main__":
    check()
    for chosen in sys.argv[1:] or TUNES:
        render(chosen)
