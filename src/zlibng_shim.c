/*
 * zlib-ng inflate shim.
 *
 * The CHD container stores deflate streams. zlib-ng's deflate produces
 * different (but valid) bytes than stock zlib, so using it for compression
 * would break byte-identical .chd output. We therefore keep stock zlib for
 * deflate and route only inflate through zlib-ng, where its AVX2/SSSE3
 * dispatch is what the original patchset measured (-76% CPU on inflate).
 *
 * This translation unit is compiled against zlib-ng's ZLIB_COMPAT header
 * built with ZLIB_SYMBOL_PREFIX=zng_, which renames every public symbol to
 * zng_*. The rest of chdman continues to use the system zlib.
 */

#include <zlib.h>

int chdsimd_inflateInit2(z_stream *strm, int window_bits)
{
	return inflateInit2(strm, window_bits);
}

int chdsimd_inflate(z_stream *strm, int flush)
{
	return inflate(strm, flush);
}

int chdsimd_inflateEnd(z_stream *strm)
{
	return inflateEnd(strm);
}

int chdsimd_inflateReset(z_stream *strm)
{
	return inflateReset(strm);
}
