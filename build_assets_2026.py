"""
Asset & 2026-Effects Table Builder for "THE SUNRIDERS: ANNO 2026" (6-Part C64 Demo)
- Logo: logo2.jpg ("THE SUNRIDERS" solar-flare emblem)
- Music: Suggest.sid by Felix Schmidt (1987)
- Fonts (from Part 3): shackled_xy_multi (2x2 multicolor bevel), geometrisch_4, scrap_writer_iii_16
- 6 Parts inspired by the top 2026 C64 demos (X'2026 & 2026 scene):
  1. 2D Multi-Sine Color Plasma + 3D Cube ("50 Plasmas for Free")
  2. Real-Time 8.8 Fixed-Point Rotozoomer ("Colors" by Lethargy)
  3. 3D Perspective Checkerboard Floor + SUNRIDER Sky ("Next Round" by Performers)
  4. 3D Lambert-Shaded Solid Twister + 3D DNA Helix ("Dane50" / "Meet Crest")
  5. 3D Perspective Vector Lab + Live SID Hex Telemetry ("The Lab" by Elysium)
  6. 3D Perspective Vortex Hyperspace + 2026 Scene Greetings ("Offline" / X'2026 Finale)
"""
import math
import os
import struct
import numpy as np
from PIL import Image, ImageEnhance

os.makedirs("build_2026", exist_ok=True)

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
    with open("Suggest.sid", "rb") as f:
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
    with open("build_2026/sid_suggest.bin", "wb") as f:
        f.write(payload)
    print(f"[SID] Extracted Suggest.sid: {len(payload)} bytes (${actual_load:04X}..${actual_load+len(payload):04X})")


