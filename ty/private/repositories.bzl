"""ty binary setup"""

load("@bazel_tools//tools/build_defs/repo:http.bzl", "http_archive")

visibility("private")

_VERSION = "1.5.0"

_RELEASES = {
    "aarch64-apple-darwin": ("macos", "aarch64", "96d7d389ffea673a1e5e2c4123a47eb59ea5726af0ffa120f9f7e3925afc2d0b"),
    "aarch64-pc-windows-msvc": ("windows", "aarch64", "2a5545b2275ccaaff7e77967090c321ca4473c6005e1e7eb0f936e36aa7c86d0"),
    "aarch64-unknown-linux-musl": ("linux", "aarch64", "d346323aa67b1d38c0f4479ba7d649058e3affa90287ea03a42788a93dc2e431"),
    "x86_64-apple-darwin": ("macos", "x86_64", "64919a4531c11e0af258d966fd0f87cb8e9db60d708885be50be695f2dce80ca"),
    "x86_64-pc-windows-msvc": ("windows", "x86_64", "6178f2e7631fff8021a6cdcb89a0720ea5139c73a90c765988e75d6fbba5da41"),
    "x86_64-unknown-linux-musl": ("linux", "x86_64", "5e399a0d6299b2781657aa3fe1602d3ec18d47a39a262dd31f00be56be0a0023"),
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
