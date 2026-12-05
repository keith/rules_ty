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
    external_actions = subprocess.check_output(
        [
            "bazelisk",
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
        expect_failure(["test", "--test_output=errors", package + ":invalid_types"], 3)
        expect_failure(["build", "--config=ty", package + ":invalid"], 1)
    subprocess.run(
        [
            "bazelisk",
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
            "bazelisk",
            "build",
            "--aspects=//tests/generated_package:stub.bzl%configured_aspect",
            "--output_groups=ty",
            "//tests/generated_package:library",
        ],
        cwd=os.environ.get("BUILD_WORKSPACE_DIRECTORY"),
        check=True,
    )
