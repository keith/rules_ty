import json
import os
import shutil
import subprocess
import sys
from pathlib import Path

from python.runfiles import runfiles


def _main() -> int:
    r = runfiles.Create()
    if r is None:
        raise RuntimeError("Bazel runfiles are unavailable")

    def locate(name: str) -> Path:
        path = r.Rlocation(name)
        if path is None:
            raise FileNotFoundError(name)
        return Path(path)

    manifest = locate(os.environ["RULES_TY_INPUTS"])
    inputs = json.loads(manifest.read_text(encoding="utf-8"))

    temp = Path(os.environ["TEST_TMPDIR"])
    root = Path(os.environ["TEST_SRCDIR"])
    if os.environ.get("RUNFILES_MANIFEST_ONLY") == "1":
        root = temp / "sources"
        for source in inputs["sources"]:
            destination = root / source
            destination.parent.mkdir(parents=True, exist_ok=True)
            shutil.copyfile(locate(source), destination)

    args = []
    for path in inputs["roots"]:
        args.extend(["--extra-search-path", path])
    args.extend(inputs["sources"])
    params = temp / "ty.args"
    params.write_text("\n".join(args) + "\n", encoding="utf-8")
    binary = locate(os.environ["RULES_TY_BINARY"]).absolute()
    return subprocess.run(
        [binary, "check", "@" + str(params), *sys.argv[1:]], check=False, cwd=root
    ).returncode


if __name__ == "__main__":
    sys.exit(_main())
