# Licenses

`chdman-simd` is a combined work built from MAME sources. The repository as a
whole is distributed under **GPL-2.0** (see `LICENSE` and
`docs/legal/GPL-2.0`). Individual files keep the license in their header.

## chdman / MAME sources

| Component | Authors | License |
|---|---|---|
| MAME 0.289 `chdman` and `src/util/*` | MAMEdev and contributors | GPL-2.0 as a whole; individual files are predominantly **BSD-3-Clause** (headers retained) |
| `OpenROMs/chdman` v1.0.0 standalone extraction | OpenROMs contributors | GPL-2.0; per-file BSD-3-Clause headers retained |
| SIMD/pipeline modifications | Grouik (ClausValcaTD), ported by OpenROMs contributors | **BSD-3-Clause**, matching the host files |

Reference: https://github.com/mamedev/mame/tree/mame0289

## CHDMAN_SIMD patchset

- Author: **Grouik** (GitHub: [ClausValcaTD](https://github.com/ClausValcaTD))
- Repository: https://github.com/ClausValcaTD/chdman-simd
- Repository license: **BSD-2-Clause**
- The patchset modifies MAME files that carry BSD-3-Clause headers; the
  modifications here retain those headers.

## Third-party libraries

| Library | Version | License | Source |
|---|---|---|---|
| zlib-ng | 2.3.3 (fetched by CMake) | zlib | https://github.com/zlib-ng/zlib-ng |
| zlib | system, or 1.3.1 fetched | zlib | https://zlib.net |
| 7-Zip LZMA SDK | vendored | Public domain | https://www.7-zip.org/sdk.html |
| FLAC | vendored | BSD-3-Clause (Xiph) | https://xiph.org/flac |
| zstd | vendored | BSD-3-Clause / GPL-2.0 dual | https://github.com/facebook/zstd |
| utf8proc | vendored | MIT | https://github.com/JuliaStrings/utf8proc |
| libutil (Linux) | system | BSD-style | util-linux |

Vendored license texts:

- `vendor/flac/COPYING.Xiph`
- `vendor/zstd/LICENSE`
- `vendor/zstd/COPYING`
- `vendor/utf8proc/LICENSE.md`
- 7-Zip public-domain declaration: `vendor/lzma/C/7zTypes.h`

## Notes

- zlib-ng is used **only for inflate**; stock zlib performs all deflate calls
  so CHD output stays byte-identical to conforming `chdman` builds.
- No MAME ROM data, BIOS images, or copyrighted game content is included.
- "MAME" is a registered trademark of Gregory Ember. This project is not
  endorsed by MAMEdev.
