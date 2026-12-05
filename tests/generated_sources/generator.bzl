"""Model a generator that exposes its Python outputs like py_grpc_library."""

load("@rules_python//python:defs.bzl", "PyInfo")

def _generate_impl(ctx):
    source = ctx.actions.declare_file(ctx.label.name + ".py")
    ctx.actions.write(source, ctx.attr.content)
    return [
        DefaultInfo(files = depset([source])),
        PyInfo(transitive_sources = depset([source])),
    ]

generate = rule(
    implementation = _generate_impl,
    attrs = {"content": attr.string(mandatory = True)},
)
