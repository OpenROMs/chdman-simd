# Changelog

## v1.0.0 — 2026-12-09

First release of the standalone `chdman-simd` build for OpenROM.

- Ported the CHDMAN_SIMD patchset from MAME 0.286 to the MAME 0.289
  `OpenROMs/chdman` extraction:
  - triple-buffered verify pipeline using the OSD work queue;
  - runtime-dispatched SHA-1 (SSE2, SSSE3, AVX2 byte-swap, SHA-NI);
  - CRC16 slice-by-16;
  - persistent LZMA encoder;
  - two-pass FLAC encoding;
  - `FILE_FLAG_SEQUENTIAL_SCAN` on Windows read-only opens.
- Added zlib-ng for **inflate only**; stock zlib remains the deflate
  implementation so `.chd` output stays byte-identical.
- Defined `LSB_FIRST`, fixing incorrect SHA-1 fields written by the upstream
  standalone extraction on little-endian hosts. Payloads are unchanged; only
  the 40-byte SHA-1 header pair differs from the official v1.0.0 binary.
- Bounded the verify pipeline to ~32 MiB per slot so 1 MiB hunks stay cache
  friendly and memory use stays flat.
- Added x86_64 release builds for Linux, Windows, and macOS.
- Added deterministic byte-identical verification against a same-flags
  reference `chdman`.
