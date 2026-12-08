"""Collect ty's inputs from Python targets and describe them to the runner."""

load("@rules_python//python:defs.bzl", "PyInfo", "PyRuntimeInfo")

PY_TOOLCHAIN = config_common.toolchain_type(Label("@rules_python//python:toolchain_type"), mandatory = False)

def is_python_source(file):
    return not file.is_directory and file.extension in ("py", "pyi")

def _direct_sources(target, info):
    originals = info.direct_original_sources
    if not originals:
        # Some generators (e.g. py_grpc_library) publish their Python outputs
        # only in transitive_sources. Ownership distinguishes their outputs
        # from forwarded dependency files when no direct metadata is available.
        generated = [
            file
            for file in target[DefaultInfo].files.to_list()
            if file.owner == target.label and is_python_source(file)
        ]
        if generated:
            runtime_sources = {file: True for file in info.transitive_sources.to_list()}
            originals = depset([file for file in generated if file in runtime_sources])
    return depset(transitive = [originals, info.direct_pyi_files])

def collect_sources(targets, config = None):
    """Collect direct files to check and transitive inputs for resolving imports.

    Args:
        targets: Python targets to check.
        config: Optional target providing a ty configuration file.

    Returns:
        A struct with the direct and transitive file depsets, ordered import
        paths, the configuration file, and the runtimes of any executables.
    """
    direct = []
    transitive = []
    imports = {}
    for target in targets:
        info = target[PyInfo]
        direct.append(_direct_sources(target, info))

        # rules_python 2.5.0 added a separate PyInfo for type-only dependencies.
        infos = [info]
        type_checking_info = getattr(info, "type_checking_info", None)
        if type_checking_info != None:
            infos.append(type_checking_info)
        for source_info in infos:
            transitive.extend([
                source_info.transitive_original_sources,
                source_info.transitive_pyi_files,
                source_info.transitive_sources,
            ])
            for path in source_info.imports.to_list():
                imports[path] = True

    config_file = None
    if config:
        config_file = config[DefaultInfo].files.to_list()[0]
        transitive.extend([config[DefaultInfo].files, config[DefaultInfo].data_runfiles.files])

    return struct(
        config = config_file,
        direct = depset(transitive = direct),
        transitive = depset(transitive = direct + transitive),
        imports = imports.keys(),
        runtimes = [target[PyRuntimeInfo] for target in targets if PyRuntimeInfo in target],
    )

def _logical_path(file):
    # The path of the file relative to the root of a merged execroot, where
    # sources and generated files share one tree as they do in runfiles.
    if file.short_path.startswith("../"):
        return "external/" + file.short_path[3:]
    return file.short_path

def _logical_and_exec_path(file):
    return [_logical_path(file), file.path]

def _python_version(ctx, sources):
    # Binaries and tests provide the runtime of their own configuration, which
    # python_version can make differ from the configuration checking them.
    runtimes = sources.runtimes or [ctx.toolchains[PY_TOOLCHAIN.toolchain_type].py3_runtime]
    versions = {
        "{}.{}".format(runtime.interpreter_version_info.major, runtime.interpreter_version_info.minor): None
        for runtime in runtimes
    }
    if len(versions) > 1:
        fail("Targets checked together must use one Python version, not " + " and ".join(sorted(versions)))
    return versions.keys()[0]

def runner_spec(ctx, sources, binary, args = [], output = None):
    """Describe a check to the runner without flattening its inputs.

    The first line is a JSON object, and each remaining line names an input by
    its logical path. Outside a test, each logical path is followed by the
    input's execroot path.

    Args:
        ctx: The rule or aspect context.
        sources: The result of collect_sources.
        binary: The path to ty, relative to the execroot or, in a test, the runfiles root.
        args: Additional arguments to ty check.
        output: The path to touch when an action's check passes.

    Returns:
        An Args object.
    """
    spec = ctx.actions.args()
    spec.set_param_file_format("multiline")
    spec.add(json.encode({
        "args": args,
        "binary": binary,
        "config": _logical_path(sources.config) if sources.config else None,
        "imports": sources.imports,
        "output": output,
        "python_version": _python_version(ctx, sources),
        "sources": [_logical_path(f) for f in sources.direct.to_list()],
        "workspace": ctx.workspace_name,
    }))
    spec.add_all(
        sources.transitive,
        map_each = _logical_and_exec_path if output else _logical_path,
        expand_directories = False,
    )
    return spec
