"""
Asset & FX Table Builder for Sunriders Demo #4: "COOL TIMES OVERDRIVE" (6-Part C64 Demo)
- All 8 Logos from logos/ (converted to 160x56 C64 Multicolor + LZ/RLE compressed for instant switching)
- All Fonts from fonts/ (dead-test-font-c64-lc.png & dead-test-font-pet-uc-green.png):
  * Row 8 Header: 1x1 dead-test-font-pet-uc-green
  * Permanent Bottom 2x2 Scroller (Rows 21..22): 2x2 Multicolor Bevel dead-test-font-pet-uc-green
  * Permanent Sub-Scroller (Row 23): 1x1 Mixed-Case dead-test-font-c64-lc
  * Part 1 Big Extra Scrollline (Rows 12..15): 4x4 (32x32 px) Multicolor Bevel Extra Font
  * Part 5 Gigantic Hotline Scrollline (Rows 10..17): 8x8 (64x64 px) Connected Chrome-Bevel Mega-Font
- Music: Cool_Times_II.sid by Felix Schmidt ($A000..$CBD4, init=$C000, play=$C020)
"""
import math
import os
import struct
import numpy as np
from PIL import Image, ImageDraw, ImageEnhance

OUT_DIR = "build_4"
os.makedirs(OUT_DIR, exist_ok=True)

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
    assert magic == b"PSID"
    payload = raw[data_offset:]
    actual_load = struct.unpack("<H", payload[:2])[0] if load_addr == 0 else load_addr
    if load_addr == 0:
        payload = payload[2:]
    assert actual_load == 0xA000 and init_addr == 0xC000 and play_addr == 0xC020
    with open(f"{OUT_DIR}/sid_cooltimes.bin", "wb") as f:
        f.write(payload)
    print(f"[SID] Extracted Cool_Times_II.sid: {len(payload)} bytes (${actual_load:04X}..${actual_load+len(payload):04X})")


def compress_lz_rle(data: bytes) -> bytes:
    """
    Fast 6510-friendly byte-aligned LZ77 + RLE compressor:
    - $00:           End of stream
    - $01..$7F (L):  Copy L literal bytes (1..127)
    - $80..$BF:      Repeat next 1 byte (cmd - $7E) times (2..65)
    - $C0..$FF:      Copy (cmd - $BD) bytes (3..66) from (dst - next_byte), where next_byte in 1..255
    """
    n = len(data)
    out = bytearray()
    lit = bytearray()

    def flush_lit():
        idx = 0
        while idx < len(lit):
            chunk = lit[idx : idx + 127]
            out.append(len(chunk))
            out.extend(chunk)
            idx += len(chunk)
        lit.clear()

    i = 0
    while i < n:
        # 1. Check RLE run
        run_len = 1
        while i + run_len < n and run_len < 65 and data[i + run_len] == data[i]:
            run_len += 1

        # 2. Check LZ backward match (offset 1..255, length 3..66)
        best_len = 0
        best_off = 0
        max_off = min(255, i)
        max_mlen = min(66, n - i)
        if max_mlen >= 3:
            b0 = data[i]
            for off in range(1, max_off + 1):
                if data[i - off] != b0:
                    continue
                ml = 1
                while ml < max_mlen and data[i - off + ml] == data[i + ml]:
                    ml += 1
                if ml > best_len:
                    best_len = ml
                    best_off = off
                    if best_len == 66:
                        break

        # Pick best encoding (RLE needs 2 bytes, LZ needs 2 bytes)
        if run_len >= 3 and run_len >= best_len:
            flush_lit()
            out.append(0x80 + (run_len - 2))
            out.append(data[i])
            i += run_len
        elif best_len >= 3:
            flush_lit()
            out.append(0xC0 + (best_len - 3))
            out.append(best_off)
            i += best_len
        elif run_len == 2 and len(lit) == 0:
            out.append(0x80)
            out.append(data[i])
            i += 2
        else:
            lit.append(data[i])
            i += 1

    flush_lit()
    out.append(0x00)
    return bytes(out)


def decompress_lz_rle_verify(comp: bytes) -> bytes:
    out = bytearray()
    i = 0
    while i < len(comp):
        cmd = comp[i]
        i += 1
        if cmd == 0:
            break
        elif cmd < 0x80:
            out.extend(comp[i : i + cmd])
            i += cmd
        elif cmd < 0xC0:
            cnt = cmd - 0x7E
            val = comp[i]
            i += 1
            out.extend([val] * cnt)
        else:
            cnt = cmd - 0xBD
            off = comp[i]
            i += 1
            for _ in range(cnt):
                out.append(out[-off])
    return bytes(out)


