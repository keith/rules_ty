"""Test rule for running ty."""

load("@rules_python//python:defs.bzl", "PyInfo")
load("//ty/private:sources.bzl", "collect_sources")

def _runfile_path(file, workspace):
    if file.short_path.startswith("../"):
        return file.short_path[3:]
    return workspace + "/" + file.short_path

def _ty_test_impl(ctx):
    sources = collect_sources(ctx.attr.targets)
    paths = [_runfile_path(f, ctx.workspace_name) for f in sources.direct.to_list()]
    if not paths:
        fail("ty_test targets provide no Python sources (.py) or stubs (.pyi): {}".format(
            ", ".join([str(target.label) for target in ctx.attr.targets]),
        ))
    inputs = sources.transitive
    if ctx.attr.config:
        inputs = depset([ctx.file.config], transitive = [inputs, ctx.attr.config[DefaultInfo].data_runfiles.files])
    input_paths = [_runfile_path(f, ctx.workspace_name) for f in inputs.to_list()]
    roots = {path: True for path in sources.imports}
    for repo in sorted({path.partition("/")[0]: True for path in input_paths}):
        roots[repo] = True

    manifest = ctx.actions.declare_file(ctx.label.name + ".json")
    ctx.actions.write(manifest, json.encode({
        "roots": roots.keys(),
        "inputs": input_paths,
        "sources": paths,
    }))
    runner = ctx.executable._runner
    windows = runner.extension == "exe"

    # Python imports from the bootstrap executable's directory before the
    # standard library when an executor materializes the runfiles symlinks.
    launcher = ctx.label.name + ".launcher/" + ctx.label.name.rpartition("/")[2]
    executable = ctx.actions.declare_file(launcher + (".exe" if windows else ""))
    ctx.actions.symlink(output = executable, target_file = runner, is_executable = True)
    companions = []
    if windows:
        for file in ctx.attr._runner[DefaultInfo].files.to_list():
            if file != runner:
                suffix = "." + file.extension if file.extension else ""
                companion = ctx.actions.declare_file(launcher + suffix)
                ctx.actions.symlink(output = companion, target_file = file)
                companions.append(companion)

    runfiles = ctx.runfiles(
        files = [manifest, ctx.file._ty] + companions + ctx.files.data,
        transitive_files = inputs,
    ).merge_all([dep[DefaultInfo].default_runfiles for dep in [ctx.attr._runner] + ctx.attr.data])
    environment = {
        key: ctx.expand_make_variables("env", ctx.expand_location(value, targets = ctx.attr.data), {})
        for key, value in ctx.attr.env.items()
    }
    environment.update({
        "RULES_TY_INPUTS": _runfile_path(manifest, ctx.workspace_name),
        "RULES_TY_BINARY": _runfile_path(ctx.file._ty, ctx.workspace_name),
    })
    if ctx.file.config:
        environment["RULES_TY_CONFIG"] = _runfile_path(ctx.file.config, ctx.workspace_name)
    return [
        DefaultInfo(executable = executable, runfiles = runfiles),
        RunEnvironmentInfo(environment = environment, inherited_environment = ctx.attr.env_inherit),
    ]

ty_test = rule(
    doc = "Run ty on the listed Python targets.",
    implementation = _ty_test_impl,
    test = True,
    exec_groups = {"test": exec_group()},
    attrs = {
        "config": attr.label(allow_single_file = [".toml"], doc = "Optional ty TOML configuration file."),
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
