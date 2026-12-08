import tempfile
import unittest
from pathlib import Path

from ty.private.runner import _link_inputs, _search_path


class LinkInputsTest(unittest.TestCase):
    def setUp(self) -> None:
        temp = tempfile.TemporaryDirectory()
        self.addCleanup(temp.cleanup)
        self.root = Path(temp.name)
        self.work = self.root / "work"

    def _files(self, *paths: str) -> dict[str, str]:
        # Map each logical path to a physical file under a root directory.
        files: dict[str, str] = {}
        for path in paths:
            physical = self.root / path
            physical.parent.mkdir(parents=True, exist_ok=True)
            physical.write_text("", encoding="utf-8")
            files[path.partition("/")[2]] = physical.as_posix()
        return files

    def test_link_only_declared_files(self) -> None:
        # A manifest-only runfiles tree points into the source checkout.
        undeclared = self._files("src/pkg/undeclared.py")
        _link_inputs(self._files("src/pkg/declared.py"), self.work)
        self.assertTrue(Path(undeclared["pkg/undeclared.py"]).is_file())
        self.assertEqual(
            [path.name for path in (self.work / "pkg").iterdir()], ["declared.py"]
        )

    def test_merge_packages_across_roots(self) -> None:
        files = self._files(
            "src/pkg/__init__.py", "bin/pkg/generated.py", "bin/pkg/tree/module.py"
        )
        # A directory input is linked whole, along with the inputs it holds.
        files["pkg/tree"] = (self.root / "bin/pkg/tree").as_posix()
        _link_inputs(files, self.work)
        self.assertEqual(
            sorted(path.name for path in (self.work / "pkg").iterdir()),
            ["__init__.py", "generated.py", "tree"],
        )
        self.assertTrue((self.work / "pkg/tree/module.py").is_file())

    def test_reject_directory_inputs_that_span_roots(self) -> None:
        source = ("pkg/module.py", (self.root / "src/pkg/module.py").as_posix())
        tree = ("pkg", (self.root / "bin/pkg").as_posix())
        for files in ([source, tree], [tree, source]):
            with self.assertRaises(ValueError):
                _link_inputs(dict(files), self.work)
        self.assertFalse(self.work.exists())


class SearchPathTest(unittest.TestCase):
    def test_main_repository(self) -> None:
        self.assertEqual(_search_path("_main/lib/python", "_main"), "lib/python")
        self.assertEqual(_search_path("_main", "_main"), ".")

    def test_external_repository(self) -> None:
        self.assertEqual(
            _search_path("pip+numpy/site-packages", "_main"),
            "external/pip+numpy/site-packages",
        )
        self.assertEqual(_search_path("pip+numpy", "_main"), "external/pip+numpy")


if __name__ == "__main__":
    unittest.main()
