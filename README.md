# chdman-simd

A SIMD- and pipeline-optimized build of MAME's **chdman** (Compressed Hunks of
Data manager), targeting **x86_64** Linux, Windows, and macOS. It is a drop-in
replacement for the standalone [`OpenROMs/chdman`](https://github.com/OpenROMs/chdman)
binary, producing **byte-identical CHD payloads** while verifying and
decompressing substantially faster.

`chdman-simd` is the optional turbo backend for **SIMD Mode** in
[OpenROM](https://github.com/M5Devs/OpenROM). It is a separate executable from
the standard `chdman`, so default/minimal installs are unchanged.

## Upstream credit

This repository is a clean standalone port, **not a GitHub fork**. It combines:

| Component | Source | Notes |
|---|---|---|
| Base `chdman` | [MAME 0.289](https://github.com/mamedev/mame/tree/mame0289) via [`OpenROMs/chdman` v1.0.0](https://github.com/OpenROMs/chdman/tree/v1.0.0) (commit `d513f7f`) | MAME source extraction; per-file BSD-3-Clause headers retained |
| SIMD/pipeline patchset | [`ClausValcaTD/chdman-simd`](https://github.com/ClausValcaTD/chdman-simd) (fork of [`grouik1er-coder/chdman-simd`](https://github.com/grouik1er-coder/chdman-simd)) | Original MAME **0.286** patchset, ported to the 0.289 layout |
| `zlib-ng` | [zlib-ng 2.3.3](https://github.com/zlib-ng/zlib-ng) | Inflate only, see below |
| 7-Zip LZMA SDK | [7-Zip SDK](https://www.7-zip.org/sdk.html) | Already vendored by MAME; public domain |
| FLAC / zstd / utf8proc | Vendored by MAME | See `LICENSES.md` |

The original patchset's measurements (Intel i5-6200U, 2C/4T, Windows 11,
`kinst2.chd`, 131 MB LZMA-dominant) reported **11.15 s → 3.26 s (−71%)** for
verification. This port preserves its techniques on the current MAME 0.289
source base.

## Optimizations

| Area | Change |
|---|---|
| Verify pipeline | Triple-buffered (`N_SLOTS = 3`) OSD work-queue pipeline: decompress batch *N+1* and *N+2* while the main thread hashes batch *N* from hot cache. Batch size is bounded to ~32 MiB per slot so 1 MiB hunks stay cache-friendly. |
| SHA-1 | Runtime CPUID dispatch: scalar → **SSE2** rounds → **SHA-NI** (`_mm_sha1rnds4_epu32`); scalar → **SSSE3** → **AVX2** byte-swap. Accelerated paths are validated against the scalar implementation on first use. |
| CRC16 | Slice-by-16 (16 bytes per iteration instead of 1). |
| zlib inflate | Routed through **zlib-ng** with runtime AVX2/SSSE3 dispatch. Stock zlib is still used for **deflate** (see compatibility below). |
| FLAC | Two encode passes instead of three: little-endian into the destination, big-endian into a scratch buffer, then copy the smaller result. |
| LZMA | Persistent `CLzmaEncHandle` per compressor instance instead of create/destroy per hunk. |
| Windows I/O | `FILE_FLAG_SEQUENTIAL_SCAN` on read-only CHD opens. |
| Endianness | Defines `LSB_FIRST`, which the upstream standalone extraction omitted (see the SHA-1 note below). |

## Compatibility: byte-identical CHDs

The compressor path is unchanged: **stock zlib performs every deflate call**.
zlib-ng's deflate emits different (valid) bytes, so it is deliberately used
**only for inflate**. This keeps compressed hunks and metadata bit-for-bit
identical to a correctly-built standard `chdman`.

Verified on 2026-12-09 with an x86_64 Linux build of MAME 0.289:

| Test | Result |
|---|---|
| `createcd` (`cdlz`, `cdlz,cdfl`, `cdzl`) | **Full-file byte-identical** |
| `createcd` data-only | **Full-file byte-identical** |
| `createhd` (default compression) | **Full-file byte-identical** |
| `createdvd` | **Full-file byte-identical** |
| `createraw` | **Full-file byte-identical** |
| `verify` matrix (`ref` + `chdman-simd` on every CHD) | Pass |
| `extractcd` cross-check (`ref`, `chdman-simd`, standard v1.0.0) | Extracted BIN identical |
| Corrupted CHD | Both binaries reject it |

The reference used for the full-file comparisons is the OpenROMs/chdman source
built with `-DLSB_FIRST`, the define MAME's own build system sets and the
standalone extraction omitted. That isolates this port's changes as the only
delta.

### Important: SHA-1 fix relative to `OpenROMs/chdman` v1.0.0

The official `OpenROMs/chdman` v1.0.0 release was built **without**
`LSB_FIRST`. On little-endian hosts this makes `osdcomm.h` byte-swap
little-endian values and `hashing.cpp` hash native words without the required
swizzle. The release binary is self-consistent (its own `verify` passes), but
it writes **incorrect SHA-1 values** into every CHD header.

`chdman-simd` defines `LSB_FIRST`. Its `Data SHA1` matches `sha1sum` of the
source data (verified: `87f43468…` for a 16 MiB test image), and its compressed
payloads remain **identical** to the official binary. When comparing the two
release files, exactly **40 bytes differ**, at offsets `64..103` — the raw and
overall SHA-1 header fields — and nothing else.

Consequences for OpenROM:

- **Creation and extraction are unaffected.** Both directions work across
  standard and SIMD binaries; the extracted data is identical.
- **Verification is not cross-compatible.** A CHD made by the official
  v1.0.0 binary will fail `chdman-simd verify`, and a CHD made by
  `chdman-simd` will fail the official binary's `verify`. Prefer
  `chdman-simd` for verification when SIMD Mode is enabled, or rebuild the
  standard binary with `-DLSB_FIRST`.

This is a fix, not a regression: the values `chdman-simd` writes are the ones
MAME and other conforming CHD tools expect.

## Performance

Measured on a 4-vCPU x86_64 Linux container (GCC 14, Release), comparing the
same-flags reference build against `chdman-simd`:

| Workload | Reference | `chdman-simd` | Speed-up |
|---|---:|---:|---:|
| `verify`, 256 MiB CHD (LZMA, SHA-bound) | 2.20 s | **0.22 s** | **~10×** |
| `extractraw`, 256 MiB zlib CHD | 2.47 s | **1.89 s** | ~1.3× |

The verify figure is the pipeline's best case (I/O + SHA-1 bound); the
decompression figure is limited by disk writes. Creation remains dominated by
single-threaded LZMA and sees little change. The original patchset's
end-to-end VTune result was **−71%** on a real CD CHD.

## Build

Requirements:

- CMake ≥ 3.20, Ninja or Make
- C++20 compiler (GCC 10+, Clang 12+, MSVC 2022)
- POSIX (Linux/macOS) or Windows
- Stock zlib development headers (CMake fetches zlib 1.3.1 if absent)
- Network access on first configure (CMake fetches `zlib-ng` 2.3.3), or a
  pre-populated `FETCHCONTENT_SOURCE_DIR_ZLIBNG`

```sh
cmake -B build -DCMAKE_BUILD_TYPE=Release
cmake --build build --parallel
./build/chdman-simd --help
```

Windows (Visual Studio 2022):

```powershell
cmake -B build -A x64
cmake --build build --config Release
.\build\Release\chdman-simd.exe --help
```

The startup banner reports the runtime paths selected by the CPU, for example:

```
chdman-simd 1.0.0 - ... [SIMD: SHA1=SHA-NI+AVX2  inflate=zlib-ng(AVX2)  FLAC=optimized  LZMA=C]
```

## Supported platforms

| Platform | Status |
|---|---|
| Linux x86_64 | Built and tested in CI |
| Windows x86_64 | Built in CI (MSVC) |
| macOS x86_64 | Built in CI (Intel runner) |
| ARM64 / other | Builds without SIMD paths; OpenROM falls back to standard `chdman` |

`chdman-simd` is x86_64-only by design. On ARM64, OpenROM keeps using the
standard `chdman` binary.

## Verification

The `scripts/verify-byte-identical.sh` script generates deterministic CD, DVD,
HD, and raw images and compares every output against a reference `chdman`
(`CHDMAN_REF`). It is run by CI on Linux. See the script and
`docs/VERIFICATION.md` for the exact commands and captured results.

## License

The combined work is distributed under the **GNU GPL v2** because it includes
MAME sources. Individual source files retain their original BSD-3-Clause
headers, and the SIMD modifications are released under the same BSD-3-Clause
terms. See [`LICENSE`](LICENSE) and [`LICENSES.md`](LICENSES.md).

MAME is a registered trademark of Gregory Ember. This project is not endorsed
by MAMEdev, OpenROMs, or the original patchset author.
