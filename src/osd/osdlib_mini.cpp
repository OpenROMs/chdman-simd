// Minimal OSD library for the standalone tool build.
// MAME's full osdlib_unix.cpp pulls in SDL, which chdman does not need;
// osd_getenv is the only symbol the extracted OSD core requires.

#include "osdcore.h"

#include <cstdlib>

const char *osd_getenv(const char *name)
{
    return std::getenv(name);
}
