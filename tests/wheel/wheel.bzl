"""A small stand-in for the PyInfo provided by an installed wheel."""

load("@rules_python//python:defs.bzl", "PyInfo")

def _wheel_impl(ctx):
    wheel = ctx.actions.declare_directory(ctx.label.name)
    ctx.actions.run(
        executable = ctx.executable._install,
        arguments = [ctx.file.stub.path, wheel.path],
        inputs = [ctx.file.stub],
        outputs = [wheel],
    )
    return [
        DefaultInfo(files = depset([wheel])),
        PyInfo(
            imports = depset(["/".join([ctx.workspace_name, wheel.short_path, "site-packages"])]),
            transitive_sources = depset([wheel]),
        ),
    ]

wheel = rule(
    implementation = _wheel_impl,
    attrs = {
        "stub": attr.label(allow_single_file = [".pyi"], mandatory = True),
        "_install": attr.label(default = ":install", executable = True, cfg = "exec"),
    },
)
