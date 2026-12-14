#!/usr/bin/env python3
"""Writes the two alert sounds as small WAV files, with no dependencies.

Usage:  python3 Tools/make_sounds.py

GlassDataWarning.wav is a firm two-step beep for a warning.
GlassDataSummary.wav is a soft chime for a summary.
CI draws them before the build, so the repository stays text-only.
"""
import math
import os
import struct
import wave

RATE = 44_100
OUT_DIR = os.path.join(os.path.dirname(os.path.abspath(__file__)),
                       "..", "GlassData", "Resources")


def tone(seconds, frequency, gain, decay=5.0, harmonics=(1.0,)):
    """One soft tone. A short attack and an exponential decay, so there is no click."""
    frames = []
    count = int(RATE * seconds)
    for index in range(count):
        time = index / RATE
        envelope = math.exp(-decay * time)
        attack = min(1.0, time / 0.012)
        value = 0.0
        for step, weight in enumerate(harmonics, start=1):
            value += weight * math.sin(2 * math.pi * frequency * step * time)
        value *= gain * envelope * attack
        frames.append(int(max(-1.0, min(1.0, value)) * 32_767))
    return frames


def silence(seconds):
    return [0] * int(RATE * seconds)


def write(name, frames):
    os.makedirs(OUT_DIR, exist_ok=True)
    path = os.path.join(OUT_DIR, name)
    with wave.open(path, "wb") as handle:
        handle.setnchannels(1)
        handle.setsampwidth(2)
        handle.setframerate(RATE)
        handle.writeframes(b"".join(struct.pack("<h", frame) for frame in frames))
    print("wrote", os.path.normpath(path), len(frames) * 2, "bytes")


def main():
    warning = (tone(0.16, 880.0, 0.34, decay=7.0)
               + silence(0.04)
               + tone(0.28, 1174.7, 0.34, decay=6.0))
    summary = tone(0.55, 523.25, 0.22, decay=5.0, harmonics=(1.0, 0.35, 0.12))
    write("GlassDataWarning.wav", warning)
    write("GlassDataSummary.wav", summary)


if __name__ == "__main__":
    main()
