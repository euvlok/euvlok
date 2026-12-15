import colorsys
import json
import re
import sys
from functools import cache
from itertools import cycle, product
from pathlib import Path

palette_path, tokens_path, flavor, accent = sys.argv[1:]
palette = json.loads(Path(palette_path).read_text())
specs = {}
for row in Path(tokens_path).read_text().splitlines():
    if not row or row.startswith("#"):
        continue
    names, values = row.split("=")
    keys = product(*(part.split(",") for part in names.split()))
    for key, value in zip(keys, cycle(values.split())):
        specs["-".join(key)] = value


def tokens(mode):
    """Resolve each distinct color once per Catppuccin flavor."""
    colors = palette[mode]["colors"]

    @cache
    def resolve(spec):
        if spec == "transparent":
            return spec
        if "/" in spec:
            light, dark = spec.split("/")
            spec = light if mode == "latte" else dark
        name, op, value = re.fullmatch(r"(\w+)([@+-]?)([\d.]*)", spec).groups()
        color = colors[accent if name == "brand" else name]
        if not op:
            return color["hex"]
        shift = float(value) / 100
        if op == "@":
            return color["hex"] + f"{int(shift * 255 + 0.5):02x}"
        hsl = color["hsl"]
        level = hsl["l"] + (shift if op == "+" else -shift)
        rgb = colorsys.hls_to_rgb(hsl["h"] / 360, level, hsl["s"])
        return "#" + bytes(int(c * 255 + 0.5) for c in rgb).hex()

    return {key: resolve(value) for key, value in specs.items()}


json.dump({
    "name": f"Catppuccin {flavor.capitalize()} ({accent.capitalize()})",
    "description": "Soothing pastel theme for Discord Phoenix matching "
                   "catppuccin/discord",
    "author": "Catppuccin",
    "version": "0.2.0",
    "source": "https://github.com/catppuccin/discord",
    "dark_tokens": tokens("frappe" if flavor == "latte" else flavor),
    "light_tokens": tokens("latte"),
}, sys.stdout)
