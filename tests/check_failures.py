#!/usr/bin/env python3

"""Verify that ty will fail on invalid code."""

import os
import subprocess
import sys


def expect_failure(args: list[str], expected_code: int) -> None:
    result = subprocess.run(
        ["bazelisk", *args],
        check=False,
        cwd=os.environ.get("BUILD_WORKSPACE_DIRECTORY"),
        stdout=subprocess.PIPE,
        stderr=subprocess.STDOUT,
    )
    sys.stdout.buffer.write(result.stdout)
    if result.returncode != expected_code:
        sys.exit(
            f"Expected Bazel exit {expected_code} for {args}, got {result.returncode}"
        )
    if b"invalid-assignment" not in result.stdout or b"invalid.py" not in result.stdout:
        sys.exit(f"Missing ty diagnostic for invalid.py in {args}")


if __name__ == "__main__":
    expect_failure(["test", "--test_output=errors", "//tests:invalid_types"], 3)
    expect_failure(
        ["test", "--test_output=errors", "//tests/native_extension:invalid_types"], 3
    )
    expect_failure(["build", "--config=ty", "//tests:invalid"], 1)
    expect_failure(["build", "--config=ty", "//tests/native_extension:invalid"], 1)
