#!/usr/bin/env python3
"""Generate deterministic images used by verify-byte-identical.sh."""
import os
import struct
import sys

out = sys.argv[1]
os.makedirs(out, exist_ok=True)


def mode1_sector(lba, seed):
    sync = b"\x00" + b"\xff" * 10 + b"\x00"
    header = bytes([(lba // 75) // 60, (lba // 75) % 60, lba % 75, 0x01])
    r = seed + lba * 2654435761
    buf = bytearray(2048)
    for i in range(0, 2048, 4):
        r = (r * 6364136223846793005 + 1442695040888963407) & 0xFFFFFFFFFFFFFFFF
        buf[i:i + 4] = struct.pack("<I", (r >> 32) & 0xFFFFFFFF)
    for i in range(0, 2048, 97):
        buf[i:i + 60] = b"OPENROM-CHDMAN-SIMD-TEST-" * 2 + b"\x00" * 8
    return sync + header + b"\x00" * 8 + bytes(buf) + b"\x00" * (2352 - 12 - 8 - 2048)


n_sectors = 4000
with open(os.path.join(out, "track1.bin"), "wb") as f:
    for lba in range(n_sectors):
        f.write(mode1_sector(lba, 0x123456789ABCDEF0))

frames = 44100
pcm = bytearray()
r = 0xDEADBEEF
for i in range(frames * 2):
    r = (r * 1103515245 + 12345) & 0x7FFFFFFF
    v = ((i * 137) % 5000) + ((r % 200) - 100)
    pcm += struct.pack("<h", max(-32768, min(32767, v)))
wav = b"RIFF" + struct.pack("<I", 36 + len(pcm)) + b"WAVE"
wav += b"fmt " + struct.pack("<IHHIIHH", 16, 1, 2, 44100, 44100 * 4, 4, 16)
wav += b"data" + struct.pack("<I", len(pcm)) + pcm
with open(os.path.join(out, "track2.wav"), "wb") as f:
    f.write(wav)

with open(os.path.join(out, "game.cue"), "w", newline="\n") as f:
    f.write('FILE "track1.bin" BINARY\n  TRACK 01 MODE1/2352\n    INDEX 01 00:00:00\n')
    f.write('FILE "track2.wav" WAVE\n  TRACK 02 AUDIO\n    INDEX 01 00:00:00\n')
with open(os.path.join(out, "data.cue"), "w", newline="\n") as f:
    f.write('FILE "track1.bin" BINARY\n  TRACK 01 MODE1/2352\n    INDEX 01 00:00:00\n')

hd = bytearray(16 * 1024 * 1024)
r = 0xC0FFEE
for i in range(0, len(hd), 4):
    r = (r * 6364136223846793005 + 1442695040888963407) & 0xFFFFFFFFFFFFFFFF
    hd[i:i + 4] = struct.pack("<I", (r >> 32) & 0xFFFFFFFF)
for i in range(0, len(hd), 4096):
    hd[i:i + 2048] = bytes([(i // 4096) & 0xFF]) * 2048
with open(os.path.join(out, "disk.raw"), "wb") as f:
    f.write(hd)

n = 24 * 1024 * 1024
dvd = bytearray(n)
r = 0xFEEDFACE
for i in range(0, n, 4):
    r = (r * 6364136223846793005 + 1442695040888963407) & 0xFFFFFFFFFFFFFFFF
    dvd[i:i + 4] = struct.pack("<I", (r >> 32) & 0xFFFFFFFF)
pat = b"OPENROM-DVD-SIMD-TEST-"
for i in range(0, n, 2048):
    dvd[i:i + 1024] = (pat * 64)[:1024]
with open(os.path.join(out, "dvd.iso"), "wb") as f:
    f.write(dvd)

print(f"test images written to {out}")
