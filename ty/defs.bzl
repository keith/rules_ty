"""Bazel aspect and test for the ty Python type checker."""

load(":ty_aspect.bzl", _make_ty_aspect = "make_ty_aspect", _ty_aspect = "ty_aspect")
load(":ty_test.bzl", _ty_test = "ty_test")

make_ty_aspect = _make_ty_aspect
ty_aspect = _ty_aspect
ty_test = _ty_test
