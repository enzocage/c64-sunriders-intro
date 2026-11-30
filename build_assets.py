"""
Asset & Table Builder for "The Sunriders" C64 Intro.
Generates all binaries and c64jasm include tables in build/.
"""
import math
import os
import struct
import numpy as np
from PIL import Image, ImageEnhance

os.makedirs("build", exist_ok=True)

# Authentic Pepto PAL C64 16-color RGB palette
C64_PALETTE = np.array([
    [0x00, 0x00, 0x00],  # $00 Black
    [0xFF, 0xFF, 0xFF],  # $01 White
    [0x68, 0x37, 0x2B],  # $02 Red
    [0x70, 0xA4, 0xB2],  # $03 Cyan
    [0x6F, 0x3D, 0x86],  # $04 Purple
    [0x58, 0x8D, 0x43],  # $05 Green
    [0x35, 0x28, 0x79],  # $06 Blue
    [0xB8, 0xC7, 0x6F],  # $07 Yellow
    [0x6F, 0x4F, 0x25],  # $08 Orange
    [0x43, 0x39, 0x00],  # $09 Brown
    [0x9A, 0x67, 0x59],  # $0A Light Red
    [0x44, 0x44, 0x44],  # $0B Dark Grey
    [0x6C, 0x6C, 0x6C],  # $0C Mid Grey
    [0x9A, 0xD2, 0x84],  # $0D Light Green
    [0x6C, 0x5E, 0xB5],  # $0E Light Blue
    [0x95, 0x95, 0x95],  # $0F Light Grey
], dtype=np.float32)


def extract_sid():
    with open("Cool_Times_II.sid", "rb") as f:
        raw = f.read()
    magic, version, data_offset, load_addr, init_addr, play_addr = struct.unpack(
        ">4sHHHHH", raw[:14]
    )
    assert magic == b"PSID", f"Unexpected SID magic: {magic}"
    payload = raw[data_offset:]
    if load_addr == 0:
        actual_load = struct.unpack("<H", payload[:2])[0]
        payload = payload[2:]
    else:
        actual_load = load_addr
    assert actual_load == 0xA000, f"Unexpected load addr: ${actual_load:04X}"
    assert init_addr == 0xC000 and play_addr == 0xC020
    with open("build/sid_cool_times.bin", "wb") as f:
        f.write(payload)
    print(f"[SID] Extracted {len(payload)} bytes (${actual_load:04X}..${actual_load+len(payload):04X})")


