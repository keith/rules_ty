"""Select source files for Python providers, including generated modules."""

def is_python_source(file):
    return not file.is_directory and file.extension in ("py", "pyi")

def direct_sources(target, info):
    """Collect the source files to check for a single target.

    Args:
        target: The Python target.
        info: The target's PyInfo.

    Returns:
        A depset of direct source and stub files.
    """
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
