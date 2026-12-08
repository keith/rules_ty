"""Collect the Python sources and import paths used by ty."""

load("@rules_python//python:defs.bzl", "PyInfo")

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

def collect_sources(targets):
    """Collect direct files to check and transitive inputs for resolving imports.

    Args:
        targets: Python targets to check.

    Returns:
        A struct with direct and transitive file depsets and ordered import paths.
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

    return struct(
        direct = depset(transitive = direct),
        transitive = depset(transitive = direct + transitive),
        imports = imports.keys(),
    )
