// Minimal OSD library for the standalone tool build on Windows.
// MAME's full OSD library pulls in the GUI, video and input subsystems that
// chdman does not need.  winutil.cpp supplies osd_subst_env() and the Win32
// error/entry helpers; version.cpp supplies build_version.

#include "osdcore.h"

#include <windows.h>

#include <string>

const char *osd_getenv(const char *name)
{
    static thread_local std::string value;

    DWORD const size = GetEnvironmentVariableA(name, nullptr, 0);
    if (!size)
    {
        value.clear();
        return nullptr;
    }

    value.resize(size);
    DWORD const written = GetEnvironmentVariableA(name, value.data(), size);
    if (!written || (written >= size))
    {
        value.clear();
        return nullptr;
    }

    value.resize(written);
    return value.c_str();
}