def build_logo():
    im = Image.open("sunriders.jpeg").convert("RGB")
    arr = np.array(im)
    # Crop near-black outer border
    mask = arr.max(axis=2) > 20
    ys, xs = np.where(mask)
    im = im.crop((int(xs.min()), int(ys.min()), int(xs.max()) + 1, int(ys.max()) + 1))

    # Enhance slightly so metallic copper/chrome survives 16-color quantization crisply
    im = ImageEnhance.Color(im).enhance(1.25)
    im = ImageEnhance.Contrast(im).enhance(1.12)

    # Target: 160x56 multicolor canvas (40 cols x 7 rows), 2:1 pixel aspect ratio
    w_src, h_src = im.size
    # In C64 multicolor, 160 px wide looks like 320 hires px wide -> height = 320 * h_src / w_src
    target_w = 160
    target_h = max(44, min(52, round(320.0 * h_src / w_src)))
    im_resized = im.resize((target_w, target_h), Image.Resampling.LANCZOS)

    canvas = Image.new("RGB", (160, 56), (0, 0, 0))
    y_off = (56 - target_h) // 2
    canvas.paste(im_resized, (0, y_off))

    img = np.array(canvas, dtype=np.float32)
    # Clamp dark pixels to pure black so background doesn't get noisy grey speckles
    is_black = img.max(axis=2) < 26
    img[is_black] = 0.0

    # Weighted perceptual distance (slight extra green sensitivity)
    weights = np.array([0.299, 0.587, 0.114], dtype=np.float32)

    # Precompute all C(15,3) = 455 non-black color combinations
    combos = []
    for a in range(1, 16):
        for b in range(a + 1, 16):
            for c in range(b + 1, 16):
                combos.append((0, a, b, c))
    combos = np.array(combos, dtype=np.int32)  # (455, 4)
    combo_rgb = C64_PALETTE[combos]  # (455, 4, 3)

    bitmap = bytearray(40 * 7 * 8)
    screen = bytearray(40 * 7)
    color = bytearray(40 * 7)
    preview_mc = np.zeros((56, 160, 3), dtype=np.uint8)

    for row in range(7):
        for col in range(40):
            cell_idx = row * 40 + col
            cell = img[row * 8 : (row + 1) * 8, col * 4 : (col + 1) * 4].reshape(32, 3)

            # Fast path if cell is pure black
            if cell.max() == 0:
                screen[cell_idx] = 0x00
                color[cell_idx] = 0x00
                continue

            # Distance of each of 32 pixels to each of 16 C64 colors -> (32, 16)
            diff = cell[:, None, :] - C64_PALETTE[None, :, :]
            dist16 = np.sum((diff * diff) * weights[None, None, :], axis=2)

            # For each of 455 combos, pick min distance among its 4 colors per pixel -> (455, 32)
            d_combos = dist16[:, combos]  # (32, 455, 4)
            best_in_combo = np.min(d_combos, axis=2)  # (32, 455)
            total_err = np.sum(best_in_combo, axis=0)  # (455,)
            best_combo_idx = int(np.argmin(total_err))
            pal4 = combos[best_combo_idx]  # (0, c1, c2, c3)

            # Assign each pixel to best of the 4 colors
            pix_dists = dist16[:, pal4]  # (32, 4)
            pix_assign = np.argmin(pix_dists, axis=1).reshape(8, 4)

            # Encode: 00=bg(0), 01=screen hi(c1), 10=screen lo(c2), 11=color RAM(c3)
            c1, c2, c3 = int(pal4[1]), int(pal4[2]), int(pal4[3])
            screen[cell_idx] = (c1 << 4) | c2
            color[cell_idx] = c3

            for y in range(8):
                b = 0
                for x in range(4):
                    code = int(pix_assign[y, x])
                    b = (b << 2) | code
                    preview_mc[row * 8 + y, col * 4 + x] = C64_PALETTE[pal4[code]].astype(np.uint8)
                bitmap[cell_idx * 8 + y] = b

    with open("build/logo_bitmap.bin", "wb") as f:
        f.write(bitmap)
    with open("build/logo_screen.bin", "wb") as f:
        f.write(screen)
    with open("build/logo_color.bin", "wb") as f:
        f.write(color)

    # Save aspect-corrected 640x112 preview (4x wide mc-px = 640, 2x tall = 112)
    prev_im = Image.fromarray(preview_mc, mode="RGB").resize((640, 112), Image.Resampling.NEAREST)
    prev_im.save("build/logo_preview.png")
    print("[LOGO] Generated 160x56 multicolor bitmap (2240 B) + screen/color (280 B each)")


