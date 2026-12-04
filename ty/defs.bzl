"""Bazel aspect and test for the ty Python type checker."""

load("@rules_python//python:defs.bzl", "PyInfo")
load(":test_test.bzl", _ty_test = "ty_test")

ty_test = _ty_test

def _ty_impl(target, ctx):
    if PyInfo not in target:
        return []

    info = target[PyInfo]
    srcs = info.direct_original_sources.to_list() + info.direct_pyi_files.to_list()
    reports = []
    if srcs:
        report = ctx.actions.declare_file(ctx.label.name + ".ty.ok")
        inputs = depset(srcs, transitive = [info.transitive_original_sources, info.transitive_pyi_files])
        roots = {}

        # ty requires each search path to exist in the action sandbox.
        input_dirs = {".": True}
        for f in inputs.to_list():
            directory = f.dirname
            for _ in directory.split("/"):
                if not directory or directory in input_dirs:
                    break
                input_dirs[directory] = True
                directory = directory.rpartition("/")[0]
            root = "/".join([part for part in [f.root.path, f.owner.workspace_root] if part])
            roots[root or "."] = True

        for path in info.imports.to_list():
            repo, _, suffix = path.partition("/")
            rel = suffix if repo == ctx.workspace_name or repo == "_main" else "external/" + path
            for prefix in ["", ctx.bin_dir.path]:
                directory = "/".join([p for p in [prefix, rel] if p]) or "."
                if directory in input_dirs:
                    roots[directory] = True

        args = ctx.actions.args()
        args.add_all(sorted(roots), before_each = "--extra-search-path")
        args.add_all(srcs)
        args.set_param_file_format("multiline")
        args.use_param_file("@%s", use_always = True)
        ctx.actions.run(
            executable = ctx.executable._runner,
            arguments = [ctx.file._ty.path, report.path, args],
            inputs = inputs,
            tools = [ctx.file._ty],
            outputs = [report],
            mnemonic = "TyCheck",
            progress_message = "Type checking %{label}",
        )
        reports.append(report)

    upstream = [
        dep[OutputGroupInfo].ty
        for dep in getattr(ctx.rule.attr, "deps", [])
        if OutputGroupInfo in dep and hasattr(dep[OutputGroupInfo], "ty")
    ]
    return [OutputGroupInfo(ty = depset(reports, transitive = upstream))]

ty_aspect = aspect(
    implementation = _ty_impl,
    attr_aspects = ["deps"],
    attrs = {
        "_runner": attr.label(default = "//ty/private:aspect_runner", executable = True, cfg = "exec"),
        "_ty": attr.label(default = "@ty_binaries//:ty", allow_single_file = True, cfg = "exec"),
    },
)
