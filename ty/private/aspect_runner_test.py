import unittest

from ty.private.aspect_runner import _package_links


class PackageLinksTest(unittest.TestCase):
    def test_separate_roots_suffice_for_namespace_packages(self):
        files = {
            "src/pkg/consumer.py": "src/pkg/consumer.py",
            "bin/src/pkg/generated.pyi": "src/pkg/generated.pyi",
            "src/other/__init__.py": "src/other/__init__.py",
        }
        self.assertEqual(_package_links(files), {})

    def test_only_open_directories_that_span_roots(self):
        files = {
            "src/pkg/__init__.py": "src/pkg/__init__.py",
            "bin/src/pkg/generated.pyi": "src/pkg/generated.pyi",
            "src/pkg/helpers/one.py": "src/pkg/helpers/one.py",
            "src/pkg/helpers/two.py": "src/pkg/helpers/two.py",
            "bin/external/wheel/site-packages": "external/wheel/site-packages",
        }
        self.assertEqual(
            _package_links(files),
            {
                "src/pkg/__init__.py": "src/pkg/__init__.py",
                "src/pkg/generated.pyi": "bin/src/pkg/generated.pyi",
                "src/pkg/helpers": "src/pkg/helpers",
                "external": "bin/external",
            },
        )


if __name__ == "__main__":
    unittest.main()
