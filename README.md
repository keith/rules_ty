# rules_ty

Bazel rules for running Astral's [ty](https://github.com/astral-sh/ty)
type checker on Python targets.

# Usage

## Setup

Checkout [the releases page](https://github.com/keith/rules_ty/releases)
for the `MODULE.bazel` snippet.

## Aspects

If you want to run ty over all Python targets you're building, you can
use the provided aspect:

```sh
bazel build //app:library --aspects=@rules_ty//ty:defs.bzl%ty_aspect --output_groups=+ty
```

To run this for every build, you can add it to your `.bazelrc`:

```
build --aspects=@rules_ty//ty:defs.bzl%ty_aspect
build --output_groups=+ty
```

You can also create a `ty_aspect` with some custom behavior if needed:

```bzl
load("@rules_ty//ty:defs.bzl", "make_ty_aspect")

ty_aspect = make_ty_aspect(
    # Optionally list extra arguments to pass to ty
    args = [...],
    # Optionally specify a config file
    config = Label("//:pyproject.toml"),
    # Optionally specify tags that disables ty if the target has them
    suppression_tags = ["skip-ty"],
)
```

Then specify your aspect path instead with
`--aspects=//path/to:ty_aspect.bzl%ty_aspect`.

## Tests

If you would prefer to run `ty` as a test target, you can use the
`ty_test` rule:

```bzl
load("@rules_ty//ty:defs.bzl", "ty_test")

ty_test(
    name = "library_types_test",
    targets = [":library"],
    # Optional config file
    # config = "//:pyproject.toml"
)
```

You need to enumerate all the `targets` you want to run `ty` on,
so this is likely best done in some company specific macro:

```bzl
load("@rules_python//python:defs.bzl", "py_library")
load("@rules_ty//ty:defs.bzl", "ty_test")

def my_py_library(name, library):
    py_library(
        name = name,
        ...
    )

    ty_test(
        name = name + ".ty_test",
        targets = [name],
    )
```
