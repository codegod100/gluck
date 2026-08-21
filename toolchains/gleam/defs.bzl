# A "system" gleam toolchain: assumes a `gleam` binary is already on PATH
# at action-execution time (this box doesn't have one installed -- see
# README). A pinned/downloaded toolchain can replace this later without
# touching gleam_rules/defs.bzl, since consumers only see GleamToolchainInfo.

GleamToolchainInfo = provider(fields = ["compiler"])

def _system_gleam_toolchain_impl(ctx):
    return [
        DefaultInfo(),
        GleamToolchainInfo(
            compiler = RunInfo(args = ["gleam"]),
        ),
    ]

system_gleam_toolchain = rule(
    impl = _system_gleam_toolchain_impl,
    attrs = {},
    is_toolchain_rule = True,
)
