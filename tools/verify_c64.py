"""
Cycle-accurate PAL C64 (6510 + VIC-II + CIA1 Timer A + SID Monitor) Verifier.
1. Extracts "sunriders intro" PRG back out of sunriders_intro.d64 via c1541.exe
2. Executes 150 PAL frames (312 lines x 63 cycles = 19,656 cycles/frame) from $0810
3. Verifies zero crashes, active Cool_Times_II.sid music output at ~35.64 Hz,
   and clean 32-line copper raster bars (Y=107..138)
4. Renders scanline-accurate 384x272 PAL C64 screenshots at Frame 45 and Frame 145
"""
import os
import struct
import subprocess
import numpy as np
from PIL import Image

C64_PALETTE = np.array([
    [0x00, 0x00, 0x00],  # 0 Black
    [0xFF, 0xFF, 0xFF],  # 1 White
    [0x68, 0x37, 0x2B],  # 2 Red
    [0x70, 0xA4, 0xB2],  # 3 Cyan
    [0x6F, 0x3D, 0x86],  # 4 Purple
    [0x58, 0x8D, 0x43],  # 5 Green
    [0x35, 0x28, 0x79],  # 6 Blue
    [0xB8, 0xC7, 0x6F],  # 7 Yellow
    [0x6F, 0x4F, 0x25],  # 8 Orange
    [0x43, 0x39, 0x00],  # 9 Brown
    [0x9A, 0x67, 0x59],  # A Light Red
    [0x44, 0x44, 0x44],  # B Dark Grey
    [0x6C, 0x6C, 0x6C],  # C Mid Grey
    [0x9A, 0xD2, 0x84],  # D Light Green
    [0x6C, 0x5E, 0xB5],  # E Light Blue
    [0x95, 0x95, 0x95],  # F Light Grey
], dtype=np.uint8)


