cmake_minimum_required(VERSION 3.20)
project(chdman-simd LANGUAGES C CXX)

if(MINGW)
    # CMake probes libssp with -Wl,-Bdynamic, which otherwise makes the
    # implicit libstdc++/winpthread links dynamic.  Re-assert static mode
    # after the standard libraries so the executable has no mingw DLL deps.
    set(CMAKE_CXX_STANDARD_LIBRARIES "${CMAKE_CXX_STANDARD_LIBRARIES} -static -static-libgcc -static-libstdc++ -Wl,-Bstatic")
endif()

set(CMAKE_CXX_STANDARD 20)
set(CMAKE_CXX_STANDARD_REQUIRED ON)
set(CMAKE_CXX_EXTENSIONS OFF)
set(CMAKE_C_STANDARD 99)

if(NOT CMAKE_BUILD_TYPE AND NOT CMAKE_CONFIGURATION_TYPES)
    set(CMAKE_BUILD_TYPE Release CACHE STRING "Build type" FORCE)
endif()

set(BUILD_SHARED_LIBS OFF CACHE BOOL "" FORCE)

# ---------------------------------------------------------------- system deps
# Stock zlib is REQUIRED: it compresses every deflate hunk, and zlib-ng's
# deflate output differs, which would break byte-identical .chd output.
# zlib-ng is added separately below for inflate only.
if(WIN32)
    set(ZLIB_USE_STATIC_LIBS ON)
endif()
find_package(ZLIB QUIET)
if(NOT ZLIB_FOUND)
    include(FetchContent)
    set(ZLIB_BUILD_EXAMPLES OFF CACHE BOOL "" FORCE)
    FetchContent_Declare(zlib
        URL https://github.com/madler/zlib/archive/refs/tags/v1.3.1.tar.gz
        DOWNLOAD_EXTRACT_TIMESTAMP TRUE)
    FetchContent_MakeAvailable(zlib)
    if(NOT TARGET ZLIB::ZLIB)
        add_library(ZLIB::ZLIB ALIAS zlibstatic)
    endif()
endif()
find_package(Threads REQUIRED)

if(UNIX AND NOT APPLE)
    find_library(UTIL_LIBRARY util REQUIRED)
endif()

# ------------------------------------------------------------ zlib-ng inflate
# ZLIB_COMPAT gives us the zlib API; the symbol prefix keeps it linkable
# alongside (and distinct from) the stock zlib used for compression.
if(CMAKE_SYSTEM_PROCESSOR MATCHES "^(x86_64|AMD64|amd64|x86_64h)$")
    set(CHDMAN_SIMD_X86 ON)
endif()

if(CHDMAN_SIMD_X86)
    include(FetchContent)
    set(ZLIB_COMPAT ON CACHE BOOL "" FORCE)
    # Windows' FindZLIB can define concrete zlib/zlibstatic targets; zlib-ng's
    # compatibility aliases would collide with them.
    set(ZLIB_ALIASES OFF CACHE BOOL "" FORCE)
    set(ZLIB_SYMBOL_PREFIX "zng_" CACHE STRING "" FORCE)
    set(ZLIB_ENABLE_TESTS OFF CACHE BOOL "" FORCE)
    set(WITH_GTEST OFF CACHE BOOL "" FORCE)
    set(WITH_BENCHMARKS OFF CACHE BOOL "" FORCE)
    set(WITH_NATIVE_INSTRUCTIONS OFF CACHE BOOL "" FORCE)
    set(WITH_OPTIM ON CACHE BOOL "" FORCE)
    FetchContent_Declare(zlibng
        URL https://github.com/zlib-ng/zlib-ng/archive/refs/tags/2.3.3.tar.gz
        DOWNLOAD_EXTRACT_TIMESTAMP TRUE)
    FetchContent_MakeAvailable(zlibng)

    add_library(chdsimd_zlibng STATIC src/zlibng_shim.c)
    target_link_libraries(chdsimd_zlibng PRIVATE zlib-ng-static)
    # BEFORE ensures the generated ZLIB_COMPAT zlib.h wins over /usr/include.
    target_include_directories(chdsimd_zlibng BEFORE PRIVATE
        ${zlibng_BINARY_DIR}
        ${zlibng_SOURCE_DIR})
