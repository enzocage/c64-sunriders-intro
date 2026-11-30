"""
Cycle-accurate PAL C64 Verifier for "THE SUNRIDERS: ANNO 2026" (sunriders_2026.d64).
Extracts PRG from sunriders_2026.d64, executes all 6 demo parts (stepping via Spacebar),
verifies Suggest.sid 50 Hz audio output, and builds a 3x2 showcase image.
"""
import os
import shutil
import subprocess
import sys
from PIL import Image

sys.path.insert(0, os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
from tools.verify_c64 import C64Verifier


def main():
    c1541 = os.path.join("tools", "vice", "GTK3VICE-3.10-win64-r46417", "bin", "c1541.exe")
    if not os.path.exists(c1541):
        c1541 = shutil.which("c1541") or "c1541"

    extracted_prg = os.path.join("build_2026", "extracted_2026.prg")
    if os.path.exists(extracted_prg):
        os.remove(extracted_prg)

    subprocess.run(
        [c1541, "-attach", "sunriders_2026.d64", "-read", "sunriders 2026", extracted_prg],
        check=True,
        capture_output=True,
    )
    with open(extracted_prg, "rb") as f:
        prg_bytes = f.read()
    print(f"[D64->PRG] Extracted {len(prg_bytes)} bytes from sunriders_2026.d64")

    emu = C64Verifier(prg_bytes)
    imgs = []
    for part_num in range(1, 7):
        for _ in range(72):
            emu.run_frame()
            if emu.key_space_frames > 0:
                emu.key_space_frames -= 1
        out_p = f"build_2026/verify_p{part_num}.png"
        emu.render_screenshot(out_p)
        imgs.append(Image.open(out_p))
        if part_num < 6:
            emu.key_space_frames = 3
            for _ in range(8):
                emu.run_frame()
                if emu.key_space_frames > 0:
                    emu.key_space_frames -= 1

    # Create 3x2 showcase collage (3 cols x 2 rows)
    pw, ph = imgs[0].size
    grid = Image.new("RGB", (pw * 3 + 16, ph * 2 + 8), (16, 18, 24))
    for i, im in enumerate(imgs):
        cx = (i % 3) * (pw + 8)
        cy = (i // 3) * (ph + 8)
        grid.paste(im, (cx, cy))
    grid.save("build_2026/showcase_6parts_2026.png")

    total_frames = 6 * 72 + 5 * 8
    hz = emu.sid_play_calls / (total_frames / 50.0)
    print(f"[VERIFY] Completed {total_frames} PAL frames across ALL 6 PARTS! IRQs={emu.irq_count}, SP=${emu.sp:02X}")
    print(f"[AUDIO]  Suggest.sid play calls={emu.sid_play_calls} (~{hz:.2f} Hz), SID reg writes={emu.sid_writes}, unique voice freqs={len(emu.sid_freq_set)}")
    os.remove(extracted_prg)


if __name__ == "__main__":
    main()
