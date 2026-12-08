"""Bazel aspect for the ty Python type checker."""

load("@rules_python//python:defs.bzl", "PyInfo")
load("//ty/private:sources.bzl", "PY_TOOLCHAIN", "collect_sources", "runner_spec")

# rules_python 2.5.0 added type-only dependencies.
_DEPS = ["deps", "pyi_deps"]

def _ty_impl(target, ctx):
    reports = []
    if (
        not target.label.workspace_root and
        PyInfo in target and
        not any([tag in ctx.rule.attr.tags for tag in ctx.attr._suppression_tags])
    ):
        sources = collect_sources([target], getattr(ctx.attr, "_config", None))
        if sources.direct:
            report = ctx.actions.declare_file(ctx.label.name + ".ty.ok")
            spec = runner_spec(ctx, sources, ctx.file._ty.path, ctx.attr._args, report.path)
            spec.use_param_file("%s", use_always = True)
            ctx.actions.run(
                executable = ctx.executable._runner,
                arguments = [spec],
                inputs = sources.transitive,
                tools = [ctx.file._ty],
                outputs = [report],
                mnemonic = "TyCheck",
                progress_message = "Type checking %{label}",
            )
            reports.append(report)

    # Forward checks through targets that aren't checked themselves, so
    # building any target checks the Python targets beneath it.
    upstream = [
        dep[OutputGroupInfo].ty
        for attr in _DEPS
        for dep in getattr(ctx.rule.attr, attr, [])
        if OutputGroupInfo in dep and hasattr(dep[OutputGroupInfo], "ty")
    ]
    if not reports and not upstream:
        return []
    return [OutputGroupInfo(ty = depset(reports, transitive = upstream))]

def make_ty_aspect(suppression_tags = [], args = [], config = None):
    """Configure which Python targets in the main repository receive a ty check.

    Args:
        suppression_tags: Skip checking targets carrying any of these tags.
        args: Additional arguments to ty check.
        config: Optional pyproject.toml or ty TOML configuration file.

    Returns:
        An aspect exposing the ty output group.
    """
    return aspect(
        implementation = _ty_impl,
        attr_aspects = _DEPS,
        toolchains = [PY_TOOLCHAIN],
        attrs = {
            "_args": attr.string_list(default = args),
            "_suppression_tags": attr.string_list(default = suppression_tags),
            "_runner": attr.label(default = "//ty/private:runner", executable = True, cfg = "exec"),
            "_ty": attr.label(default = "@ty_binaries//:ty", allow_single_file = True, cfg = "exec"),
        } | ({"_config": attr.label(default = config, allow_single_file = [".toml"])} if config else {}),
    )

ty_aspect = make_ty_aspect()
