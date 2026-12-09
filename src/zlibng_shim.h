/* See zlibng_shim.c. These wrappers use zlib-ng for inflate only. */
#ifndef CHDMAN_ZLIBNG_SHIM_H
#define CHDMAN_ZLIBNG_SHIM_H

#include <zlib.h>

#ifdef __cplusplus
extern "C" {
#endif

int chdsimd_inflateInit2(z_stream *strm, int window_bits);
int chdsimd_inflate(z_stream *strm, int flush);
int chdsimd_inflateEnd(z_stream *strm);
int chdsimd_inflateReset(z_stream *strm);

#ifdef __cplusplus
}
#endif

#endif
