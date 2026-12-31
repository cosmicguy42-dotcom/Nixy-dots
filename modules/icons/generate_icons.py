#!/usr/bin/env python3
"""
Fast Pure-Python Vector SVG + Pillow Frosted Glass macOS Icon Theme Generator.
Builds both:
  - Maxy-Mono-Blue (Light-Blue Unicolor Frosted Glass — Default)
  - Maxy-Mono-Dark (Dark & Grey Smoked Frosted Glass — R=G=B, 0% Saturation)

Architecture:
  - Deduplicates real SVG targets from WhiteSur-dark (+ WhiteSur symlink targets)
    and transforms all unique SVGs in parallel across CPU cores via ProcessPoolExecutor.
  - Preserves GTK/Qt symbolic icon semantics (`currentColor` / `ColorScheme-*`)
    while eliminating all chromatic/rainbow accent colors everywhere.
  - Closes the `hicolor` rainbow fallback leak by scanning installed packages'
    `.desktop` `Icon=` entries and `hicolor`/`pixmaps` assets (+ Papirus vector
    fallbacks) so 100% of installed apps have translucent frosted glass icons.
"""

from __future__ import annotations

import argparse
import base64
import concurrent.futures
import configparser
import io
import math
import os
import re
import shutil
import struct
import subprocess
import sys
import time
import xml.etree.ElementTree as ET
from pathlib import Path
from typing import Dict, Iterable, List, Optional, Set, Tuple

from PIL import Image, ImageChops, ImageDraw

# Register standard SVG namespaces so ElementTree emits clean `<svg>` without `ns0:` prefixes
SVG_NS = "http://www.w3.org/2000/svg"
XLINK_NS = "http://www.w3.org/1999/xlink"
SODIPODI_NS = "http://sodipodi.sourceforge.net/DTD/sodipodi-0.dtd"
INKSCAPE_NS = "http://www.inkscape.org/namespaces/inkscape"

ET.register_namespace("", SVG_NS)
ET.register_namespace("xlink", XLINK_NS)
ET.register_namespace("sodipodi", SODIPODI_NS)
ET.register_namespace("inkscape", INKSCAPE_NS)

# Complete W3C CSS/SVG named colors -> (R, G, B)
NAMED_COLORS: Dict[str, Tuple[int, int, int]] = {
    "aliceblue": (240, 248, 255), "antiquewhite": (250, 235, 215), "aqua": (0, 255, 255),
    "aquamarine": (127, 255, 212), "azure": (240, 255, 255), "beige": (245, 245, 220),
    "bisque": (255, 228, 196), "black": (0, 0, 0), "blanchedalmond": (255, 235, 205),
    "blue": (0, 0, 255), "blueviolet": (138, 43, 226), "brown": (165, 42, 42),
    "burlywood": (222, 184, 135), "cadetblue": (95, 158, 160), "chartreuse": (127, 255, 0),
    "chocolate": (210, 105, 30), "coral": (255, 127, 80), "cornflowerblue": (100, 149, 237),
    "cornsilk": (255, 248, 220), "crimson": (220, 20, 60), "cyan": (0, 255, 255),
    "darkblue": (0, 0, 139), "darkcyan": (0, 139, 139), "darkgoldenrod": (184, 134, 11),
    "darkgray": (169, 169, 169), "darkgreen": (0, 100, 0), "darkgrey": (169, 169, 169),
    "darkkhaki": (189, 183, 107), "darkmagenta": (139, 0, 139), "darkolivegreen": (85, 107, 47),
    "darkorange": (255, 140, 0), "darkorchid": (153, 50, 204), "darkred": (139, 0, 0),
    "darksalmon": (233, 150, 122), "darkseagreen": (143, 188, 143), "darkslateblue": (72, 61, 139),
    "darkslategray": (47, 79, 79), "darkslategrey": (47, 79, 79), "darkturquoise": (0, 206, 209),
    "darkviolet": (148, 0, 211), "deeppink": (255, 20, 147), "deepskyblue": (0, 191, 255),
    "dimgray": (105, 105, 105), "dimgrey": (105, 105, 105), "dodgerblue": (30, 144, 255),
    "firebrick": (178, 34, 34), "floralwhite": (255, 250, 240), "forestgreen": (34, 139, 34),
    "fuchsia": (255, 0, 255), "gainsboro": (220, 220, 220), "ghostwhite": (248, 248, 255),
    "gold": (255, 215, 0), "goldenrod": (218, 165, 32), "gray": (128, 128, 128),
    "green": (0, 128, 0), "greenyellow": (173, 255, 47), "grey": (128, 128, 128),
    "honeydew": (240, 255, 240), "hotpink": (255, 105, 180), "indianred": (205, 92, 92),
    "indigo": (75, 0, 130), "ivory": (255, 255, 240), "khaki": (240, 230, 140),
    "lavender": (230, 230, 250), "lavenderblush": (255, 240, 245), "lawngreen": (124, 252, 0),
    "lemonchiffon": (255, 250, 205), "lightblue": (173, 216, 230), "lightcoral": (240, 128, 128),
    "lightcyan": (224, 255, 255), "lightgoldenrodyellow": (250, 250, 210), "lightgray": (211, 211, 211),
    "lightgreen": (144, 238, 144), "lightgrey": (211, 211, 211), "lightpink": (255, 182, 193),
    "lightsalmon": (255, 160, 122), "lightseagreen": (32, 178, 170), "lightskyblue": (135, 206, 250),
    "lightslategray": (119, 136, 153), "lightslategrey": (119, 136, 153), "lightsteelblue": (176, 196, 222),
    "lightyellow": (255, 255, 224), "lime": (0, 255, 0), "limegreen": (50, 205, 50),
    "linen": (250, 240, 230), "magenta": (255, 0, 255), "maroon": (128, 0, 0),
    "mediumaquamarine": (102, 205, 170), "mediumblue": (0, 0, 205), "mediumorchid": (186, 85, 211),
    "mediumpurple": (147, 112, 219), "mediumseagreen": (60, 179, 113), "mediumslateblue": (123, 104, 238),
    "mediumspringgreen": (0, 250, 154), "mediumturquoise": (72, 209, 204), "mediumvioletred": (199, 21, 133),
    "midnightblue": (25, 25, 112), "mintcream": (245, 255, 250), "mistyrose": (255, 228, 225),
    "moccasin": (255, 228, 181), "navajowhite": (255, 222, 173), "navy": (0, 0, 128),
    "oldlace": (253, 245, 230), "olive": (128, 128, 0), "olivedrab": (107, 142, 35),
    "orange": (255, 165, 0), "orangered": (255, 69, 0), "orchid": (218, 112, 214),
    "palegoldenrod": (238, 232, 170), "palegreen": (152, 251, 152), "paleturquoise": (175, 238, 238),
    "palevioletred": (219, 112, 147), "papayawhip": (255, 239, 213), "peachpuff": (255, 218, 185),
    "peru": (205, 133, 63), "pink": (255, 192, 203), "plum": (221, 160, 221),
    "powderblue": (176, 224, 230), "purple": (128, 0, 128), "rebeccapurple": (102, 51, 153),
    "red": (255, 0, 0), "rosybrown": (188, 143, 143), "royalblue": (65, 105, 225),
    "saddlebrown": (139, 69, 19), "salmon": (250, 128, 114), "sandybrown": (244, 164, 96),
    "seagreen": (46, 139, 87), "seashell": (255, 245, 238), "sienna": (160, 82, 45),
    "silver": (192, 192, 192), "skyblue": (135, 206, 235), "slateblue": (106, 90, 205),
    "slategray": (112, 128, 144), "slategrey": (112, 128, 144), "snow": (255, 250, 250),
    "springgreen": (0, 255, 127), "steelblue": (70, 130, 180), "tan": (210, 180, 140),
    "teal": (0, 128, 128), "thistle": (216, 191, 216), "tomato": (255, 99, 71),
    "turquoise": (64, 224, 208), "violet": (238, 130, 238), "wheat": (245, 222, 179),
    "white": (255, 255, 255), "whitesmoke": (245, 245, 245), "yellow": (255, 255, 0),
    "yellowgreen": (154, 205, 50),
}

SKIP_PAINT_VALUES = {
    "", "none", "transparent", "currentcolor", "inherit", "initial", "unset",
    "context-fill", "context-stroke",
}

COLOR_ATTRS = {
    "fill", "stroke", "stop-color", "flood-color", "lighting-color", "color", "solid-color",
    "pagecolor", "bordercolor", "inkscape:deskcolor",
}

STYLE_COLOR_PROPS = {
    "fill", "stroke", "stop-color", "flood-color", "lighting-color", "color", "solid-color",
    "text-decoration-color", "background", "background-color", "border-color",
}

HEX_TOKEN_RE = re.compile(r'(?<!href=")(?<!href=\')#([0-9a-fA-F]{3,8})\b')
RGB_FUNC_RE = re.compile(r"rgba?\(\s*([^)]+)\)", re.IGNORECASE)
B64_PNG_RE = re.compile(r"(data:image/png;base64,)([A-Za-z0-9+/=\s]+)")
URL_ID_RE = re.compile(r"^url\(#([^)]+)\)$")


def clamp_byte(v: float) -> int:
    return 0 if v <= 0 else (255 if v >= 255 else int(round(v)))


def luminance(r: int, g: int, b: int) -> float:
    return (0.2126 * r + 0.7152 * g + 0.0722 * b) / 255.0


def lerp_rgb(c0: Tuple[int, int, int], c1: Tuple[int, int, int], t: float) -> Tuple[int, int, int]:
    t = 0.0 if t < 0.0 else (1.0 if t > 1.0 else t)
    return (
        clamp_byte(c0[0] + (c1[0] - c0[0]) * t),
        clamp_byte(c0[1] + (c1[1] - c0[1]) * t),
        clamp_byte(c0[2] + (c1[2] - c0[2]) * t),
    )