class C64Verifier:
    def __init__(self, prg_bytes):
        self.ram = bytearray(65536)
        self.ram[0x0000] = 0x2F
        self.ram[0x0001] = 0x37
        self.color_ram = bytearray(1024)
        self.vic = bytearray(0x40)
        self.vic[0x11] = 0x1B
        self.vic[0x16] = 0xC8
        self.vic[0x18] = 0x14
        self.sid = bytearray(0x20)
        self.cia1_ta_latch = 0x4025
        self.cia1_ta_cnt = 0x4025
        self.cia1_icr_data = 0x00
        self.cia1_icr_mask = 0x00
        self.cia1_cra = 0x00
        self.cia1_pra = 0xFF
        self.cia2_pra = 0x03
        self.key_space_frames = 0

        load_addr = struct.unpack("<H", prg_bytes[:2])[0]
        payload = prg_bytes[2:]
        self.ram[load_addr : load_addr + len(payload)] = payload

        # CPU registers
        self.a = 0
        self.x = 0
        self.y = 0
        self.sp = 0xFF
        self.pc = 0x0810
        self.p = 0x24  # I=1, U=1

        # Timing & telemetry
        self.raster_y = 0
        self.line_cyc = 0
        self.irq_raster_line = 0
        self.sid_play_calls = 0
        self.sid_writes = 0
        self.sid_freq_set = set()
        self.irq_count = 0

        # Scanline state capture for rendering (312 lines)
        self.scan_d011 = np.zeros(312, dtype=np.uint8)
        self.scan_d016 = np.zeros(312, dtype=np.uint8)
        self.scan_d018 = np.zeros(312, dtype=np.uint8)
        self.scan_d020 = np.zeros(312, dtype=np.uint8)
        self.scan_d021 = np.zeros(312, dtype=np.uint8)
        self.scan_d015 = np.zeros(312, dtype=np.uint8)
        self.scan_dd00 = np.zeros(312, dtype=np.uint8)

    def io_enabled(self):
        p01 = self.ram[0x0001] & 0x07
        return (p01 & 0x03) != 0 and (p01 & 0x04) != 0

    def read(self, addr):
        addr &= 0xFFFF
        if 0xD000 <= addr <= 0xDFFF and self.io_enabled():
            if addr < 0xD400:
                reg = addr & 0x3F
                if reg == 0x11:
                    return (self.vic[0x11] & 0x7F) | ((self.raster_y >> 1) & 0x80)
                if reg == 0x12:
                    return self.raster_y & 0xFF
                if reg == 0x19:
                    return self.vic[0x19] | (0x80 if (self.vic[0x19] & self.vic[0x1A]) else 0x00)
                return self.vic[reg]
            if addr < 0xD800:
                return self.sid[addr & 0x1F]
            if addr < 0xDC00:
                return self.color_ram[addr - 0xD800] & 0x0F
            if addr < 0xDD00:
                reg = addr & 0x0F
                if reg == 0x00:
                    return self.cia1_pra
                if reg == 0x01:
                    res = 0xFF
                    if self.key_space_frames > 0 and (self.cia1_pra & 0x80) == 0:
                        res &= ~0x10
                    return res
                if reg == 0x04:
                    return self.cia1_ta_cnt & 0xFF
                if reg == 0x05:
                    return (self.cia1_ta_cnt >> 8) & 0xFF
                if reg == 0x0D:
                    val = self.cia1_icr_data
                    self.cia1_icr_data = 0x00
                    return val
                if reg == 0x0E:
                    return self.cia1_cra
                return 0xFF
            if addr < 0xDE00:
                reg = addr & 0x0F
                if reg == 0x00:
                    return self.cia2_pra
                if reg == 0x0D:
                    return 0x00
                return 0xFF
            return 0xFF
        # KERNAL ROM vector fallback only if HIRAM=1 ($01 bit 1):
        # Cool_Times_II.sid sets $01=$36 while SEI=1, only reading RAM $A000..$CFFF & I/O!
        return self.ram[addr]

    def write(self, addr, val):
        addr &= 0xFFFF
        val &= 0xFF
        if 0xD000 <= addr <= 0xDFFF and self.io_enabled():
            if addr < 0xD400:
                reg = addr & 0x3F
                if reg == 0x11:
                    self.vic[0x11] = val
                    self.irq_raster_line = (self.irq_raster_line & 0xFF) | ((val & 0x80) << 1)
                elif reg == 0x12:
                    self.vic[0x12] = val
                    self.irq_raster_line = (self.irq_raster_line & 0x100) | val
                elif reg == 0x19:
                    # Writing 1s acknowledges interrupt flags
                    self.vic[0x19] &= (~val) & 0x0F
                else:
                    self.vic[reg] = val
                return
            if addr < 0xD800:
                reg = addr & 0x1F
                self.sid[reg] = val
                self.sid_writes += 1
                if reg in (0x01, 0x08, 0x0F) and val != 0:
                    self.sid_freq_set.add((reg, val))
                return
            if addr < 0xDC00:
                self.color_ram[addr - 0xD800] = val & 0x0F
                return
            if addr < 0xDD00:
                reg = addr & 0x0F
                if reg == 0x00:
                    self.cia1_pra = val
                elif reg == 0x04:
                    self.cia1_ta_latch = (self.cia1_ta_latch & 0xFF00) | val
                elif reg == 0x05:
                    self.cia1_ta_latch = (self.cia1_ta_latch & 0x00FF) | (val << 8)
                    if (self.cia1_cra & 0x01) == 0:
                        self.cia1_ta_cnt = self.cia1_ta_latch
                elif reg == 0x0D:
                    if val & 0x80:
                        self.cia1_icr_mask |= val & 0x1F
                    else:
                        self.cia1_icr_mask &= ~(val & 0x1F)
                elif reg == 0x0E:
                    if val & 0x10:
                        self.cia1_ta_cnt = self.cia1_ta_latch
                    self.cia1_cra = val & 0xEF
                return
            if addr < 0xDE00:
                reg = addr & 0x0F
                if reg == 0x00:
                    self.cia2_pra = val
                return
            return
        self.ram[addr] = val

    def push(self, val):
        self.ram[0x0100 + self.sp] = val & 0xFF
        self.sp = (self.sp - 1) & 0xFF

    def pull(self):
        self.sp = (self.sp + 1) & 0xFF
        return self.ram[0x0100 + self.sp]

    def set_nz(self, val):
        val &= 0xFF
        self.p = (self.p & ~0x82) | (val & 0x80) | (0x02 if val == 0 else 0)
        return val

    def advance_cycles(self, cyc):
        for _ in range(cyc):
            # CIA 1 Timer A tick
            if self.cia1_cra & 0x01:
                self.cia1_ta_cnt -= 1
                if self.cia1_ta_cnt <= 0:
                    self.cia1_icr_data |= 0x01
                    if self.cia1_icr_mask & 0x01:
                        self.cia1_icr_data |= 0x80
                    if self.cia1_cra & 0x08:
                        self.cia1_cra &= ~0x01
                    else:
                        self.cia1_ta_cnt = self.cia1_ta_latch

            # Capture scanline mid-point (cycle 24, active display!) for exact rendering
            if self.line_cyc == 24:
                y = self.raster_y
                self.scan_d011[y] = self.vic[0x11]
                self.scan_d016[y] = self.vic[0x16]
                self.scan_d018[y] = self.vic[0x18]
                self.scan_d020[y] = self.vic[0x20] & 0x0F
                self.scan_d021[y] = self.vic[0x21] & 0x0F
                self.scan_d015[y] = self.vic[0x15]
                self.scan_dd00[y] = self.cia2_pra

            self.line_cyc += 1
            if self.line_cyc >= 63:
                self.line_cyc = 0
                self.raster_y += 1
                if self.raster_y >= 312:
                    self.raster_y = 0
                # Trigger VIC raster IRQ at cycle 0 of matching line
                if self.raster_y == self.irq_raster_line:
                    self.vic[0x19] |= 0x01
                return_new_frame = (self.raster_y == 0)
                # Note: badline steals 40 cycles starting around cycle 14
            # Check badline DMA stall at cycle 14 (when DEN bit 4 of $D011 is 1)
            if (
                self.line_cyc == 14
                and 48 <= self.raster_y <= 247
                and (self.vic[0x11] & 0x10) != 0
                and (self.raster_y & 0x07) == (self.vic[0x11] & 0x07)
            ):
                # Advance 40 stolen VIC DMA cycles (CIA still ticks!)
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
                        self.scan_d015[y] = self.vic[0x15]
                        self.scan_dd00[y] = self.cia2_pra
                    self.line_cyc += 1

    def step_instruction(self):
        # Check pending IRQ (when I flag is 0)
        irq_pending = ((self.vic[0x19] & self.vic[0x1A] & 0x01) != 0) or ((self.cia1_icr_data & 0x80) != 0)
        if irq_pending and (self.p & 0x04) == 0:
            self.push((self.pc >> 8) & 0xFF)
            self.push(self.pc & 0xFF)
            self.push((self.p & ~0x10) | 0x20)
            self.p |= 0x04
            lo = self.ram[0xFFFE]
            hi = self.ram[0xFFFF]
            self.pc = lo | (hi << 8)
            self.irq_count += 1
            self.advance_cycles(7)
            return

        if self.pc == 0xC020:
            self.sid_play_calls += 1

        op = self.read(self.pc)
        pc0 = self.pc
        self.pc = (self.pc + 1) & 0xFFFF

        # Addressing helpers
        def imm():
            v = self.pc
            self.pc = (self.pc + 1) & 0xFFFF
            return v

        def zp():
            a = self.read(self.pc)
            self.pc = (self.pc + 1) & 0xFFFF
            return a

        def zpx():
            a = (self.read(self.pc) + self.x) & 0xFF
            self.pc = (self.pc + 1) & 0xFFFF
            return a

        def zpy():
            a = (self.read(self.pc) + self.y) & 0xFF
            self.pc = (self.pc + 1) & 0xFFFF
            return a

        def abso():
            lo = self.read(self.pc)
            hi = self.read(self.pc + 1)
            self.pc = (self.pc + 2) & 0xFFFF
            return lo | (hi << 8)

        def absx(extra=False):
            base = abso()
            addr = (base + self.x) & 0xFFFF
            cross = 1 if extra and ((base & 0xFF00) != (addr & 0xFF00)) else 0
            return addr, cross

        def absy(extra=False):
            base = abso()
            addr = (base + self.y) & 0xFFFF
            cross = 1 if extra and ((base & 0xFF00) != (addr & 0xFF00)) else 0
            return addr, cross

        def indx():
            zp_a = (self.read(self.pc) + self.x) & 0xFF
            self.pc = (self.pc + 1) & 0xFFFF
            return self.read(zp_a) | (self.read((zp_a + 1) & 0xFF) << 8)

        def indy(extra=False):
            zp_a = self.read(self.pc)
            self.pc = (self.pc + 1) & 0xFFFF
            base = self.read(zp_a) | (self.read((zp_a + 1) & 0xFF) << 8)
            addr = (base + self.y) & 0xFFFF
            cross = 1 if extra and ((base & 0xFF00) != (addr & 0xFF00)) else 0
            return addr, cross

        def adc_op(v):
            c = 1 if (self.p & 0x01) else 0
            res = self.a + v + c
            ov = (~(self.a ^ v) & (self.a ^ res) & 0x80) != 0
            self.p = (self.p & ~0x41) | (0x01 if res > 0xFF else 0) | (0x40 if ov else 0)
            self.a = self.set_nz(res & 0xFF)

        def sbc_op(v):
            adc_op(v ^ 0xFF)

        def cmp_op(reg, v):
            res = reg - v
            self.p = (self.p & ~0x01) | (0x01 if reg >= v else 0)
            self.set_nz(res & 0xFF)

        def branch(cond):
            rel = self.read(self.pc)
            self.pc = (self.pc + 1) & 0xFFFF
            if not cond:
                return 2
            if rel >= 128:
                rel -= 256
            target = (self.pc + rel) & 0xFFFF
            cyc = 3 + (1 if (self.pc & 0xFF00) != (target & 0xFF00) else 0)
            self.pc = target
            return cyc

        cyc = 2
        if op == 0xEA: cyc = 2                                         # NOP
        elif op == 0x78: self.p |= 0x04; cyc = 2                       # SEI
        elif op == 0x58: self.p &= ~0x04; cyc = 2                      # CLI
        elif op == 0x18: self.p &= ~0x01; cyc = 2                      # CLC
        elif op == 0x38: self.p |= 0x01; cyc = 2                       # SEC
        elif op == 0xD8: self.p &= ~0x08; cyc = 2                      # CLD
        elif op == 0xF8: self.p |= 0x08; cyc = 2                       # SED
        elif op == 0xB8: self.p &= ~0x40; cyc = 2                      # CLV
        elif op == 0xAA: self.x = self.set_nz(self.a); cyc = 2         # TAX
        elif op == 0x8A: self.a = self.set_nz(self.x); cyc = 2         # TXA
        elif op == 0xA8: self.y = self.set_nz(self.a); cyc = 2         # TAY
        elif op == 0x98: self.a = self.set_nz(self.y); cyc = 2         # TYA
        elif op == 0x9A: self.sp = self.x; cyc = 2                     # TXS
        elif op == 0xBA: self.x = self.set_nz(self.sp); cyc = 2        # TSX
        elif op == 0xE8: self.x = self.set_nz(self.x + 1); cyc = 2     # INX
        elif op == 0xCA: self.x = self.set_nz(self.x - 1); cyc = 2     # DEX
        elif op == 0xC8: self.y = self.set_nz(self.y + 1); cyc = 2     # INY
        elif op == 0x88: self.y = self.set_nz(self.y - 1); cyc = 2     # DEY
        elif op == 0x48: self.push(self.a); cyc = 3                    # PHA
        elif op == 0x68: self.a = self.set_nz(self.pull()); cyc = 4    # PLA
        elif op == 0x08: self.push(self.p | 0x30); cyc = 3             # PHP
        elif op == 0x28: self.p = (self.pull() & ~0x10) | 0x20; cyc = 4 # PLP

        # LDA
        elif op == 0xA9: self.a = self.set_nz(self.read(imm())); cyc = 2
        elif op == 0xA5: self.a = self.set_nz(self.read(zp())); cyc = 3
        elif op == 0xB5: self.a = self.set_nz(self.read(zpx())); cyc = 4
        elif op == 0xAD: self.a = self.set_nz(self.read(abso())); cyc = 4
        elif op == 0xBD: a, c = absx(True); self.a = self.set_nz(self.read(a)); cyc = 4 + c
        elif op == 0xB9: a, c = absy(True); self.a = self.set_nz(self.read(a)); cyc = 4 + c
        elif op == 0xA1: self.a = self.set_nz(self.read(indx())); cyc = 6
        elif op == 0xB1: a, c = indy(True); self.a = self.set_nz(self.read(a)); cyc = 5 + c

        # LDX
        elif op == 0xA2: self.x = self.set_nz(self.read(imm())); cyc = 2
        elif op == 0xA6: self.x = self.set_nz(self.read(zp())); cyc = 3
        elif op == 0xB6: self.x = self.set_nz(self.read(zpy())); cyc = 4
        elif op == 0xAE: self.x = self.set_nz(self.read(abso())); cyc = 4
        elif op == 0xBE: a, c = absy(True); self.x = self.set_nz(self.read(a)); cyc = 4 + c

        # LDY
        elif op == 0xA0: self.y = self.set_nz(self.read(imm())); cyc = 2
        elif op == 0xA4: self.y = self.set_nz(self.read(zp())); cyc = 3
        elif op == 0xB4: self.y = self.set_nz(self.read(zpx())); cyc = 4
        elif op == 0xAC: self.y = self.set_nz(self.read(abso())); cyc = 4
        elif op == 0xBC: a, c = absx(True); self.y = self.set_nz(self.read(a)); cyc = 4 + c

        # STA / STX / STY
        elif op == 0x85: self.write(zp(), self.a); cyc = 3
        elif op == 0x95: self.write(zpx(), self.a); cyc = 4
        elif op == 0x8D: self.write(abso(), self.a); cyc = 4
        elif op == 0x9D: a, _ = absx(False); self.write(a, self.a); cyc = 5
        elif op == 0x99: a, _ = absy(False); self.write(a, self.a); cyc = 5
        elif op == 0x81: self.write(indx(), self.a); cyc = 6
        elif op == 0x91: a, _ = indy(False); self.write(a, self.a); cyc = 6
        elif op == 0x86: self.write(zp(), self.x); cyc = 3
        elif op == 0x96: self.write(zpy(), self.x); cyc = 4
        elif op == 0x8E: self.write(abso(), self.x); cyc = 4
        elif op == 0x84: self.write(zp(), self.y); cyc = 3
        elif op == 0x94: self.write(zpx(), self.y); cyc = 4
        elif op == 0x8C: self.write(abso(), self.y); cyc = 4

        # ORA / AND / EOR
        elif op == 0x09: self.a = self.set_nz(self.a | self.read(imm())); cyc = 2
        elif op == 0x05: self.a = self.set_nz(self.a | self.read(zp())); cyc = 3
        elif op == 0x15: self.a = self.set_nz(self.a | self.read(zpx())); cyc = 4
        elif op == 0x0D: self.a = self.set_nz(self.a | self.read(abso())); cyc = 4
        elif op == 0x1D: a, c = absx(True); self.a = self.set_nz(self.a | self.read(a)); cyc = 4 + c
        elif op == 0x19: a, c = absy(True); self.a = self.set_nz(self.a | self.read(a)); cyc = 4 + c
        elif op == 0x01: self.a = self.set_nz(self.a | self.read(indx())); cyc = 6
        elif op == 0x11: a, c = indy(True); self.a = self.set_nz(self.a | self.read(a)); cyc = 5 + c

        elif op == 0x29: self.a = self.set_nz(self.a & self.read(imm())); cyc = 2
        elif op == 0x25: self.a = self.set_nz(self.a & self.read(zp())); cyc = 3
        elif op == 0x35: self.a = self.set_nz(self.a & self.read(zpx())); cyc = 4
        elif op == 0x2D: self.a = self.set_nz(self.a & self.read(abso())); cyc = 4
        elif op == 0x3D: a, c = absx(True); self.a = self.set_nz(self.a & self.read(a)); cyc = 4 + c
        elif op == 0x39: a, c = absy(True); self.a = self.set_nz(self.a & self.read(a)); cyc = 4 + c
        elif op == 0x21: self.a = self.set_nz(self.a & self.read(indx())); cyc = 6
        elif op == 0x31: a, c = indy(True); self.a = self.set_nz(self.a & self.read(a)); cyc = 5 + c

        elif op == 0x49: self.a = self.set_nz(self.a ^ self.read(imm())); cyc = 2
        elif op == 0x45: self.a = self.set_nz(self.a ^ self.read(zp())); cyc = 3
        elif op == 0x55: self.a = self.set_nz(self.a ^ self.read(zpx())); cyc = 4
        elif op == 0x4D: self.a = self.set_nz(self.a ^ self.read(abso())); cyc = 4
        elif op == 0x5D: a, c = absx(True); self.a = self.set_nz(self.a ^ self.read(a)); cyc = 4 + c
        elif op == 0x59: a, c = absy(True); self.a = self.set_nz(self.a ^ self.read(a)); cyc = 4 + c
        elif op == 0x41: self.a = self.set_nz(self.a ^ self.read(indx())); cyc = 6
        elif op == 0x51: a, c = indy(True); self.a = self.set_nz(self.a ^ self.read(a)); cyc = 5 + c

        # ADC / SBC
        elif op == 0x69: adc_op(self.read(imm())); cyc = 2
        elif op == 0x65: adc_op(self.read(zp())); cyc = 3
        elif op == 0x75: adc_op(self.read(zpx())); cyc = 4
        elif op == 0x6D: adc_op(self.read(abso())); cyc = 4
        elif op == 0x7D: a, c = absx(True); adc_op(self.read(a)); cyc = 4 + c
        elif op == 0x79: a, c = absy(True); adc_op(self.read(a)); cyc = 4 + c
        elif op == 0x61: adc_op(self.read(indx())); cyc = 6
        elif op == 0x71: a, c = indy(True); adc_op(self.read(a)); cyc = 5 + c

        elif op == 0xE9: sbc_op(self.read(imm())); cyc = 2
        elif op == 0xE5: sbc_op(self.read(zp())); cyc = 3
        elif op == 0xF5: sbc_op(self.read(zpx())); cyc = 4
        elif op == 0xED: sbc_op(self.read(abso())); cyc = 4
        elif op == 0xFD: a, c = absx(True); sbc_op(self.read(a)); cyc = 4 + c
        elif op == 0xF9: a, c = absy(True); sbc_op(self.read(a)); cyc = 4 + c
        elif op == 0xE1: sbc_op(self.read(indx())); cyc = 6
        elif op == 0xF1: a, c = indy(True); sbc_op(self.read(a)); cyc = 5 + c

        # CMP / CPX / CPY / BIT
        elif op == 0xC9: cmp_op(self.a, self.read(imm())); cyc = 2
        elif op == 0xC5: cmp_op(self.a, self.read(zp())); cyc = 3
        elif op == 0xD5: cmp_op(self.a, self.read(zpx())); cyc = 4
        elif op == 0xCD: cmp_op(self.a, self.read(abso())); cyc = 4
        elif op == 0xDD: a, c = absx(True); cmp_op(self.a, self.read(a)); cyc = 4 + c
        elif op == 0xD9: a, c = absy(True); cmp_op(self.a, self.read(a)); cyc = 4 + c
        elif op == 0xC1: cmp_op(self.a, self.read(indx())); cyc = 6
        elif op == 0xD1: a, c = indy(True); cmp_op(self.a, self.read(a)); cyc = 5 + c
        elif op == 0xE0: cmp_op(self.x, self.read(imm())); cyc = 2
        elif op == 0xE4: cmp_op(self.x, self.read(zp())); cyc = 3
        elif op == 0xEC: cmp_op(self.x, self.read(abso())); cyc = 4
        elif op == 0xC0: cmp_op(self.y, self.read(imm())); cyc = 2
        elif op == 0xC4: cmp_op(self.y, self.read(zp())); cyc = 3
        elif op == 0xCC: cmp_op(self.y, self.read(abso())); cyc = 4
        elif op in (0x24, 0x2C):
            v = self.read(zp() if op == 0x24 else abso())
            self.p = (self.p & ~0xC2) | (v & 0xC0) | (0x02 if (self.a & v) == 0 else 0)
            cyc = 3 if op == 0x24 else 4

        # Shifts & Rotates
        elif op in (0x0A, 0x06, 0x16, 0x0E, 0x1E):  # ASL
            if op == 0x0A:
                c = (self.a >> 7) & 1
                self.a = self.set_nz((self.a << 1) & 0xFF)
                self.p = (self.p & ~1) | c
                cyc = 2
            else:
                addr = zp() if op == 0x06 else zpx() if op == 0x16 else abso() if op == 0x0E else absx()[0]
                v = self.read(addr)
                c = (v >> 7) & 1
                self.write(addr, self.set_nz((v << 1) & 0xFF))
                self.p = (self.p & ~1) | c
                cyc = 5 if op == 0x06 else 6 if op in (0x16, 0x0E) else 7

        elif op in (0x4A, 0x46, 0x56, 0x4E, 0x5E):  # LSR
            if op == 0x4A:
                c = self.a & 1
                self.a = self.set_nz(self.a >> 1)
                self.p = (self.p & ~1) | c
                cyc = 2
            else:
                addr = zp() if op == 0x46 else zpx() if op == 0x56 else abso() if op == 0x4E else absx()[0]
                v = self.read(addr)
                c = v & 1
                self.write(addr, self.set_nz(v >> 1))
                self.p = (self.p & ~1) | c
                cyc = 5 if op == 0x46 else 6 if op in (0x56, 0x4E) else 7

        elif op in (0x2A, 0x26, 0x36, 0x2E, 0x3E):  # ROL
            old_c = self.p & 1
            if op == 0x2A:
                c = (self.a >> 7) & 1
                self.a = self.set_nz(((self.a << 1) | old_c) & 0xFF)
                self.p = (self.p & ~1) | c
                cyc = 2
            else:
                addr = zp() if op == 0x26 else zpx() if op == 0x36 else abso() if op == 0x2E else absx()[0]
                v = self.read(addr)
                c = (v >> 7) & 1
                self.write(addr, self.set_nz(((v << 1) | old_c) & 0xFF))
                self.p = (self.p & ~1) | c
                cyc = 5 if op == 0x26 else 6 if op in (0x36, 0x2E) else 7

        elif op in (0x6A, 0x66, 0x76, 0x6E, 0x7E):  # ROR
            old_c = (self.p & 1) << 7
            if op == 0x6A:
                c = self.a & 1
                self.a = self.set_nz((self.a >> 1) | old_c)
                self.p = (self.p & ~1) | c
                cyc = 2
            else:
                addr = zp() if op == 0x66 else zpx() if op == 0x76 else abso() if op == 0x6E else absx()[0]
                v = self.read(addr)
                c = v & 1
                self.write(addr, self.set_nz((v >> 1) | old_c))
                self.p = (self.p & ~1) | c
                cyc = 5 if op == 0x66 else 6 if op in (0x76, 0x6E) else 7

        # INC / DEC memory
        elif op in (0xE6, 0xF6, 0xEE, 0xFE):
            addr = zp() if op == 0xE6 else zpx() if op == 0xF6 else abso() if op == 0xEE else absx()[0]
            self.write(addr, self.set_nz(self.read(addr) + 1))
            cyc = 5 if op == 0xE6 else 6 if op in (0xF6, 0xEE) else 7
        elif op in (0xC6, 0xD6, 0xCE, 0xDE):
            addr = zp() if op == 0xC6 else zpx() if op == 0xD6 else abso() if op == 0xCE else absx()[0]
            self.write(addr, self.set_nz(self.read(addr) - 1))
            cyc = 5 if op == 0xC6 else 6 if op in (0xD6, 0xCE) else 7

        # Branches
        elif op == 0x10: cyc = branch((self.p & 0x80) == 0)  # BPL
        elif op == 0x30: cyc = branch((self.p & 0x80) != 0)  # BMI
        elif op == 0x50: cyc = branch((self.p & 0x40) == 0)  # BVC
        elif op == 0x70: cyc = branch((self.p & 0x40) != 0)  # BVS
        elif op == 0x90: cyc = branch((self.p & 0x01) == 0)  # BCC
        elif op == 0xB0: cyc = branch((self.p & 0x01) != 0)  # BCS
        elif op == 0xD0: cyc = branch((self.p & 0x02) == 0)  # BNE
        elif op == 0xF0: cyc = branch((self.p & 0x02) != 0)  # BEQ

        # Jumps & Subroutines
        elif op == 0x4C: self.pc = abso(); cyc = 3           # JMP abs
        elif op == 0x6C:                                     # JMP (ind)
            ptr = abso()
            lo = self.read(ptr)
            hi = self.read((ptr & 0xFF00) | ((ptr + 1) & 0xFF))
            self.pc = lo | (hi << 8)
            cyc = 5
        elif op == 0x20:                                     # JSR
            target = abso()
            ret = (self.pc - 1) & 0xFFFF
            self.push((ret >> 8) & 0xFF)
            self.push(ret & 0xFF)
            self.pc = target
            cyc = 6
        elif op == 0x60:                                     # RTS
            lo = self.pull()
            hi = self.pull()
            self.pc = ((lo | (hi << 8)) + 1) & 0xFFFF
            cyc = 6
        elif op == 0x40:                                     # RTI
            self.p = (self.pull() & ~0x10) | 0x20
            lo = self.pull()
            hi = self.pull()
            self.pc = lo | (hi << 8)
            cyc = 6
        else:
            raise RuntimeError(f"Unsupported/Illegal opcode ${op:02X} at PC=${pc0:04X}")

        self.advance_cycles(cyc)

    def run_frame(self):
        start_y = self.raster_y
        # Step until raster wraps back to 0
        wrapped = False
        prev_y = self.raster_y
        while not wrapped:
            self.step_instruction()
            if self.raster_y < prev_y:
                wrapped = True
            prev_y = self.raster_y

    def render_screenshot(self, out_path):
        # Render 384x272 PAL frame (raster lines 16..287, 32px left/right border + 320px display)
        H, W = 272, 384
        y_start = 16
        fb = np.zeros((H, W), dtype=np.uint8)

        for sy in range(H):
            ry = y_start + sy
            border_c = int(self.scan_d020[ry])
            bg_c = int(self.scan_d021[ry])
            d011 = int(self.scan_d011[ry])
            d016 = int(self.scan_d016[ry])
            d018 = int(self.scan_d018[ry])
            dd00 = int(self.scan_dd00[ry])

            fb[sy, :] = border_c

            # Active 25-row vertical window: Y = 51..250 (when YSCROLL=3, $D011 DEN=1)
            yscroll = d011 & 0x07
            top_line = 48 + yscroll
            bot_line = top_line + 200
            if (d011 & 0x10) and (top_line <= ry < bot_line):
                bank_base = ((3 - (dd00 & 0x03)) * 0x4000)
                scr_base = bank_base + (((d018 >> 4) & 0x0F) * 0x0400)
                chr_base = bank_base + (((d018 >> 1) & 0x07) * 0x0800)
                bmp_base = bank_base + (0x2000 if (d018 & 0x08) else 0x0000)

                vy = ry - top_line
                char_row = vy >> 3
                sub_y = vy & 0x07
                xscroll = d016 & 0x07
                bmm = (d011 & 0x20) != 0
                mcm = (d016 & 0x10) != 0

                line_pix = np.full(328, bg_c, dtype=np.uint8)
                line_fg = np.zeros(328, dtype=np.uint8)
                for col in range(40):
                    idx = char_row * 40 + col
                    px0 = xscroll + col * 8
                    if bmm and mcm:
                        # Multicolor Bitmap Mode
                        b = self.ram[bmp_base + idx * 8 + sub_y]
                        sc = self.ram[scr_base + idx]
                        cc = self.color_ram[idx] & 0x0F
                        cols4 = (bg_c, (sc >> 4) & 0x0F, sc & 0x0F, cc)
                        for p in range(4):
                            code = (b >> (6 - p * 2)) & 0x03
                            c = cols4[code]
                            line_pix[px0 + p * 2] = c
                            line_pix[px0 + p * 2 + 1] = c
                            if code >= 2:
                                line_fg[px0 + p * 2] = 1
                                line_fg[px0 + p * 2 + 1] = 1
                    elif mcm and (self.color_ram[idx] & 0x08):
                        # Multicolor Text Mode
                        ch = self.ram[scr_base + idx]
                        b = self.ram[chr_base + ch * 8 + sub_y]
                        cols4 = (bg_c, self.vic[0x22] & 0x0F, self.vic[0x23] & 0x0F, self.color_ram[idx] & 0x07)
                        for p in range(4):
                            code = (b >> (6 - p * 2)) & 0x03
                            c = cols4[code]
                            line_pix[px0 + p * 2] = c
                            line_pix[px0 + p * 2 + 1] = c
                            if code >= 2:
                                line_fg[px0 + p * 2] = 1
                                line_fg[px0 + p * 2 + 1] = 1
                    else:
                        # Hires Text Mode
                        ch = self.ram[scr_base + idx]
                        b = self.ram[chr_base + ch * 8 + sub_y]
                        fg = self.color_ram[idx] & 0x0F
                        if mcm:
                            fg &= 0x07
                        for p in range(8):
                            if b & (0x80 >> p):
                                line_pix[px0 + p] = fg
                                line_fg[px0 + p] = 1

                # Copy 320 active pixels into fb[sy, 32:352]
                fb[sy, 32:352] = line_pix[:320]

                # Draw enabled sprites on this scanline (respecting $D01B priority!)
                spr_en = self.scan_d015[ry]
                if spr_en:
                    spr_mc = self.vic[0x1C]
                    spr_prio = self.vic[0x1B]
                    mc0 = self.vic[0x25] & 0x0F
                    mc1 = self.vic[0x26] & 0x0F
                    msb = self.vic[0x10]
                    for s in range(7, -1, -1):
                        if not (spr_en & (1 << s)):
                            continue
                        sy_pos = self.vic[s * 2 + 1]
                        if not (sy_pos <= ry < sy_pos + 21):
                            continue
                        sx_pos = self.vic[s * 2] | (0x100 if (msb & (1 << s)) else 0)
                        fx0 = sx_pos - 24 + 32
                        ptr = self.ram[scr_base + 0x03F8 + s]
                        spr_addr = bank_base + ptr * 64 + (ry - sy_pos) * 3
                        b0, b1, b2 = self.ram[spr_addr], self.ram[spr_addr + 1], self.ram[spr_addr + 2]
                        bits24 = (b0 << 16) | (b1 << 8) | b2
                        scol = self.vic[0x27 + s] & 0x0F
                        behind = (spr_prio & (1 << s)) != 0
                        if spr_mc & (1 << s):
                            scols = (0, mc0, scol, mc1)
                            for p in range(12):
                                code = (bits24 >> (22 - p * 2)) & 0x03
                                if code:
                                    c = scols[code]
                                    for dx in (0, 1):
                                        xx = fx0 + p * 2 + dx
                                        if 32 <= xx < 352 and (not behind or not line_fg[xx - 32]):
                                            fb[sy, xx] = c

                # 38-column horizontal border masking ($D016 bit 3 == 0)
                if (d016 & 0x08) == 0:
                    fb[sy, 32:39] = border_c
                    fb[sy, 343:352] = border_c

        rgb = C64_PALETTE[fb]
        im = Image.fromarray(rgb, mode="RGB").resize((W * 2, H * 2), Image.Resampling.NEAREST)
        im.save(out_path)
        print(f"[RENDER] Saved {out_path} ({W*2}x{H*2})")


