#!/usr/bin/env python3
"""Generate 5 crisp 640x360 retro pixel-art title frames for The Fourth Floor.

Deterministic procedural pixel-art renderer (no AI image generation).
Canvas: native 640x360 (exact 16:9 viewport; scales cleanly 3x nearest-neighbor to 1920x1080).
Outputs 5 PNG frames into assets/sprites/ui/ and optional 3x QA previews into QA_DIR.
"""

from __future__ import annotations

import os
import sys
import numpy as np
from PIL import Image, ImageDraw

W, H = 640, 360

REPO_ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), ".."))
OUT_UI_DIR = os.path.join(REPO_ROOT, "assets", "sprites", "ui")

BAYER_4X4 = (
    np.array(
        [
            [0, 8, 2, 10],
            [12, 4, 14, 6],
            [3, 11, 1, 9],
            [15, 7, 13, 5],
        ],
        dtype=np.float32,
    )
    / 16.0
    - 0.5
)

# Hand-crafted 7x9 pixel bitmap glyphs (1 = foreground, 0 = transparent)
GLYPHS_7X9: dict[str, list[str]] = {
    "5": [
        "1111111",
        "1111111",
        "1100000",
        "1111110",
        "0000011",
        "0000011",
        "0000011",
        "1100011",
        "0111110",
    ],
    "3": [
        "0111110",
        "1100011",
        "0000011",
        "0011110",
        "0011110",
        "0000011",
        "0000011",
        "1100011",
        "0111110",
    ],
    "2": [
        "0111110",
        "1100011",
        "0000011",
        "0000110",
        "0011100",
        "0110000",
        "1100000",
        "1111111",
        "1111111",
    ],
    "1": [
        "0001100",
        "0011100",
        "0111100",
        "0001100",
        "0001100",
        "0001100",
        "0001100",
        "0111111",
        "0111111",
    ],
}

# Hand-crafted 15x9 door open/close icons (clear 1-2px air gap around center split)
DOOR_ICONS_15X9: dict[str, list[str]] = {
    "open": [
        "000100010001000",
        "001100010001100",
        "011100010001110",
        "111100010001111",
        "111100010001111",
        "111100010001111",
        "011100010001110",
        "001100010001100",
        "000100010001000",
    ],
    "close": [
        "100000010000001",
        "110000010000011",
        "111000010000111",
        "111100010001111",
        "111100010001111",
        "111100010001111",
        "111000010000111",
        "110000010000011",
        "100000010000001",
    ],
}

# Palette-snapped steel/tungsten ramp (18 ordered steps from deep charcoal to bright warm olive-steel)
STEEL_RAMP_BASE = np.array(
    [
        [14, 17, 17],
        [20, 24, 23],
        [27, 32, 30],
        [35, 41, 38],
        [44, 51, 46],
        [54, 62, 55],
        [65, 74, 64],
        [77, 86, 74],
        [89, 98, 84],
        [102, 111, 94],
        [116, 125, 105],
        [130, 139, 117],
        [145, 153, 129],
        [159, 167, 141],
        [173, 180, 153],
        [186, 192, 164],
        [198, 203, 175],
        [210, 214, 186],
    ],
    dtype=np.float32,
)

FRAME_SPECS = [
    {
        "filename": "title_elevator_frame_1_on.png",
        "label": "frame_1_on",
        "light_scale": 1.00,
        "warm_shift": 0.00,
        "disp_mode": "on",
        "btn5_level": 1.00,
    },
    {
        "filename": "title_elevator_frame_2_dim.png",
        "label": "frame_2_dim",
        "light_scale": 0.86,
        "warm_shift": -0.06,
        "disp_mode": "dim",
        "btn5_level": 0.80,
    },
    {
        "filename": "title_elevator_frame_3_off.png",
        "label": "frame_3_off",
        "light_scale": 0.77,
        "warm_shift": -0.10,
        "disp_mode": "off",
        "btn5_level": 0.68,
    },
    {
        "filename": "title_elevator_frame_4_glitch.png",
        "label": "frame_4_glitch",
        "light_scale": 0.93,
        "warm_shift": -0.02,
        "disp_mode": "glitch",
        "btn5_level": 0.90,
    },
    {
        "filename": "title_elevator_frame_5_surge.png",
        "label": "frame_5_surge",
        "light_scale": 1.08,
        "warm_shift": 0.05,
        "disp_mode": "surge",
        "btn5_level": 1.08,
    },
]


