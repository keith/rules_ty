"""Bazel aspect and test for the ty Python type checker."""

load("@rules_python//python:defs.bzl", "PyInfo")
load("//ty/private:sources.bzl", "direct_sources", "is_python_source")
load(":ty_test.bzl", _ty_test = "ty_test")

ty_test = _ty_test

def _logical_path(file):
    if file.short_path.startswith("../"):
        return "external/" + file.short_path[3:]
    return file.short_path

def _join(root, path):
    return "/".join([p for p in [root, path] if p]) or "."

def _ty_impl(target, ctx):
    if target.label.workspace_root or PyInfo not in target:
        return []

    info = target[PyInfo]
    srcs = direct_sources(target, info).to_list()
    reports = []
    if srcs and not any([tag in ctx.rule.attr.tags for tag in ctx.attr._suppression_tags]):
        report = ctx.actions.declare_file(ctx.label.name + ".ty.ok")
        inputs = depset(srcs, transitive = [info.transitive_original_sources, info.transitive_pyi_files, info.transitive_sources])
        roots = {}
        python_roots = {}
        for f in inputs.to_list():
            repo = f.owner.workspace_root
            roots.setdefault(repo, {})[f.root.path] = None
            if is_python_source(f):
                python_roots.setdefault(repo, {})[f.root.path] = None

        # Keep rules_python's import order, followed by the repository roots.
        search_paths = []
        for path in info.imports.to_list():
            repo, _, suffix = path.partition("/")
            repo = "" if repo in [ctx.workspace_name, "_main"] else "external/" + repo
            logical = _join(repo, suffix)
            search_paths.append((logical, [_join(base, logical) for base in sorted(roots.get(repo, {}))]))
        for repo in sorted(roots):
            search_paths.append((repo or ".", [_join(base, repo) for base in sorted(roots[repo])]))

        config = getattr(ctx.file, "_config", None)
        if config:
            inputs = depset([config], transitive = [inputs, ctx.attr._config[DefaultInfo].data_runfiles.files])

        # A package can span execroot directories only if its repository
        # supplies Python files from more than one artifact root.
        layout = {}
        if any([len(bases) > 1 for bases in python_roots.values()]):
            layout = {f.path: _logical_path(f) for f in inputs.to_list()}

        spec = ctx.actions.args()
        spec.add(json.encode({
            "args": ctx.attr._args,
            "config": config.path if config else None,
            "layout": layout,
            "roots": search_paths,
            "sources": [f.path for f in srcs],
        }))
        spec.set_param_file_format("multiline")
        spec.use_param_file("%s", use_always = True)
        ctx.actions.run(
            executable = ctx.executable._runner,
            arguments = [ctx.file._ty.path, report.path, spec],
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
        attr_aspects = ["deps"],
        attrs = {
            "_args": attr.string_list(default = args),
            "_suppression_tags": attr.string_list(default = suppression_tags),
            "_runner": attr.label(default = "//ty/private:aspect_runner", executable = True, cfg = "exec"),
            "_ty": attr.label(default = "@ty_binaries//:ty", allow_single_file = True, cfg = "exec"),
        } | ({"_config": attr.label(default = config, allow_single_file = [".toml"])} if config else {}),
    )

ty_aspect = make_ty_aspect()
