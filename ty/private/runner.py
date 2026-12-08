"""Run ty over Python inputs arranged as Python imports them at runtime."""

import json
import os
import re
import shutil
import subprocess
import sys
import tempfile
from pathlib import Path
from typing import Any

from python.runfiles import runfiles

# ty's --quiet also hides diagnostics. Suppress only the plain or colored success line.
_SUCCESS_LINE = re.compile(
    rb"(?:\x1b\[[\d;]*m)*All checks passed!(?:\x1b\[[\d;]*m)*\r?\n"
)


def _link_inputs(files: dict[str, str], directory: Path) -> None:
    """Link each input from its physical path to its logical path in directory.

    Bazel splits a package across output roots when some of its modules are
    generated, and ty does not merge a regular package from several search
    paths (https://github.com/astral-sh/ty/issues/1749). Inputs are linked one
    by one, since the directory holding an input can also hold undeclared
    files, such as the source checkout behind a manifest-only runfiles tree.
    """
    links: dict[str, str] = {}
    for logical, physical in files.items():
        ancestor = logical.rpartition("/")[0]
        while ancestor and ancestor not in files:
            ancestor = ancestor.rpartition("/")[0]
        if not ancestor:
            links[logical] = physical
        elif files[ancestor] + logical[len(ancestor) :] != physical:
            # A directory input brings the inputs inside it, so it can't also
            # hold one from another root.
            raise ValueError(f"{logical} overlaps the directory input {ancestor}")

    parents: set[Path] = set()
    for logical, physical in links.items():
        destination = directory / logical
        if destination.parent not in parents:
            destination.parent.mkdir(parents=True, exist_ok=True)
            parents.add(destination.parent)
        _link(Path(physical), destination)


def _link(source: Path, destination: Path) -> None:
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


def _python_environment(directory: Path, version: str) -> Path:
    # Without an explicit environment, ty resolves imports from whichever
    # Python installation it discovers on the host. An empty environment
    # keeps checks hermetic and supplies a default Python version, which a
    # configuration file can still override.
    if sys.platform == "win32":
        site_packages = directory / "Lib" / "site-packages"
    else:
        site_packages = directory / "lib" / f"python{version}" / "site-packages"
    site_packages.mkdir(parents=True)
    (directory / "pyvenv.cfg").write_text(
        f"home = {directory}\nversion_info = {version}\n", encoding="utf-8"
    )
    return directory


def _search_path(import_path: str, workspace: str) -> str:
    # Map a runfiles-relative import path to its logical path.
    repo, _, path = import_path.partition("/")
    if repo not in (workspace, "_main"):
        path = "/".join(filter(None, ["external", repo, path]))
    return path or "."


def _runfiles_path(logical: str, workspace: str) -> str:
    if logical.startswith("external/"):
        return logical.removeprefix("external/")
    return f"{workspace}/{logical}"


def _repository(logical: str) -> str:
    parts = logical.split("/", 2)
    return "/".join(parts[:2]) if parts[0] == "external" else "."


def _check(
    binary: Path, spec: dict[str, Any], files: dict[str, str], extra: list[str]
) -> int:
    with tempfile.TemporaryDirectory() as temp:
        work = Path(temp, "inputs")
        work.mkdir()
        _link_inputs(files, work)

        environment = _python_environment(Path(temp, "venv"), spec["python_version"])
        args = ["--python", str(environment)]
        if config := spec["config"]:
            if Path(config).name == "pyproject.toml":
                args.extend(["--project", str(Path(config).parent)])
            else:
                args.extend(["--config-file", config])
        args.extend(spec["args"])

        # Keep rules_python's import order, followed by the repository roots.
        search_paths = [
            _search_path(path, spec["workspace"]) for path in spec["imports"]
        ]
        search_paths.extend(sorted({_repository(logical) for logical in files}))
        for path in dict.fromkeys(search_paths):
            if (work / path).is_dir():
                args.extend(["--extra-search-path", path])
        args.extend(spec["sources"])
        params = Path(temp, "ty.args")
        params.write_text("\n".join(args) + "\n", encoding="utf-8")

        with subprocess.Popen(
            [binary.absolute(), "check", "@" + str(params), *extra],
            # Match the casing of ty's canonical import roots on Windows.
            cwd=work.resolve(),
            # Ignore user-level ty configuration.
            env=dict(os.environ, APPDATA=temp, XDG_CONFIG_HOME=temp),
            stdout=subprocess.PIPE,
        ) as process:
            assert process.stdout is not None
            for line in process.stdout:
                if not _SUCCESS_LINE.fullmatch(line):
                    sys.stdout.buffer.write(line)
            return process.wait()


def _read_spec(path: Path) -> tuple[dict[str, Any], list[str]]:
    first, *inputs = path.read_text(encoding="utf-8").splitlines()
    return json.loads(first), inputs


def _main() -> int:
    if manifest := os.environ.get("RULES_TY_INPUTS"):
        # ty_test: inputs are located through the test's runfiles.
        r = runfiles.Create()
        if r is None:
            raise RuntimeError("Bazel runfiles are unavailable")

        def locate(path: str) -> str:
            location = r.Rlocation(path)
            if location is None:
                raise FileNotFoundError(path)
            # _links walks up physical paths by their slash-separated parents.
            return location.replace(os.sep, "/")

        spec, inputs = _read_spec(Path(locate(manifest)))
        files = {
            logical: locate(_runfiles_path(logical, spec["workspace"]))
            for logical in inputs
        }
        return _check(Path(locate(spec["binary"])), spec, files, sys.argv[1:])

    # The aspect: inputs are listed by logical and execroot paths.
    spec, inputs = _read_spec(Path(sys.argv[1]))
    files = dict(zip(inputs[::2], inputs[1::2]))
    returncode = _check(Path(spec["binary"]), spec, files, [])
    if returncode == 0:
        Path(spec["output"]).touch()
    return returncode


if __name__ == "__main__":
    sys.exit(_main())
