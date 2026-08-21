"""buck2 rules for building Gleam packages by wrapping the real `gleam` CLI.

Gleam's own build system operates on a whole package directory (a
`gleam.toml` manifest plus a `src/` tree), not per-file compiler
invocations the way rustc/cc do, so each of these rules assembles its
inputs into one project directory (via `symlinked_dir`) and runs a single
`gleam` action over it, rather than compiling file-by-file.

Local deps between `gleam_library`/`gleam_binary` targets and Hex package
fetching are both out of scope for this first pass -- `deps` isn't wired
up yet. Treat this as a working skeleton for a single self-contained
package, not a full multi-package build graph.
"""

load("@toolchains//gleam:defs.bzl", "GleamToolchainInfo")

def _project_dir(ctx):
    srcs_map = {src.short_path: src for src in ctx.attrs.srcs}
    srcs_map["gleam.toml"] = ctx.attrs.manifest
    if ctx.attrs.lockfile:
        srcs_map["manifest.toml"] = ctx.attrs.lockfile
    return ctx.actions.symlinked_dir("project", srcs_map)

def _gleam_library_impl(ctx):
    toolchain = ctx.attrs._toolchain[GleamToolchainInfo]
    project_dir = _project_dir(ctx)
    build_dir = ctx.actions.declare_output("build", dir = True)

    ctx.actions.run(
        cmd_args(
            "sh", "-c",
            '(cd "$1" && "$2" build) && mkdir -p "$(dirname "$3")" && rm -rf "$3" && cp -r "$1/build" "$3"',
            "sh",
            project_dir,
            toolchain.compiler.args,
            build_dir.as_output(),
        ),
        category = "gleam_build",
        local_only = True,  # gleam isn't a hermetic/sandboxed toolchain here
    )

    return [DefaultInfo(default_output = build_dir)]

gleam_library = rule(
    impl = _gleam_library_impl,
    attrs = {
        "srcs": attrs.list(attrs.source(), default = []),
        "manifest": attrs.source(doc = "the package's gleam.toml"),
        "lockfile": attrs.option(attrs.source(), default = None, doc = "manifest.toml, if pinned"),
        "_toolchain": attrs.toolchain_dep(default = "toolchains//gleam:gleam", providers = [GleamToolchainInfo]),
    },
)

def _gleam_binary_impl(ctx):
    toolchain = ctx.attrs._toolchain[GleamToolchainInfo]
    project_dir = _project_dir(ctx)

    # `project_dir` renders as a path relative to the project root, which is
    # only valid as a `cd` target if the script is *invoked* with the project
    # root as cwd. `buck2 run` doesn't guarantee that -- it preserves
    # whatever directory the caller was in. `project_dir` and `run_script`
    # both land as sibling outputs under this target's own output dir, so
    # self-locate via `$0` instead of trusting the caller's cwd.
    run_script, hidden = ctx.actions.write(
        "run.sh",
        [
            "#!/bin/sh",
            "set -e",
            'cd "$(cd "$(dirname "$0")" && pwd)/project"',
            cmd_args(toolchain.compiler.args, "run", "-m", ctx.attrs.module, "--", "\"$@\"", delimiter = " "),
        ],
        is_executable = True,
        allow_args = True,
    )

    # `project_dir` is only referenced as text inside run.sh (a `cd` target),
    # not passed to `write` as a resolvable arg, so it isn't picked up by
    # `hidden` automatically -- add it explicitly or the script's `cd` fails
    # at run time with the project dir never having been materialized.
    hidden = hidden + [project_dir]

    return [
        DefaultInfo(default_output = run_script, other_outputs = hidden),
        RunInfo(args = cmd_args(run_script, hidden = hidden)),
    ]

gleam_binary = rule(
    impl = _gleam_binary_impl,
    attrs = {
        "srcs": attrs.list(attrs.source(), default = []),
        "manifest": attrs.source(doc = "the package's gleam.toml"),
        "lockfile": attrs.option(attrs.source(), default = None, doc = "manifest.toml, if pinned"),
        "module": attrs.string(doc = "module to run, passed to `gleam run -m`"),
        "_toolchain": attrs.toolchain_dep(default = "toolchains//gleam:gleam", providers = [GleamToolchainInfo]),
    },
)
