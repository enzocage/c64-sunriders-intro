"""
Build script for Sunriders Demo #4: "COOL TIMES OVERDRIVE" (6-Part C64 Demo -> sunriders_cooltimes.d64).
Keeps sunriders_intro.d64 and sunriders_2026.d64 untouched!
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
    run([sys.executable, "build_assets_4.py"])

    c64jasm_cli = os.path.join("tools", "node_modules", "c64jasm", "dist", "src", "cli.js")
    prg_path = os.path.join("build_4", "sunriders_cooltimes.prg")
    labels_path = os.path.join("build_4", "labels.txt")
    run([
        "node", c64jasm_cli,
        "--out", prg_path,
        "--dump-labels", labels_path,
        os.path.join("src_4", "sunriders_cooltimes.asm"),
    ])

    with open(prg_path, "rb") as f:
        prg = f.read()
    load_addr = struct.unpack("<H", prg[:2])[0]
    end_addr = load_addr + len(prg) - 2
    print(f"[PRG] {prg_path}: {len(prg)} bytes (${load_addr:04X}..${end_addr:04X})")
    assert load_addr == 0x0801 and end_addr <= 0xCC00

    # Verify non-overlapping segment boundaries in labels.txt (format: "ADDR ... NAME")
    labels = {}
    with open(labels_path, "r", encoding="utf-8") as f:
        for line in f:
            parts = line.split()
            if len(parts) >= 3:
                try:
                    labels[parts[2]] = int(parts[0], 16)
                except ValueError:
                    pass
    st_end = labels.get("scrolltexts_end", 0)
    print(f"[CHECK] scrolltexts_end=${st_end:04X} (must be <= $3800 HOTLINE_TAB)")
    assert 0 < st_end <= 0x3800, f"Code+Tables overflowed into HOTLINE_TAB ($3800): ${st_end:04X}"

    c1541 = os.path.join("tools", "vice", "GTK3VICE-3.10-win64-r46417", "bin", "c1541.exe")
    if not os.path.exists(c1541):
        c1541 = shutil.which("c1541") or "c1541"

    d64_path = "sunriders_cooltimes.d64"
    if os.path.exists(d64_path):
        os.remove(d64_path)

    run([
        c1541,
        "-format", "sunriders iv,04", "d64", d64_path,
        "-attach", d64_path,
        "-write", prg_path, "sunriders iv",
    ])

    add_dir_notes(d64_path, [
        "----------------",
        "SUNRIDERS DEMO 4",
        "6 PARTS + 8 LOGO",
        "COOL TIMES II   ",
        "BALLBLAZ+HOTLINE",
    ])

    run([c1541, "-attach", d64_path, "-validate"])
    run([c1541, "-attach", d64_path, "-list"])
    print(f"[D64] Successfully built {d64_path} ({os.path.getsize(d64_path)} bytes)")


if __name__ == "__main__":
    main()
