"""Build the glviskit extension against a prebuilt glviskit_c bundle.

GLVISKIT_LIB_DIR must name a directory holding the static bundle, as built with
-DGLVISKIT_BUILD_STATIC_BUNDLE=ON; a relative path is taken from this file.
"""

import os
import shutil
import sys
from pathlib import Path

from Cython.Build import cythonize
from setuptools import Extension, setup
from setuptools.command.build_ext import build_ext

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


def bundle_dir():
    value = os.environ.get("GLVISKIT_LIB_DIR")
    if not value:
        raise SystemExit("set GLVISKIT_LIB_DIR to a directory holding the glviskit_c bundle")
    directory = (ROOT / value).resolve()
    if not directory.is_dir():
        raise SystemExit(f"GLVISKIT_LIB_DIR does not exist: {directory}")
    return directory


class BuildExt(build_ext):
    # ship the stub next to the extension module
    def run(self):
        super().run()
        shutil.copy(ROOT / "python" / "src" / "glviskit.pyi", self.build_lib)


libraries = ["glviskit_c_bundle"]
extra_compile_args = []
extra_link_args = []

if sys.platform == "darwin":
    extra_link_args = [argument for name in MACOS_FRAMEWORKS for argument in ("-framework", name)]
elif sys.platform == "win32":
    libraries += WINDOWS_LIBRARIES

if sys.platform != "win32":
    extra_compile_args = ["-O3", "-g0"]

extension = Extension(
    "glviskit",
    sources=["python/src/glviskit.pyx"],
    include_dirs=[str(ROOT / "include"), str(ROOT / "python" / "src")],
    library_dirs=[str(bundle_dir())],
    libraries=libraries,
    define_macros=[("GLVISKIT_C_STATIC", "1")],
    language="c++",
    extra_compile_args=extra_compile_args,
    extra_link_args=extra_link_args,
)

setup(
    ext_modules=cythonize([extension], language_level=3),
    cmdclass={"build_ext": BuildExt},
)
