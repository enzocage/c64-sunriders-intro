# The Sunriders — Commodore 64 Assembler Demos (`D64`)

Multi-part **Commodore 64 (PAL, 6510 Assembler)** demos & cracktros for **The Sunriders**, featuring real-time 3D animations, authentic C64 demoscene typography, compressed multi-logo galleries, and **Felix Schmidt** 1987 SID soundtracks.

---

## 1. "Delta +4 Trainer / Cool Times II" — 6-Part 1987 C64 Megademo (`sunriders_cooltimes.d64`)

Authentic 1987 **The Sunriders** cracktro & 6-part C64 megademo announcing the *Delta +4 Trainer* release with greetings to the classic 1987 C64 cracking scene (*Fairlight, Triad, Hotline, Ikari, 1001 Crew, The Judges, Danish Gold, Stoopid & Devious, Dynamic Duo, Eaglesoft Inc., Red Sector Inc., Radwar, The Silents, 64CG, FCS, Beastie Boys, Starlight, Dominators, West Coast Crackers, Science 451, Talent, Success*, and more). Packs **all 8 Sunriders logos** (`logos/`), **both Dead-Test fonts** (`fonts/`), and Felix Schmidt's ***Cool Times II*** (`Cool_Times_II.sid`, CIA1-locked to its true `35.64 Hz` tempo).

![The Sunriders Cool Times II 6-Part C64 Demo](build_4/showcase_6parts_cooltimes.png)

- **1541 Disk Image:** [`sunriders_cooltimes.d64`](sunriders_cooltimes.d64) (`174,848` bytes, 35 tracks)
- **Standalone PRG:** [`build_4/sunriders_cooltimes.prg`](build_4/sunriders_cooltimes.prg) (`2026 SYS 2064`)
- **Controls:** `SPACE` / **Joy 2 Fire** (next part), `1`–`6` (jump directly to Part 1–6), `L` (cycle all 8 Sunriders logos live), `T` / `F3` (color theme), `F1` (pause)

### The 6 Parts (`sunriders_cooltimes.d64`)
1. **Part 1 — Big `4x4` (`32px`) Extra Bevel Scroller, Plasma Rails & 8 3D Depth-Weaving Orbs**
2. **Part 2 — Moving Scanline & Louver Color Bars with Continuous 64-Step Color Cycle**
3. **Part 3 — 360°-Rotating Subpixel Checkerboard Color Patterns**
4. **Part 4 — *Ballblazer*-Style 360°-Rotating 3D Perspective Checkerboard Floor, Goalposts & Rotofoils**
5. **Part 5 — *Hotline*-Style Gigantic `64px` (`8x8` Chars) Chamfered Chrome Mega-Scroller**
6. **Part 6 — 3D Starfield Warp Zoom with 32 Colored Stars Growing to `48x42` Hardware-Expanded Sprites**

---

## 2. "Anno 2026" — 6-Part C64 Megademo (`sunriders_2026.d64`)

Inspired by the top C64 demoscene productions of **2026** (*The Lab* / Elysium, *Next Round* / Performers, *Colors* / Lethargy, *50 Plasmas for Free*, *Meet Crest*, *Dane50*, and *Offline* / Fairlight), featuring the new **Sunriders** solar emblem (`logo2.jpg`), the Part-3 font suite (`shackled_xy_multi`, `geometrisch_4`, `scrap_writer_iii_16`), and Felix Schmidt's ***Suggest*** (`Suggest.sid`).

![The Sunriders Anno 2026 6-Part C64 Demo](build_2026/showcase_6parts_2026.png)

- **1541 Disk Image:** [`sunriders_2026.d64`](sunriders_2026.d64) (`174,848` bytes, 35 tracks)
- **Standalone PRG:** [`build_2026/sunriders_2026.prg`](build_2026/sunriders_2026.prg) (`2026 SYS 2064`)
- **Controls:** `SPACE` / **Joy 2 Fire** (next part), `1`–`6` (jump directly to Part 1–6), `T` / `F3` (horizon color theme), `F1` (pause)

### The 6 Parts (`sunriders_2026.d64`)
1. **Part 1 — 2D Multi-Sine Color Plasma & Z-Sorted 3D Vector-Ball Cube**
2. **Part 2 — Real-Time 8.8 Fixed-Point Affine Rotozoomer & 8 Spinning 3D Gyro-Stars**
3. **Part 3 — Amiga-Style 3D Perspective Checkerboard Floor & Flying `"SUNRIDER"` Sky Sprites**
4. **Part 4 — 3D Lambert-Shaded Solid Twister Column & Orbiting 3D DNA Double-Helix (`$D01B` priority)**
5. **Part 5 — "The Lab" 3D Perspective Vector Crystal, 3-Channel SID Spectrum & Live Hex Frequency HUD**
6. **Part 6 — 3D Perspective Radial Vortex Hyperspace & 2026 Scene Champions Plaque**

