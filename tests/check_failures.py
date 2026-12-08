#!/usr/bin/env python3

"""Verify that ty will fail on invalid code."""

import os
import shutil
import subprocess
import sys


def _expect_failure(bazel: str, args: list[str], expected_code: int) -> None:
    print(f"Checking bazel {' '.join(args)} (expect exit {expected_code})", flush=True)
    result = subprocess.run(
        [bazel, *args],
        check=False,
        cwd=os.environ.get("BUILD_WORKSPACE_DIRECTORY"),
        stdout=subprocess.PIPE,
        stderr=subprocess.STDOUT,
    )
    if result.returncode != expected_code:
        sys.stderr.buffer.write(result.stdout)
        sys.exit(
            f"Expected Bazel exit {expected_code} for {args}, got {result.returncode}"
        )
    if b"invalid-assignment" not in result.stdout or b"invalid.py" not in result.stdout:
        sys.exit(f"Missing ty diagnostic for invalid.py in {args}")


if __name__ == "__main__":
    # Windows runners provide bazelisk.cmd through npm.
    bazel = shutil.which("bazelisk")
    if bazel is None:
        sys.exit("bazelisk was not found on PATH")

    external_actions = subprocess.check_output(
        [
            bazel,
            "aquery",
            "--config=ty",
            "mnemonic(TyCheck, @rules_python//python/runfiles)",
            "--output=text",
        ],
        cwd=os.environ.get("BUILD_WORKSPACE_DIRECTORY"),
    )
    if external_actions.strip():
        sys.exit("The aspect registered a TyCheck action for an external library")

    for package in (
        "//tests",
        "//tests/native_extension",
        "//tests/wheel",
        "//tests/generated_package",
        "//tests/generated_sources",
    ):
        _expect_failure(
            bazel, ["test", "--test_output=errors", package + ":invalid_types"], 3
        )
        _expect_failure(bazel, ["build", "--config=ty", package + ":invalid"], 1)
    subprocess.run(
        [
            bazel,
            "build",
            "--aspects=//tests/wheel:aspect.bzl%wheel_aspect",
            "--output_groups=ty",
            "//tests/wheel:direct_only",
        ],
        cwd=os.environ.get("BUILD_WORKSPACE_DIRECTORY"),
        check=True,
    )

    subprocess.run(
        [
            bazel,
            "build",
            "--aspects=//tests/generated_package:stub.bzl%configured_aspect",
            "--output_groups=ty",
            "//tests/generated_package:library",
        ],
        cwd=os.environ.get("BUILD_WORKSPACE_DIRECTORY"),
        check=True,
    )
