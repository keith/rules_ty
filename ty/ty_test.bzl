"""Test rule for running ty."""

load("@rules_python//python:defs.bzl", "PyInfo")
load("//ty/private:sources.bzl", "PY_TOOLCHAIN", "collect_sources", "runner_spec")

def _runfile_path(file, workspace):
    if file.short_path.startswith("../"):
        return file.short_path[3:]
    return workspace + "/" + file.short_path

def _ty_test_impl(ctx):
    sources = collect_sources(ctx.attr.targets, ctx.attr.config)
    if not sources.direct:
        fail("ty_test targets provide no Python sources (.py) or stubs (.pyi): {}".format(
            ", ".join([str(target.label) for target in ctx.attr.targets]),
        ))

    manifest = ctx.actions.declare_file(ctx.label.name + ".ty_inputs")
    ctx.actions.write(manifest, runner_spec(ctx, sources, _runfile_path(ctx.file._ty, ctx.workspace_name)))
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
        transitive_files = sources.transitive,
    ).merge_all([dep[DefaultInfo].default_runfiles for dep in [ctx.attr._runner] + ctx.attr.data])
    environment = {
        key: ctx.expand_make_variables("env", ctx.expand_location(value, targets = ctx.attr.data), {})
        for key, value in ctx.attr.env.items()
    }
    environment["RULES_TY_INPUTS"] = _runfile_path(manifest, ctx.workspace_name)
    return [
        DefaultInfo(executable = executable, runfiles = runfiles),
        RunEnvironmentInfo(environment = environment, inherited_environment = ctx.attr.env_inherit),
    ]

ty_test = rule(
    doc = "Run ty on the listed Python targets.",
    implementation = _ty_test_impl,
    test = True,
    exec_groups = {"test": exec_group()},
    toolchains = [PY_TOOLCHAIN],
    attrs = {
        "config": attr.label(allow_single_file = [".toml"], doc = "Optional ty TOML configuration file."),
        "targets": attr.label_list(providers = [PyInfo], mandatory = True, allow_empty = False),
        "data": attr.label_list(allow_files = True),
        "env": attr.string_dict(),
        "env_inherit": attr.string_list(),
        "_runner": attr.label(
            default = "//ty/private:runner",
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
