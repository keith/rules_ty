# rules_ty

Bazel rules for running Astral's [ty](https://github.com/astral-sh/ty)
type checker on Python targets.

## Usage

### Aspects

If you want to run ty over all Python targets you're building, you can
use the provided aspect:

```sh
bazel build //app:library --aspects=@rules_ty//ty:defs.bzl%ty_aspect --output_groups=+ty
```

If this is the workflow you prefer, you should add the aspect to your `.bazelrc` file:

```
build --aspects=@rules_ty//ty:defs.bzl%ty_aspect
build --output_groups=+ty
```

### Tests

If you would prefer to run `ty` as a test target, you can use the
`ty_test` rule:

```starlark
load("@rules_ty//ty:defs.bzl", "ty_test")

ty_test(
    name = "library_types_test",
    targets = [":library"],
)
```

Run `bazel test :types`. Each Python target in the `deps` graph gets a
separately cached check of its own sources and stubs, with its transitive
Python sources and import paths available for resolving imports. A type
error fails the build phase of the test and prints ty's diagnostic.
