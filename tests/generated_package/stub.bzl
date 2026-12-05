"""Generate a module and its stub in a package whose other files are checked in."""

load("//ty:defs.bzl", "make_ty_aspect")

configured_aspect = make_ty_aspect(config = Label(":pyproject.toml"))

def _generated_module_impl(ctx):
    # consumer.py needs the narrower type from the stub to pass.
    ctx.actions.write(ctx.outputs.implementation, "from . import Value\n\nvalue: object = Value(42)\n")
    ctx.actions.write(ctx.outputs.stub, "from . import Value\n\nvalue: Value\n")

generated_module = rule(
    implementation = _generated_module_impl,
    attrs = {
        "implementation": attr.output(mandatory = True),
        "stub": attr.output(mandatory = True),
    },
)