def _make_bayer_tile() -> np.ndarray:
    return np.tile(BAYER_4X4, (H // 4 + 1, W // 4 + 1))[:H, :W]


def _clamp_u8(arr: np.ndarray) -> np.ndarray:
    return np.clip(np.rint(arr), 0, 255).astype(np.uint8)


def _quantize_to_ramp(scalar_field: np.ndarray, ramp: np.ndarray, bayer: np.ndarray) -> np.ndarray:
    """Map [0..1] scalar field smoothly onto fixed discrete ramp using 4x4 Bayer dithering."""
    max_idx = float(len(ramp) - 1)
    idx_f = np.clip(scalar_field, 0.0, 1.0) * max_idx + bayer * 0.85
    idx = np.clip(np.rint(idx_f), 0, len(ramp) - 1).astype(np.int32)
    return ramp[idx].astype(np.uint8)


def _point_in_poly_mask(poly: list[tuple[float, float]]) -> np.ndarray:
    mask_img = Image.new("L", (W, H), 0)
    ImageDraw.Draw(mask_img).polygon(poly, fill=255)
    return np.array(mask_img) > 0


def _build_cabin_scalar_field() -> np.ndarray:
    """Build scalar luminance map [0..1] for walls, doors, seams, wear, and overhead light."""
    yy, xx = np.mgrid[0:H, 0:W].astype(np.float32)
    rng = np.random.default_rng(404)

    # 1. Zone base values (1/3 scale of 1920x1080 spec)
    # Left strip x<143, Left door 143..326, Center seam 326..334, Right door 334..513, Right wall 513..640
    field = np.zeros((H, W), dtype=np.float32)
    field[:, :143] = 0.25
    field[:, 143:326] = 0.56
    field[:, 326:334] = 0.04
    field[:, 334:513] = 0.49
    field[:, 513:] = 0.41

    # 2. Brushed stainless vertical grain (subtle 1px/2px streaks, stronger on doors)
    col_noise = rng.normal(0.0, 0.016, size=(1, W)).astype(np.float32)
    band_sheen = (
        0.095 * np.exp(-((xx - 196.0) / 22.0) ** 2)
        + 0.065 * np.exp(-((xx - 270.0) / 18.0) ** 2)
        + 0.085 * np.exp(-((xx - 388.0) / 22.0) ** 2)
        + 0.055 * np.exp(-((xx - 462.0) / 18.0) ** 2)
    )
    door_mask = ((xx >= 145) & (xx < 326)) | ((xx >= 334) & (xx < 512))
    field += col_noise * np.where(door_mask, 1.0, 0.45)
    field += np.where(door_mask, band_sheen, 0.0)

    # Subtle 1px brushed micro-grain
    micro = rng.uniform(-0.014, 0.014, size=(H, W)).astype(np.float32)
    field += micro * 0.7

    # 3. Natural overhead tungsten falloff + dark lower-left pocket for menu contrast
    # Brightest centered around x=350, y=-30 (ceiling lamp just above camera/doors)
    dx = (xx - 355.0) / 420.0
    dy = (yy + 40.0) / 390.0
    lamp_falloff = np.exp(-(0.55 * dx * dx + 0.95 * dy * dy))

    # Deliberate lower-left shadow pocket (angled smoothly so it never creates a horizontal bar)
    ll_dx = np.maximum(0.0, (250.0 - xx) / 250.0)
    ll_dy = np.maximum(0.0, (yy - 145.0) / 215.0)
    lower_left_pocket = 0.48 * (ll_dx ** 1.35) * (ll_dy ** 1.25)

    field = field * (0.48 + 0.62 * lamp_falloff) - lower_left_pocket

    # Slightly darken far right edge for natural corner vignette
    right_vignette = 0.08 * np.maximum(0.0, (xx - 585.0) / 55.0) ** 1.5
    field -= right_vignette

    # 4. Intentional sparse pixel-stepped scratches & subtle tarnish near edges/COP
    # Thin diagonal micro-scratches on door leaves
    scratches = [
        (178, 128, 184, 158, -0.11),
        (238, 195, 233, 232, -0.10),
        (292, 92, 297, 118, 0.07),
        (372, 148, 368, 179, -0.10),
        (434, 86, 440, 120, -0.09),
        (478, 214, 474, 240, -0.08),
    ]
    for x0, y0, x1, y1, delta in scratches:
        steps = max(abs(x1 - x0), abs(y1 - y0))
        for s in range(steps + 1):
            t = s / max(1, steps)
            px = int(round(x0 + (x1 - x0) * t))
            py = int(round(y0 + (y1 - y0) * t))
            if 0 <= px < W and 0 <= py < H:
                field[py, px] += delta

    # Subtle grime/smudge near bottom jambs and right door edge
    smudge = (
        0.07 * np.exp(-(((xx - 165.0) / 14.0) ** 2 + ((yy - 270.0) / 28.0) ** 2))
        + 0.06 * np.exp(-(((xx - 488.0) / 14.0) ** 2 + ((yy - 185.0) / 36.0) ** 2))
        + 0.05 * np.exp(-(((xx - 318.0) / 10.0) ** 2 + ((yy - 205.0) / 42.0) ** 2))
    )
    field -= smudge

    # Subtle finger wear darkening on right wall right next to button panel
    cop_wear = 0.06 * np.exp(-(((xx - 526.0) / 10.0) ** 2 + ((yy - 165.0) / 55.0) ** 2))
    field -= cop_wear

    # 5. Architectural 3D pixel bevels for jambs & center door seam
    # Left jamb (around x=143)
    field[:, 140] -= 0.08
    field[:, 141] = 0.05
    field[:, 142] = 0.14
    field[:, 143] = 0.20
    field[:, 144] += 0.10  # 1px warm edge highlight on left door margin

    # Center double-door seam (center x=330)
    field[:, 325] += 0.09   # 1px specular bevel on left door inner edge
    field[:, 326] = 0.15
    field[:, 327:329] = 0.07  # left rubber bumper strip
    field[:, 329:332] = 0.01  # black vertical seam
    field[:, 332:334] = 0.06  # right rubber bumper strip
    field[:, 334] = 0.16
    field[:, 335] += 0.04

    # Right jamb (around x=513)
    field[:, 511] += 0.05
    field[:, 512] = 0.14
    field[:, 513:515] = 0.04
    field[:, 515] = 0.16
    field[:, 516] += 0.06

    return np.clip(field, 0.0, 1.0)


def _scale_color(rgb: tuple[int, int, int], bright: float, warm_shift: float = 0.0) -> tuple[int, int, int]:
    r = rgb[0] * bright * (1.0 + 0.18 * warm_shift)
    g = rgb[1] * bright * (1.0 + 0.05 * warm_shift)
    b = rgb[2] * bright * (1.0 - 0.16 * warm_shift)
    return (
        max(0, min(255, int(round(r)))),
        max(0, min(255, int(round(g)))),
        max(0, min(255, int(round(b)))),
    )


def _draw_pixel_glyph(
    arr: np.ndarray,
    rows: list[str],
    cx: int,
    cy: int,
    color: tuple[int, int, int],
    clip_mask: np.ndarray | None = None,
) -> None:
    gh = len(rows)
    gw = len(rows[0])
    x0 = cx - gw // 2
    y0 = cy - gh // 2
    for dy, row in enumerate(rows):
        py = y0 + dy
        if py < 0 or py >= H:
            continue
        for dx, ch in enumerate(row):
            if ch != "1":
                continue
            px = x0 + dx
            if px < 0 or px >= W:
                continue
            if clip_mask is not None and not clip_mask[py, px]:
                continue
            arr[py, px] = color


def _draw_led_4(
    arr: np.ndarray,
    x0: int,
    y0: int,
    core_col: tuple[int, int, int],
    body_col: tuple[int, int, int],
    edge_col: tuple[int, int, int],
    clip_mask: np.ndarray,
    x_shift_bottom: int = 0,
    cut_band: tuple[int, int] | None = None,
) -> None:
    """Draw a pinhole-free 15x23 LED digit '4' via inverse perspective mapping along display trapezoid."""
    # Inverse map target pixels (px, py) -> local continuous (lx, ly) to avoid forward-shear pinholes
    # Forward model: dx = lx - 0.111 * (ly - 11.5), dy = ly + 0.117 * lx
    det = 1.0 + 0.111 * 0.117
    for py in range(max(0, y0 - 4), min(H, y0 + 30)):
        for px in range(max(0, x0 - 6), min(W, x0 + 24)):
            if not clip_mask[py, px]:
                continue
            dx = float(px - x0)
            dy = float(py - y0)
            # Invert shear
            ly = (dy - 0.117 * (dx - 0.111 * 11.5)) / det
            lx = dx + 0.111 * (ly - 11.5)
            if ly > 15.0 and x_shift_bottom != 0:
                dx_s = float(px - x_shift_bottom - x0)
                ly = (dy - 0.117 * (dx_s - 0.111 * 11.5)) / det
                lx = dx_s + 0.111 * (ly - 11.5)
            if cut_band is not None and cut_band[0] <= ly <= cut_band[1]:
                continue

            in_left_leg = (0.5 <= lx <= 4.3) and (0.5 <= ly <= 13.0)
            in_crossbar = (0.5 <= lx <= 14.3) and (9.5 <= ly <= 13.2)
            in_right_stem = (10.3 <= lx <= 14.3) and (0.5 <= ly <= 22.5)
            if not (in_left_leg or in_crossbar or in_right_stem):
                continue

            core_left = (1.4 <= lx <= 3.4) and (1.4 <= ly <= 12.2)
            core_cross = (1.4 <= lx <= 13.4) and (10.4 <= ly <= 12.3)
            core_right = (11.2 <= lx <= 13.4) and (1.4 <= ly <= 21.6)
            if core_left or core_cross or core_right:
                arr[py, px] = core_col
            elif ly < 1.2 or ly > 21.8:
                arr[py, px] = edge_col
            else:
                arr[py, px] = body_col


def _draw_led_arrow_up(
    arr: np.ndarray,
    cx: int,
    top_y: int,
    core_col: tuple[int, int, int],
    body_col: tuple[int, int, int],
    edge_col: tuple[int, int, int],
    clip_mask: np.ndarray,
    x_shift_bottom: int = 0,
    cut_band: tuple[int, int] | None = None,
) -> None:
    """Draw a pinhole-free 13x20 up arrow LED glyph via inverse perspective mapping."""
    det = 1.0 + 0.111 * 0.117
    for py in range(max(0, top_y - 4), min(H, top_y + 26)):
        for px in range(max(0, cx - 10), min(W, cx + 11)):
            if not clip_mask[py, px]:
                continue
            dx = float(px - cx)
            dy = float(py - top_y)
            ly = (dy - 0.117 * (dx - 0.111 * 9.5)) / det
            lx = dx + 0.111 * (ly - 9.5)
            if ly > 12.5 and x_shift_bottom != 0:
                dx_s = float(px - x_shift_bottom - cx)
                ly = (dy - 0.117 * (dx_s - 0.111 * 9.5)) / det
                lx = dx_s + 0.111 * (ly - 9.5)
            if cut_band is not None and cut_band[0] <= ly <= cut_band[1]:
                continue
            if ly < -0.2 or ly > 19.2:
                continue

            if ly <= 9.3:
                half_w = 0.7 + (ly / 9.3) * 5.3
                inside = abs(lx) <= half_w
                in_core = abs(lx) <= max(0.0, half_w - 1.1) and 1.8 <= ly <= 8.4
            else:
                half_w = 2.2
                inside = abs(lx) <= half_w
                in_core = abs(lx) <= 1.2 and 9.3 < ly <= 17.8

            if not inside:
                continue
            if in_core:
                arr[py, px] = core_col
            elif ly < 0.8 or ly > 18.4:
                arr[py, px] = edge_col
            else:
                arr[py, px] = body_col


def _render_frame(spec: dict, base_field: np.ndarray, bayer: np.ndarray) -> np.ndarray:
    light = float(spec["light_scale"])
    warm = float(spec["warm_shift"])
    disp_mode = str(spec["disp_mode"])
    btn5_lvl = float(spec["btn5_level"])

    # 1. Transform steel ramp according to frame lighting & warmth
    ramp = STEEL_RAMP_BASE.copy()
    ramp[:, 0] *= light * (1.0 + 0.14 * warm)
    ramp[:, 1] *= light * (1.0 + 0.04 * warm)
    ramp[:, 2] *= light * (1.0 - 0.14 * warm)
    ramp = np.clip(np.rint(ramp), 0, 255)

    # Quantize cabin field with Bayer 4x4 dithering (pure crisp retro pixel steel)
    arr = _quantize_to_ramp(base_field, ramp, bayer)
    img = Image.fromarray(arr, mode="RGB")
    draw = ImageDraw.Draw(img)

    # 2. Panel shadow & Display shadow on the steel wall (pixel dithered drop-shadow down-left)
    arr_np = np.array(img)
    disp_outer = [(537, 19), (624, 29), (621, 65), (534, 56)]
    disp_inner = [(542, 24), (619, 33), (616, 60), (539, 51)]
    panel_outer = [(529, 79), (629, 95), (629, 249), (529, 228)]
    panel_inner = [(535, 86), (623, 101), (623, 241), (535, 221)]

    # Subtle 3px dithered drop shadow down-left of display & button housing
    for ox, oy, poly in [(-3, 2, disp_outer), (-4, 3, panel_outer)]:
        shifted = [(px + ox, py + oy) for (px, py) in poly]
        sh_mask = _point_in_poly_mask(shifted) & (~_point_in_poly_mask(poly))
        checker = ((np.arange(H)[:, None] + np.arange(W)[None, :]) % 2) == 0
        dark_mask = sh_mask & checker
        arr_np[dark_mask] = (arr_np[dark_mask].astype(np.float32) * 0.55).astype(np.uint8)
        solid_mask = sh_mask & (~checker)
        arr_np[solid_mask] = (arr_np[solid_mask].astype(np.float32) * 0.78).astype(np.uint8)

    # 3. Draw Display Housing (dark beveled steel + 4 corner rivets)
    img = Image.fromarray(arr_np, mode="RGB")
    draw = ImageDraw.Draw(img)
    c_outline = _scale_color((18, 22, 24), light, warm)
    c_frame_dk = _scale_color((32, 39, 41), light, warm)
    c_bevel_hi = _scale_color((88, 97, 84), light, warm)
    c_bevel_lo = _scale_color((22, 27, 29), light, warm)
    c_glass = (8, 10, 12)

    draw.polygon(disp_outer, fill=c_frame_dk)
    draw.line([disp_outer[0], disp_outer[1]], fill=c_bevel_hi, width=1)
    draw.line([disp_outer[0], disp_outer[3]], fill=c_bevel_hi, width=1)
    draw.line([disp_outer[1], disp_outer[2]], fill=c_outline, width=1)
    draw.line([disp_outer[2], disp_outer[3]], fill=c_bevel_lo, width=1)

    draw.polygon(disp_inner, fill=c_glass)
    # 1px inner recessed rim on glass
    draw.line([disp_inner[0], disp_inner[1]], fill=(16, 20, 22), width=1)
    draw.line([disp_inner[0], disp_inner[3]], fill=(16, 20, 22), width=1)

    # Tiny subtle glass highlight diagonal streak inside top-left of glass
    for i in range(6):
        gx, gy = 544 + i, 33 - i
        if 540 <= gx <= 614 and 25 <= gy <= 56:
            img.putpixel((gx, gy), (16, 20, 22))

    # 4 corner screw pixels on display housing
    for sx, sy in [(539, 22), (621, 31), (618, 62), (536, 53)]:
        img.putpixel((sx, sy), c_bevel_hi)

    # 4. Draw LED '4' and '↑' strictly inside the inner glass clip polygon (inset 1px from recessed rim)
    arr_np = np.array(img)
    disp_glass_interior = [(544, 26), (617, 34), (614, 59), (541, 50)]
    glass_clip = _point_in_poly_mask(disp_glass_interior)

    if disp_mode == "on":
        _draw_led_4(
            arr_np, 560, 29,
            core_col=(255, 118, 72),
            body_col=(255, 62, 38),
            edge_col=(188, 34, 22),
            clip_mask=glass_clip,
        )
        _draw_led_arrow_up(
            arr_np, 600, 34,
            core_col=(255, 232, 150),
            body_col=(255, 196, 92),
            edge_col=(192, 134, 44),
            clip_mask=glass_clip,
        )
    elif disp_mode == "surge":
        _draw_led_4(
            arr_np, 560, 29,
            core_col=(255, 152, 98),
            body_col=(255, 76, 46),
            edge_col=(214, 42, 26),
            clip_mask=glass_clip,
        )
        _draw_led_arrow_up(
            arr_np, 600, 34,
            core_col=(255, 246, 184),
            body_col=(255, 210, 108),
            edge_col=(210, 150, 56),
            clip_mask=glass_clip,
        )
    elif disp_mode == "dim":
        _draw_led_4(
            arr_np, 560, 29,
            core_col=(190, 58, 38),
            body_col=(146, 38, 24),
            edge_col=(96, 22, 16),
            clip_mask=glass_clip,
        )
        _draw_led_arrow_up(
            arr_np, 600, 34,
            core_col=(184, 138, 62),
            body_col=(144, 102, 42),
            edge_col=(98, 66, 28),
            clip_mask=glass_clip,
        )
    elif disp_mode == "off":
        # Faint dark-crimson ghost of the unlit LED segments
        _draw_led_4(
            arr_np, 560, 29,
            core_col=(56, 18, 14),
            body_col=(42, 14, 11),
            edge_col=(28, 10, 8),
            clip_mask=glass_clip,
        )
        _draw_led_arrow_up(
            arr_np, 600, 34,
            core_col=(44, 30, 14),
            body_col=(34, 22, 10),
            edge_col=(22, 15, 8),
            clip_mask=glass_clip,
        )
    elif disp_mode == "glitch":
        # Upper portion + crossbar + upper lower-stem stay bright so '4' stays unmistakable,
        # lower stem shifts horizontally across scanline tear strictly clipped inside LED glass!
        _draw_led_4(
            arr_np, 560, 29,
            core_col=(255, 116, 70),
            body_col=(246, 58, 36),
            edge_col=(172, 32, 20),
            clip_mask=glass_clip,
            x_shift_bottom=2,
            cut_band=(16, 18),
        )
        _draw_led_arrow_up(
            arr_np, 600, 34,
            core_col=(255, 224, 140),
            body_col=(242, 186, 86),
            edge_col=(176, 120, 38),
            clip_mask=glass_clip,
            x_shift_bottom=2,
            cut_band=(13, 15),
        )
        # Dim the lower slice below y=45 inside glass & add crisp horizontal LED scanline noise clipped to glass
        yy_g, xx_g = np.mgrid[0:H, 0:W]
        lower_glass = glass_clip & (yy_g >= 46)
        arr_np[lower_glass] = (arr_np[lower_glass].astype(np.float32) * 0.45).astype(np.uint8)
        scan_line_mask = glass_clip & (yy_g >= 36) & ((yy_g % 4) == 0) & (arr_np[:, :, 0] < 40)
        arr_np[scan_line_mask] = np.array([62, 18, 14], dtype=np.uint8)
        bright_glitch_bar = glass_clip & (yy_g == 46) & (xx_g >= 554) & (xx_g <= 610)
        arr_np[bright_glitch_bar] = np.array([150, 40, 26], dtype=np.uint8)

    # Subtle dithered red-orange LED bloom inside dark glass & faint red halo around display bezel on on/surge
    if disp_mode in ("on", "surge"):
        yy_g, xx_g = np.mgrid[0:H, 0:W]
        dist_4 = np.sqrt(((xx_g - 569.0) / 15.0) ** 2 + ((yy_g - 42.0) / 14.0) ** 2)
        bloom_chk = ((xx_g + yy_g) % 2) == 0
        bloom_px = glass_clip & (arr_np[:, :, 0] < 24) & (dist_4 < 1.15) & bloom_chk
        arr_np[bloom_px] = np.array([32, 11, 10] if disp_mode == "on" else [44, 14, 12], dtype=np.uint8)

        # Very subtle quantized red-orange ambient halo around display frame (keeps palette compact)
        disp_mask = _point_in_poly_mask(disp_outer)
        halo_zone = (
            (~disp_mask)
            & (xx_g >= 526) & (xx_g <= 632)
            & (yy_g >= 12) & (yy_g <= 72)
        )
        d_halo = np.sqrt(((xx_g - 578.0) / 54.0) ** 2 + ((yy_g - 42.0) / 30.0) ** 2)
        outer_halo = halo_zone & (d_halo < 1.05) & bloom_chk
        # Fixed warm-red cast per pixel quantized into 6 RGB-step bins to avoid 150+ stray colors
        boost_r = 22 if disp_mode == "on" else 28
        boost_g = 4 if disp_mode == "on" else 6
        halo_vals = arr_np[outer_halo].astype(np.int32)
        halo_vals[:, 0] = np.clip(halo_vals[:, 0] + boost_r, 0, 255)
        halo_vals[:, 1] = np.clip(halo_vals[:, 1] + boost_g, 0, 255)
        arr_np[outer_halo] = halo_vals.astype(np.uint8)

    # 5. Draw Trapezoidal Button Panel Housing (COP)
    img = Image.fromarray(arr_np, mode="RGB")
    draw = ImageDraw.Draw(img)

    c_cop_body = _scale_color((46, 55, 58), light, warm)
    c_cop_face = _scale_color((62, 73, 75), light, warm)
    c_cop_hi = _scale_color((104, 114, 100), light, warm)
    c_cop_lo = _scale_color((24, 30, 32), light, warm)

    draw.polygon(panel_outer, fill=c_cop_body)
    draw.line([panel_outer[0], panel_outer[1]], fill=c_cop_hi, width=1)
    draw.line([panel_outer[0], panel_outer[3]], fill=c_cop_hi, width=1)
    draw.line([panel_outer[1], panel_outer[2]], fill=c_outline, width=1)
    draw.line([panel_outer[2], panel_outer[3]], fill=c_cop_lo, width=1)

    draw.polygon(panel_inner, fill=c_cop_face)
    draw.line([panel_inner[0], panel_inner[1]], fill=c_cop_lo, width=1)
    draw.line([panel_inner[0], panel_inner[3]], fill=c_cop_lo, width=1)
    draw.line([panel_inner[1], panel_inner[2]], fill=c_cop_hi, width=1)
    draw.line([panel_inner[2], panel_inner[3]], fill=c_cop_hi, width=1)

    # Add subtle brushed metal vertical lines inside COP faceplate + 4 corner rivets
    arr_np = np.array(img)
    cop_mask = _point_in_poly_mask(panel_inner)
    yy_c, xx_c = np.mgrid[0:H, 0:W]
    stripe_mod = ((xx_c % 5) == 0) & cop_mask
    arr_np[stripe_mod] = (arr_np[stripe_mod].astype(np.float32) * 0.94).astype(np.uint8)
    # Subtle wear ring around button 5 (562, 122) & close door (599, 210)
    for wx, wy in [(562, 122), (599, 210)]:
        d2 = (xx_c - wx) ** 2 + (yy_c - wy) ** 2
        wear_m = cop_mask & (d2 >= 15 ** 2) & (d2 <= 19 ** 2) & (((xx_c + yy_c) % 2) == 0)
        arr_np[wear_m] = (arr_np[wear_m].astype(np.float32) * 0.88).astype(np.uint8)

    img = Image.fromarray(arr_np, mode="RGB")
    draw = ImageDraw.Draw(img)
    for rx, ry in [(532, 83), (625, 98), (625, 244), (532, 224)]:
        img.putpixel((rx, ry), c_cop_hi)
        img.putpixel((rx + 1, ry + 1), c_cop_lo)

    # 6. Draw 6 Circular Pixel-Art Buttons (2 cols x 3 rows):
    #    Row 1: 5 (lit) | 3
    #    Row 2: 2       | 1
    #    Row 3: <>      | ><
    #    ZERO button 4!
    buttons = [
        (562, 122, "5", True, False),
        (599, 128, "3", False, False),
        (562, 163, "2", False, False),
        (599, 169, "1", False, False),
        (562, 204, "open", False, True),
        (599, 210, "close", False, True),
    ]

    arr_np = np.array(img)
    yy_b, xx_b = np.mgrid[0:H, 0:W]

    for cx, cy, kind, lit, is_icon in buttons:
        r_well = 13.5
        r_cap = 11.2
        dx_b = xx_b - cx
        dy_b = yy_b - cy
        dist = np.sqrt(dx_b * dx_b + dy_b * dy_b)

        # Lit yellow dithered outer halo for button 5 only
        if lit:
            halo_ring = (dist >= r_cap) & (dist <= r_well + 3.2) & (((xx_b + yy_b) % 2) == 0)
            halo_col = _scale_color((255, 192, 84), btn5_lvl, 0.0)
            arr_np[halo_ring] = np.clip(
                arr_np[halo_ring].astype(np.float32) * 0.45 + np.array(halo_col) * 0.55,
                0,
                255,
            ).astype(np.uint8)

        # Dark circular recessed socket border
        well_m = (dist <= r_well) & (dist > r_cap)
        arr_np[well_m] = _scale_color((22, 28, 30), light, warm)

        if lit:
            # Illuminated pale-yellow bezel ring around cap of button 5
            lit_ring = (dist <= r_cap + 1.1) & (dist > r_cap - 1.7)
            arr_np[lit_ring] = _scale_color((255, 214, 114), btn5_lvl, 0.0)

            cap_m = dist <= (r_cap - 1.7)
            cap_base = _scale_color((248, 206, 108), btn5_lvl, 0.0)
            cap_hi = _scale_color((255, 240, 176), btn5_lvl, 0.0)
            cap_lo = _scale_color((198, 148, 62), btn5_lvl, 0.0)
            arr_np[cap_m] = cap_base
            # Top-left highlight crescent & bottom-right bevel inside cap
            arr_np[cap_m & ((dx_b + dy_b) < -5)] = cap_hi
            arr_np[cap_m & ((dx_b + dy_b) > 5)] = cap_lo
            glyph_col = _scale_color((42, 28, 10), min(1.0, light + 0.1), 0.0)
        else:
            cap_m = dist <= r_cap
            cap_base = _scale_color((148, 158, 146), light, warm)
            cap_hi = _scale_color((182, 190, 174), light, warm)
            cap_lo = _scale_color((98, 108, 100), light, warm)
            arr_np[cap_m] = cap_base
            arr_np[cap_m & ((dx_b + dy_b) < -6)] = cap_hi
            arr_np[cap_m & ((dx_b + dy_b) > 6)] = cap_lo
            # Inner thin metallic bevel ring
            inner_ring = (dist >= r_cap - 1.5) & (dist <= r_cap)
            arr_np[inner_ring] = _scale_color((56, 66, 68), light, warm)
            glyph_col = _scale_color((24, 31, 34), light, warm)

        if is_icon:
            _draw_pixel_glyph(arr_np, DOOR_ICONS_15X9[kind], cx, cy, glyph_col)
        else:
            _draw_pixel_glyph(arr_np, GLYPHS_7X9[kind], cx, cy, glyph_col)

    return arr_np


def main() -> None:
    os.makedirs(OUT_UI_DIR, exist_ok=True)
    qa_dir = os.environ.get("TITLE_QA_DIR", "")
    if qa_dir:
        os.makedirs(qa_dir, exist_ok=True)

    base_field = _build_cabin_scalar_field()
    bayer = _make_bayer_tile()

    print(f"Canvas source: {W}x{H} pixel art (1:1 viewport, integer 3x = 1920x1080)")
    for i, spec in enumerate(FRAME_SPECS, start=1):
        arr = _render_frame(spec, base_field, bayer)
        img = Image.fromarray(arr, mode="RGB")
        # Convert to minimal exact palette (quantize disabled; count exact unique RGB colors)
        flat = arr.reshape(-1, 3)
        unique_colors = len(np.unique(flat, axis=0))
        out_path = os.path.join(OUT_UI_DIR, spec["filename"])
        img.save(out_path, format="PNG", optimize=True)
        sz = os.path.getsize(out_path)
        print(
            f"  [{i}/5] {spec['filename']} -> {img.size[0]}x{img.size[1]}, "
            f"{unique_colors} unique colors, {sz} bytes"
        )
        if qa_dir:
            preview = img.resize((1920, 1080), Image.Resampling.NEAREST)
            preview_path = os.path.join(qa_dir, f"raw_f{i}_{spec['label']}.png")
            preview.save(preview_path, format="PNG")


if __name__ == "__main__":
    main()
