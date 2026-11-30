# The Sunriders — C64 Assembler Intro (`D64`)

Classic 1987/88-style **Commodore 64 (PAL, 6510 Assembler)** cracktro/demo intro for **The Sunriders**, featuring **Felix Schmidt's** original 1987 SID tune ***Cool Times II***.

![The Sunriders C64 Intro Screenshot](build/verify_frame_145.png)

## Quick Start (Emulator & Real C64)

- **Ready-to-run 1541 Disk Image:** [`sunriders_intro.d64`](sunriders_intro.d64) (`174,848` bytes, 35 tracks)
- **Standalone PRG:** [`build/sunriders_intro.prg`](build/sunriders_intro.prg) (`$0801` BASIC `10 SYS 2064` stub)

### How to Run
1. **VICE (`x64sc`), Denise, Hoxs64, VirtualC64, Ultimate64:**
   Drag and drop `sunriders_intro.d64` into the emulator window (Autostart).
2. **Manual C64 BASIC / 1541 / SD2IEC:**
   ```basic
   LOAD "*",8,1
   RUN
   ```

### Controls
| Input | Action |
|---|---|
| `SPACE` / **Joystick Port 2 Fire** | Cycle color themes (*Solar Gold*, *Cyber Plasma*, *Chrome Ice*, *Synthwave Sunset*) |
| `F1` | Pause / resume scrollers |

---

## Technical Highlights

- **7-Stage PAL Raster IRQ Chain (`$FFFE/$FFFF`, `$01 = $35`):**
  - **Multicolor Bitmap Logo (`Rows 0–6`):** Converted from [`sunriders.jpeg`](sunriders.jpeg) using per-cell optimal 4-color Pepto PAL quantization (`$4400` video matrix, `$6000` bitmap in VIC Bank 1).
  - **Double-IRQ Stabilized 32-Line Copper Raster Bars (`Y = 107..138`):** Cycle-exact unrolled scanline renderer (`23` CPU cycles on badlines, `63` cycles on normal lines) with 3 overlapping sine-modulated bars and zero horizontal jitter.
  - **Color-Washed Credits & Live 3-Voice SID VU Equalizer (`Rows 11–13`):** Rendered in `scrap_writer_iii_16` (`$4800`) with custom double-LED bar glyphs (`$60..$68`) driven directly by *Cool Times II*'s voice frequency shadow registers (`$CDF5`, `$CDFC`, `$CE03`).
  - **1x2 Main Scroller + Real-Time Water Reflection (`Rows 16–20`):** Smooth 50 FPS `$D016` fine-scrolling in `devils_collection_25_y` (`$5000`) with dynamic speed control codes (`1/2/3 px/frame`), separated by a shimmering raster horizon bar (`Row 18`) above a vertically mirrored, scanline-dithered water reflection.
  - **Reverse 1x1 Mini-Scroller (`Row 23`) & Twinkling Parallax Starfield (`Rows 14 & 22`).**
  - **8 Multicolor 3D Lissajous Sprites (`$5800`):** Depth-scaled glossy orbs weaving both **in front of** (`Sprites 0–3`) and **behind** (`Sprites 4–7`, `$D01B = $F0`) the text and scrollers.
- **Authentic CIA-Timed SID Playback (35.64 Hz, Zero Raster Jitter):**
  - [`Cool_Times_II.sid`](Cool_Times_II.sid) (*Felix Schmidt, 1987*) is embedded at `$7000..$9BD4` in the PRG (keeping the file strictly below `$A000` BASIC ROM during `LOAD`), relocated on startup to `$A000..$CBD4`, and clocked via **CIA 1 Timer A underflow polling** (`$DC04/$DC05 = $6C00` -> `35.64 Hz`) in the bottom border so CIA interrupts never disturb raster splits.

## Memory Map

| Range | Purpose |
|---|---|
| `$0002..$002A` | Intro Zero-Page state (isolated from SID ZP `$01`, `$A5..$AC`) |
| `$0801..$080F` | BASIC `10 SYS 2064` stub |
| `$0810..$1CC0` | 6510 code, 7-stage raster IRQs, effects, sine/color tables & scrolltexts |
| `$3000..$324F` | Logo Screen/Color RAM init data & 32-byte `copper_buf` |
| `$4000..$7FFF` | **VIC-II Bank 1:** `$4000` Text Screen, `$4400` Logo Screen, `$4800` Font #1 (`1x1`), `$5000` Font #2 (`1x2` + mirror), `$5800` 16 Multicolor Sprites, `$6000` Logo Bitmap |
| `$7000..$9BD4` | Embedded SID payload in PRG (copied to `$A000..$CBD4` at boot) |
| `$A000..$CEFF` | *Cool Times II* SID code, music data & runtime workspace |

## Building from Source

Requirements: **Python 3.10+** (`pillow`, `numpy`), **Node.js** (`c64jasm`), and VICE `c1541` (on `PATH` or under `tools/vice/`).

```bash
npm install --prefix tools
python build.py
python tools/verify_c64.py
```
