"""Run ty and record a successful aspect check."""

import json
import os
import re
import shutil
import subprocess
import sys
import tempfile
from pathlib import Path

# ty's --quiet also hides diagnostics. Suppress only the plain or colored success line.
_SUCCESS_LINE = re.compile(
    rb"(?:\x1b\[[\d;]*m)*All checks passed!(?:\x1b\[[\d;]*m)*\r?\n"
)


def _package_links(files: dict[str, str]) -> dict[str, str]:
    # A directory with a single physical location can be linked as a whole.
    # Bazel supplies slash-separated paths on every platform. Keep them in
    # that form until we know which entries actually need a filesystem link.
    locations: dict[str, str | None] = {}
    packages = set()
    for physical, logical in files.items():
        directory, _, basename = logical.rpartition("/")
        if basename in ("__init__.py", "__init__.pyi"):
            packages.add(directory)
        if logical in locations and locations[logical] != physical:
            raise ValueError(f"Multiple inputs map to {logical}")
        while logical:
            if logical in locations:
                if locations[logical] in (None, physical):
                    break
                locations[logical] = None
            else:
                locations[logical] = physical
            logical = logical.rpartition("/")[0]
            physical = physical.rpartition("/")[0]

    # The aspect passes Bazel imports as extra search paths. Within that tier
    # a regular package hides its siblings in other roots
    # https://github.com/astral-sh/ty/issues/1749
    if not any(
        package in locations and locations[package] is None for package in packages
    ):
        return {}

    return {
        name: source
        for name, source in locations.items()
        if source is not None and locations.get(name.rpartition("/")[0]) is None
    }


def _link(source: Path, destination: Path) -> None:
    destination.parent.mkdir(parents=True, exist_ok=True)
    if sys.platform != "win32":
        destination.symlink_to(source.absolute())
    elif source.is_dir():
        import _winapi

        # Directory junctions do not require Windows symlink privileges.
        _winapi.CreateJunction(str(source.resolve()), str(destination))
    else:
        try:
            os.link(source.resolve(), destination)
        except FileExistsError:
            raise
        except OSError:
            shutil.copyfile(source, destination)


def _main() -> int:
    binary, output, spec = sys.argv[1:]
    inputs = json.loads(Path(spec).read_text(encoding="utf-8"))
    layout = inputs["layout"]
    links = _package_links(layout)
    with tempfile.TemporaryDirectory() as temp:
        work = Path(temp) / "project" if links else Path.cwd()
        for name, source in links.items():
            _link(Path(source), work / name)

        args = []
        if config := inputs["config"]:
            path = Path(layout[config] if links else config)
            if path.name == "pyproject.toml":
                args.extend(["--project", str(path.parent)])
            else:
                args.extend(["--config-file", str(path)])

        args.extend(inputs["args"])
        roots = dict.fromkeys(
            path
            for logical, physical in inputs["roots"]
            for path in ([logical] if links else physical)
        )
        for path in roots:
            if (work / path).is_dir():
                args.extend(["--extra-search-path", path])
        args.extend(layout[src] if links else src for src in inputs["sources"])
        params = Path(temp) / "ty.args"
        params.write_text("\n".join(args) + "\n", encoding="utf-8")
        # Match the casing of ty's canonical import roots on Windows.
        with subprocess.Popen(
            [Path(binary).absolute(), "check", "@" + str(params)],
            cwd=work.resolve(),
            stdout=subprocess.PIPE,
        ) as process:
            assert process.stdout is not None
            for line in process.stdout:
                if not _SUCCESS_LINE.fullmatch(line):
                    sys.stdout.buffer.write(line)
            returncode = process.wait()
    if returncode == 0:
        Path(output).touch()
    return returncode


if __name__ == "__main__":
    sys.exit(_main())