def build_fonts():
    # --- Font 1: scrap_writer_iii_16.64c (1x1 hires + VU bars + stars) ---
    with open("assets/fonts/scrap_writer_iii_16.64c", "rb") as f:
        raw1 = f.read()
    font1 = bytearray(raw1[2:])
    assert len(font1) == 2048

    # Custom VU meter horizontal bar chars at $60..$68 (0..8 px filled, 6px tall with crisp 1px split)
    for lvl in range(9):
        mask = (0xFF << (8 - lvl)) & 0xFF if lvl > 0 else 0x00
        # Double-deck LED bar: top 2px, 1px gap, bottom 2px -> sleek hardware look
        glyph = [0x00, mask, mask, 0x00, mask, mask, 0x00, 0x00]
        font1[(0x60 + lvl) * 8 : (0x60 + lvl + 1) * 8] = bytes(glyph)

    # Custom Starfield dot chars at $69..$6C
    stars = [
        [0x00, 0x00, 0x00, 0x10, 0x00, 0x00, 0x00, 0x00],  # $69 dim 1px
        [0x00, 0x00, 0x10, 0x38, 0x10, 0x00, 0x00, 0x00],  # $6A medium cross
        [0x00, 0x10, 0x10, 0x7C, 0x10, 0x10, 0x00, 0x00],  # $6B bright sparkle
        [0x00, 0x00, 0x18, 0x18, 0x00, 0x00, 0x00, 0x00],  # $6C 2x2 dot
    ]
    for i, g in enumerate(stars):
        font1[(0x69 + i) * 8 : (0x6A + i) * 8] = bytes(g)

    with open("build/font_1x1.bin", "wb") as f:
        f.write(font1)
    print("[FONT1] Built 2048 B font_1x1.bin with VU glyphs ($60-$68) & stars ($69-$6C)")

    # --- Font 2: devils_collection_25_y.64c (1x2 upright + flipped water reflection) ---
    with open("assets/fonts/devils_collection_25_y.64c", "rb") as f:
        raw2 = f.read()
    src2 = bytearray(raw2[2:])
    assert len(src2) == 1024  # 128 chars: 0..63 top, 64..127 bottom

    # Patch missing punctuation in 1x2 layout so scrolltext is 100% legible
    patches = {
        32: ([0]*8, [0]*8),  # space
        44: ([0,0,0,0,0,0,0,0], [0,0,0,0x18,0x18,0x18,0x30,0]),  # ','
        45: ([0,0,0,0,0,0,0,0x7E], [0x7E,0,0,0,0,0,0,0]),        # '-'
        46: ([0,0,0,0,0,0,0,0], [0,0,0,0,0x18,0x18,0x18,0]),     # '.'
        58: ([0,0,0x18,0x18,0x18,0,0,0], [0,0,0x18,0x18,0x18,0,0,0]),  # ':'
        59: ([0,0,0x18,0x18,0x18,0,0,0], [0,0,0x18,0x18,0x30,0,0,0]),  # ';'
        42: ([0,0x18,0x7E,0x3C,0x7E,0x18,0,0], [0]*8),           # '*'
        63: ([0x3C,0x7E,0x66,0x06,0x0C,0x18,0x18,0x18], [0x18,0x18,0,0x18,0x18,0,0,0]),  # '?'
    }
    for ch, (top_g, bot_g) in patches.items():
        # Only patch if blank in original font
        if not any(src2[ch * 8 : (ch + 1) * 8]) and not any(src2[(64 + ch) * 8 : (65 + ch) * 8]):
            src2[ch * 8 : (ch + 1) * 8] = bytes(top_g)
            src2[(64 + ch) * 8 : (65 + ch) * 8] = bytes(bot_g)
        elif ch in (44, 45, 46, 58, 59):
            # Also ensure '-', '.', ',', ':' are clean if empty
            if not any(src2[ch * 8 : (ch + 1) * 8]) and not any(src2[(64 + ch) * 8 : (65 + ch) * 8]):
                src2[ch * 8 : (ch + 1) * 8] = bytes(top_g)
                src2[(64 + ch) * 8 : (65 + ch) * 8] = bytes(bot_g)

    font2 = bytearray(2048)
    font2[0:1024] = src2  # $00..$3F top, $40..$7F bottom

    # Build vertically-mirrored water reflection in $80..$FF
    for ch in range(64):
        top = src2[ch * 8 : (ch + 1) * 8]
        bot = src2[(64 + ch) * 8 : (65 + ch) * 8]
        # Reflection Row 19 ($80+ch): flipped bottom half, gentle alternating water scanline dither
        refl_top = bytearray(8)
        for y in range(8):
            b = bot[7 - y]
            if y % 2 == 1:
                b &= 0xAA  # shimmer mask
            refl_top[y] = b
        font2[(0x80 + ch) * 8 : (0x81 + ch) * 8] = refl_top

        # Reflection Row 20 ($C0+ch): flipped top half, fading out towards the bottom
        refl_bot = bytearray(8)
        for y in range(8):
            b = top[7 - y]
            if y < 4:
                b &= 0x55 if (y % 2 == 0) else 0xAA
            elif y < 6:
                b &= 0x55 if (y % 2 == 0) else 0x00
            else:
                b = 0x00  # fade out smoothly at bottom
            refl_bot[y] = b
        font2[(0xC0 + ch) * 8 : (0xC1 + ch) * 8] = refl_bot

    with open("build/font_1x2_mirror.bin", "wb") as f:
        f.write(font2)
    print("[FONT2] Built 2048 B font_1x2_mirror.bin (1x2 upright + water-dithered mirror)")


