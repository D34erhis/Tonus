#!/usr/bin/env python3
"""Zeichnet das App-Symbol: das Ende einer beladenen Hantel, das zugleich wie ein steigendes Diagramm wirkt.
Farben und Reihenfolge entsprechen den genormten Scheiben (rot 25 kg, blau 20 kg, gelb 15 kg, grün 10 kg).

Aufruf: python3 tools/build_icon.py            (schreibt in den Asset-Katalog)
Benötigt cairocffi.
"""
import json
import math
import pathlib

import cairocffi as cairo

SIZE = 1024
TARGET = pathlib.Path(__file__).resolve().parent.parent / "Tonus/Resources/Assets.xcassets/AppIcon.appiconset"
# x, Breite, Höhe der Scheiben von außen nach innen
PLATES = [(196, 122, 300), (330, 132, 436), (474, 142, 572), (628, 152, 708)]


def rgb(hex_color):
    return [int(hex_color[i:i + 2], 16) / 255 for i in (1, 3, 5)]


def rounded(c, x, y, w, h, r):
    c.new_sub_path()
    c.arc(x + w - r, y + r, r, -math.pi / 2, 0)
    c.arc(x + w - r, y + h - r, r, 0, math.pi / 2)
    c.arc(x + r, y + h - r, r, math.pi / 2, math.pi)
    c.arc(x + r, y + r, r, math.pi, 3 * math.pi / 2)
    c.close_path()


def draw(path, background, bar, collar, plates):
    surface = cairo.ImageSurface(cairo.FORMAT_RGB24, SIZE, SIZE)
    c = cairo.Context(surface)
    c.set_antialias(cairo.ANTIALIAS_BEST)
    c.set_source_rgb(*rgb(background))
    c.paint()
    middle = SIZE / 2
    # Hülse, dahinter die dünnere Stange bis zum Rand
    c.set_source_rgb(*rgb(bar))
    rounded(c, 104, middle - 42, 760, 84, 20)
    c.fill()
    c.rectangle(850, middle - 25, SIZE - 850, 50)
    c.fill()
    c.set_source_rgb(*rgb(collar))
    rounded(c, 804, middle - 104, 62, 208, 18)
    c.fill()
    for (x, w, h), color in zip(PLATES, plates):
        c.set_source_rgb(*rgb(color))
        rounded(c, x, middle - h / 2, w, h, 34)
        c.fill()
    surface.write_to_png(str(path))


def main():
    TARGET.mkdir(parents=True, exist_ok=True)
    draw(TARGET / "icon-light.png", "#F6F7F5", "#8C9497", "#5F676B", ["#1E9150", "#E3A000", "#1F62D0", "#D8301F"])
    draw(TARGET / "icon-dark.png", "#000000", "#8A9298", "#6B7378", ["#23A562", "#E9AE2C", "#4A86EE", "#E8432F"])
    draw(TARGET / "icon-tinted.png", "#000000", "#6E6E6E", "#525252", ["#8C8C8C", "#ACACAC", "#CCCCCC", "#F2F2F2"])
    images = [
        {"filename": "icon-light.png", "idiom": "universal", "platform": "ios", "size": "1024x1024"},
        {"appearances": [{"appearance": "luminosity", "value": "dark"}], "filename": "icon-dark.png", "idiom": "universal", "platform": "ios", "size": "1024x1024"},
        {"appearances": [{"appearance": "luminosity", "value": "tinted"}], "filename": "icon-tinted.png", "idiom": "universal", "platform": "ios", "size": "1024x1024"},
    ]
    info = {"author": "xcode", "version": 1}
    (TARGET / "Contents.json").write_text(json.dumps({"images": images, "info": info}, indent=2) + "\n")
    (TARGET.parent / "Contents.json").write_text(json.dumps({"info": info}, indent=2) + "\n")
    accent = TARGET.parent / "AccentColor.colorset"
    accent.mkdir(exist_ok=True)

    def color(hex_color):
        r, g, b = (hex_color[i:i + 2] for i in (1, 3, 5))
        return {"color-space": "srgb", "components": {"alpha": "1.000", "red": f"0x{r}", "green": f"0x{g}", "blue": f"0x{b}"}}

    colors = [
        {"color": color("#13181A"), "idiom": "universal"},
        {"appearances": [{"appearance": "luminosity", "value": "dark"}], "color": color("#F2F5F3"), "idiom": "universal"},
    ]
    (accent / "Contents.json").write_text(json.dumps({"colors": colors, "info": info}, indent=2) + "\n")


if __name__ == "__main__":
    main()
