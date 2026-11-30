"""
Build script for "The Sunriders" C64 Intro.
1. Runs build_assets.py
2. Assembles src/sunriders_intro.asm with c64jasm -> build/sunriders_intro.prg
3. Packages sunriders_intro.d64 using VICE c1541.exe and validates the disk image
"""
import os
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


def main():
    # 1. Generate binary assets & tables
    run([sys.executable, "build_assets.py"])

    # 2. Assemble PRG with c64jasm
    c64jasm_cli = os.path.join("tools", "node_modules", "c64jasm", "dist", "src", "cli.js")
    prg_path = os.path.join("build", "sunriders_intro.prg")
    labels_path = os.path.join("build", "labels.txt")
    run([
        "node",
        c64jasm_cli,
        "--out", prg_path,
        "--dump-labels", labels_path,
        os.path.join("src", "sunriders_intro.asm"),
    ])

    with open(prg_path, "rb") as f:
        prg = f.read()
    load_addr = struct.unpack("<H", prg[:2])[0]
    end_addr = load_addr + len(prg) - 2
    print(f"[PRG] {prg_path}: {len(prg)} bytes (${load_addr:04X}..${end_addr:04X})")
    assert load_addr == 0x0801, f"Expected load addr $0801, got ${load_addr:04X}"
    assert end_addr < 0xA000, f"PRG end ${end_addr:04X} must stay below $A000 BASIC ROM!"

    # 3. Create authentic D64 disk image via VICE c1541
    import shutil
    c1541 = os.path.join("tools", "vice", "GTK3VICE-3.10-win64-r46417", "bin", "c1541.exe")
    if not os.path.exists(c1541):
        c1541 = shutil.which("c1541") or "c1541"
    d64_path = "sunriders_intro.d64"
    if os.path.exists(d64_path):
        os.remove(d64_path)

    run([
        c1541,
        "-format", "the sunriders,sr", "d64", d64_path,
        "-attach", d64_path,
        "-write", prg_path, "sunriders intro",
    ])

    # Add classic 0-block DEL directory art lines right after the main PRG entry
    add_dir_notes(d64_path, [
        "----------------",
        "COOL TIMES II",
        "FELIX SCHMIDT 87",
        "----------------",
        "LOAD \"*\",8,1 RUN",
    ])

    # Validate & list D64 via c1541
    run([c1541, "-attach", d64_path, "-validate"])
    run([c1541, "-attach", d64_path, "-list"])

    d64_size = os.path.getsize(d64_path)
    print(f"[D64] Successfully built {d64_path} ({d64_size} bytes)")
    assert d64_size == 174848, f"Expected standard 35-track D64 (174848 B), got {d64_size}"


def add_dir_notes(d64_path, notes):
    """Append clean 0-block locked DEL ($80) scene notes into Track 18 Sector 1 directory."""
    with open(d64_path, "r+b") as f:
        data = bytearray(f.read())
        # Track 18 Sector 1 offset: tracks 1..17 have 21 sectors = 357 sectors; +1 for S1 = 358
        dir_off = (17 * 21 + 1) * 256
        slot = 1  # Slot 0 is "SUNRIDERS INTRO" PRG
        for text in notes:
            if slot >= 8:
                break
            ent_off = dir_off + slot * 32
            if data[ent_off + 2] != 0x00:
                slot += 1
                continue
            data[ent_off + 2] = 0x80  # Closed/Locked DEL entry (0 blocks)
            data[ent_off + 3] = 0x00  # Track 0
            data[ent_off + 4] = 0x00  # Sector 0
            raw_name = text.upper().encode("ascii")[:16].ljust(16, b"\xA0")
            data[ent_off + 5 : ent_off + 21] = raw_name
            data[ent_off + 30] = 0x00
            data[ent_off + 31] = 0x00
            slot += 1
        f.seek(0)
        f.write(data)


if __name__ == "__main__":
    main()
