import sys

# Without a configured version, ty checks against the Python toolchain's
# version (3.11 in MODULE.bazel) rather than its own newer default.
if sys.version_info >= (3, 12):
    value: int = "unreachable on Python 3.11"
