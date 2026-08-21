# A minimal, prelude-free platform: one target that doubles as both the
# target platform (via `PlatformInfo`) and the sole execution platform
# (via `ExecutionPlatformRegistrationInfo`), matching what
# `[parser] target_platform_detector_spec` and `[build] execution_platforms`
# each need to point at. Local execution only -- no remote/RE config.

def _default_platform_impl(ctx):
    constraints = ConfigurationInfo(constraints = {}, values = {})
    platform = PlatformInfo(label = str(ctx.label.raw_target()), configuration = constraints)
    executor_config = CommandExecutorConfig(
        local_enabled = True,
        remote_enabled = False,
    )
    exec_platform = ExecutionPlatformInfo(
        label = ctx.label.raw_target(),
        configuration = constraints,
        executor_config = executor_config,
    )
    return [
        DefaultInfo(),
        platform,
        exec_platform,
        ExecutionPlatformRegistrationInfo(platforms = [exec_platform]),
    ]

default_platform = rule(
    impl = _default_platform_impl,
    attrs = {},
)
