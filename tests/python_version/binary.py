import sys

# ty checks a binary against its own python_version (3.12) rather than the
# default toolchain's version (3.11 in MODULE.bazel).
if sys.version_info < (3, 12):
    value: int = "unreachable on Python 3.12"