def map_fg_rgb(r: int, g: int, b: int, palette: str, invert: bool = False, is_shadow: bool = False) -> Tuple[int, int, int]:
    """
    Deterministic luminance -> unicolor ramp:
      - 'blue': #4882A4 (shadow) -> #7DC4E4 (mid) -> #E0F4FF (bright), strictly icy-blue (R <= G <= B, B > R)
      - 'dark': #6B6B6B (shadow) -> #A6A6A6 (mid) -> #F0F0F0 (bright), strictly R == G == B (0.0% saturation)
    """
    lum = luminance(r, g, b)
    if is_shadow:
        if palette == "blue":
            return lerp_rgb((15, 29, 44), (36, 64, 92), lum)
        v = clamp_byte(16 + lum * 36)
        return (v, v, v)

    if invert:
        lum = 1.0 - lum

    # Gentle S-curve boost so mid/bright foreground glyphs pop against frosted glass
    lum_boosted = math.pow(max(0.0, min(1.0, lum)), 0.82)

    if palette == "blue":
        low = (72, 130, 164)    # #4882A4
        mid = (125, 196, 228)   # #7DC4E4
        high = (224, 244, 255)  # #E0F4FF
    else:
        low = (107, 107, 107)   # #6B6B6B (R=G=B)
        mid = (166, 166, 166)   # #A6A6A6 (R=G=B)
        high = (240, 240, 240)  # #F0F0F0 (R=G=B)

    if lum_boosted <= 0.5:
        return lerp_rgb(low, mid, lum_boosted * 2.0)
    return lerp_rgb(mid, high, (lum_boosted - 0.5) * 2.0)


def rgb_to_hex(rgb: Tuple[int, int, int], alpha: Optional[int] = None) -> str:
    if alpha is not None and alpha < 255:
        return f"#{rgb[0]:02x}{rgb[1]:02x}{rgb[2]:02x}{alpha:02x}"
    return f"#{rgb[0]:02x}{rgb[1]:02x}{rgb[2]:02x}"


def parse_color(val: str) -> Optional[Tuple[int, int, int, Optional[int]]]:
    """Parse #RGB, #RGBA, #RRGGBB, #RRGGBBAA, rgb(), rgba(), or named CSS color."""
    s = re.sub(r"\s*!important\s*$", "", val.strip(), flags=re.IGNORECASE)
    low = s.lower()
    if low in SKIP_PAINT_VALUES or low.startswith("url(") or low.startswith("var("):
        return None
    if low in NAMED_COLORS:
        r, g, b = NAMED_COLORS[low]
        return (r, g, b, None)
    if s.startswith("#"):
        h = s[1:]
        try:
            if len(h) == 3:
                return (int(h[0] * 2, 16), int(h[1] * 2, 16), int(h[2] * 2, 16), None)
            if len(h) == 4:
                return (int(h[0] * 2, 16), int(h[1] * 2, 16), int(h[2] * 2, 16), int(h[3] * 2, 16))
            if len(h) == 6:
                return (int(h[0:2], 16), int(h[2:4], 16), int(h[4:6], 16), None)
            if len(h) == 8:
                return (int(h[0:2], 16), int(h[2:4], 16), int(h[4:6], 16), int(h[6:8], 16))
        except ValueError:
            return None
        return None
    m = RGB_FUNC_RE.fullmatch(s)
    if m:
        parts = [p.strip() for p in re.split(r"[,/\s]+", m.group(1).strip()) if p.strip()]
        if len(parts) >= 3:
            try:
                comps = []
                for p in parts[:3]:
                    if p.endswith("%"):
                        comps.append(clamp_byte(float(p[:-1]) * 2.55))
                    else:
                        comps.append(clamp_byte(float(p)))
                alpha: Optional[int] = None
                if len(parts) >= 4:
                    ap = parts[3]
                    if ap.endswith("%"):
                        alpha = clamp_byte(float(ap[:-1]) * 2.55)
                    else:
                        af = float(ap)
                        alpha = clamp_byte(af * 255.0 if af <= 1.0 else af)
                return (comps[0], comps[1], comps[2], alpha)
            except ValueError:
                return None
    return None


def parse_num(val: Optional[str]) -> Optional[float]:
    if not val:
        return None
    s = val.strip()
    for unit in ("px", "pt", "mm", "cm", "in"):
        if s.endswith(unit):
            s = s[: -len(unit)].strip()
            break
    if s.endswith("%"):
        return None
    try:
        return float(s)
    except ValueError:
        return None


def local_tag(tag: str) -> str:
    return tag.split("}", 1)[-1] if "}" in tag else tag


def get_svg_box(root: ET.Element) -> Tuple[float, float, float, float]:
    vb = root.get("viewBox")
    if vb:
        parts = [float(x) for x in vb.replace(",", " ").split() if x]
        if len(parts) == 4 and parts[2] > 0 and parts[3] > 0:
            return (parts[0], parts[1], parts[2], parts[3])
    w = parse_num(root.get("width")) or 64.0
    h = parse_num(root.get("height")) or 64.0
    return (0.0, 0.0, w, h)


def parse_style(style_str: str) -> List[Tuple[str, str]]:
    out: List[Tuple[str, str]] = []
    for item in style_str.split(";"):
        if ":" in item:
            k, v = item.split(":", 1)
            out.append((k.strip(), v.strip()))
    return out


def format_style(pairs: List[Tuple[str, str]]) -> str:
    return ";".join(f"{k}:{v}" for k, v in pairs if k)


def get_paint(el: ET.Element, prop: str) -> Optional[str]:
    st = el.get("style")
    if st:
        for k, v in reversed(parse_style(st)):
            if k.lower() == prop:
                return v
    return el.get(prop)


def get_opacity_val(el: ET.Element) -> float:
    op = 1.0
    for attr in ("opacity", "fill-opacity"):
        v = get_paint(el, attr)
        if v:
            try:
                op *= float(v)
            except ValueError:
                pass
    return op


def collect_gradient_lums(root: ET.Element) -> Dict[str, float]:
    """Compute average stop luminance for every linearGradient/radialGradient id."""
    grad_stops: Dict[str, List[float]] = {}
    grad_hrefs: Dict[str, str] = {}
    for el in root.iter():
        lt = local_tag(el.tag)
        if lt in ("linearGradient", "radialGradient"):
            gid = el.get("id")
            if not gid:
                continue
            href = el.get(f"{{{XLINK_NS}}}href") or el.get("href") or ""
            if href.startswith("#"):
                grad_hrefs[gid] = href[1:]
            lums: List[float] = []
            for child in el:
                if local_tag(child.tag) == "stop":
                    sc = get_paint(child, "stop-color")
                    if sc:
                        parsed = parse_color(sc)
                        if parsed:
                            lums.append(luminance(parsed[0], parsed[1], parsed[2]))
            if lums:
                grad_stops[gid] = lums

    out: Dict[str, float] = {}
    for gid in set(list(grad_stops.keys()) + list(grad_hrefs.keys())):
        cur = gid
        visited = set()
        while cur and cur not in grad_stops and cur in grad_hrefs and cur not in visited:
            visited.add(cur)
            cur = grad_hrefs[cur]
        if cur in grad_stops:
            vals = grad_stops[cur]
            out[gid] = sum(vals) / len(vals)
    return out


def paint_luminance(paint: Optional[str], grad_lums: Dict[str, float]) -> Optional[float]:
    if not paint:
        return None
    m = URL_ID_RE.match(paint.strip())
    if m:
        return grad_lums.get(m.group(1))
    parsed = parse_color(paint)
    if parsed:
        return luminance(parsed[0], parsed[1], parsed[2])
    return None


def is_squircle_path(d: str) -> bool:
    """Detect WhiteSur 64x64 or 16.933x16.933 full-bleed squircle <path> backdrops."""
    if not d or len(d) > 360:
        return False
    # Exclude hollow 2-subpath drop-shadow rings (`z m` / `zm`)
    if re.search(r"[zZ]\s*[mM]", d):
        return False
    has_64 = (
        ("17" in d or "47" in d)
        and ("3.89" in d or "3.96" in d or "3.99" in d or " 4" in d or "4A" in d or "4a" in d)
        and ("59.9" in d or "60" in d or "12.97" in d or "13.00" in d)
    )
    has_16 = (
        ("4.49" in d or "4.3" in d)
        and ("1.05" in d)
        and ("15.87" in d or "12.4" in d or "3.44" in d)
    )
    return has_64 or has_16