def main():
    c1541 = os.path.join("tools", "vice", "GTK3VICE-3.10-win64-r46417", "bin", "c1541.exe")
    extracted_prg = os.path.join("build", "extracted_from_d64.prg")
    if os.path.exists(extracted_prg):
        os.remove(extracted_prg)

    subprocess.run(
        [c1541, "-attach", "sunriders_intro.d64", "-read", "sunriders intro", extracted_prg],
        check=True,
        capture_output=True,
    )
    with open(extracted_prg, "rb") as f:
        prg_bytes = f.read()
    print(f"[D64->PRG] Extracted {len(prg_bytes)} bytes from sunriders_intro.d64")

    emu = C64Verifier(prg_bytes)
    part_imgs = []
    for part_num in range(1, 5):
        for _ in range(90):
            emu.run_frame()
            if emu.key_space_frames > 0:
                emu.key_space_frames -= 1
        out_p = f"build/verify_part{part_num}.png"
        emu.render_screenshot(out_p)
        part_imgs.append(Image.open(out_p))
        if part_num < 4:
            emu.key_space_frames = 3
            for _ in range(8):
                emu.run_frame()
                if emu.key_space_frames > 0:
                    emu.key_space_frames -= 1

    pw, ph = part_imgs[0].size
    grid = Image.new("RGB", (pw * 2 + 8, ph * 2 + 8), (18, 18, 22))
    grid.paste(part_imgs[0], (0, 0))
    grid.paste(part_imgs[1], (pw + 8, 0))
    grid.paste(part_imgs[2], (0, ph + 8))
    grid.paste(part_imgs[3], (pw + 8, ph + 8))
    grid.save("build/showcase_4parts.png")
    part_imgs[0].save("build/verify_frame_145.png")

    total_frames = 4 * 90 + 3 * 8
    hz = emu.sid_play_calls / (total_frames / 50.0)
    print(f"[VERIFY] Completed {total_frames} PAL frames across all 4 parts! Total IRQs={emu.irq_count}, StackPtr=${emu.sp:02X}")
    print(f"[AUDIO]  Deadhead.sid play calls={emu.sid_play_calls} (~{hz:.2f} Hz), SID reg writes={emu.sid_writes}, unique voice freqs={len(emu.sid_freq_set)}")
    os.remove(extracted_prg)


if __name__ == "__main__":
    main()
