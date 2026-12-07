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
        for source in inputs["inputs"]:
            destination = root / source
            destination.parent.mkdir(parents=True, exist_ok=True)
            origin = locate(source)
            if origin.is_dir():
                shutil.copytree(origin, destination, dirs_exist_ok=True)
            else:
                shutil.copyfile(origin, destination)

    # ty canonicalizes its import roots. Match their casing on Windows so it
    # recognizes checked files as members of their packages.
    root = root.resolve()
    args = []
    if config := os.environ.get("RULES_TY_CONFIG"):
        config_file = root / config
        if config_file.name == "pyproject.toml":
            args.extend(["--project", str(config_file.parent)])
        else:
            args.extend(["--config-file", str(config_file)])
    for path in inputs["roots"]:
        if (root / path).is_dir():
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
