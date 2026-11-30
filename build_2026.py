"""
Build script for "THE SUNRIDERS: ANNO 2026" (6-Part C64 Demo -> sunriders_2026.d64).
Keeps sunriders_intro.d64 intact under its own filename!
"""
import os
import shutil
import struct
import subprocess
import sys


def run(cmd):
    print(">>", " ".join(cmd))
    res = subprocess.run(cmd, capture_output=True, text=True)
    if res.stdout.strip():
        print(res.stdout.strip())
    if res.stderr.strip():
        print(res.stderr.strip())
    if res.returncode != 0:
        raise RuntimeError(f"Command failed (exit {res.returncode}): {' '.join(cmd)}")
    return res


def add_dir_notes(d64_path, notes):
    with open(d64_path, "r+b") as f:
        data = bytearray(f.read())
        dir_off = (17 * 21 + 1) * 256
        slot = 1
        for text in notes:
            if slot >= 8:
                break
            ent_off = dir_off + slot * 32
            data[ent_off + 2] = 0x80
            data[ent_off + 3] = 0x00
            data[ent_off + 4] = 0x00
            data[ent_off + 5 : ent_off + 21] = text.upper().encode("ascii")[:16].ljust(16, b"\xA0")
            data[ent_off + 30] = 0x00
            data[ent_off + 31] = 0x00
            slot += 1
        f.seek(0)
        f.write(data)


def main():
    run([sys.executable, "build_assets_2026.py"])

    c64jasm_cli = os.path.join("tools", "node_modules", "c64jasm", "dist", "src", "cli.js")
    prg_path = os.path.join("build_2026", "sunriders_2026.prg")
    labels_path = os.path.join("build_2026", "labels.txt")
    run([
        "node", c64jasm_cli,
        "--out", prg_path,
        "--dump-labels", labels_path,
        os.path.join("src_2026", "sunriders_2026.asm"),
    ])

    with open(prg_path, "rb") as f:
        prg = f.read()
    load_addr = struct.unpack("<H", prg[:2])[0]
    end_addr = load_addr + len(prg) - 2
    print(f"[PRG] {prg_path}: {len(prg)} bytes (${load_addr:04X}..${end_addr:04X})")
    assert load_addr == 0x0801 and end_addr < 0xA000

    c1541 = os.path.join("tools", "vice", "GTK3VICE-3.10-win64-r46417", "bin", "c1541.exe")
    if not os.path.exists(c1541):
        c1541 = shutil.which("c1541") or "c1541"

    d64_path = "sunriders_2026.d64"
    if os.path.exists(d64_path):
        os.remove(d64_path)

    run([
        c1541,
        "-format", "sunriders 2026,26", "d64", d64_path,
        "-attach", d64_path,
        "-write", prg_path, "sunriders 2026",
    ])

    add_dir_notes(d64_path, [
        "----------------",
        "ANNO 2026 DEMO!",
        "6-PART SHOWCASE",
        "MUSIC: SUGGEST",
        "FELIX SCHMIDT 87",
    ])

    run([c1541, "-attach", d64_path, "-validate"])
    run([c1541, "-attach", d64_path, "-list"])
    print(f"[D64] Successfully built {d64_path} ({os.path.getsize(d64_path)} bytes)")


if __name__ == "__main__":
    main()
