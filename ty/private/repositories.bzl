"""ty binary setup"""

load("@bazel_tools//tools/build_defs/repo:http.bzl", "http_archive")

visibility("private")

_VERSION = "1.3.0"

_RELEASES = {
    "aarch64-apple-darwin": ("macos", "aarch64", "19aa0440f0c143d710f49f9eaed76c2c595c91022f56f8322ef4906bea30dee1"),
    "aarch64-pc-windows-msvc": ("windows", "aarch64", "b55e8716fe9850e591c8441d93bb5cb80a4162659fe6ecbfe44fedf8ff1f77c8"),
    "aarch64-unknown-linux-musl": ("linux", "aarch64", "4438e34587ae97ecf74f8b5f815a190edd4bcad4914e3ef9496d4f8cf3e4205e"),
    "x86_64-apple-darwin": ("macos", "x86_64", "57155186abc5128c9f026dc754a25a7960b3d4aaa3486d2dbe030c84e4d1f5d0"),
    "x86_64-pc-windows-msvc": ("windows", "x86_64", "510d563c43348b9166f7ffd2db83910855f14867b5db00ef91a2ae5867cd862f"),
    "x86_64-unknown-linux-musl": ("linux", "x86_64", "117063670da3369154612c5d6a3519d502b30a8329e4d9069224fb05395e2501"),
}

def _hub_impl(rctx):
    lines = []
    choices = {}
    for triple, (os, cpu, _) in _RELEASES.items():
        repo = "ty_" + triple.replace("-", "_")
        binary = "ty.exe" if os == "windows" else "ty"
        name = os + "_" + cpu
        lines.append("config_setting(name = {}, constraint_values = {})".format(repr(name), ["@platforms//os:" + os, "@platforms//cpu:" + cpu]))
        choices[":" + name] = "@{}//:{}".format(repo, binary)
    lines.append('alias(name = "ty", actual = select({}), visibility = ["//visibility:public"])'.format(choices))
    rctx.file("BUILD.bazel", "\n".join(lines))

    if hasattr(rctx, "repo_metadata"):
        return rctx.repo_metadata(reproducible = True)
    return None

_hub = repository_rule(implementation = _hub_impl)

def _binaries_impl(mctx):
    for triple, (os, _, sha256) in _RELEASES.items():
        stem = "ty-" + triple
        windows = os == "windows"
        http_archive(
            name = "ty_" + triple.replace("-", "_"),
            urls = ["https://github.com/astral-sh/ty/releases/download/{}/{}{}".format(_VERSION, stem, ".zip" if windows else ".tar.gz")],
            sha256 = sha256,
            strip_prefix = "" if windows else stem,
            build_file_content = "exports_files({})".format(["ty.exe" if windows else "ty"]),
        )

    _hub(name = "ty_binaries")
    return mctx.extension_metadata(reproducible = True)

binaries = module_extension(implementation = _binaries_impl)
