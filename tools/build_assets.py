"""Regenerates the images the app bundles instead of drawing at runtime.

  images/logos/<channel>.png  every channel's pixel logo, from the live lineup
  images/tv-static-sheet.png  all frames of the channel-change static

Run it when channels or logos change upstream, then run tools/package.py.
Requires Pillow.
"""
import json
import os
import sys
import urllib.request

from PIL import Image

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
LINEUP_URL = "https://data.spelunkr.tv/lineup.json"
# A 32px logo is shown 48 physical pixels wide on a 1080p Roku. Exactly double
# that keeps the pixel art crisp when the TV scales it.
LOGO_SCALE = 3
STATIC_FRAME = (187, 105)
STATIC_COLUMNS = 4
FIXED_COLORS = {
    "k": "0B0F26",
    "n": "2A3580",
    "s": "8899CC",
    "p": "E8EAF0",
    "g": "FFD740",
    "o": "D2500C",
    "r": "C8143C",
}


def rgb(hex_color):
    return tuple(int(hex_color[i:i + 2], 16) for i in (0, 2, 4))


def hsv_rgb(hue, saturation, value):
    """Match spelunkr.tv's browser color conversion, including JS rounding."""
    hue %= 360
    saturation /= 100
    value /= 100
    result = []
    for offset in (5, 3, 1):
        position = (offset + hue / 60) % 6
        triangle = max(0, min(position, 4 - position, 1))
        result.append(int((value - value * saturation * triangle) * 255 + 0.5))
    return tuple(result)


def hue_toward(hue, target, maximum_step):
    difference = (target - hue + 540) % 360 - 180
    direction = (difference > 0) - (difference < 0)
    return (hue + direction * min(maximum_step, abs(difference))) % 360


def channel_colors(channel):
    hex_color = (channel.get("color") or "#FFFFFF").lstrip("#")
    if len(hex_color) != 6:
        hex_color = "FFFFFF"
    red, green, blue = (value / 255 for value in rgb(hex_color))
    high, low = max(red, green, blue), min(red, green, blue)
    delta = high - low
    hue = 0
    if delta:
        if high == red:
            hue = ((green - blue) / delta + (6 if green < blue else 0)) / 6 * 360
        elif high == green:
            hue = ((blue - red) / delta + 2) / 6 * 360
        else:
            hue = ((red - green) / delta + 4) / 6 * 360
    saturation = delta / high * 100 if high else 0
    value = high * 100
    return {
        "c": rgb(hex_color),
        "d": hsv_rgb(hue_toward(hue, 255, 14), min(100, saturation * 1.1), value * 0.6),
        "l": hsv_rgb(hue_toward(hue, 50, 10), saturation * 0.6, value + (100 - value) * 0.6),
    }


def render_logo(channel, path):
    rows = channel["logomark"]["rows"]
    palette = {key: rgb(value) for key, value in FIXED_COLORS.items()}
    palette.update(channel_colors(channel))
    image = Image.new("RGBA", (len(rows[0]), len(rows)), (0, 0, 0, 0))
    for y, row in enumerate(rows):
        for x, key in enumerate(row):
            if key in palette:
                image.putpixel((x, y), palette[key] + (255,))
    size = (image.width * LOGO_SCALE, image.height * LOGO_SCALE)
    image.resize(size, Image.NEAREST).save(path, optimize=True)


def build_logos():
    request = urllib.request.Request(
        LINEUP_URL,
        headers={
            "User-Agent": "SpelunkrRoku/1.0",
            "Referer": "https://spelunkr.tv/directory",
            "Origin": "https://spelunkr.tv",
            "Accept": "application/json,*/*",
        },
    )
    with urllib.request.urlopen(request, timeout=30) as response:
        lineup = json.load(response)
    logo_dir = os.path.join(ROOT, "images", "logos")
    os.makedirs(logo_dir, exist_ok=True)
    count = 0
    for channel in lineup["channels"]:
        if (channel.get("logomark") or {}).get("rows"):
            render_logo(channel, os.path.join(logo_dir, channel["id"] + ".png"))
            count += 1
    print(f"wrote {count} logos")
    return count


def main():
    build_logos()

    # Poster nodes draw only a GIF's first frame, so every frame goes on one sheet
    # that MainScene.xml steps through. Half size keeps its texture near 1 MB.
    gif = Image.open(os.path.join(ROOT, "images", "tv-static.gif"))
    sheet = Image.new("RGB", (STATIC_FRAME[0] * STATIC_COLUMNS, STATIC_FRAME[1] * STATIC_COLUMNS))
    for index in range(gif.n_frames):
        gif.seek(index)
        frame = gif.convert("RGB").resize(STATIC_FRAME, Image.NEAREST)
        sheet.paste(frame, ((index % STATIC_COLUMNS) * STATIC_FRAME[0], (index // STATIC_COLUMNS) * STATIC_FRAME[1]))
    sheet.quantize(32).save(os.path.join(ROOT, "images", "tv-static-sheet.png"), optimize=True)
    print(f"wrote tv-static-sheet.png with {gif.n_frames} frames")


if __name__ == "__main__":
    sys.exit(main())
