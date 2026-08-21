# gluck

buck2 build support for [Gleam](https://gleam.run). One root cell, no
vendored Facebook prelude -- everything here is custom rules on top of
buck2's built-in providers (`DefaultInfo`, `RunInfo`, platform/toolchain
types), since those are part of the buck2 binary itself, not the prelude
repo.

## Layout

- `.buckconfig` -- declares the `gleam` (root), `toolchains`, and `none`
  cells; wires the platform below into `[build] execution_platforms` and
  `[parser] target_platform_detector_spec`.
- `platforms/` -- a single prelude-free platform (`//platforms:default`)
  used as both target and execution platform. Local execution only.
- `toolchains/gleam/` -- `system_gleam_toolchain`, which just expects a
  `gleam` binary on `PATH` at action-execution time. Swap in a
  downloaded/pinned toolchain later without touching the rules, since
  consumers only depend on `GleamToolchainInfo`.
- `gleam_rules/defs.bzl` -- `gleam_library` and `gleam_binary`. Gleam
  compiles a whole package directory at once (`gleam.toml` + `src/`), not
  file-by-file like rustc/cc, so each rule assembles its inputs into a
  project dir (`symlinked_dir`) and runs a single `gleam build`/`gleam run`
  over it.
- `examples/hello/` -- a working `gleam_library` + `gleam_binary`.

## Try it

```
buck2 build //examples/hello:hello_lib   # -> build/ output dir
buck2 run   //examples/hello:hello       # -> "Hello from buck2!"
```

## Known limitations (first pass -- not wired up yet)

- **No `deps` between `gleam_library` targets.** Each package is built as
  a self-contained unit; there's no buck2-level dependency graph between
  Gleam packages yet, so local multi-package workspaces aren't supported.
- **Hex fetching happens inside the action**, unsandboxed and over the
  network (`local_only = True`), not through buck2's own dependency/cache
  machinery -- gleam's own `gleam.toml`/`manifest.toml` lockfile is what
  actually pins versions. Fine for a single dev machine, not hermetic.
- **No remote execution/cache config** on the platform -- see the buck2
  skill notes on wiring up `[buck2_re_client]` + `default_allow_cache_upload`
  if that's ever needed here.
