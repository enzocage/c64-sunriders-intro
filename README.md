# The Sunriders — "Solar Overdrive" 4-Part 3D C64 Demo (`D64`)

Multi-part **Commodore 64 (PAL, 6510 Assembler)** trackmo/demo for **The Sunriders**, featuring real-time 3D animations, four authentic C64 demoscene fonts, and **Felix Schmidt's** 1987 SID soundtrack ***Deadhead***.

![The Sunriders Solar Overdrive 4-Part 3D Demo](build/showcase_4parts.png)

## Quick Start (Emulator & Real C64)

- **1541 Disk Image:** [`sunriders_intro.d64`](sunriders_intro.d64) (`174,848` bytes, 35 tracks)
- **Standalone PRG:** [`build/sunriders_intro.prg`](build/sunriders_intro.prg) (`$0801` BASIC `10 SYS 2064` stub)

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
python build.py
python tools/verify_c64.py
```
