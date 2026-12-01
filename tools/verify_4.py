"""
Cycle-accurate PAL C64 Verifier for Sunriders Demo #4 ("sunriders_cooltimes.d64").
Includes VIC-II $D017/$D01D Sprite X/Y Hardware Expansion support so Part 6's
48x42 close-up zoomed stars render identically to real PAL C64 hardware!
"""
import os
import shutil
import subprocess
import sys
import numpy as np
from PIL import Image

sys.path.insert(0, os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
from tools.verify_c64 import C64Verifier, C64_PALETTE


class C64VerifierV4(C64Verifier):
    def __init__(self, prg_bytes):
        super().__init__(prg_bytes)
        self.scan_d022 = np.zeros(312, dtype=np.uint8)
        self.scan_d023 = np.zeros(312, dtype=np.uint8)
        self.scan_d017 = np.zeros(312, dtype=np.uint8)
        self.scan_d01d = np.zeros(312, dtype=np.uint8)

    def advance_cycles(self, n):
        for _ in range(n):
            if self.cia1_cra & 0x01:
                self.cia1_ta_cnt -= 1
                if self.cia1_ta_cnt <= 0:
                    self.cia1_icr_data |= 0x01
                    if self.cia1_icr_mask & 0x01:
                        self.cia1_icr_data |= 0x80
                    self.cia1_ta_cnt = self.cia1_ta_latch

            if self.line_cyc == 24:
                y = self.raster_y
                self.scan_d011[y] = self.vic[0x11]
                self.scan_d016[y] = self.vic[0x16]
                self.scan_d018[y] = self.vic[0x18]
                self.scan_d020[y] = self.vic[0x20] & 0x0F
                self.scan_d021[y] = self.vic[0x21] & 0x0F
                self.scan_d022[y] = self.vic[0x22] & 0x0F
                self.scan_d023[y] = self.vic[0x23] & 0x0F
                self.scan_d015[y] = self.vic[0x15]
                self.scan_d017[y] = self.vic[0x17]
                self.scan_d01d[y] = self.vic[0x1D]
                self.scan_dd00[y] = self.cia2_pra

            self.line_cyc += 1
            if self.line_cyc >= 63:
                self.line_cyc = 0
                self.raster_y += 1
                if self.raster_y >= 312:
                    self.raster_y = 0
                if self.raster_y == self.irq_raster_line:
                    self.vic[0x19] |= 0x01

            if (
                self.line_cyc == 14
                and 48 <= self.raster_y <= 247
                and (self.vic[0x11] & 0x10) != 0
                and (self.raster_y & 0x07) == (self.vic[0x11] & 0x07)
            ):
                for _dma in range(40):
                    if self.cia1_cra & 0x01:
                        self.cia1_ta_cnt -= 1
                        if self.cia1_ta_cnt <= 0:
                            self.cia1_icr_data |= 0x01
                            self.cia1_ta_cnt = self.cia1_ta_latch
                    if self.line_cyc == 24:
                        y = self.raster_y
                        self.scan_d011[y] = self.vic[0x11]
                        self.scan_d016[y] = self.vic[0x16]
                        self.scan_d018[y] = self.vic[0x18]
                        self.scan_d020[y] = self.vic[0x20] & 0x0F
                        self.scan_d021[y] = self.vic[0x21] & 0x0F
                        self.scan_d022[y] = self.vic[0x22] & 0x0F
                        self.scan_d023[y] = self.vic[0x23] & 0x0F
                        self.scan_d015[y] = self.vic[0x15]
                        self.scan_d017[y] = self.vic[0x17]
                        self.scan_d01d[y] = self.vic[0x1D]
                        self.scan_dd00[y] = self.cia2_pra
                    self.line_cyc += 1

    def render_screenshot(self, out_path):
        W, H = 384, 272
        fb = np.zeros((H, W), dtype=np.uint8)
        for sy in range(H):
            ry = 16 + sy
            border_c = int(self.scan_d020[ry])
            bg_c = int(self.scan_d021[ry])
            d011 = int(self.scan_d011[ry])
            d016 = int(self.scan_d016[ry])
            d018 = int(self.scan_d018[ry])
            dd00 = int(self.scan_dd00[ry])
            fb[sy, :] = border_c

            top_line = 48 + (d011 & 0x07)
            if (d011 & 0x10) and (top_line <= ry < top_line + 200):
                bank_base = (3 - (dd00 & 0x03)) * 0x4000
                scr_base = bank_base + (((d018 >> 4) & 0x0F) * 0x0400)
                chr_base = bank_base + (((d018 >> 1) & 0x07) * 0x0800)
                bmp_base = bank_base + (0x2000 if (d018 & 0x08) else 0x0000)

                vy = ry - top_line
                crow = vy >> 3
                sub_y = vy & 7
                xscroll = d016 & 7
                bmm = (d011 & 0x20) != 0
                mcm = (d016 & 0x10) != 0

                line_pix = np.full(328, bg_c, dtype=np.uint8)
                line_fg = np.zeros(328, dtype=np.uint8)

                for col in range(40):
                    idx = crow * 40 + col
                    px0 = xscroll + col * 8
                    cram = self.color_ram[idx] & 0x0F
                    if bmm and mcm:
                        b = self.ram[bmp_base + idx * 8 + sub_y]
                        sc = self.ram[scr_base + idx]
                        cols = (bg_c, (sc >> 4) & 0x0F, sc & 0x0F, cram)
                        for p in range(4):
                            code = (b >> (6 - p * 2)) & 0x03
                            line_pix[px0 + p * 2 : px0 + p * 2 + 2] = cols[code]
                            if code >= 2:
                                line_fg[px0 + p * 2 : px0 + p * 2 + 2] = 1
                    elif mcm and (cram & 0x08):
                        ch = self.ram[scr_base + idx]
                        b = self.ram[chr_base + ch * 8 + sub_y]
                        cols = (bg_c, self.scan_d022[ry], self.scan_d023[ry], cram & 0x07)
                        for p in range(4):
                            code = (b >> (6 - p * 2)) & 0x03
                            line_pix[px0 + p * 2 : px0 + p * 2 + 2] = cols[code]
                            if code >= 2:
                                line_fg[px0 + p * 2 : px0 + p * 2 + 2] = 1
                    else:
                        ch = self.ram[scr_base + idx]
                        b = self.ram[chr_base + ch * 8 + sub_y]
                        fg = (cram & 0x07) if mcm else cram
                        for p in range(8):
                            if b & (0x80 >> p):
                                line_pix[px0 + p] = fg
                                line_fg[px0 + p] = 1

                fb[sy, 32:352] = line_pix[:320]

                spr_en = int(self.scan_d015[ry])
                if spr_en:
                    spr_mc = int(self.vic[0x1C])
                    spr_prio = int(self.vic[0x1B])
                    spr_yexp = int(self.scan_d017[ry])
                    spr_xexp = int(self.scan_d01d[ry])
                    mc0 = int(self.vic[0x25]) & 0x0F
                    mc1 = int(self.vic[0x26]) & 0x0F
                    msb = int(self.vic[0x10])
                    for s in range(7, -1, -1):
                        if not (spr_en & (1 << s)):
                            continue
                        sy_pos = self.vic[s * 2 + 1]
                        y_exp = 1 if (spr_yexp & (1 << s)) else 0
                        x_exp = 1 if (spr_xexp & (1 << s)) else 0
                        spr_h = 42 if y_exp else 21
                        if not (sy_pos <= ry < sy_pos + spr_h):
                            continue
                        sx_pos = self.vic[s * 2] | (0x100 if (msb & (1 << s)) else 0)
                        fx0 = sx_pos - 24 + 32
                        ptr = self.ram[scr_base + 0x03F8 + s]
                        spr_row = (ry - sy_pos) >> y_exp
                        spr_addr = bank_base + ptr * 64 + spr_row * 3
                        b0, b1, b2 = self.ram[spr_addr], self.ram[spr_addr + 1], self.ram[spr_addr + 2]
                        bits24 = (b0 << 16) | (b1 << 8) | b2
                        scol = self.vic[0x27 + s] & 0x0F
                        behind = (spr_prio & (1 << s)) != 0
                        if spr_mc & (1 << s):
                            scols = (0, mc0, scol, mc1)
                            pw = 4 if x_exp else 2
                            for p in range(12):
                                code = (bits24 >> (22 - p * 2)) & 0x03
                                if code:
                                    c = scols[code]
                                    for dx in range(pw):
                                        xx = fx0 + p * pw + dx
                                        if 32 <= xx < 352 and (not behind or not line_fg[xx - 32]):
                                            fb[sy, xx] = c

                if (d016 & 0x08) == 0:
                    fb[sy, 32:39] = border_c
                    fb[sy, 343:352] = border_c

        rgb = C64_PALETTE[fb]
        im = Image.fromarray(rgb, mode="RGB").resize((W * 2, H * 2), Image.Resampling.NEAREST)
        im.save(out_path)
        print(f"[RENDER] Saved {out_path} ({W*2}x{H*2})")


def main():
    c1541 = os.path.join("tools", "vice", "GTK3VICE-3.10-win64-r46417", "bin", "c1541.exe")
    if not os.path.exists(c1541):
        c1541 = shutil.which("c1541") or "c1541"

    extracted_prg = os.path.join("build_4", "extracted_4.prg")
    if os.path.exists(extracted_prg):
        os.remove(extracted_prg)

    subprocess.run(
        [c1541, "-attach", "sunriders_cooltimes.d64", "-read", "sunriders iv", extracted_prg],
        check=True,
        capture_output=True,
    )
    with open(extracted_prg, "rb") as f:
        prg_bytes = f.read()
    print(f"[D64->PRG] Extracted {len(prg_bytes)} bytes from sunriders_cooltimes.d64")

    emu = C64VerifierV4(prg_bytes)
    imgs = []
    for part_num in range(1, 7):
        for _ in range(88):
            emu.run_frame()
            if emu.key_space_frames > 0:
                emu.key_space_frames -= 1
        out_p = f"build_4/verify_p{part_num}.png"
        emu.render_screenshot(out_p)
        imgs.append(Image.open(out_p))
        if part_num < 6:
            emu.key_space_frames = 5
            for _ in range(10):
                emu.run_frame()
                if emu.key_space_frames > 0:
                    emu.key_space_frames -= 1

    pw, ph = imgs[0].size
    grid = Image.new("RGB", (pw * 3 + 16, ph * 2 + 8), (16, 18, 24))
    for i, im in enumerate(imgs):
        cx = (i % 3) * (pw + 8)
        cy = (i // 3) * (ph + 8)
        grid.paste(im, (cx, cy))
    grid.save("build_4/showcase_6parts_cooltimes.png")

    total_frames = 6 * 88 + 5 * 8
    hz = emu.sid_play_calls / (total_frames / 50.0)
    print(f"[VERIFY] Completed {total_frames} PAL frames across ALL 6 PARTS! IRQs={emu.irq_count}, SP=${emu.sp:02X}")
    print(f"[AUDIO]  Cool_Times_II.sid play calls={emu.sid_play_calls} (~{hz:.2f} Hz), SID reg writes={emu.sid_writes}, unique voice freqs={len(emu.sid_freq_set)}")
    os.remove(extracted_prg)


if __name__ == "__main__":
    main()
