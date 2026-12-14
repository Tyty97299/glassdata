#!/usr/bin/env python3
"""Draws the GlassData app icon, with no dependencies.

Usage:  python3 Tools/make_icon.py

Writes three 1024 PNG files to GlassData/Assets.xcassets/AppIcon.appiconset:
AppIcon1024.png (light), AppIcon1024-dark.png and AppIcon1024-tinted.png.
The icons are drawn rather than stored so the repository stays text-only.
"""
import math
import os
import struct
import zlib

SIZE = 1024
CENTER = 512.0
RADIUS = 300.0
HALF_WIDTH = 42.0

ASSET_DIR = os.path.join(os.path.dirname(os.path.abspath(__file__)),
                         "..", "GlassData", "Assets.xcassets", "AppIcon.appiconset")

# One palette per appearance: background top and bottom, arc start and end, rim light.
VARIANTS = [
    ("AppIcon1024.png", {
        "bg_top": (0xFF, 0xFF, 0xFF),
        "bg_bottom": (0xDE, 0xE9, 0xF7),
        "from": (0x0A, 0x7B, 0xC4),
        "to": (0x00, 0x9E, 0x86),
        "glow": (0x00, 0x9E, 0x86),
        "glow_alpha": 0.10,
        "track_alpha": 0.10,
        "rim_alpha": 0.45,
        "dot": (0x00, 0x6E, 0x60),
        "hairline_alpha": 0.10,
    }),
    ("AppIcon1024-dark.png", {
        "bg_top": (0x0B, 0x16, 0x24),
        "bg_bottom": (0x04, 0x08, 0x0F),
        "from": (0x2A, 0xA8, 0xFF),
        "to": (0x35, 0xE6, 0xC3),
        "glow": (0x1F, 0xB6, 0xA2),
        "glow_alpha": 0.22,
        "track_alpha": 0.12,
        "rim_alpha": 0.45,
        "dot": (0x9B, 0xFF, 0xEC),
        "hairline_alpha": 0.12,
    }),
    ("AppIcon1024-tinted.png", {
        "bg_top": (0x1A, 0x1A, 0x1A),
        "bg_bottom": (0x05, 0x05, 0x05),
        "from": (0xFF, 0xFF, 0xFF),
        "to": (0xD8, 0xD8, 0xD8),
        "glow": (0xFF, 0xFF, 0xFF),
        "glow_alpha": 0.10,
        "track_alpha": 0.18,
        "rim_alpha": 0.30,
        "dot": (0xFF, 0xFF, 0xFF),
        "hairline_alpha": 0.16,
    }),
]


def smoothstep(edge0, edge1, x):
    t = max(0.0, min(1.0, (x - edge0) / (edge1 - edge0)))
    return t * t * (3.0 - 2.0 * t)


def mix(a, b, t):
    return (a[0] + (b[0] - a[0]) * t,
            a[1] + (b[1] - a[1]) * t,
            a[2] + (b[2] - a[2]) * t)


def over(base, colour, alpha):
    return mix(base, colour, max(0.0, min(1.0, alpha)))


def background(x, y, palette):
    colour = mix(palette["bg_top"], palette["bg_bottom"], y / SIZE)
    # Soft glow behind the ring.
    dx = (x - 640) / 620.0
    dy = (y - 300) / 620.0
    glow = smoothstep(1.0, 0.0, math.sqrt(dx * dx + dy * dy)) ** 2
    return over(colour, palette["glow"], palette["glow_alpha"] * glow)


def angle_degrees(x, y):
    return math.degrees(math.atan2(y - CENTER, x - CENTER)) % 360.0


def inside_arc(angle):
    # A 270 degree sweep, clockwise from the top.
    return angle >= 270.0 or angle <= 180.0


def cap_distance(x, y):
    """Distance to the round end caps of the arc."""
    best = 1e9
    for angle in (270.0, 180.0):
        cx = CENTER + RADIUS * math.cos(math.radians(angle))
        cy = CENTER + RADIUS * math.sin(math.radians(angle))
        best = min(best, math.hypot(x - cx, y - cy))
    return best