endif()

# ------------------------------------------------------------ vendored deps
# 7-Zip SDK: MAME ships no CMake build for it, so the target is defined here.
# Source list and defines mirror MAME's scripts/src/3rdparty.lua.
file(GLOB LZMA_SOURCES CONFIGURE_DEPENDS ${CMAKE_CURRENT_SOURCE_DIR}/vendor/lzma/C/*.c)
add_library(lzma STATIC ${LZMA_SOURCES})
target_include_directories(lzma PUBLIC ${CMAKE_CURRENT_SOURCE_DIR}/vendor/lzma)
target_compile_definitions(lzma PUBLIC Z7_PPMD_SUPPORT Z7_ST)

set(BUILD_CXXLIBS OFF CACHE BOOL "" FORCE)
set(BUILD_PROGRAMS OFF CACHE BOOL "" FORCE)
set(BUILD_EXAMPLES OFF CACHE BOOL "" FORCE)
set(BUILD_TESTING OFF CACHE BOOL "" FORCE)
set(BUILD_DOCS OFF CACHE BOOL "" FORCE)
set(WITH_OGG OFF CACHE BOOL "" FORCE)
set(INSTALL_MANPAGES OFF CACHE BOOL "" FORCE)
set(INSTALL_PKGCONFIG_MODULES OFF CACHE BOOL "" FORCE)
set(INSTALL_CMAKE_CONFIG_MODULE OFF CACHE BOOL "" FORCE)
add_subdirectory(vendor/flac)

set(ZSTD_BUILD_PROGRAMS OFF CACHE BOOL "" FORCE)
set(ZSTD_BUILD_CONTRIB OFF CACHE BOOL "" FORCE)
set(ZSTD_BUILD_TESTS OFF CACHE BOOL "" FORCE)
set(ZSTD_BUILD_SHARED OFF CACHE BOOL "" FORCE)
set(ZSTD_BUILD_STATIC ON CACHE BOOL "" FORCE)
add_subdirectory(vendor/zstd/build/cmake)

set(UTF8PROC_INSTALL OFF CACHE BOOL "" FORCE)
set(UTF8PROC_ENABLE_TESTING OFF CACHE BOOL "" FORCE)
add_subdirectory(vendor/utf8proc)

# ------------------------------------------------------------------- chdman
add_executable(chdman
    src/chdman.cpp

    src/util/chd.cpp
    src/util/chdcodec.cpp
    src/util/huffman.cpp
    src/util/flac.cpp
    src/util/avhuff.cpp
    src/util/aviio.cpp
    src/util/bitmap.cpp
    src/util/palette.cpp
    src/util/vbiparse.cpp
    src/util/hashing.cpp
    src/util/hash.cpp
    src/util/md5.cpp
    src/util/strformat.cpp
    src/util/path.cpp
    src/util/corefile.cpp
    src/util/corealloc.cpp
    src/util/corestr.cpp
    src/util/coreutil.cpp
    src/util/ioprocs.cpp
    src/util/ioprocsstream.cpp
    src/util/ioprocsfilter.cpp
    src/util/unicode.cpp
    src/util/timeconv.cpp
    src/util/cdrom.cpp
    src/util/dvdrom.cpp
    src/util/vecstream.cpp

    src/osd/osdcore.cpp
    src/osd/osdsync.cpp
    src/osd/strconv.cpp

    src/version.cpp
)

target_include_directories(chdman PRIVATE
    src
    src/util
    src/osd
    vendor
)

if(WIN32)
    target_sources(chdman PRIVATE
        src/osd/winfile.cpp
        src/osd/winptty.cpp
        src/osd/winsocket.cpp
        src/osd/windir.cpp
        src/osd/winutil.cpp
        src/osd/osdlib_win.cpp
    )
    target_compile_definitions(chdman PRIVATE
        CRLF=3
        UNICODE
        _UNICODE
        NOMINMAX
        WIN32_LEAN_AND_MEAN
        _CRT_SECURE_NO_WARNINGS
    )
else()
    target_sources(chdman PRIVATE
        src/osd/posixfile.cpp
        src/osd/posixsocket.cpp
        src/osd/posixptty.cpp
        src/osd/osdlib_mini.cpp
    )
    target_compile_definitions(chdman PRIVATE CRLF=2)
endif()

target_compile_definitions(chdman PRIVATE
    _FILE_OFFSET_BITS=64
    _GNU_SOURCE
    CHDMAN_SIMD=1
    CHDMAN_SIMD_VERSION="1.0.0"
    UTIL_SHA1_USE_SSE2=1
    HAVE_LZMA_ASM=0
)

include(TestBigEndian)
test_big_endian(CHDMAN_BIG_ENDIAN)
if(NOT CHDMAN_BIG_ENDIAN)
    target_compile_definitions(chdman PRIVATE LSB_FIRST)
endif()

if(CHDMAN_SIMD_X86)
    target_compile_definitions(chdman PRIVATE CHDMAN_SIMD_ZLIBNG=1)
endif()

# Compile the hash implementation with the ISA extensions whose runtime
# dispatch lives inside it. Baseline code elsewhere stays SSE2-only.
if(CHDMAN_SIMD_X86)
    if(MSVC)
        set(CHDMAN_HASH_FLAGS "/arch:AVX2")
        set(CHDMAN_COMPILED_SSSE3 1)
        set(CHDMAN_COMPILED_AVX2 1)
        set(CHDMAN_COMPILED_SHANI 0)
    else()
        include(CheckCXXCompilerFlag)
        set(CHDMAN_HASH_FLAGS "")
        set(CHDMAN_COMPILED_SSSE3 0)
        set(CHDMAN_COMPILED_AVX2 0)
        set(CHDMAN_COMPILED_SHANI 0)
        foreach(flag -mssse3 -mavx2 -msha)
            string(MAKE_C_IDENTIFIER "CHDMAN_FLAG${flag}" flag_var)
            check_cxx_compiler_flag(${flag} ${flag_var})
            if(${flag_var})
                list(APPEND CHDMAN_HASH_FLAGS ${flag})
                if(flag STREQUAL "-mssse3")
                    set(CHDMAN_COMPILED_SSSE3 1)
                elseif(flag STREQUAL "-mavx2")
                    set(CHDMAN_COMPILED_AVX2 1)
                elseif(flag STREQUAL "-msha")
                    set(CHDMAN_COMPILED_SHANI 1)
                endif()
            endif()
        endforeach()
    endif()
    set_source_files_properties(src/util/hashing.cpp PROPERTIES
        COMPILE_OPTIONS "${CHDMAN_HASH_FLAGS}")
    target_compile_definitions(chdman PRIVATE
        CHDMAN_SIMD_COMPILED_SSSE3=${CHDMAN_COMPILED_SSSE3}
        CHDMAN_SIMD_COMPILED_AVX2=${CHDMAN_COMPILED_AVX2}
        CHDMAN_SIMD_COMPILED_SHANI=${CHDMAN_COMPILED_SHANI}
    )
endif()

target_link_libraries(chdman PRIVATE
    ZLIB::ZLIB
    lzma
    FLAC
    libzstd_static
    utf8proc
    Threads::Threads
)

set_target_properties(chdman PROPERTIES OUTPUT_NAME chdman-simd)

if(CHDMAN_SIMD_X86)
    target_link_libraries(chdman PRIVATE chdsimd_zlibng)
endif()

if(UTIL_LIBRARY)
    target_link_libraries(chdman PRIVATE ${UTIL_LIBRARY})
endif()

if(WIN32)
    target_link_libraries(chdman PRIVATE ws2_32 shlwapi)
    if(MSVC)
        target_link_libraries(chdman PRIVATE Synchronization)
    endif()
endif()
