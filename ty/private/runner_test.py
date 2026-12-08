import unittest

from ty.private.runner import _links, _search_path


class LinksTest(unittest.TestCase):
    def test_link_directories_with_one_location(self) -> None:
        files = {
            "src/pkg/consumer.py": "src/pkg/consumer.py",
            "src/other/__init__.py": "src/other/__init__.py",
            "external/wheel/site-packages": "external/wheel/site-packages",
        }
        self.assertEqual(_links(files), {"src": "src", "external": "external"})

    def test_open_directories_that_span_roots(self) -> None:
        files = {
            "src/pkg/__init__.py": "src/pkg/__init__.py",
            "src/pkg/generated.pyi": "bin/src/pkg/generated.pyi",
            "src/pkg/helpers/one.py": "src/pkg/helpers/one.py",
            "src/pkg/helpers/two.py": "src/pkg/helpers/two.py",
            "external/wheel/site-packages": "bin/external/wheel/site-packages",
        }
        self.assertEqual(
            _links(files),
            {
                "src/pkg/__init__.py": "src/pkg/__init__.py",
                "src/pkg/generated.pyi": "bin/src/pkg/generated.pyi",
                "src/pkg/helpers": "src/pkg/helpers",
                "external": "bin/external",
            },
        )

    def test_reject_directory_inputs_that_span_roots(self) -> None:
        source = ("pkg/module.py", "pkg/module.py")
        tree = ("pkg", "bin/pkg")
        for files in ([source, tree], [tree, source]):
            with self.assertRaises(ValueError):
                _links(dict(files))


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
