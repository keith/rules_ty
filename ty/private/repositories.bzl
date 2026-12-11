"""ty binary setup"""

load("@bazel_tools//tools/build_defs/repo:http.bzl", "http_archive")

visibility("private")

_VERSION = "1.4.0"

_RELEASES = {
    "aarch64-apple-darwin": ("macos", "aarch64", "da95ca55f223889a881a1626369d627649fb89295bef5e9116ee866011f7e316"),
    "aarch64-pc-windows-msvc": ("windows", "aarch64", "99171d1e1176c5ccca7e35e54f8af5697b8a8b9e38da467ab6bb5b09fef60a0e"),
    "aarch64-unknown-linux-musl": ("linux", "aarch64", "ed89cfcc99dad10d147f4c5213232ceff1a8a4add2186dbde65ff560a16f27ac"),
    "x86_64-apple-darwin": ("macos", "x86_64", "39d5c84b3e09f443fa3af7b2a5440d53169c40e13252fdbfd8fe8920031aad6b"),
    "x86_64-pc-windows-msvc": ("windows", "x86_64", "978f7b9323fca20230151fd412d38a385222dc17c7c643552f6c8be4a583359f"),
    "x86_64-unknown-linux-musl": ("linux", "x86_64", "80ec879076c2c97f33c19f22600ea3a60bc9bf631703beb4d17bfbb8fea7cb01"),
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