def inject_glass_defs(
    root: ET.Element,
    palette: str,
    plate_opacity_scale: float = 1.0,
) -> None:
    """Inject translucent frosted glass fill, top frost sheen, and specular glass rim gradients."""
    defs = None
    for child in root:
        if local_tag(child.tag) == "defs":
            defs = child
            break
    if defs is None:
        defs = ET.Element(f"{{{SVG_NS}}}defs")
        root.insert(0, defs)

    # Remove any prior maxy-glass-* defs if re-running
    for existing in list(defs):
        if (existing.get("id") or "").startswith("maxy-glass-"):
            defs.remove(existing)

    # 1. Translucent Frosted Glass Plate Fill (objectBoundingBox so it works in ANY coordinate system!)
    g_fill = ET.SubElement(
        defs,
        f"{{{SVG_NS}}}linearGradient",
        {
            "id": "maxy-glass-fill",
            "x1": "0", "y1": "0", "x2": "0.35", "y2": "1",
            "gradientUnits": "objectBoundingBox",
        },
    )
    if palette == "blue":
        stops_fill = [
            ("0%", "#7DC4E4", f"{0.38 * plate_opacity_scale:.3f}"),
            ("48%", "#4882A4", f"{0.33 * plate_opacity_scale:.3f}"),
            ("100%", "#1B2D42", f"{0.36 * plate_opacity_scale:.3f}"),
        ]
        stops_rim = [
            ("0%", "#E0F4FF", "0.62"),
            ("50%", "#BAE6FD", "0.48"),
            ("100%", "#7DC4E4", "0.26"),
        ]
        sheen_color = "#E0F4FF"
    else:
        # Strict R=G=B (0.00% saturation!) smoked dark frosted glass
        stops_fill = [
            ("0%", "#3D3D3D", f"{0.40 * plate_opacity_scale:.3f}"),
            ("50%", "#262626", f"{0.37 * plate_opacity_scale:.3f}"),
            ("100%", "#161616", f"{0.40 * plate_opacity_scale:.3f}"),
        ]
        stops_rim = [
            ("0%", "#FFFFFF", "0.52"),
            ("50%", "#D8D8D8", "0.36"),
            ("100%", "#9E9E9E", "0.20"),
        ]
        sheen_color = "#FFFFFF"

    for off, col, op in stops_fill:
        ET.SubElement(g_fill, f"{{{SVG_NS}}}stop", {"offset": off, "stop-color": col, "stop-opacity": op})

    # 2. Specular Top-Lit Glass Rim Gradient
    g_rim = ET.SubElement(
        defs,
        f"{{{SVG_NS}}}linearGradient",
        {
            "id": "maxy-glass-rim",
            "x1": "0", "y1": "0", "x2": "0.5", "y2": "1",
            "gradientUnits": "objectBoundingBox",
        },
    )
    for off, col, op in stops_rim:
        ET.SubElement(g_rim, f"{{{SVG_NS}}}stop", {"offset": off, "stop-color": col, "stop-opacity": op})

    # 3. Subtle Liquid-Glass Top Frost Highlight Sheen
    g_sheen = ET.SubElement(
        defs,
        f"{{{SVG_NS}}}linearGradient",
        {
            "id": "maxy-glass-sheen",
            "x1": "0", "y1": "0", "x2": "0", "y2": "1",
            "gradientUnits": "objectBoundingBox",
        },
    )
    ET.SubElement(g_sheen, f"{{{SVG_NS}}}stop", {"offset": "0%", "stop-color": sheen_color, "stop-opacity": "0.18"})
    ET.SubElement(g_sheen, f"{{{SVG_NS}}}stop", {"offset": "42%", "stop-color": sheen_color, "stop-opacity": "0.03"})
    ET.SubElement(g_sheen, f"{{{SVG_NS}}}stop", {"offset": "100%", "stop-color": sheen_color, "stop-opacity": "0.0"})


def apply_glass_plate_attrs(el: ET.Element, stroke_w: float) -> None:
    """Convert a backdrop squircle/folder/sheet element into translucent frosted glass + specular rim."""
    if "style" in el.attrib:
        kept = [
            (k, v)
            for k, v in parse_style(el.attrib["style"])
            if k.lower() not in ("fill", "fill-opacity", "stroke", "stroke-width", "stroke-opacity", "opacity")
        ]
        if kept:
            el.set("style", format_style(kept))
        else:
            del el.attrib["style"]
    for attr in ("fill-opacity", "stroke-opacity", "opacity"):
        el.attrib.pop(attr, None)
    el.set("fill", "url(#maxy-glass-fill)")
    el.set("stroke", "url(#maxy-glass-rim)")
    el.set("stroke-width", f"{stroke_w:.3f}")


def recolor_b64_png(b64_data: str, palette: str, invert: bool = False) -> str:
    """Recolor any embedded base64 RGBA PNG so zero chromatic pixels survive."""
    try:
        raw = base64.b64decode(b64_data)
        im = Image.open(io.BytesIO(raw)).convert("RGBA")
    except Exception:
        return b64_data

    r_ch, g_ch, b_ch, a_ch = im.split()
    # Quick extrema check: if R == G == B everywhere already and palette == 'dark', keep fast path
    diff_rg = ImageChops.difference(r_ch, g_ch).getextrema()[1]
    diff_gb = ImageChops.difference(g_ch, b_ch).getextrema()[1]
    max_rgb = max(r_ch.getextrema()[1], g_ch.getextrema()[1], b_ch.getextrema()[1])

    # Pure black drop-shadow PNG (`R=G=B=0` everywhere): keep grayscale/neutral in dark, subtle navy in blue
    if max_rgb <= 4 and diff_rg == 0 and diff_gb == 0:
        if palette == "dark":
            return b64_data
        # Tint shadow slightly cool slate-blue (#0D1824) so R <= G <= B
        nr = r_ch.point(lambda _: 13)
        ng = g_ch.point(lambda _: 24)
        nb = b_ch.point(lambda _: 36)
        out_im = Image.merge("RGBA", (nr, ng, nb, a_ch))
    elif diff_rg == 0 and diff_gb == 0 and palette == "dark" and not invert:
        return b64_data
    else:
        gray = im.convert("L")
        lut_r: List[int] = []
        lut_g: List[int] = []
        lut_b: List[int] = []
        for idx in range(256):
            mr, mg, mb = map_fg_rgb(idx, idx, idx, palette, invert=invert, is_shadow=(max_rgb <= 20))
            lut_r.append(mr)
            lut_g.append(mg)
            lut_b.append(mb)
        out_im = Image.merge("RGBA", (gray.point(lut_r), gray.point(lut_g), gray.point(lut_b), a_ch))

    buf = io.BytesIO()
    out_im.save(buf, format="PNG", optimize=False)
    return base64.b64encode(buf.getvalue()).decode("ascii")


def recolor_css_text(css: str, palette: str, invert: bool) -> str:
    """Recolor hex, rgb(), and named colors inside <style> CSS blocks."""
    def repl_rgb(m: re.Match[str]) -> str:
        parsed = parse_color(m.group(0))
        if not parsed:
            return m.group(0)
        rgb = map_fg_rgb(parsed[0], parsed[1], parsed[2], palette, invert=invert)
        return rgb_to_hex(rgb, parsed[3])

    def repl_hex(m: re.Match[str]) -> str:
        parsed = parse_color(m.group(0))
        if not parsed:
            return m.group(0)
        rgb = map_fg_rgb(parsed[0], parsed[1], parsed[2], palette, invert=invert)
        return rgb_to_hex(rgb, parsed[3])

    def repl_prop_named(m: re.Match[str]) -> str:
        prop, val = m.group(1), m.group(2)
        low = val.strip().lower()
        if low in NAMED_COLORS:
            r, g, b = NAMED_COLORS[low]
            return f"{prop}:{rgb_to_hex(map_fg_rgb(r, g, b, palette, invert=invert))}"
        return m.group(0)

    out = RGB_FUNC_RE.sub(repl_rgb, css)
    out = HEX_TOKEN_RE.sub(repl_hex, out)
    out = re.sub(
        r"\b(fill|stroke|stop-color|flood-color|lighting-color|color)\s*:\s*([a-zA-Z]+)\b",
        repl_prop_named,
        out,
    )
    return out


def recolor_fe_color_matrix(el: ET.Element, palette: str, invert: bool) -> None:
    """Eliminate chromatic RGB glows/shadows inside SVG <feColorMatrix> filter primitives."""
    ctype = (el.get("type") or "matrix").strip().lower()
    if ctype == "saturate":
        el.set("values", "0")
        return
    if ctype == "huerotate":
        el.set("type", "saturate")
        el.set("values", "0")
        return
    if ctype != "matrix":
        return
    vals_str = el.get("values")
    if not vals_str:
        return
    try:
        nums = [float(x) for x in re.split(r"[\s,]+", vals_str.strip()) if x]
    except ValueError:
        return
    if len(nums) != 20:
        return

    rgb_weights_zero = all(abs(nums[i]) < 1e-6 for i in (0, 1, 2, 3, 5, 6, 7, 8, 10, 11, 12, 13))
    if rgb_weights_zero:
        rf, gf, bf = nums[4], nums[9], nums[14]
        if abs(rf) < 1e-4 and abs(gf) < 1e-4 and abs(bf) < 1e-4:
            if palette == "blue":
                nums[4], nums[9], nums[14] = round(13 / 255.0, 5), round(24 / 255.0, 5), round(36 / 255.0, 5)
                el.set("values", " ".join(f"{x:g}" for x in nums))
            return
        r8, g8, b8 = clamp_byte(rf * 255.0), clamp_byte(gf * 255.0), clamp_byte(bf * 255.0)
        sh = max(r8, g8, b8) < 45
        mr, mg, mb = map_fg_rgb(r8, g8, b8, palette, invert=invert, is_shadow=sh)
        nums[4], nums[9], nums[14] = round(mr / 255.0, 5), round(mg / 255.0, 5), round(mb / 255.0, 5)
        el.set("values", " ".join(f"{x:g}" for x in nums))
        return

    if nums[0:5] != nums[5:10] or nums[5:10] != nums[10:15]:
        lum_row = [
            0.2126 * nums[0] + 0.7152 * nums[5] + 0.0722 * nums[10],
            0.2126 * nums[1] + 0.7152 * nums[6] + 0.0722 * nums[11],
            0.2126 * nums[2] + 0.7152 * nums[7] + 0.0722 * nums[12],
            0.2126 * nums[3] + 0.7152 * nums[8] + 0.0722 * nums[13],
            0.2126 * nums[4] + 0.7152 * nums[9] + 0.0722 * nums[14],
        ]
        scales = (0.72, 0.90, 1.0) if palette == "blue" else (1.0, 1.0, 1.0)
        for row_idx, sc in enumerate(scales):
            base_i = row_idx * 5
            for c_i in range(5):
                nums[base_i + c_i] = round(lum_row[c_i] * sc, 5)
        el.set("values", " ".join(f"{x:g}" for x in nums))