def build_sprites():
    # 8 frames of 3D-shaded Multicolor Chrome/Gold Sun-Orb ($60..$67)
    # + 8 frames of spinning Sun-Star ($68..$6F) = 1024 bytes
    data = bytearray(16 * 64)

    # Multicolor sprite: 12 mc-pixels wide x 21 px tall
    # Pixel aspect: mc-px is 2x1 hires (~2:1), so x scaled by 1.0, y scaled by 0.55 for round circle
    radii = [3.6, 4.1, 4.7, 5.3, 5.6, 5.3, 4.7, 4.1]
    for fr, rad in enumerate(radii):
        off = fr * 64
        for y in range(21):
            row_bits = 0
            dy = (y - 10.0) * 0.54
            for x in range(12):
                dx = x - 5.5
                dist = math.sqrt(dx * dx + dy * dy)
                if dist <= rad:
                    # 3D shading vector from top-left (-2.0, -1.8)
                    hx = dx + 1.8
                    hy = dy + 1.6
                    hdist = math.sqrt(hx * hx + hy * hy)
                    if hdist < rad * 0.42:
                        code = 3  # $11 -> $D026 White specular highlight
                    elif dist > rad * 0.76:
                        code = 1  # $01 -> $D025 Dark copper/orange rim
                    else:
                        code = 2  # $10 -> Sprite color (Yellow/Gold/Cyan/etc.)
                else:
                    code = 0
                row_bits = (row_bits << 2) | code
            data[off + y * 3 + 0] = (row_bits >> 16) & 0xFF
            data[off + y * 3 + 1] = (row_bits >> 8) & 0xFF
            data[off + y * 3 + 2] = row_bits & 0xFF

    # 8 spinning Sun-Star frames ($68..$6F)
    for fr in range(8):
        off = (8 + fr) * 64
        ang0 = fr * (math.pi / 8.0)
        for y in range(21):
            row_bits = 0
            dy = (y - 10.0) * 0.54
            for x in range(12):
                dx = x - 5.5
                r = math.sqrt(dx * dx + dy * dy)
                theta = math.atan2(dy, dx) + ang0
                star_r = 2.6 + 2.8 * (0.5 + 0.5 * math.cos(4.0 * theta)) ** 2
                if r <= 1.6:
                    code = 3
                elif r <= star_r:
                    code = 2 if r < star_r * 0.72 else 1
                else:
                    code = 0
                row_bits = (row_bits << 2) | code
            data[off + y * 3 + 0] = (row_bits >> 16) & 0xFF
            data[off + y * 3 + 1] = (row_bits >> 8) & 0xFF
            data[off + y * 3 + 2] = row_bits & 0xFF

    with open("build/sprites.bin", "wb") as f:
        f.write(data)
    print("[SPRITES] Generated 16 multicolor sprite frames (1024 B)")


def to_screencode(s):
    out = []
    for ch in s.upper():
        o = ord(ch)
        if 64 <= o <= 90:       # @ A-Z -> 0..26
            out.append(o - 64)
        elif 32 <= o <= 63:     # space..'?' -> 32..63
            out.append(o)
        else:
            out.append(32)
    return out


def fmt_bytes(label, arr, per_line=16):
    lines = [f"{label}:"]
    for i in range(0, len(arr), per_line):
        chunk = ", ".join(f"${b:02X}" for b in arr[i : i + per_line])
        lines.append(f"    !byte {chunk}")
    return "\n".join(lines)


