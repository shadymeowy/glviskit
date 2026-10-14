# x86_64-apple-darwin, cross-compiled with zig cc. Needs MACOS_SDK in the environment.

set(CMAKE_SYSTEM_NAME Darwin)
set(CMAKE_SYSTEM_PROCESSOR x86_64)

set(MACOS_SDK "$ENV{MACOS_SDK}")
set(MACOS_FRAMEWORKS "${MACOS_SDK}/System/Library/Frameworks")

find_program(ZIG_EXECUTABLE NAMES zig REQUIRED)

# zig cc turns on UBSan at -O0, so never fall back to an unoptimized build
set(CMAKE_BUILD_TYPE_INIT Release)

# older cmake only looks for the Apple spelling of these
find_program(CMAKE_INSTALL_NAME_TOOL NAMES install_name_tool llvm-install-name-tool REQUIRED)
find_program(CMAKE_OTOOL NAMES otool llvm-otool)

set(CMAKE_C_COMPILER "${ZIG_EXECUTABLE}" cc)
set(CMAKE_CXX_COMPILER "${ZIG_EXECUTABLE}" c++)
set(CMAKE_OBJC_COMPILER "${ZIG_EXECUTABLE}" cc)
set(CMAKE_OBJCXX_COMPILER "${ZIG_EXECUTABLE}" c++)

# zig reads the minimum macOS version from the triple and ignores the
# deployment target, so it has to be spelled out here too. 10.15 is as low as
# zig goes: its compiler-rt only implements @available from there on
set(CMAKE_C_COMPILER_TARGET "x86_64-macos.10.15")
set(CMAKE_CXX_COMPILER_TARGET "x86_64-macos.10.15")
set(CMAKE_OBJC_COMPILER_TARGET "x86_64-macos.10.15")
set(CMAKE_OBJCXX_COMPILER_TARGET "x86_64-macos.10.15")

set(CMAKE_OSX_SYSROOT "${MACOS_SDK}" CACHE PATH "" FORCE)
set(CMAKE_OSX_ARCHITECTURES "x86_64" CACHE STRING "" FORCE)
set(CMAKE_OSX_DEPLOYMENT_TARGET "10.15" CACHE STRING "" FORCE)
set(CMAKE_FIND_ROOT_PATH "${MACOS_SDK}")

# zig does not derive the SDK header and framework paths from the sysroot
set(DARWIN_FLAGS "-g0 -isystem \"${MACOS_SDK}/usr/include\" -iframework \"${MACOS_FRAMEWORKS}\"")
set(CMAKE_C_FLAGS_INIT "${DARWIN_FLAGS}")
set(CMAKE_CXX_FLAGS_INIT "${DARWIN_FLAGS}")
set(CMAKE_OBJC_FLAGS_INIT "${DARWIN_FLAGS}")
set(CMAKE_OBJCXX_FLAGS_INIT "${DARWIN_FLAGS}")

# -L is resolved against the sysroot, -F is not
set(DARWIN_LINK_FLAGS "--sysroot \"${MACOS_SDK}\" -L/usr/lib -F\"${MACOS_FRAMEWORKS}\"")
set(CMAKE_EXE_LINKER_FLAGS_INIT "${DARWIN_LINK_FLAGS}")
set(CMAKE_SHARED_LINKER_FLAGS_INIT "${DARWIN_LINK_FLAGS}")
set(CMAKE_MODULE_LINKER_FLAGS_INIT "${DARWIN_LINK_FLAGS}")

set(CMAKE_AR "${CMAKE_CURRENT_LIST_DIR}/zig-ar-darwin.sh" CACHE FILEPATH "" FORCE)
set(CMAKE_RANLIB "${CMAKE_CURRENT_LIST_DIR}/zig-ranlib-darwin.sh" CACHE FILEPATH "" FORCE)
set(CMAKE_C_COMPILER_AR "${CMAKE_AR}" CACHE FILEPATH "" FORCE)
set(CMAKE_C_COMPILER_RANLIB "${CMAKE_RANLIB}" CACHE FILEPATH "" FORCE)
set(CMAKE_CXX_COMPILER_AR "${CMAKE_AR}" CACHE FILEPATH "" FORCE)
set(CMAKE_CXX_COMPILER_RANLIB "${CMAKE_RANLIB}" CACHE FILEPATH "" FORCE)
set(CMAKE_OBJC_COMPILER_AR "${CMAKE_AR}" CACHE FILEPATH "" FORCE)
set(CMAKE_OBJC_COMPILER_RANLIB "${CMAKE_RANLIB}" CACHE FILEPATH "" FORCE)
set(CMAKE_OBJCXX_COMPILER_AR "${CMAKE_AR}" CACHE FILEPATH "" FORCE)
set(CMAKE_OBJCXX_COMPILER_RANLIB "${CMAKE_RANLIB}" CACHE FILEPATH "" FORCE)

# probes cannot link a macOS binary here
set(CMAKE_TRY_COMPILE_TARGET_TYPE STATIC_LIBRARY)

set(CMAKE_FIND_ROOT_PATH_MODE_PROGRAM BEFORE)
set(CMAKE_FIND_ROOT_PATH_MODE_LIBRARY ONLY)
set(CMAKE_FIND_ROOT_PATH_MODE_INCLUDE ONLY)
