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
    elif disp_mode == "soft_dim":
        _draw_led_4(
            arr_np, 560, 29,
            core_col=(232, 94, 56),
            body_col=(214, 48, 30),
            edge_col=(148, 26, 18),
            clip_mask=glass_clip,
        )
        _draw_led_arrow_up(
            arr_np, 600, 34,
            core_col=(234, 206, 124),
            body_col=(214, 162, 72),
            edge_col=(154, 108, 36),
            clip_mask=glass_clip,
        )
    elif disp_mode == "half_on":
        _draw_led_4(
            arr_np, 560, 29,
            core_col=(214, 72, 44),
            body_col=(172, 40, 26),
            edge_col=(118, 22, 16),
            clip_mask=glass_clip,
        )
        _draw_led_arrow_up(
            arr_np, 600, 34,
            core_col=(212, 174, 92),
            body_col=(176, 128, 54),
            edge_col=(124, 84, 32),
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
    elif disp_mode in ("glitch", "surge_glitch"):
        is_surge_g = disp_mode == "surge_glitch"
        _draw_led_4(
            arr_np, 560, 29,
            core_col=(255, 148, 94) if is_surge_g else (255, 116, 70),
            body_col=(255, 74, 44) if is_surge_g else (246, 58, 36),
            edge_col=(208, 40, 24) if is_surge_g else (172, 32, 20),
            clip_mask=glass_clip,
            x_shift_bottom=2,
            cut_band=(16, 18),
        )
        _draw_led_arrow_up(
            arr_np, 600, 34,
            core_col=(255, 244, 180) if is_surge_g else (255, 224, 140),
            body_col=(255, 206, 104) if is_surge_g else (242, 186, 86),
            edge_col=(206, 146, 54) if is_surge_g else (176, 120, 38),
            clip_mask=glass_clip,
            x_shift_bottom=2,
            cut_band=(13, 15),
        )
        yy_g, xx_g = np.mgrid[0:H, 0:W]
        lower_glass = glass_clip & (yy_g >= 46)
        arr_np[lower_glass] = (arr_np[lower_glass].astype(np.float32) * 0.45).astype(np.uint8)
        scan_line_mask = glass_clip & (yy_g >= 36) & ((yy_g % 4) == 0) & (arr_np[:, :, 0] < 40)
        arr_np[scan_line_mask] = np.array([62, 18, 14], dtype=np.uint8)
        bright_glitch_bar = glass_clip & (yy_g == 46) & (xx_g >= 554) & (xx_g <= 610)
        arr_np[bright_glitch_bar] = np.array([150, 40, 26], dtype=np.uint8)

    # Subtle dithered red-orange LED bloom inside dark glass & faint red halo around display bezel on on/surge
    if disp_mode in ("on", "soft_dim", "surge", "surge_glitch"):
        yy_g, xx_g = np.mgrid[0:H, 0:W]
        dist_4 = np.sqrt(((xx_g - 569.0) / 15.0) ** 2 + ((yy_g - 42.0) / 14.0) ** 2)
        bloom_chk = ((xx_g + yy_g) % 2) == 0
        bloom_px = glass_clip & (arr_np[:, :, 0] < 24) & (dist_4 < 1.15) & bloom_chk
        if disp_mode in ("surge", "surge_glitch"):
            arr_np[bloom_px] = np.array([44, 14, 12], dtype=np.uint8)
        elif disp_mode == "on":
            arr_np[bloom_px] = np.array([32, 11, 10], dtype=np.uint8)
        else:
            arr_np[bloom_px] = np.array([22, 8, 8], dtype=np.uint8)

        # Very subtle quantized red-orange ambient halo around display frame (keeps palette compact)
        disp_mask = _point_in_poly_mask(disp_outer)
        halo_zone = (
            (~disp_mask)
            & (xx_g >= 526) & (xx_g <= 632)
            & (yy_g >= 12) & (yy_g <= 72)
        )
        d_halo = np.sqrt(((xx_g - 578.0) / 54.0) ** 2 + ((yy_g - 42.0) / 30.0) ** 2)
        outer_halo = halo_zone & (d_halo < 1.05) & bloom_chk
        if disp_mode in ("surge", "surge_glitch"):
            boost_r, boost_g = 28, 6
        elif disp_mode == "on":
            boost_r, boost_g = 22, 4
        else:
            boost_r, boost_g = 12, 2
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


V3_FLICKER_SPECS = [
    {
        "filename": "title_elevator_f06_steady_100.png",
        "label": "f06_steady_100",
        "light_scale": 1.00,
        "warm_shift": 0.00,
        "disp_mode": "on",
        "btn5_level": 1.00,
    },
    {
        "filename": "title_elevator_f07_dip_93.png",
        "label": "f07_dip_93",
        "light_scale": 0.93,
        "warm_shift": -0.03,
        "disp_mode": "soft_dim",
        "btn5_level": 0.90,
    },
    {
        "filename": "title_elevator_f08_dip_84.png",
        "label": "f08_dip_84",
        "light_scale": 0.84,
        "warm_shift": -0.06,
        "disp_mode": "dim",
        "btn5_level": 0.78,
    },
    {
        "filename": "title_elevator_f09_off_72.png",
        "label": "f09_off_72",
        "light_scale": 0.72,
        "warm_shift": -0.10,
        "disp_mode": "off",
        "btn5_level": 0.64,
    },
    {
        "filename": "title_elevator_f10_recover_88.png",
        "label": "f10_recover_88",
        "light_scale": 0.88,
        "warm_shift": -0.04,
        "disp_mode": "half_on",
        "btn5_level": 0.86,
    },
    {
        "filename": "title_elevator_f11_surge_glitch_106.png",
        "label": "f11_surge_glitch_106",
        "light_scale": 1.06,
        "warm_shift": 0.05,
        "disp_mode": "surge_glitch",
        "btn5_level": 1.08,
    },
    {
        "filename": "title_elevator_f12_settle_100.png",
        "label": "f12_settle_100",
        "light_scale": 1.00,
        "warm_shift": 0.00,
        "disp_mode": "on",
        "btn5_level": 1.00,
    },
]

V3_GAP_SPECS = [
    ("title_elevator_f13_gap_02.png", "f13_gap_02", 2, None),
    ("title_elevator_f14_gap_05.png", "f14_gap_05", 5, None),
    ("title_elevator_f15_gap_11.png", "f15_gap_11", 11, None),
    ("title_elevator_f16_gap_19.png", "f16_gap_19", 19, None),
    ("title_elevator_f17_gap_31.png", "f17_gap_31", 31, None),
    ("title_elevator_f18_gap_48.png", "f18_gap_48", 48, None),
    ("title_elevator_f19_gap_69.png", "f19_gap_69", 69, None),
    ("title_elevator_f20_gap_93.png", "f20_gap_93", 93, None),
    ("title_elevator_f20_ghost_1.png", "f20_ghost_1", 93, "ghost_1"),
    ("title_elevator_f20_ghost_2.png", "f20_ghost_2", 93, "ghost_2"),
]

VOID_WARM_RAMP = np.array(
    [
        [10, 8, 6],
        [16, 12, 7],
        [23, 18, 8],
        [33, 25, 12],
        [46, 36, 20],
        [58, 46, 26],
    ],
    dtype=np.float32,
)


def _paint_distant_half_ghost(
    arr_np: np.ndarray,
    x_open_r: int,
    bayer: np.ndarray,
    mode: str,
) -> None:
    """Paint distant faceless half-body female silhouette peeking strictly from right door edge."""
    is_g2 = mode == "ghost_2"
    x_shift = -1 if is_g2 else 0
    cx = 379 + x_shift

    c_body_hi = np.array([76, 82, 86] if not is_g2 else [46, 50, 53], dtype=np.uint8)
    c_body_mid = np.array([62, 67, 70] if not is_g2 else [36, 39, 42], dtype=np.uint8)
    c_body_lo = np.array([44, 48, 51] if not is_g2 else [26, 28, 30], dtype=np.uint8)
    c_hair = np.array([34, 36, 39] if not is_g2 else [22, 23, 25], dtype=np.uint8)
    c_rim_hi = np.array([174, 158, 124] if not is_g2 else [100, 91, 72], dtype=np.uint8)
    c_rim_soft = np.array([124, 112, 88] if not is_g2 else [72, 66, 54], dtype=np.uint8)

    sil_solid = np.zeros((H, W), dtype=bool)
    sil_mask = np.zeros((H, W), dtype=bool)
    hair_mask = np.zeros((H, W), dtype=bool)

    for py in range(126, 260):
        # Subtle non-periodic micro-shift bands for ghost_2 instead of Venetian stripes
        row_dx = float(x_shift)
        if is_g2:
            if 176 <= py <= 181:
                row_dx -= 1.0
            elif 206 <= py <= 209:
                row_dx += 1.0
        cur_cx = 379.0 + row_dx

        for px in range(344, x_open_r):
            dx = float(px) - cur_cx
            if dx >= 0.0:
                continue

            in_head = False
            if 128 <= py <= 150:
                ny = (py - 139.0) / 11.2
                nx = (dx + 0.5) / 10.2
                if nx * nx + ny * ny <= 1.0:
                    in_head = True

            in_hair = False
            if 132 <= py <= 198:
                if py <= 152:
                    outer_x = -8.5 - 3.8 * np.sin((py - 132.0) / 20.0 * np.pi * 0.65)
                elif py <= 176:
                    outer_x = -12.3 - 3.5 * ((py - 152.0) / 24.0) ** 0.85
                else:
                    outer_x = -15.8 + 2.4 * ((py - 176.0) / 22.0) ** 1.3
                inner_x = -6.0 if py >= 154 else -4.0
                if outer_x <= dx <= inner_x:
                    if py < 184 or ((px + py * 2) % 3 != 0 and dx > outer_x + 0.8):
                        in_hair = True

            in_torso = False
            if 148 <= py <= 156:
                if -5.0 <= dx <= 0.0:
                    in_torso = True
            elif 156 < py <= 174:
                t_s = (py - 156.0) / 18.0
                left_edge = -5.0 - 13.5 * (1.0 - (1.0 - t_s) ** 1.7)
                if left_edge <= dx <= 0.0:
                    in_torso = True
            elif 174 < py <= 258:
                t_t = (py - 174.0) / 84.0
                # Taper gently back inward below y=220 so bottom edge never looks boxy
                taper_in = 5.5 * max(0.0, (py - 220.0) / 38.0) ** 1.35
                left_edge = -18.5 - 3.0 * (t_t ** 1.0) + taper_in + 0.6 * np.sin(t_t * np.pi * 2.0)
                if left_edge <= dx <= 0.0:
                    in_torso = True

            if not (in_head or in_hair or in_torso):
                continue

            sil_solid[py, px] = True

            # Progressive organic Bayer fade into darkness from y=216..258 (100% -> 50% -> 25% -> 12% -> 0)
            if py >= 216:
                fade_p = (py - 216.0) / 42.0
                edge_bias = max(0.0, (-dx - 6.0) / 18.0) * 0.22
                bayer_01 = float(bayer[py, px] + 0.5)  # [0..1)
                if (fade_p + edge_bias) > bayer_01 * 0.92 + 0.04:
                    continue

            # Irregular partial signal breakup in ghost_2 (non-periodic)
            if is_g2 and (
                (142 <= py <= 144 and (px % 2 == 0))
                or (191 <= py <= 192 and (px + py) % 3 != 0)
                or (214 <= py <= 216 and (px % 2 == 1))
            ):
                continue

            sil_mask[py, px] = True
            if in_hair and not in_head:
                hair_mask[py, px] = True

    ys, xs = np.where(sil_mask)
    for py, px in zip(ys, xs):
        dist_from_door = float(x_open_r - px)
        # Check outer contour strictly against UN-DITHERED solid silhouette so holes never spawn inner rim speckles
        is_left_contour = (px == 0) or (not sil_solid[py, px - 1])
        is_near_contour = (px > 1) and (not sil_solid[py, px - 2])

        if hair_mask[py, px]:
            if is_left_contour and py <= 190:
                arr_np[py, px] = c_rim_soft
            elif is_near_contour and py <= 178 and ((px + py) % 2 == 0):
                arr_np[py, px] = c_rim_soft
            else:
                arr_np[py, px] = c_hair
            continue

        if is_left_contour and 130 <= py <= 214:
            arr_np[py, px] = c_rim_hi
        elif is_near_contour and 136 <= py <= 210 and ((px + py) % 2 == 0):
            arr_np[py, px] = c_rim_soft
        else:
            depth_t = np.clip((dist_from_door - 2.0) / 18.0 + bayer[py, px] * 0.35, 0.0, 1.0)
            if depth_t > 0.62:
                arr_np[py, px] = c_body_hi
            elif depth_t > 0.28:
                arr_np[py, px] = c_body_mid
            else:
                arr_np[py, px] = c_body_lo


def _apply_door_gap(
    closed_arr: np.ndarray,
    gap_w: int,
    bayer: np.ndarray,
    ghost_mode: str | None = None,
) -> np.ndarray:
    """Slide steel doors open by gap_w pixels at center CX=330, render warm-lit dark void & optional ghost."""
    out = closed_arr.copy()
    cx = 330
    x_open_l = cx - (gap_w // 2)
    x_open_r = x_open_l + gap_w
    shift_l = 329 - x_open_l
    shift_r = x_open_r - 331

    left_src_end = 329 - shift_l
    if shift_l > 0 and left_src_end > 144:
        out[:, 144:x_open_l] = closed_arr[:, 144 + shift_l : 329]
    elif shift_l == 0:
        out[:, 144:x_open_l] = closed_arr[:, 144:x_open_l]

    if shift_r > 0 and 512 - shift_r > 331:
        out[:, x_open_r:512] = closed_arr[:, 331 : 512 - shift_r]
    elif shift_r == 0:
        out[:, x_open_r:512] = closed_arr[:, x_open_r:512]

    out[:, 141:144] = closed_arr[:, 141:144]
    out[:, 512:515] = closed_arr[:, 512:515]

    yy, xx = np.mgrid[0:H, 0:W].astype(np.float32)
    in_gap = (xx >= x_open_l) & (xx < x_open_r)
    if np.any(in_gap):
        d_edge = np.maximum(0.0, np.minimum(xx - float(x_open_l), float(x_open_r - 1) - xx))
        edge_spill = np.exp(-d_edge / max(2.2, min(9.5, gap_w * 0.20)))
        top_falloff = 1.0 - 0.62 * (yy / float(H))

        rel_x = np.abs(xx - (float(x_open_l + x_open_r - 1) * 0.5))
        beam_half_w = np.maximum(1.5, float(gap_w) * (0.42 - 0.24 * (yy / float(H))))
        in_beam = rel_x <= beam_half_w
        beam_intensity = np.where(in_beam, 0.20 * (1.0 - 0.72 * (yy / float(H))) * (1.0 - rel_x / beam_half_w), 0.0)

        void_lum = np.clip((0.76 * edge_spill + 0.14) * top_falloff + beam_intensity, 0.0, 0.94)
        if gap_w <= 5:
            void_lum *= 0.45
        void_rgb = _quantize_to_ramp(void_lum, VOID_WARM_RAMP, bayer)
        out[in_gap] = void_rgb[in_gap]

    if ghost_mode is not None:
        _paint_distant_half_ghost(out, x_open_r, bayer, ghost_mode)

    if gap_w >= 5:
        if x_open_l - 2 >= 144:
            out[:, x_open_l - 2] = np.array([82, 80, 68], dtype=np.uint8)
            out[:, x_open_l - 1] = np.array([198, 186, 152], dtype=np.uint8)
        if x_open_r + 1 < 512:
            out[:, x_open_r] = np.array([168, 158, 128], dtype=np.uint8)
            out[:, x_open_r + 1] = np.array([72, 70, 58], dtype=np.uint8)
    else:
        if x_open_l - 1 >= 144:
            out[:, x_open_l - 1] = np.array([148, 140, 116], dtype=np.uint8)
        if x_open_r < 512:
            out[:, x_open_r] = np.array([132, 125, 104], dtype=np.uint8)

    return out


def _save_frame_and_qa(
    arr: np.ndarray,
    filename: str,
    qa_name: str,
    qa_dir: str,
    idx_label: str,
) -> None:
    img = Image.fromarray(arr, mode="RGB")
    unique_colors = len(np.unique(arr.reshape(-1, 3), axis=0))
    out_path = os.path.join(OUT_UI_DIR, filename)
    img.save(out_path, format="PNG", optimize=True)
    sz = os.path.getsize(out_path)
    print(f"  {idx_label} {filename} -> {img.size[0]}x{img.size[1]}, {unique_colors} unique colors, {sz} bytes")
    if qa_dir:
        preview = img.resize((1920, 1080), Image.Resampling.NEAREST)
        preview.save(os.path.join(qa_dir, qa_name), format="PNG")


def main() -> None:
    os.makedirs(OUT_UI_DIR, exist_ok=True)
    qa_dir = os.environ.get("TITLE_QA_DIR", "")
    if qa_dir:
        os.makedirs(qa_dir, exist_ok=True)

    base_field = _build_cabin_scalar_field()
    bayer = _make_bayer_tile()

    print(f"Canvas source: {W}x{H} pixel art (1:1 viewport, integer 3x = 1920x1080)")
    print("--- Baseline F01-F05 ---")
    for i, spec in enumerate(FRAME_SPECS, start=1):
        arr = _render_frame(spec, base_field, bayer)
        _save_frame_and_qa(arr, spec["filename"], f"raw_f{i}_{spec['label']}.png", qa_dir, f"[{i}/5]")

    print("--- V3 Group A: Smooth 7-Step Flicker (F06-F12) ---")
    f06_arr = None
    for idx, spec in enumerate(V3_FLICKER_SPECS, start=6):
        arr = _render_frame(spec, base_field, bayer)
        if idx == 6:
            f06_arr = arr.copy()
        _save_frame_and_qa(arr, spec["filename"], f"raw_{spec['label']}.png", qa_dir, f"[F{idx:02d}]")

    print("--- V3 Group B/C: 8-Step Door Crack (F13-F20) & 2 Ghost Flashes ---")
    assert f06_arr is not None
    for filename, qa_label, gap_w, ghost_mode in V3_GAP_SPECS:
        arr = _apply_door_gap(f06_arr, gap_w, bayer, ghost_mode=ghost_mode)
        _save_frame_and_qa(arr, filename, f"raw_{qa_label}.png", qa_dir, f"[{qa_label}]")


if __name__ == "__main__":
    main()
