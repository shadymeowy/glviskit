"""Build the glviskit extension against a prebuilt glviskit_c bundle.

GLVISKIT_LIB_DIR must name a directory holding the static bundle for the target;
docker/build.sh produces them. Nothing here builds the C++ library, so a wheel
needs only a compiler and Cython.

For cross-built wheels the target and its CPython are described by
GLVISKIT_TARGET_PLATFORM, GLVISKIT_PYTHON_INCLUDE, GLVISKIT_PYTHON_LIBDIR and
GLVISKIT_PYTHON_LIB.
"""

import os
import sys
from pathlib import Path

from Cython.Build import cythonize
from setuptools import Extension, setup

ROOT = Path(__file__).resolve().parent

MACOS_FRAMEWORKS = [
    "Cocoa", "IOKit", "CoreVideo", "CoreAudio", "AudioToolbox", "AVFoundation",
    "CoreHaptics", "CoreMedia", "GameController", "ForceFeedback", "Metal",
    "QuartzCore", "Carbon", "CoreFoundation", "UniformTypeIdentifiers", "OpenGL",
]

WINDOWS_LIBRARIES = [
    "user32", "gdi32", "winmm", "imm32", "ole32", "oleaut32", "version", "uuid",
    "advapi32", "setupapi", "shell32", "cfgmgr32", "opengl32",
]


def environment_path(name):
    value = os.environ.get(name)
    return Path(value).resolve() if value else None


def bundle_dir():
    directory = environment_path("GLVISKIT_LIB_DIR")
    if directory is None:
        raise SystemExit("set GLVISKIT_LIB_DIR to a directory holding the glviskit_c bundle")
    if not directory.is_dir():
        raise SystemExit(f"GLVISKIT_LIB_DIR does not exist: {directory}")
    return directory


target = os.environ.get("GLVISKIT_TARGET_PLATFORM", sys.platform)
python_include = environment_path("GLVISKIT_PYTHON_INCLUDE")
python_libdir = environment_path("GLVISKIT_PYTHON_LIBDIR")
python_lib = os.environ.get("GLVISKIT_PYTHON_LIB")

include_dirs = [str(ROOT / "include"), str(ROOT / "python" / "src")]
if python_include is not None:
    include_dirs.append(str(python_include))

library_dirs = [str(bundle_dir())]
if python_libdir is not None:
    library_dirs.append(str(python_libdir))

libraries = ["glviskit_c_bundle"]
extra_link_args = []

if target == "darwin":
    extra_link_args = [argument for name in MACOS_FRAMEWORKS for argument in ("-framework", name)]
elif target == "win32":
    libraries += WINDOWS_LIBRARIES

# the interpreter is only linked explicitly when cross-building
if python_lib is not None:
    libraries.append(python_lib)

# appended after the interpreter's own CFLAGS, which carry -g on some builds
EXTRA_COMPILE_ARGS = ["-O3", "-g0"]

extension = Extension(
    "glviskit",
    sources=["python/src/glviskit.pyx"],
    include_dirs=include_dirs,
    library_dirs=library_dirs,
    libraries=libraries,
    define_macros=[("GLVISKIT_C_STATIC", "1")],
    language="c++",
    extra_compile_args=EXTRA_COMPILE_ARGS,
    extra_link_args=extra_link_args,
)

setup(
    ext_modules=cythonize([extension], language_level=3),
    package_data={"": ["glviskit.pyi", "py.typed"]},
)
