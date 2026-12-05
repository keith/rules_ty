"""Instantiate the aspect from a consumer package, as downstream repos do."""

load("//ty:defs.bzl", "make_ty_aspect")

wheel_aspect = make_ty_aspect(config = Label(":config"), suppression_tags = ["skip-ty"])