def build_tables_and_texts():
    # Copper sine tables: 256 bytes in range 0..22 (for 9-line bars in 32-line buffer)
    sin_c1 = [round(11.0 + 11.0 * math.sin(2 * math.pi * i / 256.0)) for i in range(256)]
    sin_c2 = [round(11.0 + 11.0 * math.sin(2 * math.pi * i / 128.0 + 1.2)) for i in range(256)]
    sin_c3 = [round(11.0 + 11.0 * math.sin(2 * math.pi * i / 256.0 * 3.0 + 2.4)) for i in range(256)]

    # Sprite Lissajous X (32..312) and Y (144..224 strictly below copper bar zone!)
    spr_x = [round(172.0 + 136.0 * math.sin(2 * math.pi * i / 256.0)) for i in range(256)]
    spr_x_lo = [x & 0xFF for x in spr_x]
    spr_x_msb = [1 if x >= 256 else 0 for x in spr_x]
    spr_y = [round(184.0 + 38.0 * math.sin(2 * math.pi * i / 128.0 + 0.7)) for i in range(256)]

    # 4 Color Themes:
    # Copper bar 9-line gradient (symmetric bevel) per theme
    copper_palettes = [
        # Theme 0: Sunriders Gold/Fire
        [0x09, 0x02, 0x08, 0x0A, 0x07, 0x01, 0x07, 0x0A, 0x08, 0x02],
        # Theme 1: Cyber Plasma (Blue/Cyan/White)
        [0x06, 0x04, 0x0E, 0x03, 0x0D, 0x01, 0x0D, 0x03, 0x0E, 0x04],
        # Theme 2: Chrome Ice (Grey/Cyan/White)
        [0x0B, 0x0C, 0x0F, 0x03, 0x01, 0x01, 0x03, 0x0F, 0x0C, 0x0B],
        # Theme 3: Synthwave Sunset (Purple/Red/Yellow)
        [0x06, 0x04, 0x02, 0x0A, 0x08, 0x07, 0x01, 0x07, 0x08, 0x04],
    ]
    # 16-entry color-wash tables for text & main scroller
    text_washes = [
        [0x09, 0x08, 0x0A, 0x07, 0x01, 0x07, 0x0A, 0x08, 0x09, 0x08, 0x0A, 0x07, 0x01, 0x07, 0x0A, 0x08],
        [0x06, 0x0E, 0x03, 0x0D, 0x01, 0x0D, 0x03, 0x0E, 0x06, 0x04, 0x0E, 0x03, 0x01, 0x03, 0x0E, 0x04],
        [0x0B, 0x0C, 0x0F, 0x01, 0x0F, 0x0C, 0x0B, 0x0C, 0x0F, 0x03, 0x01, 0x03, 0x0F, 0x0C, 0x0B, 0x0C],
        [0x04, 0x02, 0x0A, 0x08, 0x07, 0x01, 0x07, 0x08, 0x0A, 0x02, 0x04, 0x0E, 0x03, 0x01, 0x03, 0x0E],
    ]
    # Water reflection shimmering color wave (16 bytes)
    water_wash = [0x06, 0x06, 0x0E, 0x03, 0x0F, 0x03, 0x0E, 0x06, 0x06, 0x0E, 0x03, 0x0E, 0x06, 0x0B, 0x06, 0x0E]

    # Copper bar 2 gradient (cool contrast)
    copper_bar2 = [0x06, 0x0E, 0x03, 0x01, 0x03, 0x0E, 0x06, 0x04, 0x06, 0x00]
    copper_bar3 = [0x05, 0x0D, 0x07, 0x01, 0x07, 0x0D, 0x05, 0x09, 0x05, 0x00]

    # Horizon bar gradient (6 lines)
    horizon_pal = [0x09, 0x08, 0x07, 0x01, 0x03, 0x0E, 0x06, 0x00]

    # Sprite trail colors (8 sprites)
    spr_cols = [0x07, 0x0A, 0x03, 0x0D, 0x0E, 0x07, 0x0A, 0x0F]

    parts = [
        "; Auto-generated by build_assets.py",
        fmt_bytes("sin_copper_1", sin_c1),
        fmt_bytes("sin_copper_2", sin_c2),
        fmt_bytes("sin_copper_3", sin_c3),
        fmt_bytes("sin_spr_x_lo", spr_x_lo),
        fmt_bytes("sin_spr_x_msb", spr_x_msb),
        fmt_bytes("sin_spr_y", spr_y),
        fmt_bytes("copper_themes", [b for p in copper_palettes for b in p], 10),
        fmt_bytes("text_themes", [b for p in text_washes for b in p], 16),
        fmt_bytes("water_wash_tab", water_wash, 16),
        fmt_bytes("copper_bar2_tab", copper_bar2, 10),
        fmt_bytes("copper_bar3_tab", copper_bar3, 10),
        fmt_bytes("horizon_pal_tab", horizon_pal, 8),
        fmt_bytes("sprite_colors_tab", spr_cols, 8),
    ]
    with open("build/tables.asm", "w", encoding="utf-8") as f:
        f.write("\n\n".join(parts) + "\n")

    # Pre-encode static screen rows & scrolltexts in build/scrolltexts.asm
    info1 = to_screencode("  THE SUNRIDERS PRESENT A NEW C64 INTRO ")
    info2 = to_screencode(" MUSIC: COOL TIMES II BY FELIX SCHMIDT  ")
    # 40 chars: " V1:          V2:          V3:          "
    vu_tpl = to_screencode(" V1:          V2:          V3:          ")
    assert len(info1) == 40 and len(info2) == 40 and len(vu_tpl) == 40

    # Main 1x2 scrolltext with control bytes:
    # $F1 = slow (1px/f), $F2 = normal (2px/f), $F3 = fast (3px/f), $F5 = switch theme, $FF = loop
    main_segments = [
        (0xF2, "    *** THE SUNRIDERS ***   ARE PROUD TO PRESENT THIS BRAND NEW 100 PERCENT ASSEMBLER INTRO ON YOUR COMMODORE 64!     "),
        (0xF5, "CREDITS FOR THIS PRODUCTION:  CODE, RASTER IRQS, COPPER BARS & FX BY THE SUNRIDERS ... "),
        (0xF3, "FABULOUS SID SOUNDTRACK 'COOL TIMES II' COMPOSED BY FELIX SCHMIDT IN 1987!     "),
        (0xF2, "CHECK OUT ALL THE REALTIME FX ON SCREEN:  CRISP MULTICOLOR SUNRIDERS LOGO * DOUBLE-IRQ STABILIZED 32-LINE RASTER COPPER BARS * 3-VOICE LIVE SID VU EQUALIZER * "),
        (0xF5, "1X2 SCROLLER WITH SYNCHRONIZED WATER REFLECTION * REVERSE MINI-SCROLLER * 8 MULTICOLOR 3D LISSAJOUS SPRITES * PARALLAX STARFIELD!     "),
        (0xF1, "CONTROLS: PRESS SPACE OR JOYSTICK PORT 2 FIRE TO SWITCH COLOR THEMES, HOLD F1 TO PAUSE SCROLL...     "),
        (0xF2, "MEGA GREETINGS FLY OUT TO ALL SCENE FRIENDS:  X-FACTOR * OKS * FAIRLIGHT * TRIAD * CREST * OXYRON * CENZOR DESIGN * BOOZE DESIGN * "),
        (0xF5, "AND EVERYBODY STILL CODING 6502/6510 IN 2026!   STAY GOLD, KEEP THE C64 SPIRIT ALIVE!   WE WRAP AROUND NOW...          "),
    ]
    main_bytes = []
    for ctrl, txt in main_segments:
        main_bytes.append(ctrl)
        main_bytes.extend(to_screencode(txt))
    main_bytes.append(0xFF)

    rev_txt_forward = (
        "    >>> REVERSE MINI-SCROLLER:  THE SUNRIDERS 1987-2026  *  "
        "MUSIC: COOL TIMES II BY FELIX SCHMIDT  *  6510 POWER  *  "
        "GREETS TO X-FACTOR, OKS, FAIRLIGHT, TRIAD, CREST & OXYRON  *  "
        "PRESS SPACE FOR NEXT COLOR THEME!    "
    )
    swap_map = str.maketrans({"<": ">", ">": "<", "(": ")", ")": "("})
    rev_txt = rev_txt_forward[::-1].translate(swap_map)
    rev_bytes = to_screencode(rev_txt) + [0xFF]

    scroll_parts = [
        "; Auto-generated by build_assets.py",
        fmt_bytes("info_line_1_txt", info1, 20),
        fmt_bytes("info_line_2_txt", info2, 20),
        fmt_bytes("vu_template_txt", vu_tpl, 20),
        fmt_bytes("main_scrolltext", main_bytes, 20),
        fmt_bytes("rev_scrolltext", rev_bytes, 20),
    ]
    with open("build/scrolltexts.asm", "w", encoding="utf-8") as f:
        f.write("\n\n".join(scroll_parts) + "\n")
    print(f"[TABLES] Built tables.asm & scrolltexts.asm (main={len(main_bytes)} B, rev={len(rev_bytes)} B)")


if __name__ == "__main__":
    extract_sid()
    build_logo()
    build_fonts()
    build_sprites()
    build_tables_and_texts()