def convert_single_logo(filepath: str, logo_idx: int):
    fn = os.path.basename(filepath)
    im = Image.open(filepath).convert("RGB")
    w0, h0 = im.size
    arr = np.array(im, dtype=np.float32)

    # Custom region-of-interest & palette per logo so all 8 look razor-sharp on C64!
    if "fbcohu" in fn:
        # Vintage CRT TV bezel: crop inside the CRT glass directly to the arched logo!
        roi = arr[int(h0 * 0.20) : int(h0 * 0.72), int(w0 * 0.20) : int(w0 * 0.78)]
        # Subtract blue CRT glow so background becomes pure black while keeping yellow/orange/cyan/white letters!
        bg = np.percentile(roi[:60, :60].reshape(-1, 3), 50, axis=0)
        sub = np.clip(roi - bg * 1.28, 0.0, 255.0)
        sub[: int(sub.shape[0] * 0.42), int(sub.shape[1] * 0.82) :] = 0.0
        sub = ((sub / 255.0) ** 1.35) * 255.0
        allowed = [1, 2, 3, 6, 7, 8, 9, 10, 14, 15]
        thresh = 55.0
    elif "b178fy" in fn:
        # Retro arcade motorcycle + sun + THE SUNRIDERS (crop cleanly right below THE SUNRIDERS!)
        roi = arr[int(h0 * 0.08) : int(h0 * 0.65), int(w0 * 0.08) : int(w0 * 0.92)]
        bg = np.median(roi[:50, :50].reshape(-1, 3), axis=0)
        sub = np.clip(roi - bg * 1.35, 0.0, 255.0)
        sub = ((sub / 255.0) ** 1.35) * 255.0
        allowed = [1, 2, 3, 6, 7, 8, 9, 10, 14, 15]
        thresh = 55.0
    elif "js3epg" in fn:
        # Cyan/blue graffiti bubble "the sunriders" on pure black
        sub = ((arr / 255.0) ** 1.20) * 255.0
        allowed = [1, 3, 6, 11, 12, 14, 15]
        thresh = 35.0
    elif "z3usdl" in fn:
        # Synthwave neon red/purple/gold "the sunriders"
        bg = np.median(arr[:80, :80].reshape(-1, 3), axis=0)
        sub = np.clip(arr - bg * 1.35, 0.0, 255.0)
        sub = ((sub / 255.0) ** 1.30) * 255.0
        allowed = [1, 2, 3, 4, 6, 7, 8, 10, 14, 15]
        thresh = 45.0
    elif "sunriders.jpeg" in fn:
        # Wide silver/gold metallic banner
        sub = ((arr / 255.0) ** 1.15) * 255.0
        allowed = [1, 7, 8, 9, 10, 11, 12, 15]
        thresh = 35.0
    else:
        # Solar flare / ringed sun planet logos (grl1r8, s3v70b, logo2.jpg)
        bg = np.median(arr[:120, :120].reshape(-1, 3), axis=0)
        sub = np.clip(arr - bg * 1.35, 0.0, 255.0)
        sub = ((sub / 255.0) ** 1.50) * 255.0
        allowed = [1, 2, 7, 8, 9, 10, 11, 12, 15]
        thresh = 75.0

    lum = sub.max(axis=2)
    ys, xs = np.where(lum > thresh)
    pad_x, pad_y = 16, 10
    x0 = max(0, int(xs.min()) - pad_x)
    x1 = min(sub.shape[1], int(xs.max()) + pad_x)
    y0 = max(0, int(ys.min()) - pad_y)
    y1 = min(sub.shape[0], int(ys.max()) + pad_y)

    cropped = sub[y0:y1, x0:x1]
    p99 = max(1.0, float(np.percentile(cropped, 99.2)))
    cropped = np.clip(cropped * (255.0 / p99), 0.0, 255.0).astype(np.uint8)
    im_crop = Image.fromarray(cropped, mode="RGB")
    im_crop = ImageEnhance.Color(im_crop).enhance(1.32)
    im_crop = ImageEnhance.Contrast(im_crop).enhance(1.20)

    cw, ch = im_crop.size
    target_h = 54
    aspect_boost = 1.15 if cw / ch > 4.2 else 1.32
    disp_w = min(312, round(target_h * cw / ch * aspect_boost))
    target_w = max(108, min(156, disp_w // 2))
    im_resized = im_crop.resize((target_w, target_h), Image.Resampling.LANCZOS)

    canvas = Image.new("RGB", (160, 56), (0, 0, 0))
    canvas.paste(im_resized, ((160 - target_w) // 2, (56 - target_h) // 2))

    img = np.array(canvas, dtype=np.float32)
    img[img.max(axis=2) < 30.0] = 0.0

    combos = []
    for i in range(len(allowed)):
        for j in range(i + 1, len(allowed)):
            for k in range(j + 1, len(allowed)):
                combos.append((0, allowed[i], allowed[j], allowed[k]))
    combos = np.array(combos, dtype=np.int32)
    weights = np.array([0.30, 0.52, 0.18], dtype=np.float32)

    bitmap = bytearray(40 * 7 * 8)   # 2240 B
    screen = bytearray(40 * 7)       # 280 B
    color_raw = bytearray(40 * 7)    # 280 B
    preview_mc = np.zeros((56, 160, 3), dtype=np.uint8)

    for row in range(7):
        for col in range(40):
            cell_idx = row * 40 + col
            cell = img[row * 8 : (row + 1) * 8, col * 4 : (col + 1) * 4].reshape(32, 3)
            if cell.max() == 0:
                continue
            diff = cell[:, None, :] - C64_PALETTE[None, :, :]
            dist16 = np.sum((diff * diff) * weights[None, None, :], axis=2)
            d_combos = dist16[:, combos]
            pal4 = combos[int(np.argmin(np.sum(np.min(d_combos, axis=2), axis=0)))]
            pix_assign = np.argmin(dist16[:, pal4], axis=1).reshape(8, 4)

            screen[cell_idx] = (int(pal4[1]) << 4) | int(pal4[2])
            color_raw[cell_idx] = int(pal4[3])
            for y in range(8):
                b = 0
                for x in range(4):
                    code = int(pix_assign[y, x])
                    b = (b << 2) | code
                    preview_mc[row * 8 + y, col * 4 + x] = C64_PALETTE[pal4[code]].astype(np.uint8)
                bitmap[cell_idx * 8 + y] = b

    # Pack color nibbles? Actually 280B raw color unpacks directly to $D800 without nibble-unpack code!
    # Let's check compressed size of 2240 + 280 + 280 = 2800 bytes!
    bundle = bytes(bitmap) + bytes(screen) + bytes(color_raw)
    comp = compress_lz_rle(bundle)
    assert decompress_lz_rle_verify(comp) == bundle
    return fn, bundle, comp, preview_mc


def build_all_logos():
    logo_files = sorted(os.listdir("logos"))
    assert len(logo_files) == 8, f"Expected 8 logos in logos/, found {len(logo_files)}"

    # Order the 8 logos so Parts 1..6 + intermediate swaps showcase maximum visual variety!
    preferred_order = [
        "Gemini_Generated_Image_b178fyb178fyb178.jpg",  # 0: Part 1A (Solar Rider)
        "Gemini_Generated_Image_fbcohufbcohufbco.jpg",  # 1: Part 2  (Arched C64 Group)
        "Gemini_Generated_Image_grl1r8grl1r8grl1.jpg",  # 2: Part 3A (Ringed Solar Planet)
        "Gemini_Generated_Image_js3epgjs3epgjs3e.jpg",  # 3: Part 4  (Cyan Bubble Chrome)
        "Gemini_Generated_Image_z3usdlz3usdlz3us.jpg",  # 4: Part 5  (Synthwave Neon Hotline)
        "sunriders.jpeg",                               # 5: Part 6  (Wide Silver-Gold Banner)
        "Gemini_Generated_Image_s3v70bs3v70bs3v7.jpg",  # 6: Swap A  (Solar Flare I)
        "logo2.jpg",                                    # 7: Swap B  (Solar Flare II)
    ]
    # Fallback in case filenames ever differ
    if set(preferred_order) != set(logo_files):
        preferred_order = logo_files

    sheet = Image.new("RGB", (680, 4 * 140 + 16), (14, 16, 22))
    dr = ImageDraw.Draw(sheet)

    comp_blobs = []
    first_bundle = None
    for idx, fn in enumerate(preferred_order):
        _, bundle, comp, prev = convert_single_logo(os.path.join("logos", fn), idx)
        if idx == 0:
            first_bundle = bundle
        comp_blobs.append(comp)
        prev_big = Image.fromarray(prev, mode="RGB").resize((320, 112), Image.Resampling.NEAREST)
        px = (idx % 2) * 336 + 10
        py = (idx // 2) * 140 + 8
        sheet.paste(prev_big, (px, py))
        dr.text((px, py + 115), f"Logo #{idx+1}: {fn[:28]} ({len(comp)}B)", (245, 215, 110))
        print(f"[LOGO {idx+1}/8] {fn:42s} -> raw=2800B, compressed={len(comp):4d}B")

    sheet.save(f"{OUT_DIR}/all_8_logos_c64_preview.png")

    # Pack all 8 compressed logos into one contiguous bank + offset table!
    bank = bytearray()
    offsets = []
    for c in comp_blobs:
        offsets.append(len(bank))
        bank.extend(c)
    with open(f"{OUT_DIR}/logos_pack.bin", "wb") as f:
        f.write(bank)
    with open(f"{OUT_DIR}/logo0_init.bin", "wb") as f:
        f.write(first_bundle[:2240])
    print(f"[LOGOS TOTAL] All 8 logos compressed into {len(bank)} bytes total! Offsets={offsets}")
    return offsets, len(bank)


def extract_png_charset(png_path: str, invert: bool) -> bytearray:
    """Losslessly extracts 128 8x8 C64 characters (1024 bytes) from the 16x8 PNG grid."""
    arr = np.array(Image.open(png_path).convert("RGB"))
    if invert:
        mask = arr.mean(axis=2) < 128.0
    else:
        mask = arr[:, :, 1] > 100.0

    out = bytearray(128 * 8)
    for ch in range(128):
        row = ch >> 4
        col = ch & 0x0F
        y0 = 99 + row * 32
        x0 = 85 + col * 32
        for py in range(8):
            b = 0
            for px in range(8):
                blk = mask[y0 + py * 2 : y0 + py * 2 + 2, x0 + px * 2 : x0 + px * 2 + 2]
                if blk.mean() > 0.45:
                    b |= (0x80 >> px)
            out[ch * 8 + py] = b
    return out


def build_fonts_and_sprites():
    # 1. Extract BOTH fonts from fonts/ folder!
    dead_c64_lc = extract_png_charset("fonts/dead-test-font-c64-lc.png", invert=True)
    dead_pet_uc = extract_png_charset("fonts/dead-test-font-pet-uc-green.png", invert=False)
    dead_c64_lc[0x20 * 8 : 0x21 * 8] = b"\x00" * 8
    dead_pet_uc[0x20 * 8 : 0x21 * 8] = b"\x00" * 8
    print("[FONTS] Extracted 128 glyphs each from dead-test-font-c64-lc.png & dead-test-font-pet-uc-green.png")

    # 2. Build Font #1 ($4800..$4FFF, 2048 bytes = 256 chars):
    # - $00..$5F (96 chars): dead-test-font-c64-lc ($00..$5F: @ a..z, punct/0..9, - A..Z!)
    # - $60..$6F (16 chars): $60 = empty space, $61..$68 = 8 progressive 3D Zoom Star glyphs, $69..$6F = rails & stars
    # - $70..$7F (16 chars): 2x2 Quadrant Subpixels (for Part 3 Roto-Checker & Part 4 Ballblazer 3D Floor!)
    # - $80..$8F (16 chars): 16-step Bayer Dither Ramp (Part 1 plasma rails & Part 4 horizon glow)
    # - $90..$9F (16 chars): 16 Moving Color-Bar / Diagonal Louver Glyphs (Part 2 Color-Cycle Bars!)
    # - $A0..$AF (16 chars): 16 Connected 3D Multicolor Chamfered Chrome-Bevel Tiles (Part 1 4x4 & Part 5 Hotline 8x8!)
    # - $B0..$BF (16 chars): 16 Bevelled Checkerboard Pattern Tiles (Part 3 Rotating Color Checkerboard!)
    # - $C0..$FF (64 chars): dead-test-font-pet-uc-green ($00..$3F mapped to $C0..$FF for Row 8 Headers!)
    font1 = bytearray(2048)
    font1[0x00 * 8 : 0x60 * 8] = dead_c64_lc[0x00 * 8 : 0x60 * 8]
    font1[0xC0 * 8 : 0x100 * 8] = dead_pet_uc[0x00 * 8 : 0x40 * 8]

    # Ensure $20 (space in dead_c64_lc) and $C0/$E0 spaces are clean
    font1[0x20 * 8 : 0x21 * 8] = b"\x00" * 8
    font1[0xE0 * 8 : 0xE1 * 8] = b"\x00" * 8
    font1[0x60 * 8 : 0x61 * 8] = b"\x00" * 8  # $60 = clean blank

    # $61..$68: 8 Progressive 3D Starfield Zoom Glyphs (growing from 1px distant dot -> 8x8 close-up flare!)
    star_zoom_glyphs = [
        [0x00, 0x00, 0x00, 0x10, 0x00, 0x00, 0x00, 0x00],  # $61: Stage 1 (1x1 tiny point)
        [0x00, 0x00, 0x00, 0x18, 0x10, 0x00, 0x00, 0x00],  # $62: Stage 2 (2px glimmer)
        [0x00, 0x00, 0x00, 0x18, 0x18, 0x00, 0x00, 0x00],  # $63: Stage 3 (2x2 dot)
        [0x00, 0x00, 0x18, 0x3C, 0x3C, 0x18, 0x00, 0x00],  # $64: Stage 4 (4x4 orb)
        [0x00, 0x18, 0x18, 0x7E, 0x7E, 0x18, 0x18, 0x00],  # $65: Stage 5 (6x6 bright cross)
        [0x18, 0x18, 0x3C, 0xFF, 0xFF, 0x3C, 0x18, 0x18],  # $66: Stage 6 (8x8 diamond star)
        [0x99, 0x5A, 0x3C, 0xFF, 0xFF, 0x3C, 0x5A, 0x99],  # $67: Stage 7 (8x8 8-ray starburst)
        [0xDB, 0x7E, 0x7E, 0xFF, 0xFF, 0x7E, 0x7E, 0xDB],  # $68: Stage 8 (8x8 blazing supernova)
    ]
    for i, gl in enumerate(star_zoom_glyphs):
        font1[(0x61 + i) * 8 : (0x62 + i) * 8] = bytes(gl)

    # $69..$6C: Twinkling background stars + $6D..$6F: Tech rail dividers
    extra_69 = [
        [0x00, 0x00, 0x00, 0x10, 0x00, 0x00, 0x00, 0x00],  # $69
        [0x00, 0x10, 0x00, 0x38, 0x00, 0x10, 0x00, 0x00],  # $6A
        [0x10, 0x10, 0x10, 0xFE, 0x10, 0x10, 0x10, 0x00],  # $6B
        [0x92, 0x54, 0x38, 0xFE, 0x38, 0x54, 0x92, 0x00],  # $6C
        [0xFF, 0x00, 0xAA, 0x00, 0x00, 0x55, 0x00, 0xFF],  # $6D: Hotline tech rail
        [0x00, 0xFF, 0xFF, 0x00, 0x00, 0xFF, 0xFF, 0x00],  # $6E: Double chrome bar
        [0xFF, 0xFF, 0xFF, 0xFF, 0xFF, 0xFF, 0xFF, 0xFF],  # $6F: Solid block
    ]
    for i, gl in enumerate(extra_69):
        font1[(0x69 + i) * 8 : (0x6A + i) * 8] = bytes(gl)

    # $70..$7F: 2x2 Quadrant Subpixels (bit0=TL, bit1=TR, bit2=BL, bit3=BR)
    for q in range(16):
        tl = 0xF0 if (q & 1) else 0x00
        tr = 0x0F if (q & 2) else 0x00
        bl = 0xF0 if (q & 4) else 0x00
        br = 0x0F if (q & 8) else 0x00
        for y in range(4):
            font1[(0x70 + q) * 8 + y] = tl | tr
        for y in range(4, 8):
            font1[(0x70 + q) * 8 + y] = bl | br

    # $80..$8F: 16-step Bayer 8x8 Dither Ramp
    bayer8 = np.array([
        [ 0, 32,  8, 40,  2, 34, 10, 42],
        [48, 16, 56, 24, 50, 18, 58, 26],
        [12, 44,  4, 36, 14, 46,  6, 38],
        [60, 28, 52, 20, 62, 30, 54, 22],
        [ 3, 35, 11, 43,  1, 33,  9, 41],
        [51, 19, 59, 27, 49, 17, 57, 25],
        [15, 47,  7, 39, 13, 45,  5, 37],
        [63, 31, 55, 23, 61, 29, 53, 21],
    ])
    for step in range(16):
        thr = step * 4 + 2
        for y in range(8):
            b = 0
            for x in range(8):
                if bayer8[y, x] < thr:
                    b |= (0x80 >> x)
            font1[(0x80 + step) * 8 + y] = b

    # $90..$9F: 16 Moving Diagonal & Vertical Color-Cycle Ribbon Glyphs (Part 2!)
    # $90..$97: 8 phase-shifted 4px diagonal ribbons (lets scanline $D021 copper bars shine through 50%!)
    for ph in range(8):
        for y in range(8):
            b = 0
            for x in range(8):
                if ((x + y + ph) & 7) < 5:
                    b |= (0x80 >> x)
            font1[(0x90 + ph) * 8 + y] = b
    # $98..$9F: 8 phase-shifted counter-diagonal ribbons
    for ph in range(8):
        for y in range(8):
            b = 0
            for x in range(8):
                if ((x - y + ph) & 7) < 5:
                    b |= (0x80 >> x)
            font1[(0x98 + ph) * 8 + y] = b

    # $A0..$AF: 16 Connected 3D Multicolor Chamfered Chrome-Bevel Tiles (4x8 multicolor pixels!)
    # Mask bits: bit3=Top neighbor, bit2=Right neighbor, bit1=Bottom neighbor, bit0=Left neighbor
    # Multicolor codes: 00=BG($00), 01=MC1($D022 shadow), 10=MC2($D023 specular white), 11=ColorRAM&7 (face!)
    for mask in range(16):
        has_n = (mask & 8) != 0
        has_e = (mask & 4) != 0
        has_s = (mask & 2) != 0
        has_w = (mask & 1) != 0
        grid = [[3] * 4 for _ in range(8)]  # default interior = face color (3)

        # Subtle metallic scanline groove on row 4 so big Hotline letters have horizontal chrome sheen!
        for x in range(4):
            grid[4][x] = 2 if (x & 1) == 0 else 3

        if not has_n:
            for x in range(4):
                grid[0][x] = 2  # bright white top specular bevel
                grid[1][x] = 2
        if not has_s:
            for x in range(4):
                grid[6][x] = 1  # dark shadow bottom bevel
                grid[7][x] = 1
        if not has_w:
            for y in range(8):
                grid[y][0] = 2  # bright white left bevel
        if not has_e:
            for y in range(8):
                grid[y][3] = 1  # dark shadow right bevel

        # 45-degree chamfered outer corners for sleek Hotline futuristic silhouette!
        if not has_n and not has_w:
            grid[0][0] = 0
            grid[0][1] = 2
            grid[1][0] = 2
        if not has_n and not has_e:
            grid[0][3] = 0
            grid[1][3] = 1
        if not has_s and not has_w:
            grid[7][0] = 0
            grid[6][0] = 1
        if not has_s and not has_e:
            grid[7][3] = 0
            grid[7][2] = 1
            grid[6][3] = 1

        for y in range(8):
            b = (grid[y][0] << 6) | (grid[y][1] << 4) | (grid[y][2] << 2) | grid[y][3]
            font1[(0xA0 + mask) * 8 + y] = b

    # $B0..$BF: 16 Checkerboard Pattern Tiles (hollow frames, concentric diamonds, solid bevels for Part 3!)
    for k in range(16):
        for y in range(8):
            b = 0
            for x in range(8):
                dx = min(x, 7 - x)
                dy = min(y, 7 - y)
                ring = min(dx, dy)  # 0..3
                if k < 4:
                    on = ring >= (3 - k)
                elif k < 8:
                    on = (dx + dy) >= (8 - k)
                elif k < 12:
                    on = (ring == 0) or (ring >= (13 - k))
                else:
                    on = ((x ^ y) & 1) == 0 if k < 14 else True
                if on:
                    b |= (0x80 >> x)
            font1[(0xB0 + k) * 8 + y] = b

    with open(f"{OUT_DIR}/font_1x1.bin", "wb") as f:
        f.write(font1)

    # 3. Build Font #2 ($7000..$77FF, 2048 B):
    # 2x2 (16x16 px) Multicolor Chiseled-Bevel version of dead-test-font-pet-uc-green ($00..$3F -> 256 chars!)
    font2x2 = bytearray(2048)
    for ch in range(64):
        # Source 8x8 bitmap in dead_pet_uc
        src8 = [[1 if (dead_pet_uc[ch * 8 + y] & (0x80 >> x)) else 0 for x in range(8)] for y in range(8)]
        # Expand to 8x16 multicolor grid (8 mc pixels wide = 16 hires px, 16 scanlines tall)
        mc = [[0] * 8 for _ in range(16)]
        for y in range(16):
            sy = y >> 1
            for x in range(8):
                if src8[sy][x]:
                    # Top edge of stroke -> white specular highlight (2); bottom edge -> shadow (1); interior -> face (3)
                    up_on = (y > 0) and (src8[(y - 1) >> 1][x] == 1)
                    dn_on = (y < 15) and (src8[(y + 1) >> 1][x] == 1)
                    lf_on = (x > 0) and (src8[sy][x - 1] == 1)
                    rt_on = (x < 7) and (src8[sy][x + 1] == 1)
                    if not up_on:
                        mc[y][x] = 2
                    elif not dn_on:
                        mc[y][x] = 1
                    elif not lf_on and (y & 1) == 0:
                        mc[y][x] = 2
                    elif not rt_on and (y & 1) == 1:
                        mc[y][x] = 1
                    else:
                        mc[y][x] = 3
                else:
                    # Drop shadow 1px below-right of lit stroke!
                    if y > 0 and x > 0 and src8[(y - 1) >> 1][x - 1]:
                        mc[y][x] = 1

        # Pack into 4 C64 chars: TL=ch, TR=ch+64, BL=ch+128, BR=ch+192
        for r2 in range(2):
            for c2 in range(2):
                cidx = ch + c2 * 64 + r2 * 128
                for py in range(8):
                    row_mc = mc[r2 * 8 + py][c2 * 4 : c2 * 4 + 4]
                    b = (row_mc[0] << 6) | (row_mc[1] << 4) | (row_mc[2] << 2) | row_mc[3]
                    font2x2[cidx * 8 + py] = b

    with open(f"{OUT_DIR}/font_2x2_deadpet.bin", "wb") as f:
        f.write(font2x2)

    # 4. Build Part 5 GIGANTIC HOTLINE 8x8 (64x64 px!) Connected Chrome-Bevel Font Table (64 chars x 64 bytes = 4096 B?
    # Let's store 48 chars (codes 0..47: @ A..Z, space, !, -, ., 0..9, *, :) * 64 bytes (8 cols x 8 rows, column-major!) = 3072 B!
    # Column-major (col 0..7, each 8 bytes for rows 0..7) makes 6510 scrolling ULTRA FAST (just 8 indexed loads per column)!
    hotline_charset_map = "@ABCDEFGHIJKLMNOPQRSTUVWXYZ !-.0123456789*:+,'"
    assert len(hotline_charset_map) <= 48

    def char_to_pet_uc_idx(c: str) -> int:
        if c == "@":
            return 0
        if "A" <= c <= "Z":
            return ord(c) - ord("A") + 1
        return ord(c)  # ASCII 0x20..0x3F matches dead_pet_uc 0x20..0x3F!

    hotline_cols = bytearray(48 * 8 * 8)  # 3072 B: char_idx * 64 + col * 8 + row
    for ci, ch_str in enumerate(hotline_charset_map):
        if ch_str == " ":
            # Blank column uses $60 (clean transparent space)
            for col in range(8):
                for row in range(8):
                    hotline_cols[ci * 64 + col * 8 + row] = 0x60
            continue
        pidx = char_to_pet_uc_idx(ch_str)
        # Extract 8x8 from dead_pet_uc and thicken vertical/horizontal strokes slightly for bold Hotline chunkiness!
        raw8 = [[1 if (dead_pet_uc[pidx * 8 + y] & (0x80 >> x)) else 0 for x in range(8)] for y in range(8)]
        g = [[raw8[y][x] for x in range(8)] for y in range(8)]
        # Bolden thin 1px vertical stems into 2px Hotline heavy chrome stems where space permits (cols 1..5)
        for y in range(8):
            for x in range(1, 6):
                if raw8[y][x] and not raw8[y][x - 1] and not raw8[y][x + 1] and not raw8[y][min(7, x + 2)]:
                    g[y][x + 1] = 1
        # Keep column 7 empty as 1-char (8px) inter-letter spacing so giant 64px letters never fuse together!
        for y in range(8):
            g[y][7] = 0

        for col in range(8):
            for row in range(8):
                if not g[row][col]:
                    hotline_cols[ci * 64 + col * 8 + row] = 0x60
                else:
                    n = 1 if (row > 0 and g[row - 1][col]) else 0
                    e = 1 if (col < 7 and g[row][col + 1]) else 0
                    s = 1 if (row < 7 and g[row + 1][col]) else 0
                    w = 1 if (col > 0 and g[row][col - 1]) else 0
                    mask = (n << 3) | (e << 2) | (s << 1) | w
                    hotline_cols[ci * 64 + col * 8 + row] = 0xA0 + mask

    with open(f"{OUT_DIR}/hotline_8x8.bin", "wb") as f:
        f.write(hotline_cols)

    # 5. Build Part 1 BIG EXTRA 4x4 (32x32 px!) Connected Bevel Font Table (48 chars x 5 cols x 4 rows = 960 B!)
    # Derived from dead_c64_lc + crisp 4x4 bold pixel glyphs so Part 1's 4-row-tall extra scrollline is super readable!
    mini4x4_glyphs = {
        " ": ["....", "....", "....", "...."],
        "A": [".##.", "#..#", "####", "#..#"],
        "B": ["###.", "###.", "#..#", "###."],
        "C": [".###", "#...", "#...", ".###"],
        "D": ["###.", "#..#", "#..#", "###."],
        "E": ["####", "###.", "#...", "####"],
        "F": ["####", "###.", "#...", "#..."],
        "G": [".###", "#...", "#.##", ".###"],
        "H": ["#..#", "####", "#..#", "#..#"],
        "I": [".##.", ".##.", ".##.", ".##."],
        "J": ["...#", "...#", "#..#", ".##."],
        "K": ["#..#", "###.", "#..#", "#..#"],
        "L": ["#...", "#...", "#...", "####"],
        "M": ["#..#", "####", "####", "#..#"],
        "N": ["###.", "#..#", "#..#", "#..#"],
        "O": [".##.", "#..#", "#..#", ".##."],
        "P": ["###.", "#..#", "###.", "#..."],
        "Q": [".##.", "#..#", "#.##", ".###"],
        "R": ["###.", "#..#", "###.", "#..#"],
        "S": [".###", "##..", "..##", "###."],
        "T": ["####", ".##.", ".##.", ".##."],
        "U": ["#..#", "#..#", "#..#", ".##."],
        "V": ["#..#", "#..#", ".##.", ".##."],
        "W": ["#..#", "####", "####", ".##."],
        "X": ["#..#", ".##.", ".##.", "#..#"],
        "Y": ["#..#", ".##.", ".##.", ".##."],
        "Z": ["####", "..#.", ".#..", "####"],
        "0": [".##.", "#..#", "#..#", ".##."],
        "1": [".##.", "###.", ".##.", "####"],
        "2": ["###.", "..##", ".##.", "####"],
        "3": ["###.", ".##.", "...#", "###."],
        "4": ["#..#", "####", "...#", "...#"],
        "5": ["####", "###.", "...#", "###."],
        "6": [".###", "###.", "#..#", ".##."],
        "7": ["####", "..#.", ".#..", ".#.."],
        "8": [".##.", ".##.", "#..#", ".##."],
        "9": [".##.", "#..#", ".###", ".##."],
        "!": [".##.", ".##.", "....", ".##."],
        "-": ["....", "####", "....", "...."],
        "+": [".##.", "####", ".##.", "...."],
        ".": ["....", "....", "....", ".##."],
        ",": ["....", "....", ".##.", "##.."],
        "'": [".##.", ".##.", "....", "...."],
        ":": [".##.", "....", ".##.", "...."],
        "*": ["#..#", ".##.", ".##.", "#..#"],
    }
    big4x5 = bytearray(48 * 5 * 4)  # 960 B: 5 cols (4 glyph + 1 gap) x 4 rows
    for ci, ch_str in enumerate(hotline_charset_map):
        pat = mini4x4_glyphs.get(ch_str, mini4x4_glyphs["*"])
        g4 = [[(1 if pat[r][c] == "#" else 0) if c < 4 else 0 for c in range(5)] for r in range(4)]
        for col in range(5):
            for row in range(4):
                if not g4[row][col]:
                    big4x5[ci * 20 + col * 4 + row] = 0x60
                else:
                    n = 1 if (row > 0 and g4[row - 1][col]) else 0
                    e = 1 if (col < 4 and g4[row][col + 1]) else 0
                    s = 1 if (row < 3 and g4[row + 1][col]) else 0
                    w = 1 if (col > 0 and g4[row][col - 1]) else 0
                    mask = (n << 3) | (e << 2) | (s << 1) | w
                    big4x5[ci * 20 + col * 4 + row] = 0xA0 + mask
    with open(f"{OUT_DIR}/big_4x5.bin", "wb") as f:
        f.write(big4x5)

    # 6. Build 16 Multicolor Sprites ($5000..$53FF = 1024 B, sprite pointers $40..$4F):
    # - $40..$43: 4 progressive 3D Zoom Star Sprites (tiny core -> small gem -> 4-point star -> full 24x21 solar flare!)
    # - $44..$47: 4 spinning 3D Chrome Sphere / Gyro-Star Sprites (Part 1 & Part 2)
    # - $48..$4B: Ballblazer Sprites! ($48=Rotofoil Left, $49=Rotofoil Right, $4A=Glowing Plasmorb, $4B=Goalpost Beam)
    # - $4C..$4F: 4 rotating Checker-Prism Sprites (Part 3 & Part 5)
    sprites = bytearray(16 * 64)

    def put_mc_spr(sidx, fn_pixel):
        base = sidx * 64
        for y in range(21):
            row_bits = 0
            for x in range(12):
                c = fn_pixel(x, y) & 3  # 0=trans, 1=$D025(shadow/glow), 2=sprCol, 3=$D026(white highlight)
                row_bits = (row_bits << 2) | c
            sprites[base + y * 3 + 0] = (row_bits >> 16) & 0xFF
            sprites[base + y * 3 + 1] = (row_bits >> 8) & 0xFF
            sprites[base + y * 3 + 2] = row_bits & 0xFF

    # $40..$43: Sleek 4/8-Pointed 3D Zoom Star Flare Sprites (growing cleanly from tiny spark -> big star!)
    radii = [1.6, 3.4, 5.8, 9.8]
    for si, rad in enumerate(radii):
        def star_px(x, y, r=rad):
            dx = abs(x - 5.5)
            dy = abs(y - 10.0) / 1.75
            dist = math.hypot(dx, dy)
            cross = min(dx, dy)
            diag = abs(dx - dy) * 0.72
            if dist < max(0.8, r * 0.18):
                return 3  # bright white pinpoint core
            if (cross < 0.65 and max(dx, dy) < r) or dist < r * 0.32:
                return 2  # vivid colored main star rays
            if r >= 5.0 and diag < 0.55 and dist < r * 0.72:
                return 2  # 8-point diagonal flare rays on close stars
            if (cross < 1.15 and max(dx, dy) < r * 0.85) or dist < r * 0.44:
                return 1  # subtle outer glow
            return 0
        put_mc_spr(si, star_px)

    # $44..$47: 4 spinning 3D Chrome Orbs / Rings
    for si in range(4):
        ang = si * math.pi / 4.0
        def orb_px(x, y, a=ang):
            nx = (x - 5.5) / 5.0
            ny = (y - 10.0) / 9.2
            r2 = nx * nx + ny * ny
            if r2 > 1.0:
                return 0
            nz = math.sqrt(max(0.0, 1.0 - r2))
            lx = 0.45 * math.cos(a) - 0.35
            ly = -0.50
            lz = 0.72
            dot = nx * lx + ny * ly + nz * lz
            if dot > 0.52:
                return 3
            if dot > 0.05:
                return 2
            return 1
        put_mc_spr(4 + si, orb_px)

    # $48..$49: Ballblazer Rotofoil Ship (sleek futuristic saucer/sled with cockpit!)
    for si in range(2):
        def roto_px(x, y, phase=si):
            dx = abs(x - 5.5)
            if 7 <= y <= 10 and dx <= 2.2:
                return 3 if y == 8 else 2  # cockpit dome
            if 11 <= y <= 14 and dx <= 5.2 - abs(y - 12.5):
                return 3 if ((x + phase) & 1) == 0 and y == 12 else 2  # rotofoil hull
            if 15 <= y <= 16 and dx <= 4.0:
                return 1  # shadow thruster
            return 0
        put_mc_spr(8 + si, roto_px)

    # $4A: Ballblazer Glowing Plasmorb
    def plasmorb_px(x, y):
        nx = (x - 5.5) / 3.8
        ny = (y - 10.0) / 7.0
        r2 = nx * nx + ny * ny
        if r2 < 0.25:
            return 3
        if r2 < 0.68:
            return 2
        if r2 < 1.0:
            return 1
        return 0
    put_mc_spr(10, plasmorb_px)

    # $4B: Ballblazer Horizon Goalpost Beacon
    def goalpost_px(x, y):
        if 4 <= x <= 7 and 2 <= y <= 4:
            return 3
        if 5 <= x <= 6 and 4 <= y <= 19:
            return 2 if (y & 2) == 0 else 3
        if 3 <= x <= 8 and 19 <= y <= 20:
            return 1
        return 0
    put_mc_spr(11, goalpost_px)

    # $4C..$4F: Rotating Checker-Diamond Sprites
    for si in range(4):
        w = [5.2, 3.8, 2.2, 3.8][si]
        def dia_px(x, y, hw=w):
            dx = abs(x - 5.5) / max(1.0, hw)
            dy = abs(y - 10.0) / 9.5
            if dx + dy > 1.0:
                return 0
            chk = ((x >> 1) ^ (y >> 2)) & 1
            if dx + dy < 0.35:
                return 3
            return 2 if chk else 1
        put_mc_spr(12 + si, dia_px)

    with open(f"{OUT_DIR}/sprites.bin", "wb") as f:
        f.write(sprites)
    print("[SPRITES] Generated 16 multicolor sprites (3D Zoom Stars, Chrome Orbs, Ballblazer Rotofoils/Plasmorb/Goalposts)")
    return hotline_charset_map


def build_tables_and_scrolltexts(logo_offsets, hotline_map):
    # 1. Sine & Cosine tables + Ballblazer 3D Perspective Floor tables + Part 3 Roto-Checker + Part 6 3D Starfield!
    lines = ["; Auto-generated Lookup Tables for Sunriders Demo #4\n"]

    sin256 = [int(round(127.5 + 127.0 * math.sin(2.0 * math.pi * i / 256.0))) & 0xFF for i in range(256)]
    cos256 = [sin256[(i + 64) & 0xFF] for i in range(256)]
    ssin256 = [int(round(112.0 * math.sin(2.0 * math.pi * i / 256.0))) & 0xFF for i in range(256)]
    scos256 = [ssin256[(i + 64) & 0xFF] for i in range(256)]

    def emit_table(name, arr):
        lines.append(f"{name}:")
        for i in range(0, len(arr), 16):
            chunk = ", ".join(f"${v & 0xFF:02X}" for v in arr[i : i + 16])
            lines.append(f"    !byte {chunk}")

    emit_table("sin256", sin256)
    emit_table("cos256", cos256)
    emit_table("ssin256", ssin256)
    emit_table("scos256", scos256)

    # 8-Logo compressed bank offset table (relative to LOGOS_PACK_BASE = $6900)
    lo_offs = [(0x6900 + o) & 0xFF for o in logo_offsets]
    hi_offs = [((0x6900 + o) >> 8) & 0xFF for o in logo_offsets]
    emit_table("logo_pack_lo", lo_offs)
    emit_table("logo_pack_hi", hi_offs)

    # Part 2: 64-entry Harmonic Color-Cycle Palette + Sine Y-positions for 6 Copper Bars!
    bar_cycle64 = [
        0x09, 0x02, 0x08, 0x0A, 0x07, 0x01, 0x07, 0x0A,
        0x08, 0x02, 0x04, 0x0E, 0x03, 0x01, 0x03, 0x0E,
        0x04, 0x06, 0x0E, 0x03, 0x0D, 0x01, 0x0D, 0x05,
        0x03, 0x06, 0x04, 0x0A, 0x07, 0x01, 0x0D, 0x03,
        0x0E, 0x06, 0x09, 0x08, 0x07, 0x01, 0x07, 0x08,
        0x02, 0x04, 0x0A, 0x0F, 0x01, 0x07, 0x0D, 0x05,
        0x03, 0x0E, 0x04, 0x02, 0x08, 0x07, 0x01, 0x0F,
        0x03, 0x05, 0x0D, 0x07, 0x0A, 0x08, 0x02, 0x09,
    ]
    emit_table("color_cycle64", bar_cycle64)

    # Part 3: Rotating Checkerboard Color-Pattern Palette (16 vibrant pattern colors, all distinct from $06 BG!)
    chk_pal16 = [0x0E, 0x03, 0x0D, 0x01, 0x07, 0x0A, 0x08, 0x04, 0x0E, 0x03, 0x05, 0x0D, 0x01, 0x07, 0x08, 0x0A]
    emit_table("chk_pat_pal16", chk_pal16)

    # Part 4: BALLBLAZER 3D Perspective Rotating Checkerboard Tables!
    # 8 perspective floor character rows (Rows 12..19 -> 16 sub-rows r=0..15 in 2x2 quadrant mode!)
    # For each of the 16 sub-rows r=0..15 (horizon at top r=0, closest to camera at bottom r=15):
    # Perspective depth Z_r = 520.0 / (r + 3.2) -> 8.8 fixed-point scale factor!
    # Wait: precompute for 64 rotation angles (a = 0..63 -> 0..360 deg) x 8 char rows (or 16 sub-rows):
    # 64 angles * 16 sub-rows = 1024 entries -> du_lo, du_hi, dv_lo, dv_hi = 4 KB? Even tighter:
    # 64 angles * 8 char rows: top sub-row (2r) & bottom sub-row (2r+1), OR 32 smooth angles?
    # No, 64 angles * 16 sub-rows is ONLY 4 tables of 1024B? Even better:
    # du(angle, r) = inv_z[r] * cos(angle)! With 64 angles and 16 sub-rows:
    # Let's check: 64 * 16 = 1024 bytes per table, OR compute du = (cos_s * scale_r) in 12 instructions per row (ONLY 16 sub-rows per frame = 192 instructions total, ZERO table memory!!)!
    # Let's precompute `bb_scale16` (16 bytes for sub-rows 0..15)! Wait: precomputing 64 angles * 8 rows?
    # Actually 8x8 unsigned multiply on 6510 takes 35 cycles * 2 * 16 = 1,120 cycles (~17 scanlines) OR a 512-byte quarter-square multiply table, OR 64 angles * 16 sub-rows? Wait: let's check our free code+table space `$0810..$3FFF` (`14,320` bytes)!
    # Code for all 6 parts + UI + IRQ is only ~5,200 bytes! So we have ~9,000 bytes free in `$0810..$3FFF`!
    # Precomputing `bb_step_lo[64 * 16]` (1024 B) and `bb_step_hi[64 * 16]` (1024 B) for `sin` (and indexing `(angle + 16) & 63` for `cos`!) takes ONLY **2,048 bytes TOTAL** for BOTH `sin` and `cos` across ALL 64 angles and ALL 16 perspective sub-rows — ZERO runtime multiplies, 100% instant table lookup!!
    bb_step_lo = []
    bb_step_hi = []
    for r in range(16):
        # Perspective distance: r=0 near horizon (large world step per pixel -> many tiny tiles),
        # r=15 close to camera (small world step per pixel -> huge foreground Ballblazer tiles!)
        z_dist = 185.0 / (r + 2.4)  # r=0 -> 77.1, r=15 -> 10.6 (7.3x true perspective foreshortening!)
        for a in range(64):
            rad = 2.0 * math.pi * a / 64.0
            val = int(round(z_dist * math.sin(rad) * 10.5))  # 8.8 fixed point step per 4px subcolumn
            u16 = val & 0xFFFF
            bb_step_lo.append(u16 & 0xFF)
            bb_step_hi.append((u16 >> 8) & 0xFF)
    emit_table("bb_step_lo", bb_step_lo)
    emit_table("bb_step_hi", bb_step_hi)

    # Ballblazer per-row authentic depth color table (Rows 12..19 = 8 rows, cycling foreground tile color!)
    # Horizon rows (0..1) = dark blue/green fog, mid rows (2..4) = cyan/green, near rows (5..7) = bright light-green/yellow/white!
    bb_row_cols_a = [0x06, 0x0E, 0x05, 0x03, 0x0D, 0x0D, 0x07, 0x01]
    bb_row_cols_b = [0x09, 0x08, 0x02, 0x0A, 0x08, 0x07, 0x07, 0x01]
    emit_table("bb_row_cols_a", bb_row_cols_a)
    emit_table("bb_row_cols_b", bb_row_cols_b)

    # Part 6: 24 Software 3D Stars + 8 Hardware Expanded 3D Sprite Stars!
    # Initial deterministic pseudo-random 3D coordinates:
    # x_star in [-36..+36] (signed byte), y_star in [-20..+20] (signed byte), z_star in [2..63], col_star in vibrant C64 colors!
    rng = np.random.default_rng(202604)
    star_xs = []
    star_ys = []
    star_zs = []
    star_cols = []
    vivid_star_pal = [0x03, 0x07, 0x0A, 0x0D, 0x0E, 0x04, 0x08, 0x05]
    for i in range(32):  # 0..23 software char stars, 24..31 hardware sprite close-up stars!
        ang = (i * 2.399963) + rng.uniform(-0.12, 0.12)  # golden-angle spiral so stars fill all 360 deg evenly!
        if i < 24:
            rad = rng.uniform(0.45, 1.05)
            sx = int(round(math.cos(ang) * rad * 48.0))
            sy = int(round(math.sin(ang) * rad * 24.0))
            sz = 4 + int((i * 56) // 24)  # evenly staggered across z = 4..58!
        else:
            sidx = i - 24
            ang_s = sidx * (2.0 * math.pi / 8.0) + 0.35
            sx = int(round(math.cos(ang_s) * 34.0))
            sy = int(round(math.sin(ang_s) * 18.0))
            sz = 6 + sidx * 7  # evenly staggered by 7 frames across z = 6..55!
        if sx == 0 and sy == 0:
            sx = 12
        star_xs.append(sx & 0xFF)
        star_ys.append(sy & 0xFF)
        star_zs.append(sz)
        star_cols.append(vivid_star_pal[i & 7])
    emit_table("star3d_init_x", star_xs)
    emit_table("star3d_init_y", star_ys)
    emit_table("star3d_init_z", star_zs)
    emit_table("star3d_col", star_cols)

    # Perspective 1/z scale table for z = 0..63: inv_z[z] = min(255, round(156.0 / max(3, z)))
    # Projected screen offset: dx = (signed_x * inv_z[z]) >> 5 (for char cols -20..+19) or >> 2 (for sprite pixels -160..+160)!
    inv_z64 = [min(255, int(round(168.0 / max(3.0, float(z))))) for z in range(64)]
    emit_table("star_inv_z64", inv_z64)

    # Row start addresses for viewport Rows 9..19 ($4400 + row*40) and ColorRAM ($D800 + row*40)
    vp_scr_lo = [((0x4400 + (9 + r) * 40) & 0xFF) for r in range(11)]
    vp_scr_hi = [(((0x4400 + (9 + r) * 40) >> 8) & 0xFF) for r in range(11)]
    vp_col_hi = [(((0xD800 + (9 + r) * 40) >> 8) & 0xFF) for r in range(11)]
    emit_table("vp_scr_lo", vp_scr_lo)
    emit_table("vp_scr_hi", vp_scr_hi)
    emit_table("vp_col_hi", vp_col_hi)

    with open(f"{OUT_DIR}/tables4.asm", "w", encoding="utf-8") as f:
        f.write("\n".join(lines) + "\n")

    # 2. Build all Scrolltexts & Headers!
    # Helper encoders:
    def enc_pet_uc(s: str, offset: int = 0) -> list:
        res = []
        for ch in s.upper():
            if ch == "@":
                c = 0
            elif "A" <= ch <= "Z":
                c = ord(ch) - ord("A") + 1
            else:
                c = ord(ch) & 0x3F
            res.append((c + offset) & 0xFF)
        return res

    def enc_c64_lc(s: str) -> list:
        # In dead-test-font-c64-lc.png:
        # 'a'..'z' = $01..$1A, ' '..'?' = $20..$3F, '-'=$40, 'A'..'Z' = $41..$5A!
        res = []
        for ch in s:
            if "a" <= ch <= "z":
                res.append(ord(ch) - ord("a") + 1)
            elif "A" <= ch <= "Z":
                res.append(ord(ch) - ord("A") + 0x41)
            elif " " <= ch <= "?":
                res.append(ord(ch))
            else:
                res.append(0x20)
        return res

    def enc_hotline(s: str) -> list:
        res = []
        for ch in s.upper():
            idx = hotline_map.find(ch)
            res.append(idx if idx >= 0 else hotline_map.find(" "))
        return res

    headers = [
        " *** THE SUNRIDERS PRESENT DELTA +4 *** ",
        " *** CRACKED & TRAINED ANNO 1987!   *** ",
        " *** COOL TIMES II BY FELIX SCHMIDT *** ",
        " *** ORIGINAL SUPPLIED BY EXPRESS!  *** ",
        " *** HOTLINE & SUNRIDERS ALLIANCE   *** ",
        " *** 1987 ELITE CRACKING GREETINGS! *** ",
    ]

    perm_2x2_text = (
        "   *** YES! THE SUNRIDERS STRIKE BACK IN 1987 WITH ANOTHER RED-HOT CRACK:  DELTA +4 TRAINER! ***   "
        "THALAMUS THOUGHT THEIR HEAVY TURBO PROTECTION COULD STOP US, BUT AFTER A SLEEPLESS NIGHT OF SOLDER SMOKE "
        "AND BLACK COFFEE WE CRACKED, CRUNCHED AND LINKED OUR EXCLUSIVE +4 TRAINER: UNLIMITED LIVES, COLLISION OFF, "
        "FULL POWER-UP CREDITS AND HIGH-SCORE SAVER!   "
        "CRACKING AND TRAINER BY SOLAR HAWK  *  CODE BY NIGHTRIDER  *  GRAPHICS BY CHROME WIZARD  *  "
        "TUNE 'COOL TIMES II' BY FELIX SCHMIDT!   "
        "MEGA GREETINGS TO ALL ELITE C64 CRACKING GROUPS OF 1987:  "
        "FAIRLIGHT - TRIAD - HOTLINE - IKARI - 1001 CREW - THE JUDGES - DANISH GOLD - "
        "STOOPID & DEVIOUS - DYNAMIC DUO - EAGLESOFT INC. - RED SECTOR INC. - RADWAR - "
        "THE SILENTS - YETI FACTORIES - THE CHAMPS - 64CG - FCS - FIREBIRD - THE PAPILLONS - "
        "BEASTIE BOYS - STARLIGHT - DOMINATORS - MEGASOFT - WEST COAST CRACKERS - PACIFIC - "
        "SCIENCE 451 - TALENT - TWILIGHT - TRILOGY - SUCCESS!   "
        "NO GREETINGS TO LAMERS RIPPING OUR WORK!  WRITE TO OUR P.O. BOX FOR FAST SWAPPING... "
        "THE SUNRIDERS SIGNING OFF!        "
    )

    perm_sub_lc_text = (
        "    The Sunriders proudly present:  Delta +4 Trainer (Thalamus 1987)  *  "
        "100% Cracked, Crunched & Trained by The Sunriders!  *  "
        "Music: Cool Times II by Felix Schmidt  *  "
        "1987 Elite Handshakes to Fairlight, Triad, Hotline, Ikari, 1001 Crew, The Judges, Danish Gold, "
        "Red Sector, Radwar, The Silents, Dynamic Duo, Stoopid & Devious, Yeti, Eaglesoft Inc., "
        "Beastie Boys, Starlight, West Coast Crackers & Talent!    "
    )

    part1_big4x4_text = (
        "  THE SUNRIDERS PRESENT:  DELTA +4 TRAINER!  CRACKED AND CRUNCHED IN 1987!  "
        "UNLIMITED LIVES - INVINCIBILITY - ALL WEAPONS - HIGH-SCORE SAVER!  "
        "RESPECT TO FAIRLIGHT - TRIAD - HOTLINE - IKARI - 1001 CREW - DANISH GOLD - THE JUDGES - RED SECTOR - RADWAR!   "
    )

    part5_hotline_text = (
        "  THE SUNRIDERS!  DELTA +4 TRAINER!  FIRST-CLASS 1987 CRACK!  "
        "GREETINGS TO HOTLINE - FAIRLIGHT - TRIAD - IKARI - 1001 CREW - THE JUDGES - "
        "DANISH GOLD - RED SECTOR - RADWAR - THE SILENTS - EAGLESOFT - DYNAMIC DUO!   "
    )

    slines = ["; Auto-generated Scrolltexts & Headers for Sunriders Demo #4\n"]
    for idx, h in enumerate(headers):
        assert len(h) == 40
        b_arr = enc_pet_uc(h, offset=0xC0)
        slines.append(f"part_hdr_{idx}:")
        slines.append("    !byte " + ", ".join(f"${v:02X}" for v in b_arr))

    def emit_zterm(name, arr):
        slines.append(f"{name}:")
        for i in range(0, len(arr), 16):
            slines.append("    !byte " + ", ".join(f"${v:02X}" for v in arr[i : i + 16]))
        slines.append("    !byte $FF")

    emit_zterm("scroll2x2_text", enc_pet_uc(perm_2x2_text, offset=0))
    emit_zterm("scroll_sub_lc_text", enc_c64_lc(perm_sub_lc_text))
    emit_zterm("part1_extra_text", enc_hotline(part1_big4x4_text))
    emit_zterm("part5_hotline_text", enc_hotline(part5_hotline_text))
    slines.append("scrolltexts_end:")

    with open(f"{OUT_DIR}/scrolltexts4.asm", "w", encoding="utf-8") as f:
        f.write("\n".join(slines) + "\n")
    print("[TEXTS] Generated part headers & 4 independent scrolltext streams")


if __name__ == "__main__":
    extract_sid()
    logo_offsets, total_logo_bytes = build_all_logos()
    hotline_map = build_fonts_and_sprites()
    build_tables_and_scrolltexts(logo_offsets, hotline_map)
    print("[DONE] All Demo #4 assets generated in build_4/!")
