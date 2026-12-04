"""Test rule for running ty."""

load("@rules_python//python:defs.bzl", "PyInfo")

def _runfile_path(file, workspace):
    if file.short_path.startswith("../"):
        return file.short_path[3:]
    return workspace + "/" + file.short_path

def _ty_test_impl(ctx):
    infos = [target[PyInfo] for target in ctx.attr.targets]
    sources = depset(transitive = [
        files
        for info in infos
        for files in [info.transitive_original_sources, info.transitive_pyi_files]
    ])
    paths = [_runfile_path(f, ctx.workspace_name) for f in sources.to_list()]
    if not paths:
        fail("ty_test targets provide no transitive Python sources (.py) or stubs (.pyi): {}".format(
            ", ".join([str(target.label) for target in ctx.attr.targets]),
        ))
    roots = {path.partition("/")[0]: True for path in paths}
    for info in infos:
        for path in info.imports.to_list():
            roots[path] = True

    manifest = ctx.actions.declare_file(ctx.label.name + ".json")
    ctx.actions.write(manifest, json.encode({
        "roots": sorted(roots),
        "sources": paths,
    }))
    runner = ctx.executable._runner
    windows = runner.extension == "exe"
    executable = ctx.actions.declare_file(ctx.label.name + (".exe" if windows else ""))
    ctx.actions.symlink(output = executable, target_file = runner, is_executable = True)
    companions = []
    if windows:
        for file in ctx.attr._runner[DefaultInfo].files.to_list():
            if file != runner:
                suffix = "." + file.extension if file.extension else ""
                companion = ctx.actions.declare_file(ctx.label.name + suffix)
                ctx.actions.symlink(output = companion, target_file = file)
                companions.append(companion)

    runfiles = ctx.runfiles(
        files = [manifest, ctx.file._ty] + companions + ctx.files.data,
        transitive_files = sources,
    ).merge_all([dep[DefaultInfo].default_runfiles for dep in [ctx.attr._runner] + ctx.attr.data])
    environment = {
        key: ctx.expand_make_variables("env", ctx.expand_location(value, targets = ctx.attr.data), {})
        for key, value in ctx.attr.env.items()
    }
    environment.update({
        "RULES_TY_INPUTS": _runfile_path(manifest, ctx.workspace_name),
        "RULES_TY_BINARY": _runfile_path(ctx.file._ty, ctx.workspace_name),
    })
    return [
        DefaultInfo(executable = executable, runfiles = runfiles),
        RunEnvironmentInfo(environment = environment, inherited_environment = ctx.attr.env_inherit),
    ]

ty_test = rule(
    doc = "Run ty on the listed Python targets and their dependencies.",
    implementation = _ty_test_impl,
    test = True,
    exec_groups = {"test": exec_group()},
    attrs = {
        "targets": attr.label_list(providers = [PyInfo], mandatory = True, allow_empty = False),
        "data": attr.label_list(allow_files = True),
        "env": attr.string_dict(),
        "env_inherit": attr.string_list(),
        "_runner": attr.label(
            default = "//ty/private:ty_test_runner",
            executable = True,
            cfg = config.exec(exec_group = "test"),
        ),
        "_ty": attr.label(
            default = "@ty_binaries//:ty",
            allow_single_file = True,
            cfg = config.exec(exec_group = "test"),
        ),
    },
)