def transform_svg_for_palette(
    svg_text: str,
    palette: str,
    role: str,
    force_wrap_squircle: bool = False,
) -> bytes:
    """
    Transform an SVG into Maxy-Mono-Blue ('blue') or Maxy-Mono-Dark ('dark').
    Roles:
      - 'symbolic': keep neutral monochrome + currentColor intact, remap any chromatic accents.
      - 'app': full-bleed frosted glass macOS squircle + luminous unicolor glyph.
      - 'place': translucent frosted glass folder + luminous unicolor glyph.
      - 'mime': translucent frosted glass document sheet + luminous unicolor glyph.
      - 'general': unicolor recolor (+ frosted glass plate if full-bleed squircle detected).
    """
    try:
        root = ET.fromstring(svg_text)
    except ET.ParseError:
        # Fallback regex color strip if malformed XML
        cleaned = recolor_css_text(svg_text, palette, invert=False)
        return cleaned.encode("utf-8")

    if role == "symbolic":
        thresh = 0 if palette == "dark" else 8
        for el in root.iter():
            for attr in list(el.attrib.keys()):
                alow = local_tag(attr).lower()
                if alow in COLOR_ATTRS or attr in COLOR_ATTRS:
                    parsed = parse_color(el.attrib[attr])
                    if parsed:
                        r, g, b, a = parsed
                        if max(r, g, b) - min(r, g, b) > thresh:
                            if palette == "dark" and max(r, g, b) - min(r, g, b) <= 10:
                                gv = clamp_byte(luminance(r, g, b) * 255.0)
                                rgb = (gv, gv, gv)
                            else:
                                rgb = map_fg_rgb(r, g, b, palette, invert=False)
                            el.set(attr, rgb_to_hex(rgb, a))
            st = el.get("style")
            if st:
                new_pairs = []
                changed = False
                for k, v in parse_style(st):
                    if k.lower() in STYLE_COLOR_PROPS:
                        parsed = parse_color(v)
                        if parsed and (max(parsed[0], parsed[1], parsed[2]) - min(parsed[0], parsed[1], parsed[2]) > thresh):
                            r, g, b, a = parsed
                            if palette == "dark" and max(r, g, b) - min(r, g, b) <= 10:
                                gv = clamp_byte(luminance(r, g, b) * 255.0)
                                rgb = (gv, gv, gv)
                            else:
                                rgb = map_fg_rgb(r, g, b, palette, invert=False)
                            v = rgb_to_hex(rgb, a)
                            changed = True
                    new_pairs.append((k, v))
                if changed:
                    el.set("style", format_style(new_pairs))
        out_sym = ET.tostring(root, encoding="utf-8", xml_declaration=False).decode("utf-8")

        def sym_final_hex(m: re.Match[str]) -> str:
            p = parse_color(m.group(0))
            if not p:
                return m.group(0)
            r, g, b, a = p
            if max(r, g, b) - min(r, g, b) <= thresh:
                return m.group(0)
            if palette == "dark" and max(r, g, b) - min(r, g, b) <= 10:
                gv = clamp_byte(luminance(r, g, b) * 255.0)
                return rgb_to_hex((gv, gv, gv), a)
            return rgb_to_hex(map_fg_rgb(r, g, b, palette, invert=False), a)

        return HEX_TOKEN_RE.sub(sym_final_hex, out_sym).encode("utf-8")

    vx, vy, vw, vh = get_svg_box(root)
    grad_lums = collect_gradient_lums(root)

    # Build parent map so we can remove backdrop shadow <image> elements cleanly
    parent_map: Dict[ET.Element, ET.Element] = {c: p for p in root.iter() for c in p}

    plate_elements: List[Tuple[ET.Element, float]] = []
    plate_lums: List[float] = []
    fg_lums: List[float] = []

    # 1. Remove full-canvas opaque/muddy drop-shadow <image> backdrops so glass interior stays crystal-clear
    for el in list(root.iter()):
        lt = local_tag(el.tag)
        if lt == "image":
            iw = parse_num(el.get("width")) or 0.0
            ih = parse_num(el.get("height")) or 0.0
            par = parent_map.get(el)
            par_tag = local_tag(par.tag) if par is not None else ""
            # Full-bleed shadow PNGs in 64x64 (~60x62), 16.933x16.933 (~15.8x13.2), 32x32 (~31x31), or inside <pattern>
            if par_tag == "pattern" or (
                (iw >= 0.82 * vw and ih >= 0.74 * vh)
                or (iw >= 54.0 and ih >= 54.0)
            ):
                if role in ("app", "place", "mime", "general") and par is not None:
                    par.remove(el)
                    continue

    # Also remove full-canvas pattern-filled shadow rects (e.g. `M1.559 1.999h60.882V64H1.559z` in Vesktop.svg)
    for el in list(root.iter()):
        if local_tag(el.tag) == "path":
            d = el.get("d") or ""
            if d.startswith("M1.559 1.999h60.882") and el in parent_map:
                parent_map[el].remove(el)

    # 2. Detect existing squircle / folder / document plate elements
    stroke_px = max(0.28, min(1.6, vw * (1.3 / 64.0)))
    for el in root.iter():
        # Skip elements inside <defs>, <clipPath>, <mask>, <filter>
        cur = el
        in_non_render = False
        while cur in parent_map:
            ptag = local_tag(parent_map[cur].tag)
            if ptag in ("defs", "clipPath", "mask", "filter", "pattern"):
                in_non_render = True
                break
            cur = parent_map[cur]
        if in_non_render:
            continue

        lt = local_tag(el.tag)
        disp_val = get_paint(el, "display")
        if disp_val and disp_val.strip().lower() == "none":
            continue
        fill_val = get_paint(el, "fill")
        if fill_val and fill_val.strip().lower() == "none":
            continue

        is_plate = False
        el_sw = stroke_px

        if role in ("app", "general"):
            if lt == "rect":
                rw = parse_num(el.get("width")) or 0.0
                rh = parse_num(el.get("height")) or 0.0
                rx = parse_num(el.get("rx")) or parse_num(el.get("ry")) or 0.0
                if (0.76 * vw <= rw <= 0.96 * vw and 0.76 * vh <= rh <= 0.96 * vh and rx > 0):
                    is_plate = True
                    el_sw = rw * (1.3 / 56.0)
                elif (52.0 <= rw <= 58.5 and 52.0 <= rh <= 58.5 and rx >= 8.0):
                    # Scaled group `scale(.26458)` inside 16.933 viewBox (like clion.svg)
                    is_plate = True
                    el_sw = 1.3
            elif lt == "path":
                d = el.get("d") or ""
                if is_squircle_path(d) and get_opacity_val(el) > 0.4:
                    is_plate = True
                    el_sw = 1.3 if ("47" in d or "60" in d) else 0.34
                elif ("84.93" in d and "256" in d) or ("171.07" in d and "256" in d):
                    # 256x256 Apple superellipse squircle inside scaled <g> (e.g. helium.svg)
                    is_plate = True
                    el_sw = 5.6
            elif lt == "circle" and role == "app" and not plate_elements:
                r_val = parse_num(el.get("r")) or 0.0
                if 0.40 * vw <= r_val <= 0.49 * vw or (25.5 <= r_val <= 29.5 and vw >= 60):
                    is_plate = True
                    el_sw = r_val * (1.3 / 28.0)

        elif role == "place":
            # Folder back tab + front pocket in WhiteSur places/scalable
            if lt == "rect":
                rw = parse_num(el.get("width")) or 0.0
                rh = parse_num(el.get("height")) or 0.0
                if rw >= 0.75 * vw and rh >= 0.45 * vh:
                    is_plate = True
                    el_sw = rw * (1.1 / 56.0)
            elif lt == "path":
                d = el.get("d") or ""
                if ("2.38" in d and "1.15" in d) or (len(d) < 320 and "6.41" in d):
                    is_plate = True
                    el_sw = vw * (0.9 / 64.0)

        elif role == "mime":
            # Document page body in mimes/scalable (first large vertical sheet path/rect)
            if not plate_elements and lt in ("path", "rect"):
                if lt == "rect":
                    rw = parse_num(el.get("width")) or 0.0
                    rh = parse_num(el.get("height")) or 0.0
                    if rw >= 0.55 * vw and rh >= 0.72 * vh:
                        is_plate = True
                else:
                    d = el.get("d") or ""
                    if ("15.61" in d and ".264" in d) or ("56" in d and "8" in d and len(d) < 260):
                        is_plate = True

        if is_plate:
            pl = paint_luminance(fill_val, grad_lums)
            if pl is not None:
                plate_lums.append(pl)
            plate_elements.append((el, el_sw))
        elif lt in ("path", "rect", "circle", "ellipse", "polygon", "text"):
            if get_opacity_val(el) > 0.35:
                fl = paint_luminance(fill_val, grad_lums)
                if fl is not None:
                    fg_lums.append(fl)

    # Determine whether foreground glyph needs luminance inversion:
    # When original plate was bright (white/yellow/light-green L > 0.58) and foreground glyph was dark (max L < 0.42),
    # inverting foreground luminance turns dark glyphs into crisp, luminous frosted ice-blue / silver glyphs!
    avg_plate_lum = (sum(plate_lums) / len(plate_lums)) if plate_lums else 0.25
    max_fg_lum = max(fg_lums) if fg_lums else 0.85
    invert_fg = (avg_plate_lum > 0.58 and max_fg_lum < 0.42)

    plate_set = {el for el, _ in plate_elements}

    # 3. If this is an `app` icon without an existing squircle plate (e.g. shaped hicolor/Papirus SVG or shaped app logo),
    # wrap all visual children onto a uniform 64x64 frosted-glass macOS squircle!
    wrapped_in_squircle = False
    if (role == "app" and not plate_elements) or force_wrap_squircle:
        wrapped_in_squircle = True
        visual_children = [
            c for c in list(root)
            if local_tag(c.tag) not in ("defs", "namedview", "metadata", "title", "desc")
        ]
        for c in visual_children:
            root.remove(c)

        root.set("width", "64")
        root.set("height", "64")
        root.set("viewBox", "0 0 64 64")

        inject_glass_defs(root, palette, plate_opacity_scale=1.0)

        # Base translucent frosted glass squircle + top frost highlight sheen
        ET.SubElement(
            root,
            f"{{{SVG_NS}}}rect",
            {
                "x": "4", "y": "4", "width": "56", "height": "56", "rx": "13", "ry": "13",
                "fill": "url(#maxy-glass-fill)",
                "stroke": "url(#maxy-glass-rim)",
                "stroke-width": "1.3",
            },
        )
        ET.SubElement(
            root,
            f"{{{SVG_NS}}}rect",
            {
                "x": "4.65", "y": "4.65", "width": "54.7", "height": "54.7", "rx": "12.35", "ry": "12.35",
                "fill": "url(#maxy-glass-sheen)",
            },
        )

        # Scale & center original artwork neatly inside the squircle (40x40 centered at 12..52)
        target_box = 40.0
        scale = min(target_box / max(vw, 1e-3), target_box / max(vh, 1e-3))
        tx = 32.0 - (vx + vw * 0.5) * scale
        ty = 32.0 - (vy + vh * 0.5) * scale
        art_g = ET.SubElement(
            root,
            f"{{{SVG_NS}}}g",
            {
                "transform": f"translate({tx:.3f} {ty:.3f}) scale({scale:.5f})",
                "opacity": "0.93",
            },
        )
        # Preserve root presentation attributes (e.g. `fill="none"` on Lucide/Feather-style SVGs!)
        for inh_attr in ("fill", "stroke", "stroke-width", "stroke-linecap", "stroke-linejoin", "fill-rule"):
            if inh_attr in root.attrib:
                art_g.set(inh_attr, root.attrib.pop(inh_attr))
        for c in visual_children:
            art_g.append(c)
    elif plate_elements:
        if role == "place":
            # Deduplicate stacked identical folder front-pocket <rect> overlays so glass stays ~0.38 translucent
            deduped_plates: List[Tuple[ET.Element, float]] = []
            seen_rect_geom: Set[Tuple[str, str, str, str]] = set()
            for el, sw in plate_elements:
                if local_tag(el.tag) == "rect":
                    geom = (el.get("x", ""), el.get("y", ""), el.get("width", ""), el.get("height", ""))
                    if geom in seen_rect_geom:
                        if el in parent_map:
                            parent_map[el].remove(el)
                            plate_set.discard(el)
                        continue
                    seen_rect_geom.add(geom)
                deduped_plates.append((el, sw))
            plate_elements = deduped_plates

        plate_scale = 1.02 if role in ("place", "mime") else 1.0
        inject_glass_defs(root, palette, plate_opacity_scale=plate_scale)
        first_plate, first_sw = plate_elements[0]
        for el, sw in plate_elements:
            apply_glass_plate_attrs(el, sw)
        # Add subtle inner frost sheen right over the primary squircle rect if it's a `<rect>`
        if role == "app" and local_tag(first_plate.tag) == "rect" and first_plate in parent_map:
            par = parent_map[first_plate]
            idx = list(par).index(first_plate)
            sheen_rect = ET.Element(f"{{{SVG_NS}}}rect", dict(first_plate.attrib))
            sheen_rect.attrib.pop("stroke", None)
            sheen_rect.attrib.pop("stroke-width", None)
            sheen_rect.attrib.pop("id", None)
            sheen_rect.set("fill", "url(#maxy-glass-sheen)")
            par.insert(idx + 1, sheen_rect)
            plate_set.add(sheen_rect)

    # Refresh parent map after structural edits so we don't touch injected glass defs
    injected_ids = {"maxy-glass-fill", "maxy-glass-rim", "maxy-glass-sheen"}
    skip_subtree: Set[ET.Element] = set()
    for el in root.iter():
        if (el.get("id") or "") in injected_ids:
            for sub in el.iter():
                skip_subtree.add(sub)

    # 4. Recolor EVERY remaining color attribute, inline style, <style> sheet, and embedded base64 PNG!
    default_fg_hex = rgb_to_hex(map_fg_rgb(200, 200, 200, palette, invert=False))
    shadow_fg_hex = rgb_to_hex(map_fg_rgb(0, 0, 0, palette, is_shadow=True))

    for el in root.iter():
        if el in skip_subtree or el in plate_set:
            continue

        lt = local_tag(el.tag)
        op_val = get_opacity_val(el)
        is_low_op_shadow = (op_val <= 0.32 and lt not in ("stop", "linearGradient", "radialGradient", "g", "svg"))

        # Handle attributes
        for attr in list(el.attrib.keys()):
            alow = local_tag(attr).lower()
            if alow in COLOR_ATTRS or attr in COLOR_ATTRS:
                parsed = parse_color(el.attrib[attr])
                if parsed:
                    r, g, b, a = parsed
                    sh = is_low_op_shadow and (r < 45 and g < 45 and b < 45)
                    rgb = map_fg_rgb(r, g, b, palette, invert=invert_fg, is_shadow=sh)
                    el.set(attr, rgb_to_hex(rgb, a))

            # Handle embedded base64 PNGs inside href / xlink:href
            if alow == "href" and "data:image/png;base64," in el.attrib[attr]:
                el.set(
                    attr,
                    B64_PNG_RE.sub(
                        lambda m: m.group(1) + recolor_b64_png(m.group(2), palette, invert=invert_fg),
                        el.attrib[attr],
                    ),
                )

        # Handle inline style="..."
        st = el.get("style")
        if st:
            new_pairs = []
            changed = False
            for k, v in parse_style(st):
                kl = k.lower()
                if kl in STYLE_COLOR_PROPS:
                    parsed = parse_color(v)
                    if parsed:
                        r, g, b, a = parsed
                        sh = is_low_op_shadow and (r < 45 and g < 45 and b < 45)
                        rgb = map_fg_rgb(r, g, b, palette, invert=invert_fg, is_shadow=sh)
                        v = rgb_to_hex(rgb, a)
                        changed = True
                new_pairs.append((k, v))
            if changed:
                el.set("style", format_style(new_pairs))

        # Handle <style> text blocks
        if lt == "style" and el.text:
            el.text = recolor_css_text(el.text, palette, invert=invert_fg)

        # Handle <feColorMatrix> RGB glow/shadow matrices
        if lt == "feColorMatrix":
            recolor_fe_color_matrix(el, palette, invert=invert_fg)

        # Handle implicit black SVG fills on shapes without explicit `fill`
        if lt in ("path", "rect", "circle", "ellipse", "polygon") and get_paint(el, "fill") is None:
            # Check if an ancestor sets a non-empty `fill` (e.g. `<g style="fill:none">` or `<g fill="#...">`)
            anc_fill = None
            acur = el
            while acur in parent_map:
                acur = parent_map[acur]
                af = get_paint(acur, "fill")
                if af is not None:
                    anc_fill = af.strip().lower()
                    break
            if anc_fill is None:
                if is_low_op_shadow:
                    if palette == "blue":
                        el.set("fill", shadow_fg_hex)
                elif invert_fg or palette == "blue":
                    el.set("fill", default_fg_hex if invert_fg else rgb_to_hex(map_fg_rgb(40, 40, 40, palette)))

    out_str = ET.tostring(root, encoding="utf-8", xml_declaration=False).decode("utf-8")

    # Final safety sweep for any residual #hex in metadata/non-standard attributes (e.g. inkscape:grid empcolor, typo attrs)
    allowed_plate_hexes = {
        "#7dc4e4", "#4882a4", "#1b2d42", "#e0f4ff", "#bae6fd",
        "#3d3d3d", "#262626", "#161616", "#ffffff", "#d8d8d8", "#9e9e9e",
    }

    def final_hex_sweep(m: re.Match[str]) -> str:
        tok = m.group(0)
        if tok.lower() in allowed_plate_hexes:
            return tok
        p = parse_color(tok)
        if not p:
            return tok
        r, g, b, a = p
        if palette == "dark":
            if r == g == b:
                return tok
            return rgb_to_hex(map_fg_rgb(r, g, b, "dark", invert=invert_fg), a)
        # In blue palette, verify hue is strictly icy-blue (R <= G < B and B - G >= 6)
        if r <= g < b and (b - g >= 6) and (b - r >= 14):
            return tok
        return rgb_to_hex(map_fg_rgb(r, g, b, "blue", invert=invert_fg), a)

    return HEX_TOKEN_RE.sub(final_hex_sweep, out_str).encode("utf-8")