def build_logo2():
    im = Image.open("logo2.jpg").convert("RGB")
    arr = np.array(im, dtype=np.float32)

    # Subtract ambient dark slate background and apply gamma curve so soft outer halo stays crisp black
    bg = np.median(arr[:120, :120].reshape(-1, 3), axis=0)
    sub = np.clip(arr - bg * 1.35, 0.0, 255.0)
    sub = ((sub / 255.0) ** 1.55) * 255.0

    # Find tight bounding box of the actual "THE / SUNRIDERS" letters + side wings (threshold > 85)
    lum = sub.max(axis=2)
    ys, xs = np.where(lum > 85.0)
    pad_x, pad_y = 20, 12
    x0 = max(0, int(xs.min()) - pad_x)
    x1 = min(arr.shape[1], int(xs.max()) + pad_x)
    y0 = max(0, int(ys.min()) - pad_y)
    y1 = min(arr.shape[0], int(ys.max()) + pad_y)

    cropped = sub[y0:y1, x0:x1]
    cropped = np.clip(cropped * (255.0 / max(1.0, np.percentile(cropped, 99.3))), 0.0, 255.0).astype(np.uint8)
    im_crop = Image.fromarray(cropped, mode="RGB")
    im_crop = ImageEnhance.Color(im_crop).enhance(1.35)
    im_crop = ImageEnhance.Contrast(im_crop).enhance(1.22)

    cw, ch = im_crop.size
    target_h = 54
    disp_w = min(304, round(target_h * cw / ch * 1.38))  # bold full-header width
    target_w = max(120, min(152, disp_w // 2))
    im_resized = im_crop.resize((target_w, target_h), Image.Resampling.LANCZOS)

    canvas = Image.new("RGB", (160, 56), (0, 0, 0))
    canvas.paste(im_resized, ((160 - target_w) // 2, (56 - target_h) // 2))

    img = np.array(canvas, dtype=np.float32)
    img[img.max(axis=2) < 34.0] = 0.0

    # Restrict palette to warm solar/metallic C64 colors so orange/gold never maps to olive green!
    # Allowed foreground colors: 1(White), 2(Red), 7(Yellow), 8(Orange), 9(Brown), 10(LightRed), 11(DkGrey), 12(Grey), 15(LtGrey)
    warm_indices = [1, 2, 7, 8, 9, 10, 11, 12, 15]
    combos = []
    for i in range(len(warm_indices)):
        for j in range(i + 1, len(warm_indices)):
            for k in range(j + 1, len(warm_indices)):
                combos.append((0, warm_indices[i], warm_indices[j], warm_indices[k]))
    combos = np.array(combos, dtype=np.int32)
    weights = np.array([0.32, 0.52, 0.16], dtype=np.float32)

    bitmap = bytearray(40 * 7 * 8)
    screen = bytearray(40 * 7)
    color = bytearray(40 * 7)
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
            color[cell_idx] = int(pal4[3])
            for y in range(8):
                b = 0
                for x in range(4):
                    code = int(pix_assign[y, x])
                    b = (b << 2) | code
                    preview_mc[row * 8 + y, col * 4 + x] = C64_PALETTE[pal4[code]].astype(np.uint8)
                bitmap[cell_idx * 8 + y] = b

    with open("build_2026/logo_bitmap.bin", "wb") as f:
        f.write(bitmap)
    with open("build_2026/logo_screen.bin", "wb") as f:
        f.write(screen)
    with open("build_2026/logo_color.bin", "wb") as f:
        f.write(color)

    Image.fromarray(preview_mc, mode="RGB").resize((640, 112), Image.Resampling.NEAREST).save(
        "build_2026/logo2_preview.png"
    )
    print(f"[LOGO2] Converted logo2.jpg (crop {cw}x{ch} -> {target_w}x{target_h} mc) with warm solar C64 palette")


def build_fonts_and_sprites():
    # Exact fonts from Part 3:
    # - Font 1 ($4800): scrap_writer_iii_16 ($00..$3F) + VU/Stars ($60..$6F) + 2x2 Quadrants ($70..$7F)
    #                   + 32-step Bayer dither ramp ($80..$9F) + Roto/Checker tiles ($A0..$AF) + geometrisch_4 ($C0..$FF)
    # - Font 3 ($7000): shackled_xy_multi (2x2 16x16 multicolor chiselled bevel font)
    with open("assets/fonts/scrap_writer_iii_16.64c", "rb") as f:
        scrap = bytearray(f.read()[2:])
    with open("assets/fonts/geometrisch_4.64c", "rb") as f:
        geom = bytearray(f.read()[2:])

    font1 = bytearray(2048)
    font1[0 : 64 * 8] = scrap[0 : 64 * 8]
    font1[0xC0 * 8 : 0x100 * 8] = geom[0 : 64 * 8]

    # Vertical & horizontal VU / Lab bar glyphs ($60..$68: 0..8 vertical fill for Lab Spectrum!)
    for lvl in range(9):
        rows = []
        for y in range(8):
            filled = (7 - y) < lvl
            rows.append(0x7E if filled else 0x00)
        font1[(0x60 + lvl) * 8 : (0x61 + lvl) * 8] = bytes(rows)

    # Starfield ($69..$6C)
    stars = [
        [0x00, 0x00, 0x00, 0x10, 0x00, 0x00, 0x00, 0x00],
        [0x00, 0x00, 0x10, 0x38, 0x10, 0x00, 0x00, 0x00],
        [0x00, 0x10, 0x10, 0x7C, 0x10, 0x10, 0x00, 0x00],
        [0x00, 0x00, 0x18, 0x18, 0x00, 0x00, 0x00, 0x00],
    ]
    for i, g in enumerate(stars):
        font1[(0x69 + i) * 8 : (0x6A + i) * 8] = bytes(g)

    # 16 Quadrant 2x2 subpixel blocks ($70..$7F) for 3D Vector Lab
    for q in range(16):
        top_b = (0xE0 if (q & 1) else 0x00) | (0x0E if (q & 2) else 0x00)
        bot_b = (0xE0 if (q & 4) else 0x00) | (0x0E if (q & 8) else 0x00)
        font1[(0x70 + q) * 8 : (0x71 + q) * 8] = bytes([top_b, top_b, top_b, 0x00, bot_b, bot_b, bot_b, 0x00])

    # 32-step periodic Bayer dither ramp ($80..$9F) for 2D Plasma, 3D Twister & 3D Vortex Tunnel
    bayer4 = [
        [ 0,  8,  2, 10],
        [12,  4, 14,  6],
        [ 3, 11,  1,  9],
        [15,  7, 13,  5],
    ]
    for step in range(32):
        val = 16.0 * (0.5 - 0.5 * math.cos(2.0 * math.pi * step / 32.0))
        rows = []
        for y in range(8):
            b = 0
            for x in range(8):
                if val > bayer4[y & 3][x & 3] + 0.5:
                    b |= (0x80 >> x)
            rows.append(b)
        font1[(0x80 + step) * 8 : (0x81 + step) * 8] = bytes(rows)

    # 16 Linear Shading Chars ($A0..$AF, monotonic 0..16 density!) for 3D Twister & 3D Floor + Rotozoomer
    for lvl in range(16):
        val = lvl * (16.0 / 15.0)
        rows = []
        for y in range(8):
            b = 0
            for x in range(8):
                if val > bayer4[y & 3][x & 3] + 0.3:
                    b |= (0x80 >> x)
            rows.append(b)
        font1[(0xA0 + lvl) * 8 : (0xA1 + lvl) * 8] = bytes(rows)

    with open("build_2026/font_1x1.bin", "wb") as f:
        f.write(font1)

    # Font 3 ($7000): shackled_xy_multi (2x2 multicolor bevel font from Part 3!)
    with open("assets/fonts/shackled_xy_multi.64c", "rb") as f:
        font3 = bytearray(f.read()[2:])

    def set_2x2(ch, tl, tr, bl, br):
        font3[ch*8:(ch+1)*8] = bytes(tl)
        font3[(ch+64)*8:(ch+65)*8] = bytes(tr)
        font3[(ch+128)*8:(ch+129)*8] = bytes(bl)
        font3[(ch+192)*8:(ch+193)*8] = bytes(br)

    set_2x2(45, [0,0,0,0,0,0,0x2A,0x3F], [0,0,0,0,0,0,0xAA,0xFC], [0x3F,0x15,0,0,0,0,0,0], [0xFC,0x54,0,0,0,0,0,0])
    set_2x2(58, [0,0,0x02,0x03,0x01,0,0,0], [0,0,0x80,0xC0,0x40,0,0,0], [0,0,0x02,0x03,0x01,0,0,0], [0,0,0x80,0xC0,0x40,0,0,0])
    set_2x2(33, [0,0x02,0x03,0x03,0x03,0x03,0x03,0x03], [0,0xAA,0xFD,0xFD,0xFD,0xFD,0xFD,0xFD], [0x03,0x03,0x01,0,0x02,0x03,0x01,0], [0xFD,0xFD,0x55,0,0xAA,0xFD,0x55,0])
    set_2x2(42, [0,0,0,0x02,0x0B,0x2F,0xBF,0xFF], [0,0,0,0x80,0xD0,0xF4,0xFD,0xFE], [0x3F,0x0F,0x03,0x01,0,0,0,0], [0xF4,0xD0,0x40,0x00,0,0,0,0])

    with open("build_2026/font_2x2_shackled.bin", "wb") as f:
        f.write(font3)

    # Reuse the 32 multicolor sprites (8 3D balls, 8 gyro-stars, 8 SUNRIDER letters, 8 3D torus rings)
    data = bytearray(32 * 64)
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
                    code = 3 if hdist < rad * 0.38 else (1 if dist > rad * 0.76 else 2)
                else:
                    code = 0
                row_bits = (row_bits << 2) | code
            data[off + y * 3 : off + y * 3 + 3] = bytes([(row_bits >> 16) & 0xFF, (row_bits >> 8) & 0xFF, row_bits & 0xFF])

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
                code = 3 if r <= 1.5 else ((2 if r < star_r * 0.72 else 1) if r <= star_r else 0)
                row_bits = (row_bits << 2) | code
            data[off + y * 3 : off + y * 3 + 3] = bytes([(row_bits >> 16) & 0xFF, (row_bits >> 8) & 0xFF, row_bits & 0xFF])

    remap = {0: 0, 1: 1, 2: 3, 3: 2}
    for idx, letter in enumerate("SUNRIDER"):
        ch = ord(letter) - 64
        off = (16 + idx) * 64
        for y16 in range(16):
            sy = y16 + 2
            bL = font3[(ch + (128 if y16 >= 8 else 0)) * 8 + (y16 & 7)]
            bR = font3[(ch + (192 if y16 >= 8 else 64)) * 8 + (y16 & 7)]
            codes12 = [0, 0] + [remap[(bL >> (6 - 2*k)) & 3] for k in range(4)] + [remap[(bR >> (6 - 2*k)) & 3] for k in range(4)] + [0, 0]
            row_bits = 0
            for c in codes12:
                row_bits = (row_bits << 2) | c
            data[off + sy * 3 : off + sy * 3 + 3] = bytes([(row_bits >> 16) & 0xFF, (row_bits >> 8) & 0xFF, row_bits & 0xFF])

    for fr in range(8):
        off = (24 + fr) * 64
        tilt = 0.35 + 0.65 * abs(math.cos(fr * math.pi / 8.0))
        for y in range(21):
            row_bits = 0
            dy = (y - 10.0) * 0.54
            for x in range(12):
                dx = (x - 5.5) / max(0.28, tilt)
                r = math.sqrt(dx * dx + dy * dy)
                code = (3 if (dx + dy < -1.5) else (2 if 3.6 <= r <= 5.0 else 1)) if (3.2 <= r <= 5.4) else 0
                row_bits = (row_bits << 2) | code
            data[off + y * 3 : off + y * 3 + 3] = bytes([(row_bits >> 16) & 0xFF, (row_bits >> 8) & 0xFF, row_bits & 0xFF])

    with open("build_2026/sprites.bin", "wb") as f:
        f.write(data)
    print("[FONTS & SPRITES] Built Part-3 font suite + linear shading chars ($A0-$AF) + 32 sprites")


def rot3d(x, y, z, ax, ay, az):
    cy, sy = math.cos(ax), math.sin(ax)
    y, z = y * cy - z * sy, y * sy + z * cy
    cx, sx = math.cos(ay), math.sin(ay)
    x, z = x * cx + z * sx, -x * sx + z * cx
    cz, sz = math.cos(az), math.sin(az)
    x, y = x * cz - y * sz, x * sz + y * cz
    return x, y, z


def pack_zsorted_3d_sprites(frames_pts, center_x=172.0, center_y=154.0, scale_x=82.0, scale_y=32.0, fov_d=3.5):
    x_lo, y_arr, pm_arr = bytearray(512), bytearray(512), bytearray(512)
    for fr in range(64):
        proj = []
        for idx, (vx, vy, vz) in enumerate(frames_pts[fr]):
            persp = fov_d / (fov_d + vz)
            sx = max(28, min(318, round(center_x + vx * scale_x * persp)))
            sy = max(120, min(182, round(center_y + vy * scale_y * persp)))
            proj.append((vz, sx, sy))
        proj.sort(key=lambda item: item[0])
        z_vals = [p[0] for p in proj]
        span = max(0.001, max(z_vals) - min(z_vals))
        for s, (vz, sx, sy) in enumerate(proj):
            norm_near = 1.0 - (vz - z_vals[0]) / span
            spr_frame = 0x60 + max(0, min(7, round(norm_near * 7.0)))
            off = fr * 8 + s
            x_lo[off] = sx & 0xFF
            y_arr[off] = sy & 0xFF
            pm_arr[off] = (0x80 if sx >= 256 else 0x00) | spr_frame
    return bytes(x_lo + y_arr + pm_arr)


def build_2026_fx_data():
    # 1) 3D Cube & 3D DNA Helix (centered over the 9-row viewport Y=120..182 so they never overlap the 2x2 scroller!)
    cube_verts = [(-1,-1,-1),(1,-1,-1),(1,1,-1),(-1,1,-1),(-1,-1,1),(1,-1,1),(1,1,1),(-1,1,1)]
    cube_frames = [[rot3d(vx*0.85, vy*0.85, vz*0.85, 2*math.pi*fr/64, 4*math.pi*fr/64, 2*math.pi*fr/64) for vx,vy,vz in cube_verts] for fr in range(64)]
    with open("build_2026/cube3d.bin", "wb") as f:
        f.write(pack_zsorted_3d_sprites(cube_frames))

    helix_frames = []
    for fr in range(64):
        t = 2.0 * math.pi * fr / 64.0
        pts = []
        for s in range(8):
            k = s % 4
            ang = t * 2.0 + k * (math.pi / 2.2) + (0.0 if s < 4 else math.pi)
            pts.append(rot3d((k - 1.5) * 0.72, 0.85 * math.sin(ang), 0.85 * math.cos(ang), 0.4 * math.sin(t), t, 0.25 * math.cos(t)))
        helix_frames.append(pts)
    with open("build_2026/helix3d.bin", "wb") as f:
        f.write(pack_zsorted_3d_sprites(helix_frames))

    # 2) 3D Lambert-Shaded Solid Twister Table (64 angles x 16 cols = 1024 B chars + 1024 B colors = 2048 B -> build_2026/twister3d.bin)
    # 4-sided 3D column of radius R=6.8 cols centered at x=7.5 inside a 16-col strip (screen cols 12..27)
    twister_chr = bytearray(64 * 16)
    twister_col = bytearray(64 * 16)
    face_cols = [0x07, 0x0A, 0x03, 0x0E]  # Gold, LightRed/Copper, Cyan, LightBlue
    for a_idx in range(64):
        ang = (2.0 * math.pi * a_idx / 64.0)
        # 4 corners at ang + k*pi/2
        xs = [7.5 + 6.8 * math.cos(ang + k * math.pi / 2.0) for k in range(4)]
        zs = [math.sin(ang + k * math.pi / 2.0) for k in range(4)]
        line_c = [0x20] * 16
        line_k = [0x00] * 16
        # Rasterize visible front-facing segments where xs[k+1] < xs[k] or vice versa:
        # With x=cos, z=sin: going k -> k+1 increases angle; front-facing to viewer (+z) has xs[(k+1)%4] < xs[k]?
        # Check at ang=0: k=0 (x=+6.8,z=0) -> k=1 (x=0,z=+1) -> k=2 (x=-6.8,z=0)! Yes: x decreases right-to-left when z > 0!
        for k in range(4):
            x_r = xs[k]
            x_l = xs[(k + 1) % 4]
            if x_r > x_l + 0.25:
                # Visible face! Face normal angle = ang + k*pi/2 + pi/4
                n_ang = ang + k * math.pi / 2.0 + math.pi / 4.0
                # Light slightly from left-front (-0.35, +0.94)
                nz = math.sin(n_ang) * 0.92 - math.cos(n_ang) * 0.38
                shade = max(2, min(15, round(2.0 + 13.0 * max(0.0, nz))))
                ch_val = 0xA0 + shade
                c_start = max(0, int(math.ceil(x_l)))
                c_end = min(15, int(math.floor(x_r)))
                for c in range(c_start, c_end + 1):
                    # Bright white specular edge on corner!
                    if c == c_start and shade >= 10:
                        line_c[c] = 0xAF
                        line_k[c] = 0x01
                    else:
                        line_c[c] = ch_val
                        line_k[c] = face_cols[k]
        twister_chr[a_idx * 16 : (a_idx + 1) * 16] = bytes(line_c)
        twister_col[a_idx * 16 : (a_idx + 1) * 16] = bytes(line_k)

    with open("build_2026/twister3d.bin", "wb") as f:
        f.write(twister_chr + twister_col)

    # 3) Rotozoomer 64-frame stepping parameters (8 bytes/frame in 8.8 fixed-point: u0_l,u0_h, v0_l,v0_h, dux_l,dux_h, dvx_l,dvx_h)
    roto_u0_lo, roto_u0_hi, roto_v0_lo, roto_v0_hi = [], [], [], []
    roto_dux_lo, roto_dux_hi, roto_dvx_lo, roto_dvx_hi = [], [], [], []
    roto_duy_lo, roto_duy_hi, roto_dvy_lo, roto_dvy_hi = [], [], [], []
    for fr in range(64):
        th = 2.0 * math.pi * fr / 64.0
        scale = 190.0 + 95.0 * math.sin(2.0 * math.pi * fr / 64.0 * 2.0)  # crisp 5x3 to 9x5 tile zoom!
        dux = int(round(math.cos(th) * scale)) & 0xFFFF
        dvx = int(round(math.sin(th) * scale)) & 0xFFFF
        duy = int(round(-math.sin(th) * scale * 1.75)) & 0xFFFF
        dvy = int(round(math.cos(th) * scale * 1.75)) & 0xFFFF
        # Center rotation around middle of 32x9 viewport (col=16, row=4.5)
        cx_u = (128 * 256 - 16 * (dux if dux < 32768 else dux - 65536) - 4 * (duy if duy < 32768 else duy - 65536)) & 0xFFFF
        cx_v = (128 * 256 - 16 * (dvx if dvx < 32768 else dvx - 65536) - 4 * (dvy if dvy < 32768 else dvy - 65536)) & 0xFFFF

        roto_u0_lo.append(cx_u & 0xFF); roto_u0_hi.append((cx_u >> 8) & 0xFF)
        roto_v0_lo.append(cx_v & 0xFF); roto_v0_hi.append((cx_v >> 8) & 0xFF)
        roto_dux_lo.append(dux & 0xFF); roto_dux_hi.append((dux >> 8) & 0xFF)
        roto_dvx_lo.append(dvx & 0xFF); roto_dvx_hi.append((dvx >> 8) & 0xFF)
        roto_duy_lo.append(duy & 0xFF); roto_duy_hi.append((duy >> 8) & 0xFF)
        roto_dvy_lo.append(dvy & 0xFF); roto_dvy_hi.append((dvy >> 8) & 0xFF)

    # 4) 3D Perspective Checkerboard Floor Lookup (6 rows: Rows 12..17 x 40 cols = 240 bytes)
    floor_u = []
    floor_shade = []
    floor_row_z = []
    for r in range(6):
        # y distance below horizon (r=0 near horizon, r=5 closest foreground)
        z_dist = 6.0 / (r + 1.15)  # larger near horizon, smaller in foreground
        floor_row_z.append(int(round(z_dist * 8.0)) & 0xFF)
        shade_char = 0xA3 + r * 2  # dimmer near horizon ($A3), solid bright in foreground ($AD)
        floor_shade.append(shade_char)
        for c in range(40):
            # Perspective lateral coordinate (c - 19.5) * z_dist
            u_val = int(round((c - 19.5) * z_dist * 3.2)) & 0xFF
            floor_u.append(u_val)

    # 5) 3D Wireframe Crystal (centered in Cols 8..31 = 48 subpixels wide x 18 subpixels tall for Elysium "The Lab" Part 5!)
    octa_verts = [(0,-1.25,0),(0,1.25,0),(-1.15,0,-1.15),(1.15,0,-1.15),(1.15,0,1.15),(-1.15,0,1.15)]
    wire_x, wire_y = [], []
    for fr in range(64):
        t = 2.0 * math.pi * fr / 64.0
        for vx, vy, vz in octa_verts:
            rx, ry, rz = rot3d(vx, vy, vz, t + 0.35, t * 2.0, t)
            persp = 3.4 / (3.4 + rz)
            wire_x.append(max(1, min(46, round(23.5 + rx * 11.2 * persp))))
            wire_y.append(max(0, min(17, round(8.5 + ry * 6.8 * persp))))

    # 6) 3D Vortex Tunnel (40 cols x 9 rows = 360 B)
    tunnel_u, tunnel_v, tunnel_cols = [], [], []
    for r in range(9):
        for c in range(40):
            dx, dy = (c - 19.5) * 0.52, (r - 4.0) * 0.95
            dist = math.sqrt(dx * dx + dy * dy)
            tunnel_u.append(int(((math.atan2(dy, dx) / (2.0 * math.pi)) % 1.0) * 32.0) & 31)
            tunnel_v.append(int(26.0 / max(0.65, dist)) & 31)
            tunnel_cols.append(0x06 if dist < 1.6 else 0x0E if dist < 3.0 else 0x03 if dist < 4.6 else 0x0D if dist < 6.8 else 0x07 if dist < 9.0 else 0x01)

    return {
        "roto": (roto_u0_lo, roto_u0_hi, roto_v0_lo, roto_v0_hi, roto_dux_lo, roto_dux_hi, roto_dvx_lo, roto_dvx_hi, roto_duy_lo, roto_duy_hi, roto_dvy_lo, roto_dvy_hi),
        "floor": (floor_u, floor_shade, floor_row_z),
        "wire": (wire_x, wire_y),
        "tunnel": (tunnel_u, tunnel_v, tunnel_cols),
    }


def to_screencode(s, font_or=0x00):
    out = []
    for ch in s.upper():
        o = ord(ch)
        code = (o - 64) if (64 <= o <= 90) else (o if (32 <= o <= 63) else 32)
        out.append(code | font_or)
    return out


def fmt_bytes(label, arr, per_line=16):
    lines = [f"{label}:"]
    for i in range(0, len(arr), per_line):
        lines.append("    !byte " + ", ".join(f"${b:02X}" for b in arr[i : i + per_line]))
    return "\n".join(lines)


def build_asm_tables(fx):
    sin256 = [round(15.5 + 15.5 * math.sin(2 * math.pi * i / 256.0)) for i in range(256)]
    sin_twist = [round(31.5 + 24.0 * math.sin(2 * math.pi * i / 128.0)) for i in range(256)]
    sin_spr_y = [round(138.0 + 18.0 * math.sin(2 * math.pi * i / 128.0)) for i in range(256)]
    sin_c2 = [round(11.0 + 11.0 * math.sin(2 * math.pi * i / 128.0 + 1.2)) for i in range(256)]

    plasma_pal = [
        0x06, 0x06, 0x04, 0x0E, 0x03, 0x0D, 0x07, 0x01,
        0x01, 0x07, 0x0A, 0x08, 0x02, 0x09, 0x04, 0x06,
        0x06, 0x0E, 0x03, 0x01, 0x07, 0x0A, 0x08, 0x02,
        0x04, 0x0E, 0x03, 0x0D, 0x07, 0x01, 0x03, 0x0E,
    ]
    mc2x2_wash = [0x09, 0x0F, 0x0F, 0x09, 0x0B, 0x0D, 0x0F, 0x09, 0x0A, 0x0C, 0x0E, 0x0B, 0x0D, 0x0F, 0x09, 0x0F]
    text_themes = [
        0x09, 0x08, 0x0A, 0x07, 0x01, 0x07, 0x0A, 0x08, 0x09, 0x08, 0x0A, 0x07, 0x01, 0x07, 0x0A, 0x08,
        0x06, 0x0E, 0x03, 0x0D, 0x01, 0x0D, 0x03, 0x0E, 0x06, 0x04, 0x0E, 0x03, 0x01, 0x03, 0x0E, 0x04,
        0x0B, 0x0C, 0x0F, 0x01, 0x0F, 0x0C, 0x0B, 0x0C, 0x0F, 0x03, 0x01, 0x03, 0x0F, 0x0C, 0x0B, 0x0C,
        0x04, 0x02, 0x0A, 0x08, 0x07, 0x01, 0x07, 0x08, 0x0A, 0x02, 0x04, 0x0E, 0x03, 0x01, 0x03, 0x0E,
    ]
    horizon_pal = [0x09, 0x08, 0x07, 0x01, 0x03, 0x0E, 0x06, 0x00]
    spr_cols = [0x01, 0x07, 0x07, 0x0D, 0x03, 0x0A, 0x0E, 0x04]

    # Wireframe 9-row canvas starts at col 8 (centered 24 cols = 48 subpixels!)
    wf_row_lo = [((0x4000 + (9 + r) * 40 + 8) & 0xFF) for r in range(9)]
    wf_row_hi = [((0x4000 + (9 + r) * 40 + 8) >> 8) for r in range(9)]
    wf_col_lo = [((0xD800 + (9 + r) * 40 + 8) & 0xFF) for r in range(9)]
    wf_col_hi = [((0xD800 + (9 + r) * 40 + 8) >> 8) for r in range(9)]

    # Rotozoomer texture 8x8 tile: crisp bevelled frame ($A6 edge -> $AF bright interior)
    roto_tex = []
    for ty in range(8):
        for tx in range(8):
            d_edge = min(tx, 7 - tx, ty, 7 - ty)
            roto_tex.append(0xA2 if d_edge == 0 else (0xAA if d_edge == 1 else 0xAF))

    hex_chars = to_screencode("0123456789ABCDEF", 0xC0)

    parts = [
        "; Auto-generated 2026 Demo Tables",
        fmt_bytes("sin_plasma", sin256),
        fmt_bytes("sin_twist", sin_twist),
        fmt_bytes("sin_spr_y", sin_spr_y),
        fmt_bytes("sin_copper_2", sin_c2),
        fmt_bytes("plasma_pal_tab", plasma_pal, 16),
        fmt_bytes("mc2x2_wash_tab", mc2x2_wash, 16),
        fmt_bytes("text_themes", text_themes, 16),
        fmt_bytes("horizon_pal_tab", horizon_pal, 8),
        fmt_bytes("sprite_colors_tab", spr_cols, 8),
        fmt_bytes("wf_row_lo", wf_row_lo, 9),
        fmt_bytes("wf_row_hi", wf_row_hi, 9),
        fmt_bytes("wf_col_lo", wf_col_lo, 9),
        fmt_bytes("wf_col_hi", wf_col_hi, 9),
        fmt_bytes("octa_edge_a", [0,0,0,0,1,1,1,1,2,3,4,5], 12),
        fmt_bytes("octa_edge_b", [2,3,4,5,2,3,4,5,3,4,5,2], 12),
        fmt_bytes("octa_edge_col", [0x01,0x07,0x01,0x07,0x03,0x0D,0x03,0x0D,0x0E,0x0F,0x01,0x0F], 12),
        fmt_bytes("roto_tex_tab", roto_tex, 8),
        fmt_bytes("hex_glyphs", hex_chars, 16),
    ]
    with open("build_2026/tables.asm", "w", encoding="utf-8") as f:
        f.write("\n\n".join(parts) + "\n")

    ru0l, ru0h, rv0l, rv0h, rduxl, rduxh, rdvxl, rdvxh, rduyl, rduyh, rdvyl, rdvyh = fx["roto"]
    floor_u, floor_shade, floor_row_z = fx["floor"]
    wire_x, wire_y = fx["wire"]
    tunnel_u, tunnel_v, tunnel_cols = fx["tunnel"]

    geo_parts = [
        "; 2026 FX Lookup Tables ($2400..$31FF)",
        fmt_bytes("roto_u0_lo", ru0l), fmt_bytes("roto_u0_hi", ru0h),
        fmt_bytes("roto_v0_lo", rv0l), fmt_bytes("roto_v0_hi", rv0h),
        fmt_bytes("roto_dux_lo", rduxl), fmt_bytes("roto_dux_hi", rduxh),
        fmt_bytes("roto_dvx_lo", rdvxl), fmt_bytes("roto_dvx_hi", rdvxh),
        fmt_bytes("roto_duy_lo", rduyl), fmt_bytes("roto_duy_hi", rduyh),
        fmt_bytes("roto_dvy_lo", rdvyl), fmt_bytes("roto_dvy_hi", rdvyh),
        fmt_bytes("floor_u_tab", floor_u, 20),
        fmt_bytes("floor_shade_tab", floor_shade, 6),
        fmt_bytes("floor_row_z_tab", floor_row_z, 6),
        fmt_bytes("wire3d_x_tab", wire_x, 24),
        fmt_bytes("wire3d_y_tab", wire_y, 24),
        fmt_bytes("tunnel_u_tab", tunnel_u, 20),
        fmt_bytes("tunnel_v_tab", tunnel_v, 20),
        fmt_bytes("tunnel_col_tab", tunnel_cols, 20),
    ]
    with open("build_2026/geo2026.asm", "w", encoding="utf-8") as f:
        f.write("\n\n".join(geo_parts) + "\n")

    hdrs = [
        to_screencode(" PART 1/6: 2D COLOR PLASMA & 3D CUBE    ", 0xC0),
        to_screencode(" PART 2/6: REALTIME AFFINE ROTOZOOMER   ", 0xC0),
        to_screencode(" PART 3/6: 3D PERSPECTIVE CHECKER FLOOR ", 0xC0),
        to_screencode(" PART 4/6: 3D SOLID TWISTER & DNA HELIX ", 0xC0),
        to_screencode(" PART 5/6: THE LAB 3D VECTOR & SID TELEM", 0xC0),
        to_screencode(" PART 6/6: 3D VORTEX & 2026 HALL OF FAME", 0xC0),
    ]
    lab_left1 = to_screencode("SIDLAB", 0xC0)
    lab_right1 = to_screencode("HEXREG", 0xC0)

    greets_pages = [
        ("    SALUTE TO THE 2026 C64 CHAMPIONS    ", "   ELYSIUM  *  PERFORMERS  *  LETHARGY  "),
        ("     RESPECT TO THE ETERNAL MASTERS     ", "  BOOZE DESIGN  *  CREST  *  FAIRLIGHT  "),
        ("     PLASMA & VECTOR BROTHERHOOD IN     ", "  CENSOR  *  OXYRON  *  RESOURCE  *  OKS"),
        ("     THE SUNRIDERS  *  ANNO 2026 DEMO   ", "   SOUNDTRACK: SUGGEST BY F. SCHMIDT    "),
    ]
    g_top, g_bot = [], []
    for gt, gb in greets_pages:
        g_top.extend(to_screencode(gt, 0xC0))
        g_bot.extend(to_screencode(gb, 0x00))

    txt_2x2 = (
        "   * THE SUNRIDERS *   ANNO 2026 - SIX-PART SHOWCASE INSPIRED BY THE BEST C64 DEMOS OF 2026!   "
        "PART 1: 50 FPS COLOR PLASMA & 3D CUBE * PART 2: AFFINE ROTOZOOMER * PART 3: 3D PERSPECTIVE CHECKERBOARD FLOOR * "
        "PART 4: LAMBERT-SHADED 3D SOLID TWISTER & DNA HELIX * PART 5: THE LAB 3D CRYSTAL & LIVE SID HEX TELEMETRY * "
        "PART 6: 3D VORTEX HYPERSPACE & 2026 GREETINGS!   MUSIC: 'SUGGEST' BY FELIX SCHMIDT!   "
        "KEYS: 1-6 OR SPACE = SELECT PART, T = THEME, F1 = PAUSE!      "
    )
    sc2x2_bytes = to_screencode(txt_2x2) + [0xFF]

    rev_fwd = (
        "    >>> THE SUNRIDERS ANNO 2026 (6 PARTS)  *  MUSIC: SUGGEST BY FELIX SCHMIDT  *  "
        "TRIBUTE TO ELYSIUM, PERFORMERS, LETHARGY, BOOZE DESIGN, CREST, CENSOR & FAIRLIGHT  *  "
        "KEYS 1-6 / SPACE: SWITCH PART    "
    )
    swap_map = str.maketrans({"<": ">", ">": "<", "(": ")", ")": "("})
    rev_bytes = to_screencode(rev_fwd[::-1].translate(swap_map)) + [0xFF]

    txt_parts = [
        "; Auto-generated 6-part headers & scrolltexts",
        fmt_bytes("part_headers_tab", [b for h in hdrs for b in h], 20),
        fmt_bytes("lab_left_lbl", lab_left1, 6),
        fmt_bytes("lab_right_lbl", lab_right1, 6),
        fmt_bytes("greets_top_tab", g_top, 20),
        fmt_bytes("greets_bot_tab", g_bot, 20),
        fmt_bytes("scroll2x2_text", sc2x2_bytes, 20),
        fmt_bytes("rev_scrolltext", rev_bytes, 20),
    ]
    with open("build_2026/scrolltexts.asm", "w", encoding="utf-8") as f:
        f.write("\n\n".join(txt_parts) + "\n")
    print(f"[TABLES] Built build_2026 tables & texts (2x2={len(sc2x2_bytes)} B, rev={len(rev_bytes)} B)")


if __name__ == "__main__":
    extract_sid()
    build_logo2()
    build_fonts_and_sprites()
    fx = build_2026_fx_data()
    build_asm_tables(fx)
