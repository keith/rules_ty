"""ty binary setup"""

load("@bazel_tools//tools/build_defs/repo:http.bzl", "http_archive")

visibility("private")

_VERSION = "1.1.0"

_RELEASES = {
    "aarch64-apple-darwin": ("macos", "aarch64", "851da936d2215a7337607d92bff755d54f31064c1aabd14493b09f520b00306b"),
    "aarch64-pc-windows-msvc": ("windows", "aarch64", "2d5a855e17215b46a52681aca491f0ebab0403f6a5b69fccfc4d6117a5f426db"),
    "aarch64-unknown-linux-musl": ("linux", "aarch64", "8e9a2c5d24f5b307cf147d27e395949b1763078963ccfda6184b6c53deb44dba"),
    "x86_64-apple-darwin": ("macos", "x86_64", "ca55cda4d53fbc120570770d09533aca2bffe21a95f0ca4a0a6674fb09f08381"),
    "x86_64-pc-windows-msvc": ("windows", "x86_64", "cc813cf1a44aab0e331010712cb805837ea8c670f8e3123cc84a69902c2d401b"),
    "x86_64-unknown-linux-musl": ("linux", "x86_64", "8e509dbf97207fa1cf58641b7ab521e82d94c4577e64c2c2fab78001c5f85a70"),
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
