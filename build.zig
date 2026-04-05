const std = @import("std");

pub fn build(b: *std.Build) void {
    const target = b.standardTargetOptions(.{});
    const optimize = b.standardOptimizeOption(.{});

    // Phantom is a build-time package dependency declared in build.zig.zon.
    // The framework modules are compiled into janus; there is no Phantom
    // runtime, daemon, or installed filesystem tree.
    //
    // Phantom exposes three modules:
    //   phantom        core runtime, UI, widgets, GPU
    //   phantom-term   terminal server/PTY/VT/grid (re-exports the core)
    //   phantom-audio  audio output sink
    // Janus is a terminal, so it consumes phantom-term.
    const phantom_dep = b.dependency("phantom", .{ .target = target, .optimize = optimize });
    const term = phantom_dep.module("phantom-term");

    const app = b.createModule(.{
        .root_source_file = b.path("src/main.zig"),
        .target = target,
        .optimize = optimize,
    });
    app.link_libc = true;
    app.addImport("phantom-term", term);
    const exe = b.addExecutable(.{ .name = "janus", .root_module = app });
    b.installArtifact(exe);

    // The shipped binary must depend only on system libraries: Phantom is
    // compiled in, never linked at runtime.
    const standalone = b.addSystemCommand(&.{ "sh", "tools/check-standalone.sh" });
    standalone.addFileArg(exe.getEmittedBin());
    b.step("standalone", "Prove the built binary depends only on system libraries, not Phantom").dependOn(&standalone.step);

    const dist = b.step("dist", "Create the standalone release directory");
    const install_dist = b.addInstallBinFile(exe.getEmittedBin(), "janus");
    dist.dependOn(&install_dist.step);

    const run = b.addRunArtifact(exe);
    run.step.dependOn(b.getInstallStep());
    b.step("run", "Run Janus").dependOn(&run.step);

    const app_module = b.createModule(.{
        .root_source_file = b.path("src/app.zig"),
        .target = target,
        .optimize = optimize,
        .imports = &.{.{ .name = "phantom-term", .module = term }},
    });

    const tests = b.addTest(.{
        .name = "janus-tests",
        .root_module = b.createModule(.{
            .root_source_file = b.path("tests/app_test.zig"),
            .target = target,
            .optimize = optimize,
        }),
    });
    const test_step = b.step("test", "Run Janus application and input tests");
    const run_tests = b.addRunArtifact(tests);
    tests.root_module.addImport("phantom-term", term);
    tests.root_module.addImport("janus-app", app_module);
    test_step.dependOn(&run_tests.step);

    // Input-to-PTY fidelity suite: pure key translation plus real-PTY
    // assertions about the exact bytes a child receives.
    const input_tests = b.addTest(.{
        .name = "janus-input-tests",
        .root_module = b.createModule(.{
            .root_source_file = b.path("tests/input_test.zig"),
            .target = target,
            .optimize = optimize,
        }),
    });
    const run_input_tests = b.addRunArtifact(input_tests);
    input_tests.root_module.addImport("phantom-term", term);
    input_tests.root_module.addImport("janus-app", app_module);
    test_step.dependOn(&run_input_tests.step);
}