def shade(x, y, palette):
    colour = background(x, y, palette)
    distance = math.hypot(x - CENTER, y - CENTER)
    angle = angle_degrees(x, y)

    band = abs(distance - RADIUS)
    # Crisp edge with one pixel of anti-aliasing.
    ring = 1.0 - smoothstep(HALF_WIDTH - 1.0, HALF_WIDTH + 1.0, band)
    cap = 1.0 - smoothstep(HALF_WIDTH - 1.0, HALF_WIDTH + 1.0, cap_distance(x, y))
    filled = ring if inside_arc(angle) else cap

    # Gradient across the filled arc.
    t = max(0.0, min(1.0, ((x - 212.0) + (y - 212.0)) / 1200.0))
    ring_colour = mix(palette["from"], palette["to"], t)

    # Inner shading and a bright specular rim on the upper left.
    inner_shadow = smoothstep(0.0, 1.0, 1.0 - abs(band - (HALF_WIDTH - 14.0)) / 12.0)
    dark_ink = (0x02, 0x2A, 0x30) if palette["bg_top"][0] < 0x80 else (0x0A, 0x22, 0x33)
    ring_colour = over(ring_colour, dark_ink, 0.18 * inner_shadow)

    rim = smoothstep(0.0, 1.0, 1.0 - abs(band - (HALF_WIDTH - 3.0)) / 6.0)
    rim_angle = smoothstep(0.0, 1.0, math.cos(math.radians(angle - 215.0)))
    ring_colour = over(ring_colour, (0xFF, 0xFF, 0xFF), palette["rim_alpha"] * rim * max(0.0, rim_angle))

    colour = over(colour, ring_colour, filled)

    # The unfilled part of the track.
    track = ring * (0.0 if inside_arc(angle) else 1.0)
    ink = (0xFF, 0xFF, 0xFF) if palette["bg_top"][0] < 0x80 else (0x0C, 0x16, 0x22)
    colour = over(colour, ink, palette["track_alpha"] * track)

    # A thin outer hairline, and a small inner dot as a focal point.
    hairline = smoothstep(0.0, 1.0, 1.0 - abs(distance - (RADIUS + HALF_WIDTH + 9.0)) / 6.0)
    colour = over(colour, palette["to"], palette["hairline_alpha"] * hairline)

    dot = 1.0 - smoothstep(17.0, 19.0, math.hypot(x - CENTER, y - CENTER))
    colour = over(colour, palette["dot"], 0.85 * dot)

    return tuple(int(round(max(0.0, min(255.0, channel)))) for channel in colour)


def render(palette):
    rows = []
    for y in range(SIZE):
        row = bytearray()
        previous = (0, 0, 0)
        row.append(1)  # PNG filter: Sub
        for x in range(SIZE):
            pixel = shade(float(x) + 0.5, float(y) + 0.5, palette)
            row.extend(((pixel[0] - previous[0]) & 0xFF,
                        (pixel[1] - previous[1]) & 0xFF,
                        (pixel[2] - previous[2]) & 0xFF))
            previous = pixel
        rows.append(bytes(row))
    return b"".join(rows)


def chunk(kind, data):
    return (struct.pack(">I", len(data)) + kind + data
            + struct.pack(">I", zlib.crc32(kind + data) & 0xFFFFFFFF))


def main():
    os.makedirs(ASSET_DIR, exist_ok=True)
    for filename, palette in VARIANTS:
        header = struct.pack(">IIBBBBB", SIZE, SIZE, 8, 2, 0, 0, 0)
        png = (b"\x89PNG\r\n\x1a\n"
               + chunk(b"IHDR", header)
               + chunk(b"IDAT", zlib.compress(render(palette), 9))
               + chunk(b"IEND", b""))
        path = os.path.join(ASSET_DIR, filename)
        with open(path, "wb") as handle:
            handle.write(png)
        print("wrote", os.path.normpath(path), len(png), "bytes")


if __name__ == "__main__":
    main()
