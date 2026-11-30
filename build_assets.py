"""
Multi-Part Asset, Font, Sprite & 3D Geometry Builder for
"THE SUNRIDERS - SOLAR OVERDRIVE" C64 Demo (Music: Deadhead.sid by Felix Schmidt).
"""
import math
import os
import struct
import numpy as np
from PIL import Image, ImageEnhance

os.makedirs("build", exist_ok=True)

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
    with open("Deadhead.sid", "rb") as f:
        raw = f.read()
    magic, version, data_offset, load_addr, init_addr, play_addr = struct.unpack(
        ">4sHHHHH", raw[:14]
    )
    assert magic == b"PSID", f"Unexpected SID magic: {magic}"
    payload = raw[data_offset:]
    actual_load = struct.unpack("<H", payload[:2])[0] if load_addr == 0 else load_addr
    if load_addr == 0:
        payload = payload[2:]
    assert actual_load == 0xA000 and init_addr == 0xC000 and play_addr == 0xC020
    with open("build/sid_deadhead.bin", "wb") as f:
        f.write(payload)
    print(f"[SID] Extracted Deadhead.sid: {len(payload)} bytes (${actual_load:04X}..${actual_load+len(payload):04X})")


def build_logo():
    im = Image.open("sunriders.jpeg").convert("RGB")
    arr = np.array(im)
    mask = arr.max(axis=2) > 20
    ys, xs = np.where(mask)
    im = im.crop((int(xs.min()), int(ys.min()), int(xs.max()) + 1, int(ys.max()) + 1))
    im = ImageEnhance.Color(im).enhance(1.25)
    im = ImageEnhance.Contrast(im).enhance(1.12)

    w_src, h_src = im.size
    target_w = 160
    target_h = max(44, min(52, round(320.0 * h_src / w_src)))
    im_resized = im.resize((target_w, target_h), Image.Resampling.LANCZOS)

    canvas = Image.new("RGB", (160, 56), (0, 0, 0))
    canvas.paste(im_resized, (0, (56 - target_h) // 2))

    img = np.array(canvas, dtype=np.float32)
    img[img.max(axis=2) < 26] = 0.0
    weights = np.array([0.299, 0.587, 0.114], dtype=np.float32)

    combos = []
    for a in range(1, 16):
        for b in range(a + 1, 16):
            for c in range(b + 1, 16):
                combos.append((0, a, b, c))
    combos = np.array(combos, dtype=np.int32)

    bitmap = bytearray(40 * 7 * 8)
    screen = bytearray(40 * 7)
    color = bytearray(40 * 7)

    for row in range(7):
        for col in range(40):
            cell_idx = row * 40 + col
            cell = img[row * 8 : (row + 1) * 8, col * 4 : (col + 1) * 4].reshape(32, 3)
            if cell.max() == 0:
                continue
            diff = cell[:, None, :] - C64_PALETTE[None, :, :]
            dist16 = np.sum((diff * diff) * weights[None, None, :], axis=2)
            d_combos = dist16[:, combos]
            total_err = np.sum(np.min(d_combos, axis=2), axis=0)
            pal4 = combos[int(np.argmin(total_err))]
            pix_assign = np.argmin(dist16[:, pal4], axis=1).reshape(8, 4)

            screen[cell_idx] = (int(pal4[1]) << 4) | int(pal4[2])
            color[cell_idx] = int(pal4[3])
            for y in range(8):
                b = 0
                for x in range(4):
                    b = (b << 2) | int(pix_assign[y, x])
                bitmap[cell_idx * 8 + y] = b

    with open("build/logo_bitmap.bin", "wb") as f:
        f.write(bitmap)
    with open("build/logo_screen.bin", "wb") as f:
        f.write(screen)
    with open("build/logo_color.bin", "wb") as f:
        f.write(color)
    print("[LOGO] Built 160x56 multicolor Sunriders logo")


def build_fonts():
    # --- Font 1 ($4800):
    # $00..$3F: scrap_writer_iii_16 (bold 1x1)
    # $60..$68: VU double-LED bars
    # $69..$6C: Starfield glyphs
    # $70..$7F: 16 Quadrant 2x2 subpixel glyphs for realtime 3D wireframe
    # $80..$9F: 32-step periodic dither wave ramp for realtime 3D Vortex Tunnel
    # $C0..$FF: geometrisch_4 (sleek sci-fi 1x1 font -> screencode | $C0)
    with open("assets/fonts/scrap_writer_iii_16.64c", "rb") as f:
        scrap = bytearray(f.read()[2:])
    with open("assets/fonts/geometrisch_4.64c", "rb") as f:
        geom = bytearray(f.read()[2:])

    font1 = bytearray(2048)
    font1[0 : 64 * 8] = scrap[0 : 64 * 8]
    font1[0xC0 * 8 : 0x100 * 8] = geom[0 : 64 * 8]

    # VU meter bars ($60..$68)
    for lvl in range(9):
        mask = (0xFF << (8 - lvl)) & 0xFF if lvl > 0 else 0x00
        font1[(0x60 + lvl) * 8 : (0x61 + lvl) * 8] = bytes([0x00, mask, mask, 0x00, mask, mask, 0x00, 0x00])

    # Starfield ($69..$6C)
    stars = [
        [0x00, 0x00, 0x00, 0x10, 0x00, 0x00, 0x00, 0x00],
        [0x00, 0x00, 0x10, 0x38, 0x10, 0x00, 0x00, 0x00],
        [0x00, 0x10, 0x10, 0x7C, 0x10, 0x10, 0x00, 0x00],
        [0x00, 0x00, 0x18, 0x18, 0x00, 0x00, 0x00, 0x00],
    ]
    for i, g in enumerate(stars):
        font1[(0x69 + i) * 8 : (0x6A + i) * 8] = bytes(g)

    # 16 Quadrant 2x2 subpixel blocks ($70..$7F):
    # bit 0 = TL, bit 1 = TR, bit 2 = BL, bit 3 = BR (crisp 3x3 lit block per 4x4 cell)
    for q in range(16):
        top_b = (0xE0 if (q & 1) else 0x00) | (0x0E if (q & 2) else 0x00)
        bot_b = (0xE0 if (q & 4) else 0x00) | (0x0E if (q & 8) else 0x00)
        glyph = [top_b, top_b, top_b, 0x00, bot_b, bot_b, bot_b, 0x00]
        font1[(0x70 + q) * 8 : (0x71 + q) * 8] = bytes(glyph)

    # 32-step periodic Bayer-8x8 dither wave ($80..$9F) for seamless 3D Vortex Tunnel
    bayer4 = [
        [ 0,  8,  2, 10],
        [12,  4, 14,  6],
        [ 3, 11,  1,  9],
        [15,  7, 13,  5],
    ]
    for step in range(32):
        # Smooth triangle/sine wave density 0..16..0 across 32 steps
        val = 16.0 * (0.5 - 0.5 * math.cos(2.0 * math.pi * step / 32.0))
        rows = []
        for y in range(8):
            b = 0
            for x in range(8):
                thresh = bayer4[y & 3][x & 3] + 0.5
                if val > thresh:
                    b |= (0x80 >> x)
            rows.append(b)
        font1[(0x80 + step) * 8 : (0x81 + step) * 8] = bytes(rows)

    with open("build/font_1x1.bin", "wb") as f:
        f.write(font1)

    # --- Font 2 ($5000): devils_collection_25_y (1x2 + water reflection) ---
    with open("assets/fonts/devils_collection_25_y.64c", "rb") as f:
        src2 = bytearray(f.read()[2:])
    patches_1x2 = {
        32: ([0]*8, [0]*8),
        42: ([0,0x18,0x7E,0x3C,0x7E,0x18,0,0], [0]*8),
        44: ([0]*8, [0,0,0,0x18,0x18,0x18,0x30,0]),
        45: ([0,0,0,0,0,0,0,0x7E], [0x7E,0,0,0,0,0,0,0]),
        46: ([0]*8, [0,0,0,0,0x18,0x18,0x18,0]),
        58: ([0,0,0x18,0x18,0x18,0,0,0], [0,0,0x18,0x18,0x18,0,0,0]),
        59: ([0,0,0x18,0x18,0x18,0,0,0], [0,0,0x18,0x18,0x30,0,0,0]),
    }
    for ch, (tg, bg) in patches_1x2.items():
        if not any(src2[ch * 8 : (ch + 1) * 8]) and not any(src2[(64 + ch) * 8 : (65 + ch) * 8]):
            src2[ch * 8 : (ch + 1) * 8] = bytes(tg)
            src2[(64 + ch) * 8 : (65 + ch) * 8] = bytes(bg)

    font2 = bytearray(2048)
    font2[0:1024] = src2
    for ch in range(64):
        top = src2[ch * 8 : (ch + 1) * 8]
        bot = src2[(64 + ch) * 8 : (65 + ch) * 8]
        for y in range(8):
            b = bot[7 - y]
            font2[(0x80 + ch) * 8 + y] = (b & 0xAA) if (y & 1) else b
            b2 = top[7 - y]
            if y < 4:
                b2 &= 0x55 if (y % 2 == 0) else 0xAA
            elif y < 6:
                b2 &= 0x55 if (y % 2 == 0) else 0x00
            else:
                b2 = 0
            font2[(0xC0 + ch) * 8 + y] = b2
    with open("build/font_1x2_mirror.bin", "wb") as f:
        f.write(font2)

    # --- Font 3 ($7000 via $3800): shackled_xy_multi (2x2 multicolor bevel font) ---
    with open("assets/fonts/shackled_xy_multi.64c", "rb") as f:
        font3 = bytearray(f.read()[2:])
    assert len(font3) == 2048

    # Ensure '-', ':', '!', '*' exist cleanly in 2x2 multicolor bevel style
    # Multicolor codes: 00=bg, 10($A)=highlight TL, 11($F)=face, 01($5)=shadow BR
    def set_2x2(ch, tl, tr, bl, br, force=False):
        if force or (
            not any(font3[ch*8:(ch+1)*8])
            and not any(font3[(ch+64)*8:(ch+65)*8])
            and not any(font3[(ch+128)*8:(ch+129)*8])
            and not any(font3[(ch+192)*8:(ch+193)*8])
        ):
            font3[ch*8:(ch+1)*8] = bytes(tl)
            font3[(ch+64)*8:(ch+65)*8] = bytes(tr)
            font3[(ch+128)*8:(ch+129)*8] = bytes(bl)
            font3[(ch+192)*8:(ch+193)*8] = bytes(br)

    # '-' (45)
    set_2x2(
        45,
        [0,0,0,0,0,0, 0x2A, 0x3F],
        [0,0,0,0,0,0, 0xAA, 0xFC],
        [0x3F, 0x15, 0,0,0,0,0,0],
        [0xFC, 0x54, 0,0,0,0,0,0],
        force=True,
    )
    # ':' (58)
    set_2x2(
        58,
        [0,0, 0x02, 0x03, 0x01, 0,0,0],
        [0,0, 0x80, 0xC0, 0x40, 0,0,0],
        [0,0, 0x02, 0x03, 0x01, 0,0,0],
        [0,0, 0x80, 0xC0, 0x40, 0,0,0],
        force=True,
    )
    # '!' (33)
    set_2x2(
        33,
        [0, 0x02, 0x03, 0x03, 0x03, 0x03, 0x03, 0x03],
        [0, 0xAA, 0xFD, 0xFD, 0xFD, 0xFD, 0xFD, 0xFD],
        [0x03, 0x03, 0x01, 0, 0x02, 0x03, 0x01, 0],
        [0xFD, 0xFD, 0x55, 0, 0xAA, 0xFD, 0x55, 0],
        force=True,
    )
    # '*' (42) - crisp 16x16 bevelled diamond/star!
    set_2x2(
        42,
        [0,0,0, 0x02, 0x0B, 0x2F, 0xBF, 0xFF],
        [0,0,0, 0x80, 0xD0, 0xF4, 0xFD, 0xFE],
        [0x3F, 0x0F, 0x03, 0x01, 0,0,0,0],
        [0xF4, 0xD0, 0x40, 0x00, 0,0,0,0],
        force=True,
    )

    with open("build/font_2x2_shackled.bin", "wb") as f:
        f.write(font3)
    print("[FONTS] Built font_1x1.bin (dual font + 3D quadrants + tunnel ramp), font_1x2_mirror.bin, font_2x2_shackled.bin")
    return font3


def build_sprites(font3_2x2):
    # 32 multicolor sprites = 2048 bytes ($5800..$5FFF, pointers $60..$7F)
    data = bytearray(32 * 64)

    # 1) $60..$67: 8 monotonic depth-scaled 3D Glossy Vector-Balls (0=far/small .. 7=near/large)
    radii = [2.4, 2.9, 3.5, 4.1, 4.6, 5.1, 5.5, 5.9]
    for fr, rad in enumerate(radii):
        off = fr * 64
        for y in range(21):
            row_bits = 0
            dy = (y - 10.0) * 0.54
            for x in range(12):
                dx = x - 5.5
                dist = math.sqrt(dx * dx + dy * dy)
                if dist <= rad:
                    hdist = math.sqrt((dx + rad * 0.35) ** 2 + (dy + rad * 0.35) ** 2)
                    if hdist < rad * 0.38:
                        code = 3  # White specular ($D026)
                    elif dist > rad * 0.76:
                        code = 1  # Dark copper rim ($D025)
                    else:
                        code = 2  # Individual sprite color
                else:
                    code = 0
                row_bits = (row_bits << 2) | code
            data[off + y * 3 : off + y * 3 + 3] = bytes([(row_bits >> 16) & 0xFF, (row_bits >> 8) & 0xFF, row_bits & 0xFF])

    # 2) $68..$6F: 8 Spinning 3D Gyro-Stars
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
                star_r = 2.4 + 3.0 * (0.5 + 0.5 * math.cos(4.0 * theta)) ** 2
                if r <= 1.5:
                    code = 3
                elif r <= star_r:
                    code = 2 if r < star_r * 0.72 else 1
                else:
                    code = 0
                row_bits = (row_bits << 2) | code
            data[off + y * 3 : off + y * 3 + 3] = bytes([(row_bits >> 16) & 0xFF, (row_bits >> 8) & 0xFF, row_bits & 0xFF])

    # 3) $70..$77: 8 Chiselled Multicolor Letter Sprites "S","U","N","R","I","D","E","R"
    # Extracted directly from shackled_xy_multi 2x2 font (remapping code 2->3 white highlight, 3->2 sprite col, 1->1 shadow)
    remap = {0: 0, 1: 1, 2: 3, 3: 2}
    word = "SUNRIDER"
    for idx, letter in enumerate(word):
        ch = ord(letter) - 64  # 1..26
        off = (16 + idx) * 64
        for y16 in range(16):
            sy = y16 + 2  # center vertically in 21px sprite
            if y16 < 8:
                bL = font3_2x2[ch * 8 + y16]
                bR = font3_2x2[(ch + 64) * 8 + y16]
            else:
                bL = font3_2x2[(ch + 128) * 8 + (y16 - 8)]
                bR = font3_2x2[(ch + 192) * 8 + (y16 - 8)]
            # Center 8 mc-pixels (2 bytes) inside 12 mc-pixels (3 bytes -> 2px pad left/right)
            codes8 = [remap[(bL >> (6 - 2*k)) & 3] for k in range(4)] + [remap[(bR >> (6 - 2*k)) & 3] for k in range(4)]
            codes12 = [0, 0] + codes8 + [0, 0]
            row_bits = 0
            for c in codes12:
                row_bits = (row_bits << 2) | c
            data[off + sy * 3 : off + sy * 3 + 3] = bytes([(row_bits >> 16) & 0xFF, (row_bits >> 8) & 0xFF, row_bits & 0xFF])

    # 4) $78..$7F: 8 3D Torus Ring Sprites (tilted rotating 3D rings!)
    for fr in range(8):
        off = (24 + fr) * 64
        tilt = 0.35 + 0.65 * abs(math.cos(fr * math.pi / 8.0))
        for y in range(21):
            row_bits = 0
            dy = (y - 10.0) * 0.54
            for x in range(12):
                dx = (x - 5.5) / max(0.28, tilt)
                r = math.sqrt(dx * dx + dy * dy)
                if 3.2 <= r <= 5.4:
                    code = 3 if (dx + dy < -1.5) else (2 if 3.6 <= r <= 5.0 else 1)
                else:
                    code = 0
                row_bits = (row_bits << 2) | code
            data[off + y * 3 : off + y * 3 + 3] = bytes([(row_bits >> 16) & 0xFF, (row_bits >> 8) & 0xFF, row_bits & 0xFF])

    with open("build/sprites.bin", "wb") as f:
        f.write(data)
    print("[SPRITES] Built 32 multicolor sprites (2048 B: 3D balls, gyro-stars, SUNRIDER letters, 3D rings)")


def rot3d(x, y, z, ax, ay, az):
    # Rotate X
    cy, sy = math.cos(ax), math.sin(ax)
    y, z = y * cy - z * sy, y * sy + z * cy
    # Rotate Y
    cx, sx = math.cos(ay), math.sin(ay)
    x, z = x * cx + z * sx, -x * sx + z * cx
    # Rotate Z
    cz, sz = math.cos(az), math.sin(az)
    x, y = x * cz - y * sz, x * sz + y * cz
    return x, y, z


def pack_zsorted_3d_sprites(frames_pts, center_x=172.0, center_y=180.0, scale_x=96.0, scale_y=46.0, fov_d=3.4):
    """
    Takes 64 frames of 8 (x,y,z) points in ~[-1.4, 1.4]^3,
    applies true perspective projection, Z-sorts nearest-first (Sprite 0 = closest),
    and assigns depth-scaled ball sprite frame $60..$67 + X MSB bit 7!
    Returns 1536 bytes: x_lo[512] + y[512] + ptr_msb[512].
    """
    x_lo = bytearray(512)
    y_arr = bytearray(512)
    pm_arr = bytearray(512)

    for fr in range(64):
        proj = []
        for idx, (vx, vy, vz) in enumerate(frames_pts[fr]):
            persp = fov_d / (fov_d + vz)  # vz < 0 is closer -> larger persp!
            sx = round(center_x + vx * scale_x * persp)
            sy = round(center_y + vy * scale_y * persp)
            sx = max(28, min(318, sx))
            sy = max(142, min(224, sy))
            proj.append((vz, sx, sy, idx))

        # Sort by vz ascending: smallest vz (closest to viewer) -> Sprite 0 (top hardware priority!)
        proj.sort(key=lambda item: item[0])

        z_vals = [p[0] for p in proj]
        z_min, z_max = min(z_vals), max(z_vals)
        span = max(0.001, z_max - z_min)

        for s, (vz, sx, sy, orig_id) in enumerate(proj):
            # Closest (vz == z_min) gets largest frame 7 ($67); farthest gets frame 0 ($60)
            norm_near = 1.0 - (vz - z_min) / span
            spr_frame = 0x60 + max(0, min(7, round(norm_near * 7.0)))
            msb_flag = 0x80 if sx >= 256 else 0x00
            off = fr * 8 + s
            x_lo[off] = sx & 0xFF
            y_arr[off] = sy & 0xFF
            pm_arr[off] = msb_flag | spr_frame

    return bytes(x_lo + y_arr + pm_arr)


def build_3d_animations():
    # 1) 3D Perspective Z-Sorted Vector-Ball Cube (64 seamless frames -> build/cube3d.bin, 1536 B)
    cube_verts = [
        (-1, -1, -1), ( 1, -1, -1), ( 1,  1, -1), (-1,  1, -1),
        (-1, -1,  1), ( 1, -1,  1), ( 1,  1,  1), (-1,  1,  1),
    ]
    cube_frames = []
    for fr in range(64):
        t = 2.0 * math.pi * fr / 64.0
        pts = [rot3d(vx * 0.85, vy * 0.85, vz * 0.85, t, t * 2.0, t) for (vx, vy, vz) in cube_verts]
        cube_frames.append(pts)
    cube_bin = pack_zsorted_3d_sprites(cube_frames, center_x=172.0, center_y=178.0, scale_x=78.0, scale_y=36.0, fov_d=3.5)
    with open("build/cube3d.bin", "wb") as f:
        f.write(cube_bin)

    # 2) 3D Perspective Z-Sorted DNA Double-Helix / Torus Knot (64 frames -> build/helix3d.bin, 1536 B)
    helix_frames = []
    for fr in range(64):
        t = 2.0 * math.pi * fr / 64.0
        pts = []
        for s in range(8):
            strand = -1.0 if (s < 4) else 1.0
            k = s % 4
            ang = t * 2.0 + k * (math.pi / 2.2) + (0.0 if strand < 0 else math.pi)
            hx = (k - 1.5) * 0.68
            hy = 0.85 * math.sin(ang)
            hz = 0.85 * math.cos(ang)
            pts.append(rot3d(hx, hy, hz, 0.45 * math.sin(t), t, 0.25 * math.cos(t)))
        helix_frames.append(pts)
    helix_bin = pack_zsorted_3d_sprites(helix_frames, center_x=172.0, center_y=176.0, scale_x=90.0, scale_y=36.0, fov_d=3.6)
    with open("build/helix3d.bin", "wb") as f:
        f.write(helix_bin)

    # 3) 3D Perspective Spinning Diamond-Octahedron Wireframe (6 verts, 12 edges, 64 frames)
    # Rendered into 36 cols (cols 2..37 = 72 subpixels) x 9 rows (rows 9..17 = 18 subpixels)
    octa_verts = [
        ( 0.0, -1.25,  0.0),  # 0 Top apex
        ( 0.0,  1.25,  0.0),  # 1 Bottom apex
        (-1.15, 0.0, -1.15),  # 2 Waist BL
        ( 1.15, 0.0, -1.15),  # 3 Waist BR
        ( 1.15, 0.0,  1.15),  # 4 Waist FR
        (-1.15, 0.0,  1.15),  # 5 Waist FL
    ]
    wire_x = []
    wire_y = []
    for fr in range(64):
        t = 2.0 * math.pi * fr / 64.0
        for vx, vy, vz in octa_verts:
            rx, ry, rz = rot3d(vx, vy, vz, t + 0.35, t * 2.0, t)
            persp = 3.4 / (3.4 + rz)
            px = max(2, min(69, round(35.5 + rx * 12.0 * persp)))
            py = max(0, min(17, round(8.5 + ry * 6.8 * persp)))
            wire_x.append(px)
            wire_y.append(py)

    # 4) 3D Radial Perspective Vortex Tunnel Lookup (40 cols x 9 rows = 360 bytes each for u & v)
    tunnel_u = []
    tunnel_v = []
    for r in range(9):
        for c in range(40):
            dx = (c - 19.5) * 0.52
            dy = (r - 4.0) * 0.95
            dist = math.sqrt(dx * dx + dy * dy)
            ang = math.atan2(dy, dx)
            u = int(((ang / (2.0 * math.pi)) % 1.0) * 32.0) & 31
            v = int(26.0 / max(0.65, dist)) & 31
            tunnel_u.append(u)
            tunnel_v.append(v)

    print("[3D] Built cube3d.bin (1536 B), helix3d.bin (1536 B), 64-frame 3D wireframe mesh (768 B), & 3D tunnel (720 B)")
    return wire_x, wire_y, tunnel_u, tunnel_v


def to_screencode(s, font_or=0x00):
    out = []
    for ch in s.upper():
        o = ord(ch)
        if 64 <= o <= 90:
            code = o - 64
        elif 32 <= o <= 63:
            code = o
        else:
            code = 32
        out.append(code | font_or)
    return out


def fmt_bytes(label, arr, per_line=16):
    lines = [f"{label}:"]
    for i in range(0, len(arr), per_line):
        chunk = ", ".join(f"${b:02X}" for b in arr[i : i + per_line])
        lines.append(f"    !byte {chunk}")
    return "\n".join(lines)


def build_tables_and_texts(wire_x, wire_y, tunnel_u, tunnel_v):
    sin_c1 = [round(11.0 + 11.0 * math.sin(2 * math.pi * i / 256.0)) for i in range(256)]
    sin_c2 = [round(11.0 + 11.0 * math.sin(2 * math.pi * i / 128.0 + 1.2)) for i in range(256)]
    sin_c3 = [round(11.0 + 11.0 * math.sin(2 * math.pi * i / 256.0 * 3.0 + 2.4)) for i in range(256)]

    spr_x = [round(172.0 + 132.0 * math.sin(2 * math.pi * i / 256.0)) for i in range(256)]
    spr_x_lo = [x & 0xFF for x in spr_x]
    spr_x_msb = [1 if x >= 256 else 0 for x in spr_x]
    spr_y = [round(162.0 + 26.0 * math.sin(2 * math.pi * i / 128.0 + 0.7)) for i in range(256)]

    copper_palettes = [
        [0x09, 0x02, 0x08, 0x0A, 0x07, 0x01, 0x07, 0x0A, 0x08, 0x02],
        [0x06, 0x04, 0x0E, 0x03, 0x0D, 0x01, 0x0D, 0x03, 0x0E, 0x04],
        [0x0B, 0x0C, 0x0F, 0x03, 0x01, 0x01, 0x03, 0x0F, 0x0C, 0x0B],
        [0x06, 0x04, 0x02, 0x0A, 0x08, 0x07, 0x01, 0x07, 0x08, 0x04],
    ]
    text_washes = [
        [0x09, 0x08, 0x0A, 0x07, 0x01, 0x07, 0x0A, 0x08, 0x09, 0x08, 0x0A, 0x07, 0x01, 0x07, 0x0A, 0x08],
        [0x06, 0x0E, 0x03, 0x0D, 0x01, 0x0D, 0x03, 0x0E, 0x06, 0x04, 0x0E, 0x03, 0x01, 0x03, 0x0E, 0x04],
        [0x0B, 0x0C, 0x0F, 0x01, 0x0F, 0x0C, 0x0B, 0x0C, 0x0F, 0x03, 0x01, 0x03, 0x0F, 0x0C, 0x0B, 0x0C],
        [0x04, 0x02, 0x0A, 0x08, 0x07, 0x01, 0x07, 0x08, 0x0A, 0x02, 0x04, 0x0E, 0x03, 0x01, 0x03, 0x0E],
    ]
    # Multicolor $D800 color-wash for 2x2 shackled font (must have bit 3 = 1 -> $09..$0F!)
    mc2x2_wash = [0x09, 0x0F, 0x0F, 0x09, 0x0B, 0x0D, 0x0F, 0x09, 0x0A, 0x0C, 0x0E, 0x0B, 0x0D, 0x0F, 0x09, 0x0F]

    water_wash = [0x06, 0x06, 0x0E, 0x03, 0x0F, 0x03, 0x0E, 0x06, 0x06, 0x0E, 0x03, 0x0E, 0x06, 0x0B, 0x06, 0x0E]
    copper_bar2 = [0x06, 0x0E, 0x03, 0x01, 0x03, 0x0E, 0x06, 0x04, 0x06, 0x00]
    copper_bar3 = [0x05, 0x0D, 0x07, 0x01, 0x07, 0x0D, 0x05, 0x09, 0x05, 0x00]
    horizon_pal = [0x09, 0x08, 0x07, 0x01, 0x03, 0x0E, 0x06, 0x00]
    spr_cols = [0x01, 0x07, 0x07, 0x0D, 0x03, 0x0A, 0x0E, 0x04]

    # Radial color table for 3D tunnel cells (360 bytes: bright outer -> cyan/blue/purple center!)
    tunnel_cols = []
    for r in range(9):
        for c in range(40):
            dx = (c - 19.5) * 0.52
            dy = (r - 4.0) * 0.95
            d = math.sqrt(dx * dx + dy * dy)
            if d < 1.6:
                col = 0x06
            elif d < 3.0:
                col = 0x0E
            elif d < 4.6:
                col = 0x03
            elif d < 6.8:
                col = 0x0D
            elif d < 9.0:
                col = 0x07
            else:
                col = 0x01
            tunnel_cols.append(col)

    # Row start lo/hi tables for Wireframe 9-row canvas (Rows 9..17 -> TEXT_SCR + (9+r)*40 + 2)
    wf_row_lo = [((0x4000 + (9 + r) * 40 + 2) & 0xFF) for r in range(9)]
    wf_row_hi = [((0x4000 + (9 + r) * 40 + 2) >> 8) for r in range(9)]
    wf_col_lo = [((0xD800 + (9 + r) * 40 + 2) & 0xFF) for r in range(9)]
    wf_col_hi = [((0xD800 + (9 + r) * 40 + 2) >> 8) for r in range(9)]

    # 12 edges of Octahedron (vertex indices 0..5)
    edges_a = [0, 0, 0, 0, 1, 1, 1, 1, 2, 3, 4, 5]
    edges_b = [2, 3, 4, 5, 2, 3, 4, 5, 3, 4, 5, 2]
    edges_col = [0x01, 0x07, 0x01, 0x07, 0x03, 0x0D, 0x03, 0x0D, 0x0E, 0x0F, 0x01, 0x0F]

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
        fmt_bytes("mc2x2_wash_tab", mc2x2_wash, 16),
        fmt_bytes("water_wash_tab", water_wash, 16),
        fmt_bytes("copper_bar2_tab", copper_bar2, 10),
        fmt_bytes("copper_bar3_tab", copper_bar3, 10),
        fmt_bytes("horizon_pal_tab", horizon_pal, 8),
        fmt_bytes("sprite_colors_tab", spr_cols, 8),
        fmt_bytes("wf_row_lo", wf_row_lo, 9),
        fmt_bytes("wf_row_hi", wf_row_hi, 9),
        fmt_bytes("wf_col_lo", wf_col_lo, 9),
        fmt_bytes("wf_col_hi", wf_col_hi, 9),
        fmt_bytes("octa_edge_a", edges_a, 12),
        fmt_bytes("octa_edge_b", edges_b, 12),
        fmt_bytes("octa_edge_col", edges_col, 12),
    ]
    with open("build/tables.asm", "w", encoding="utf-8") as f:
        f.write("\n\n".join(parts) + "\n")

    # Separate binary/asm block at $2800 for 3D Wireframe + 3D Tunnel tables
    geo_parts = [
        "; 3D Geometry & Tunnel Lookup Tables",
        fmt_bytes("wire3d_x_tab", wire_x, 24),
        fmt_bytes("wire3d_y_tab", wire_y, 24),
        fmt_bytes("tunnel_u_tab", tunnel_u, 20),
        fmt_bytes("tunnel_v_tab", tunnel_v, 20),
        fmt_bytes("tunnel_col_tab", tunnel_cols, 20),
    ]
    with open("build/geo3d.asm", "w", encoding="utf-8") as f:
        f.write("\n\n".join(geo_parts) + "\n")

    # Part Titles & Greetings Pages (40 chars each, using geometrisch_4 = font_or=0xC0 for sci-fi headers!)
    p1_hdr = to_screencode(" PART 1/4: 3D CUBE & WATER REFLECTION   ", 0xC0)
    p1_sub = to_screencode(" SOUNDTRACK: DEADHEAD BY FELIX SCHMIDT  ", 0x00)
    p2_hdr = to_screencode(" PART 2/4: 3D WIREFRAME & 2X2 MULTIFONT ", 0xC0)
    p3_hdr = to_screencode(" PART 3/4: 3D VORTEX TUNNEL & SPRITES   ", 0xC0)
    p4_hdr = to_screencode(" PART 4/4: 3D DNA HELIX & HALL OF FAME  ", 0xC0)
    vu_tpl = to_screencode(" V1:          V2:          V3:          ", 0x00)

    greets_pages = [
        ("   GREETINGS TO OUR DEMOSCENE FRIENDS   ", "  X-FACTOR  *  OKS  *  FAIRLIGHT  *  FLT"),
        ("     RESPECT TO THE C64 LEGENDS IN      ", "   TRIAD  *  CREST  *  OXYRON  *  BOOZE "),
        ("   SHOUTOUTS ACROSS ALL 8-BIT BORDERS   ", "  CENZOR  *  PADUA  *  GENESIS PROJECT  "),
        ("     THE SUNRIDERS  *  SOLAR OVERDRIVE  ", "    MUSIC: DEADHEAD BY FELIX SCHMIDT    "),
    ]
    greets_top = []
    greets_bot = []
    for gt, gb in greets_pages:
        t_enc = to_screencode(gt, 0xC0)
        b_enc = to_screencode(gb, 0x00)
        assert len(t_enc) == 40 and len(b_enc) == 40
        greets_top.extend(t_enc)
        greets_bot.extend(b_enc)

    # 1x2 Scroller text (Part 1)
    main_segments = [
        (0xF2, "    *** THE SUNRIDERS ***   WELCOME YOU TO 'SOLAR OVERDRIVE' - OUR MULTI-PART 3D MEGADEMO FOR COMMODORE 64!     "),
        (0xF3, "PUMP UP THE VOLUME FOR 'DEADHEAD' BY FELIX SCHMIDT (1987)!     "),
        (0xF2, "PRESS SPACE OR KEYS 1-4 AT ANY TIME TO SWITCH BETWEEN ALL 4 DEMO PARTS, OR SIT BACK FOR THE AUTOMATIC SHOWCASE!     "),
        (0xF1, "PART 1: Z-SORTED 3D VECTOR-BALL CUBE + WATER REFLECTION * PART 2: REALTIME 3D WIREFRAME CRYSTAL + 2X2 MULTICOLOR FONT * "),
        (0xF2, "PART 3: 3D PERSPECTIVE VORTEX TUNNEL + FLYING SUNRIDER SPRITES * PART 4: 3D DNA DOUBLE-HELIX + SCENE GREETINGS!          "),
    ]
    main_bytes = []
    for ctrl, txt in main_segments:
        main_bytes.append(ctrl)
        main_bytes.extend(to_screencode(txt))
    main_bytes.append(0xFF)

    # Giant 2x2 Multicolor Bevel Scroller text (Parts 2, 3, 4)
    txt_2x2 = (
        "   * THE SUNRIDERS *   SOLAR OVERDRIVE 4-PART 3D DEMO!   "
        "FEATURING REALTIME 6510 3D PERSPECTIVE WIREFRAME, 3D VORTEX TUNNEL, "
        "Z-SORTED 3D CUBE & DNA HELIX, FOUR DEMOSCENE FONTS AND 'DEADHEAD' BY FELIX SCHMIDT!   "
        "KEYS: SPACE OR 1-4 = SELECT PART, T = THEME, F1 = PAUSE!   "
        "MEGA GREETS TO X-FACTOR, OKS, FAIRLIGHT, TRIAD, CREST, OXYRON & BOOZE DESIGN!      "
    )
    sc2x2_bytes = to_screencode(txt_2x2) + [0xFF]

    # Reverse 1x1 Mini-Scroller (Left-to-Right on Row 23)
    rev_fwd = (
        "    >>> THE SUNRIDERS 4-PART 3D DEMO  *  DEADHEAD BY FELIX SCHMIDT (1987)  *  "
        "SPACE / KEYS 1-4: SWITCH DEMO PART  *  T: COLOR THEME  *  F1: PAUSE    "
    )
    swap_map = str.maketrans({"<": ">", ">": "<", "(": ")", ")": "("})
    rev_bytes = to_screencode(rev_fwd[::-1].translate(swap_map)) + [0xFF]

    scroll_parts = [
        "; Auto-generated texts & scrolltexts",
        fmt_bytes("p1_hdr_txt", p1_hdr, 20),
        fmt_bytes("p1_sub_txt", p1_sub, 20),
        fmt_bytes("p2_hdr_txt", p2_hdr, 20),
        fmt_bytes("p3_hdr_txt", p3_hdr, 20),
        fmt_bytes("p4_hdr_txt", p4_hdr, 20),
        fmt_bytes("vu_template_txt", vu_tpl, 20),
        fmt_bytes("greets_top_tab", greets_top, 20),
        fmt_bytes("greets_bot_tab", greets_bot, 20),
        fmt_bytes("main_scrolltext", main_bytes, 20),
        fmt_bytes("scroll2x2_text", sc2x2_bytes, 20),
        fmt_bytes("rev_scrolltext", rev_bytes, 20),
    ]
    with open("build/scrolltexts.asm", "w", encoding="utf-8") as f:
        f.write("\n\n".join(scroll_parts) + "\n")
    print(f"[TEXTS] Built scrolltexts.asm (1x2={len(main_bytes)} B, 2x2={len(sc2x2_bytes)} B, rev={len(rev_bytes)} B)")


if __name__ == "__main__":
    extract_sid()
    build_logo()
    font3 = build_fonts()
    build_sprites(font3)
    wx, wy, tu, tv = build_3d_animations()
    build_tables_and_texts(wx, wy, tu, tv)