---

## 3. "Solar Overdrive" — 4-Part 3D C64 Demo (`sunriders_intro.d64`)

Multi-part **Commodore 64 (PAL, 6510 Assembler)** trackmo/demo featuring real-time 3D animations, four authentic C64 demoscene fonts, and **Felix Schmidt's** 1987 SID soundtrack ***Deadhead***.

![The Sunriders Solar Overdrive 4-Part 3D Demo](build/showcase_4parts.png)

## Quick Start (Emulator & Real C64)

- **1541 Disk Images:** [`sunriders_cooltimes.d64`](sunriders_cooltimes.d64) | [`sunriders_2026.d64`](sunriders_2026.d64) | [`sunriders_intro.d64`](sunriders_intro.d64)
- **Standalone PRGs:** [`build_4/sunriders_cooltimes.prg`](build_4/sunriders_cooltimes.prg) | [`build_2026/sunriders_2026.prg`](build_2026/sunriders_2026.prg) | [`build/sunriders_intro.prg`](build/sunriders_intro.prg)

### How to Run
1. **VICE (`x64sc`), Denise, Hoxs64, VirtualC64, Ultimate64:**
   Drag and drop `sunriders_intro.d64` into the emulator window.
2. **Manual C64 BASIC / 1541 / SD2IEC:**
   ```basic
   LOAD "*",8,1
   RUN
   ```

### Controls
| Input | Action |
|---|---|
| `SPACE` / **Joystick Port 2 Fire** | Advance immediately to the next Demo Part |
| `1`, `2`, `3`, `4` | Jump directly to **Part 1–4** |
| `T` / `F3` | Cycle color themes (*Solar Gold*, *Cyber Plasma*, *Chrome Ice*, *Synthwave Sunset*) |
| `F1` | Pause / resume scrollers & auto-part timer |

---

## The 4 Demo Parts

1. **Part 1 — 3D Vector-Ball Cube & Water Reflection**
   - Perspective-projected, painter-Z-sorted **3D Vector-Ball Cube** (`$D01B` depth priority weaving spheres in front of and behind text), Double-IRQ stabilized **32-line sine copper raster bars**, live 3-channel SID VU equalizer, and bold `1x2` scroller (`devils_collection_25_y`) with a real-time vertically mirrored water reflection.
2. **Part 2 — Real-Time 6510 3D Perspective Wireframe & 2x2 Multicolor Font**
   - 3-axis perspective **3D Diamond-Octahedron Wireframe** rasterized live on the 6510 CPU into a `2x2` quadrant subpixel canvas (`17` binary-subdivided points per edge + dirty-cell erase for 50 FPS), flanked by 8 spinning 3D gyro-stars, above a giant **`2x2` (`16x16`) multicolor chiselled bevel scroller** (`shackled_xy_multi`).
3. **Part 3 — 3D Perspective Radial Vortex Tunnel & Flying "SUNRIDER" Sprites**
   - Polar `(angle, 1/z)` **3D Perspective Vortex Tunnel** shaded across 360 character cells using a 32-step periodic Bayer-dither ramp, while 8 chiselled multicolor **`S-U-N-R-I-D-E-R`** sprites undulate in a 3D sine wave above the `2x2` multicolor scroller.
4. **Part 4 — 3D DNA Double-Helix & Hall-of-Fame Greetings Finale**
   - Music-energized copper plasma bars, perspective Z-sorted **3D Rotating DNA Double-Helix**, typewriter-wiped scene greetings pages (`geometrisch_4` & `scrap_writer_iii_16`), live 3-voice SID VU meter, `2x2` multicolor scroller, and reverse `1x1` mini-scroller.

## Building from Source

```bash
npm install --prefix tools

# Build & verify "Delta +4 / Cool Times II" (6-Part Demo -> sunriders_cooltimes.d64)
python build_4.py
python tools/verify_4.py

# Build & verify "Anno 2026" (6-Part Demo -> sunriders_2026.d64)
python build_2026.py
python tools/verify_2026.py

# Build & verify "Solar Overdrive" (4-Part Demo -> sunriders_intro.d64)
python build.py
python tools/verify_c64.py
```
