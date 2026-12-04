"""Run ty and record a successful aspect check."""

import subprocess
import sys
from pathlib import Path


def _main() -> int:
    binary, output, params = sys.argv[1:]
    result = subprocess.run([binary, "check", params], check=False)
    if result.returncode == 0:
        Path(output).touch()
    return result.returncode


if __name__ == "__main__":
    sys.exit(_main())