def _worker_transform_batch(
    batch: List[Tuple[str, str, str, bool]]
) -> List[Tuple[str, bytes, bytes]]:
    """Worker function: transforms a batch of `(key, src_path, role, force_wrap)` into `(key, blue_bytes, dark_bytes)`."""
    results: List[Tuple[str, bytes, bytes]] = []
    for key, src_path, role, force_wrap in batch:
        svg_text = Path(src_path).read_text(encoding="utf-8", errors="ignore")
        blue_b = transform_svg_for_palette(svg_text, "blue", role, force_wrap_squircle=force_wrap)
        dark_b = transform_svg_for_palette(svg_text, "dark", role, force_wrap_squircle=force_wrap)
        results.append((key, blue_b, dark_b))
    return results


def _ensure_exact_png_size(png_bytes: bytes, target_size: int = 128) -> bytes:
    """Fast PNG IHDR check; centers non-square outputs onto an exact `target_size x target_size` RGBA canvas."""
    if len(png_bytes) >= 24 and png_bytes[:8] == b"\x89PNG\r\n\x1a\n":
        w, h = struct.unpack(">II", png_bytes[16:24])
        if w == target_size and h == target_size:
            return png_bytes
    im = Image.open(io.BytesIO(png_bytes)).convert("RGBA")
    if im.size == (target_size, target_size):
        return png_bytes
    im.thumbnail((target_size, target_size), Image.Resampling.LANCZOS)
    canvas = Image.new("RGBA", (target_size, target_size), (0, 0, 0, 0))
    canvas.paste(im, ((target_size - im.width) // 2, (target_size - im.height) // 2))
    buf = io.BytesIO()
    canvas.save(buf, format="PNG", optimize=False)
    return buf.getvalue()


def _rasterize_one_svg(rsvg_bin: str, svg_bytes: bytes, palette: str, size: int = 128) -> bytes:
    cp = subprocess.run(
        [rsvg_bin, "-w", str(size), "-h", str(size), "--keep-aspect-ratio"],
        input=svg_bytes,
        stdout=subprocess.PIPE,
        stderr=subprocess.PIPE,
    )
    if cp.returncode == 0 and cp.stdout:
        return _ensure_exact_png_size(cp.stdout, size)
    fallback = make_frosted_squircle_base(size, palette)
    buf = io.BytesIO()
    fallback.save(buf, format="PNG", optimize=False)
    return buf.getvalue()


def _worker_rasterize_app_batch(
    args_tuple: Tuple[str, List[Tuple[str, bytes, bytes]]]
) -> List[Tuple[str, bytes, bytes]]:
    """Worker function: rasterizes unique `apps/scalable` SVGs to crisp `128x128` RGBA PNGs via `rsvg-convert`."""
    rsvg_bin, batch = args_tuple
    results: List[Tuple[str, bytes, bytes]] = []
    for job_key, blue_svg, dark_svg in batch:
        blue_png = _rasterize_one_svg(rsvg_bin, blue_svg, "blue", 128)
        dark_png = _rasterize_one_svg(rsvg_bin, dark_svg, "dark", 128)
        results.append((job_key, blue_png, dark_png))
    return results


def make_frosted_squircle_base(size: int, palette: str) -> Image.Image:
    """Render a supersampled 2x->1x anti-aliased translucent frosted glass macOS squircle RGBA image."""
    ss = size * 2
    pad = int(round(ss * (4.0 / 64.0)))
    box_w = ss - 2 * pad
    radius = int(round(ss * (13.0 / 64.0)))
    rim_w = max(2, int(round(ss * (1.35 / 64.0))))

    # Build vertical frosted glass RGBA gradient
    grad = Image.new("RGBA", (1, ss), (0, 0, 0, 0))
    for y in range(ss):
        t = 0.0 if y <= pad else (1.0 if y >= ss - pad else (y - pad) / max(1, box_w))
        if palette == "blue":
            if t < 0.48:
                rgb = lerp_rgb((125, 196, 228), (72, 130, 164), t / 0.48)
                a = int(round(97 + (84 - 97) * (t / 0.48)))
            else:
                rgb = lerp_rgb((72, 130, 164), (27, 45, 66), (t - 0.48) / 0.52)
                a = int(round(84 + (92 - 84) * ((t - 0.48) / 0.52)))
        else:
            if t < 0.5:
                v = clamp_byte(61 + (38 - 61) * (t / 0.5))
                a = int(round(102 + (94 - 102) * (t / 0.5)))
            else:
                v = clamp_byte(38 + (22 - 38) * ((t - 0.5) / 0.5))
                a = int(round(94 + (102 - 94) * ((t - 0.5) / 0.5)))
            rgb = (v, v, v)
        grad.putpixel((0, y), (rgb[0], rgb[1], rgb[2], a))
    grad_full = grad.resize((ss, ss), Image.Resampling.NEAREST)

    mask = Image.new("L", (ss, ss), 0)
    ImageDraw.Draw(mask).rounded_rectangle(
        [pad, pad, ss - pad - 1, ss - pad - 1],
        radius=radius,
        fill=255,
    )
    base = Image.new("RGBA", (ss, ss), (0, 0, 0, 0))
    base = Image.composite(grad_full, base, mask)

    # Specular glass rim
    rim_layer = Image.new("RGBA", (ss, ss), (0, 0, 0, 0))
    rim_col = (186, 230, 253, 140) if palette == "blue" else (255, 255, 255, 120)
    ImageDraw.Draw(rim_layer).rounded_rectangle(
        [pad, pad, ss - pad - 1, ss - pad - 1],
        radius=radius,
        outline=rim_col,
        width=rim_w,
    )
    base = Image.alpha_composite(base, rim_layer)
    return base.resize((size, size), Image.Resampling.LANCZOS)


def render_png_icon_pair(src_png: Path, size: int = 256) -> Tuple[bytes, bytes]:
    """Convert a raster hicolor/pixmaps PNG into (blue_png_bytes, dark_png_bytes) on frosted glass squircles."""
    im = Image.open(src_png).convert("RGBA")
    # Crop transparent border if needed so small glyphs fill nicely, then fit to 66% of squircle
    bbox = im.getbbox()
    if bbox:
        im = im.crop(bbox)
    glyph_box = int(round(size * 0.62))
    im.thumbnail((glyph_box, glyph_box), Image.Resampling.LANCZOS)

    gray = im.convert("L")
    _, _, _, alpha = im.split()
    # Scale glyph alpha slightly (~0.92) for frosted integration
    alpha_scaled = alpha.point(lambda a: int(round(a * 0.92)))

    outputs: List[bytes] = []
    for palette in ("blue", "dark"):
        lut_r, lut_g, lut_b = [], [], []
        for idx in range(256):
            mr, mg, mb = map_fg_rgb(idx, idx, idx, palette, invert=False)
            lut_r.append(mr)
            lut_g.append(mg)
            lut_b.append(mb)
        glyph = Image.merge(
            "RGBA",
            (gray.point(lut_r), gray.point(lut_g), gray.point(lut_b), alpha_scaled),
        )
        plate = make_frosted_squircle_base(size, palette)
        gx = (size - glyph.width) // 2
        gy = (size - glyph.height) // 2
        layer = Image.new("RGBA", (size, size), (0, 0, 0, 0))
        layer.paste(glyph, (gx, gy))
        merged = Image.alpha_composite(plate, layer)
        # Normalize post-composite RGB channels so anti-aliased edge pixels preserve exact palette hue/neutrality
        if palette == "dark":
            mg = merged.convert("L")
            _, _, _, ma = merged.split()
            merged = Image.merge("RGBA", (mg, mg, mg, ma))
        else:
            mr_c, mg_c, mb_c, ma_c = merged.split()
            mg_l = merged.convert("L")
            # Keep plate/glyph tonal brightness while locking exact icy-blue channel ratios
            plut_r, plut_g, plut_b = [], [], []
            for idx in range(256):
                pr, pg, pb = lerp_rgb((27, 45, 66), (224, 244, 255), idx / 255.0)
                plut_r.append(pr)
                plut_g.append(pg)
                plut_b.append(pb)
            merged = Image.merge("RGBA", (mg_l.point(plut_r), mg_l.point(plut_g), mg_l.point(plut_b), ma_c))
        buf = io.BytesIO()
        merged.save(buf, format="PNG", optimize=False)
        outputs.append(buf.getvalue())

    return (outputs[0], outputs[1])


def determine_role(top_dir: str, sub_dir: str, filename: str) -> str:
    if sub_dir == "symbolic" or filename.endswith("-symbolic.svg") or filename.endswith("-symbolic-rtl.svg"):
        return "symbolic"
    if top_dir == "apps" and sub_dir == "scalable":
        return "app"
    if top_dir == "places" and sub_dir == "scalable":
        return "place"
    if top_dir == "mimes" and sub_dir == "scalable":
        return "mime"
    return "general"


def discover_missing_app_icons(
    pkg_dirs: List[Path],
    papirus_root: Optional[Path],
    existing_app_names: Set[str],
) -> Dict[str, Tuple[str, Path]]:
    """
    Scan installed packages for `.desktop` `Icon=` names AND `hicolor`/`pixmaps` app icons
    missing from WhiteSur's `apps/scalable`.
    Returns `{icon_name: ('svg'|'png', source_path)}`.
    """
    needed_names: Set[str] = set()
    svg_candidates: Dict[str, Path] = {}
    png_candidates: Dict[str, Tuple[int, Path]] = {}

    # 1. Index Papirus 64x64 SVGs first as crisp vector fallbacks
    if papirus_root and papirus_root.is_dir():
        for sub in ("64x64/apps", "64x64/places", "64x64/devices"):
            d = papirus_root / sub
            if d.is_dir():
                for entry in os.scandir(d):
                    if entry.name.endswith(".svg"):
                        stem = entry.name[:-4]
                        rp = Path(os.path.realpath(entry.path))
                        if rp.is_file() and stem not in svg_candidates:
                            svg_candidates[stem] = rp

    # 2. Scan every installed package's .desktop files + hicolor + pixmaps
    size_re = re.compile(r"(\d+)x(\d+)")
    for pkg in pkg_dirs:
        if not pkg.is_dir():
            continue
        apps_d = pkg / "share" / "applications"
        if apps_d.is_dir():
            for entry in os.scandir(apps_d):
                if entry.name.endswith(".desktop"):
                    try:
                        txt = Path(os.path.realpath(entry.path)).read_text(encoding="utf-8", errors="ignore")
                    except OSError:
                        continue
                    for line in txt.splitlines():
                        if line.startswith("Icon="):
                            ic = line.split("=", 1)[1].strip()
                            if ic and "/" not in ic:
                                ic_stem = re.sub(r"\.(svg|png|xpm)$", "", ic)
                                needed_names.add(ic_stem)
                            break

        hicolor_d = pkg / "share" / "icons" / "hicolor"
        if hicolor_d.is_dir():
            for root_s, _, files in os.walk(hicolor_d, followlinks=True):
                rel = os.path.relpath(root_s, hicolor_d)
                in_apps = ("apps" in rel.split(os.sep))
                sm = size_re.search(rel)
                px_score = int(sm.group(1)) if sm else (512 if "scalable" in rel else 64)
                for fn in files:
                    fp = Path(os.path.realpath(os.path.join(root_s, fn)))
                    if not fp.is_file():
                        continue
                    if fn.endswith(".svg") and not fn.endswith("-symbolic.svg"):
                        stem = fn[:-4]
                        svg_candidates[stem] = fp
                        if in_apps:
                            needed_names.add(stem)
                    elif fn.endswith(".png"):
                        stem = fn[:-4]
                        prev = png_candidates.get(stem)
                        if prev is None or px_score > prev[0]:
                            png_candidates[stem] = (px_score, fp)
                        if in_apps and not stem.startswith("nm-stage") and not stem.startswith("nm-vpn-connecting"):
                            needed_names.add(stem)

        pix_d = pkg / "share" / "pixmaps"
        if pix_d.is_dir():
            for entry in os.scandir(pix_d):
                fp = Path(os.path.realpath(entry.path))
                if not fp.is_file():
                    continue
                if entry.name.endswith(".svg"):
                    stem = entry.name[:-4]
                    svg_candidates.setdefault(stem, fp)
                    needed_names.add(stem)
                elif entry.name.endswith(".png"):
                    stem = entry.name[:-4]
                    if stem not in png_candidates:
                        png_candidates[stem] = (128, fp)
                    needed_names.add(stem)

    # Always ensure common aliases & desktop utilities are covered
    extra_aliases = {
        "qimgv", "pcmanfm-qt", "ark", "satty", "waypaper", "yazi", "noctalia",
        "ghidra", "rofi", "btop", "foot", "kitty", "mpv", "pavucontrol",
        "spotify-client", "spotify", "firefox", "librewolf", "helium",
        "signal-desktop", "neovim", "nvim", "dunst", "github", "user-desktop", "wlogout",
    }
    needed_names.update(extra_aliases)

    resolved: Dict[str, Tuple[str, Path]] = {}
    for name in sorted(needed_names):
        if name in existing_app_names or name.endswith("-symbolic"):
            continue
        if name in svg_candidates:
            resolved[name] = ("svg", svg_candidates[name])
        elif name in png_candidates:
            resolved[name] = ("png", png_candidates[name][1])
    return resolved


def write_index_theme(src_index: Path, dst_index: Path, theme_name: str, comment: str) -> None:
    txt = src_index.read_text(encoding="utf-8")
    txt = re.sub(r"^Name=.*$", f"Name={theme_name}", txt, count=1, flags=re.MULTILINE)
    txt = re.sub(r"^Comment=.*$", f"Comment={comment}", txt, count=1, flags=re.MULTILINE)
    # Remove `breeze` from Inherits so non-installed Qt/KDE icons never pull colored Breeze icons; keep hicolor last-resort
    txt = re.sub(r"^Inherits=.*$", "Inherits=hicolor", txt, count=1, flags=re.MULTILINE)
    # Allow both .png and .svg in KDE/Qt6 icon engines (WhiteSur-dark defaulted to .svg only!)
    txt = re.sub(r"^KDE-Extensions=.*$", "KDE-Extensions=.png,.svg", txt, count=1, flags=re.MULTILINE)
    raster_dirs = "128x128/apps,64x64/apps,48x48/apps,32x32/apps,apps/256,"
    raster_scaled = "128x128@2x/apps,64x64@2x/apps,48x48@2x/apps,32x32@2x/apps,apps@2x/256,"
    if "128x128/apps" not in txt:
        txt = txt.replace("apps/scalable,", raster_dirs + "apps/scalable,", 1)
        txt = txt.replace("apps@2x/scalable,", raster_scaled + "apps@2x/scalable,", 1)
        txt += (
            "\n[128x128/apps]\n"
            "Size=128\n"
            "Context=Applications\n"
            "Type=Scalable\n"
            "MinSize=16\n"
            "MaxSize=512\n"
            "\n[64x64/apps]\n"
            "Size=64\n"
            "Context=Applications\n"
            "Type=Scalable\n"
            "MinSize=16\n"
            "MaxSize=256\n"
            "\n[48x48/apps]\n"
            "Size=48\n"
            "Context=Applications\n"
            "Type=Scalable\n"
            "MinSize=16\n"
            "MaxSize=256\n"
            "\n[32x32/apps]\n"
            "Size=32\n"
            "Context=Applications\n"
            "Type=Scalable\n"
            "MinSize=16\n"
            "MaxSize=128\n"
            "\n[apps/256]\n"
            "Size=256\n"
            "Context=Applications\n"
            "Type=Scalable\n"
            "MinSize=16\n"
            "MaxSize=512\n"
            "\n[128x128@2x/apps]\n"
            "Size=128\n"
            "Scale=2\n"
            "Context=Applications\n"
            "Type=Scalable\n"
            "MinSize=16\n"
            "MaxSize=512\n"
            "\n[64x64@2x/apps]\n"
            "Size=64\n"
            "Scale=2\n"
            "Context=Applications\n"
            "Type=Scalable\n"
            "MinSize=16\n"
            "MaxSize=256\n"
            "\n[48x48@2x/apps]\n"
            "Size=48\n"
            "Scale=2\n"
            "Context=Applications\n"
            "Type=Scalable\n"
            "MinSize=16\n"
            "MaxSize=256\n"
            "\n[32x32@2x/apps]\n"
            "Size=32\n"
            "Scale=2\n"
            "Context=Applications\n"
            "Type=Scalable\n"
            "MinSize=16\n"
            "MaxSize=128\n"
            "\n[apps@2x/256]\n"
            "Size=256\n"
            "Scale=2\n"
            "Context=Applications\n"
            "Type=Scalable\n"
            "MinSize=16\n"
            "MaxSize=512\n"
        )
    dst_index.write_text(txt, encoding="utf-8")


def main() -> None:
    t0 = time.monotonic()
    ap = argparse.ArgumentParser()
    ap.add_argument("--whitesur-root", required=True, type=Path)
    ap.add_argument("--papirus-root", required=False, type=Path, default=None)
    ap.add_argument("--pkg-list-file", required=False, type=Path, default=None)
    ap.add_argument("--out-dir", required=True, type=Path)
    ap.add_argument("--rsvg-convert", required=False, default=shutil.which("rsvg-convert") or "rsvg-convert")
    ap.add_argument("--workers", type=int, default=os.cpu_count() or 8)
    args = ap.parse_args()

    ws_dark = args.whitesur_root / "WhiteSur-dark"
    if not ws_dark.is_dir():
        raise SystemExit(f"Missing WhiteSur-dark directory at {ws_dark}")

    blue_root = args.out_dir / "Maxy-Mono-Blue"
    dark_root = args.out_dir / "Maxy-Mono-Dark"
    blue_root.mkdir(parents=True, exist_ok=True)
    dark_root.mkdir(parents=True, exist_ok=True)

    # 1. Walk WhiteSur-dark structure, separating unique real SVG jobs vs intra-directory symlinks
    unique_jobs: Dict[str, Tuple[str, str, str, bool]] = {}  # key -> (key, real_src, role, force_wrap)
    file_placements: List[Tuple[str, str]] = []              # (rel_path, job_key)
    intra_symlinks: List[Tuple[str, str]] = []               # (rel_path, link_target_filename)
    top_dirs: List[str] = []
    existing_app_names: Set[str] = set()

    for top_entry in sorted(os.listdir(ws_dark)):
        if top_entry.endswith("@2x") or top_entry in ("index.theme", "icon-theme.cache"):
            continue
        top_real = Path(os.path.realpath(ws_dark / top_entry))
        if not top_real.is_dir():
            continue
        top_dirs.append(top_entry)

        for sub_entry in sorted(os.listdir(top_real)):
            sub_real = Path(os.path.realpath(top_real / sub_entry))
            if not sub_real.is_dir():
                continue

            rel_dir = f"{top_entry}/{sub_entry}"
            (blue_root / rel_dir).mkdir(parents=True, exist_ok=True)
            (dark_root / rel_dir).mkdir(parents=True, exist_ok=True)

            entries_in_sub = set(os.listdir(sub_real))
            for fn in sorted(entries_in_sub):
                if not fn.endswith(".svg"):
                    continue
                if top_entry == "apps" and sub_entry == "scalable":
                    existing_app_names.add(fn[:-4])

                raw_p = sub_real / fn
                rel_file = f"{rel_dir}/{fn}"

                # Preserve clean same-directory symlinks (`org.foo.Bar.svg -> bar.svg`) for speed & compact store size
                if os.path.islink(raw_p):
                    ltgt = os.readlink(raw_p)
                    if "/" not in ltgt and ltgt in entries_in_sub:
                        intra_symlinks.append((rel_file, ltgt))
                        continue

                real_p = os.path.realpath(raw_p)
                if not os.path.isfile(real_p):
                    continue
                role = determine_role(top_entry, sub_entry, fn)
                job_key = f"{role}:{real_p}"
                if job_key not in unique_jobs:
                    unique_jobs[job_key] = (job_key, real_p, role, False)
                file_placements.append((rel_file, job_key))

    # Recreate `<dir>@2x -> <dir>` top-level HiDPI symlinks
    for td in top_dirs:
        for troot in (blue_root, dark_root):
            at2x = troot / f"{td}@2x"
            if not at2x.exists() and not at2x.is_symlink():
                os.symlink(td, at2x)

    # 2. Discover & queue missing installed-app icons from packages + Papirus
    pkg_dirs: List[Path] = []
    if args.pkg_list_file and args.pkg_list_file.is_file():
        for line in args.pkg_list_file.read_text().split():
            if line.strip():
                pkg_dirs.append(Path(line.strip()))

    missing_apps = discover_missing_app_icons(pkg_dirs, args.papirus_root, existing_app_names)
    png_fallbacks: List[Tuple[str, Path]] = []
    for icon_name, (kind, src_p) in missing_apps.items():
        if kind == "svg":
            job_key = f"app_wrap:{src_p}"
            if job_key not in unique_jobs:
                unique_jobs[job_key] = (job_key, str(src_p), "app", True)
            file_placements.append((f"apps/scalable/{icon_name}.svg", job_key))
        else:
            png_fallbacks.append((icon_name, src_p))

    # 3. Transform all unique SVGs in parallel across CPU cores
    job_list = list(unique_jobs.values())
    chunk_size = 96
    batches = [job_list[i : i + chunk_size] for i in range(0, len(job_list), chunk_size)]

    transformed: Dict[str, Tuple[bytes, bytes]] = {}
    with concurrent.futures.ProcessPoolExecutor(max_workers=args.workers) as pool:
        for batch_res in pool.map(_worker_transform_batch, batches):
            for key, blue_b, dark_b in batch_res:
                transformed[key] = (blue_b, dark_b)

    # 4. Write transformed SVGs (using hardlinks within each theme when multiple paths share the same transformed output!)
    written_first: Dict[Tuple[str, str], Path] = {}
    for rel_file, job_key in file_placements:
        blue_b, dark_b = transformed[job_key]
        for theme_tag, troot, payload in (("blue", blue_root, blue_b), ("dark", dark_root, dark_b)):
            dst = troot / rel_file
            cache_k = (theme_tag, job_key)
            if cache_k in written_first:
                os.link(written_first[cache_k], dst)
            else:
                dst.write_bytes(payload)
                written_first[cache_k] = dst

    # 5. Materialize intra-directory symlinks (resolving multi-hop chains safely)
    for rel_file, ltgt in intra_symlinks:
        for troot in (blue_root, dark_root):
            dst = troot / rel_file
            if not dst.exists() and not dst.is_symlink():
                os.symlink(ltgt, dst)

    # Ensure common desktop/notification aliases exist in `apps/scalable` (and `128x128/apps`)
    extra_app_links = (
        ("spotify-client.svg", "spotify.svg"),
        ("nvim.svg", "neovim.svg"),
        ("dunst.svg", "cs-notifications.svg"),
        ("nix-snowflake.svg", "distributor-logo-nixos.svg"),
        ("wlogout.svg", "system-log-out.svg"),
    )
    for alias, target in extra_app_links:
        for troot in (blue_root, dark_root):
            adst = troot / "apps/scalable" / alias
            tsrc = troot / "apps/scalable" / target
            if tsrc.exists() and not adst.exists() and not adst.is_symlink():
                os.symlink(target, adst)

    # 6. Render PNG-only fallback icons onto frosted glass squircles (`apps/256/<name>.png` + `128x128/apps/<name>.png` + `apps/scalable/<name>.svg`)
    (blue_root / "128x128/apps").mkdir(parents=True, exist_ok=True)
    (dark_root / "128x128/apps").mkdir(parents=True, exist_ok=True)
    if png_fallbacks:
        (blue_root / "apps/256").mkdir(parents=True, exist_ok=True)
        (dark_root / "apps/256").mkdir(parents=True, exist_ok=True)
        for icon_name, src_png in png_fallbacks:
            blue_png, dark_png = render_png_icon_pair(src_png, size=256)
            blue_128, dark_128 = render_png_icon_pair(src_png, size=128)
            for troot, png_bytes, png128_bytes in (
                (blue_root, blue_png, blue_128),
                (dark_root, dark_png, dark_128),
            ):
                (troot / f"apps/256/{icon_name}.png").write_bytes(png_bytes)
                (troot / f"128x128/apps/{icon_name}.png").write_bytes(png128_bytes)
                b64 = base64.b64encode(png_bytes).decode("ascii")
                svg_wrap = (
                    f'<svg xmlns="http://www.w3.org/2000/svg" width="64" height="64" viewBox="0 0 64 64">'
                    f'<image x="0" y="0" width="64" height="64" href="data:image/png;base64,{b64}"/>'
                    f"</svg>"
                )
                svg_dst = troot / f"apps/scalable/{icon_name}.svg"
                if not svg_dst.exists():
                    svg_dst.write_text(svg_wrap, encoding="utf-8")

    # 6b. Rasterize crisp `128x128` RGBA frosted glass PNGs for ALL unique `apps/scalable/*.svg` icons in parallel
    app_svg_placements: List[Tuple[str, str]] = [
        (rel_file[len("apps/scalable/") : -4], job_key)
        for rel_file, job_key in file_placements
        if rel_file.startswith("apps/scalable/") and rel_file.endswith(".svg")
    ]
    unique_app_jobs: Dict[str, Tuple[str, bytes, bytes]] = {}
    for _, job_key in app_svg_placements:
        if job_key not in unique_app_jobs:
            b_svg, d_svg = transformed[job_key]
            unique_app_jobs[job_key] = (job_key, b_svg, d_svg)

    app_job_list = list(unique_app_jobs.values())
    png_chunk = 48
    png_batches = [
        (args.rsvg_convert, app_job_list[i : i + png_chunk])
        for i in range(0, len(app_job_list), png_chunk)
    ]
    rasterized_apps: Dict[str, Tuple[bytes, bytes]] = {}
    with concurrent.futures.ProcessPoolExecutor(max_workers=args.workers) as pool:
        for batch_res in pool.map(_worker_rasterize_app_batch, png_batches):
            for job_key, b_png, d_png in batch_res:
                rasterized_apps[job_key] = (b_png, d_png)

    written_png_first: Dict[Tuple[str, str], Path] = {}
    for stem, job_key in app_svg_placements:
        b_png, d_png = rasterized_apps[job_key]
        for theme_tag, troot, payload in (("blue", blue_root, b_png), ("dark", dark_root, d_png)):
            dst = troot / "128x128/apps" / f"{stem}.png"
            if dst.exists() or dst.is_symlink():
                continue
            cache_k = (theme_tag, job_key)
            if cache_k in written_png_first:
                os.link(written_png_first[cache_k], dst)
            else:
                dst.write_bytes(payload)
                written_png_first[cache_k] = dst

    # Mirror all `apps/scalable/*.svg` symlinks as `128x128/apps/*.png` symlinks (zero broken links)
    for troot in (blue_root, dark_root):
        scalable_apps = troot / "apps/scalable"
        raster_apps = troot / "128x128/apps"
        for entry in sorted(os.scandir(scalable_apps), key=lambda e: e.name):
            if not entry.is_symlink() or not entry.name.endswith(".svg"):
                continue
            stem = entry.name[:-4]
            png_link = raster_apps / f"{stem}.png"
            if png_link.exists() or png_link.is_symlink():
                continue
            ltgt = os.readlink(entry.path)
            if "/" not in ltgt and ltgt.endswith(".svg"):
                os.symlink(f"{ltgt[:-4]}.png", png_link)
            else:
                rp = Path(os.path.realpath(entry.path))
                if rp.is_file() and rp.suffix == ".svg" and (raster_apps / f"{rp.stem}.png").exists():
                    os.symlink(f"{rp.stem}.png", png_link)

        # Symlink `64x64/apps`, `48x48/apps`, `32x32/apps` -> `../128x128/apps` (+ HiDPI `@2x` aliases)
        for sz in ("64x64", "48x48", "32x32"):
            sz_dir = troot / sz
            sz_dir.mkdir(parents=True, exist_ok=True)
            sz_apps = sz_dir / "apps"
            if not sz_apps.exists() and not sz_apps.is_symlink():
                os.symlink("../128x128/apps", sz_apps)
        for sz in ("128x128", "64x64", "48x48", "32x32"):
            at2x = troot / f"{sz}@2x"
            if not at2x.exists() and not at2x.is_symlink():
                os.symlink(sz, at2x)

    # 7. Write index.theme for both themes
    write_index_theme(
        ws_dark / "index.theme",
        blue_root / "index.theme",
        "Maxy-Mono-Blue",
        "Maxy Translucent Light-Blue Frosted Glass macOS Icon Theme",
    )
    write_index_theme(
        ws_dark / "index.theme",
        dark_root / "index.theme",
        "Maxy-Mono-Dark",
        "Maxy Translucent Smoked Dark-Grey Frosted Glass macOS Icon Theme",
    )

    dt = time.monotonic() - t0
    print(
        f"[maxy-frosted-icons] Generated Maxy-Mono-Blue & Maxy-Mono-Dark in {dt:.2f}s "
        f"(unique_svgs={len(unique_jobs)}, unique_app_pngs={len(rasterized_apps) + len(png_fallbacks)}, "
        f"total_files={len(file_placements)}, symlinks={len(intra_symlinks)}, fallback_apps={len(missing_apps)})"
    )


if __name__ == "__main__":
    main()
