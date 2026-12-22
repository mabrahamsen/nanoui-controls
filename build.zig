//! nanoui-controls: controls for nanoui apps, built on nanoui's
//! core. An app adds it with `zig fetch --save` and imports the module:
//!
//!     const controls = b.dependency("nanoui_controls", .{ .target = target, .optimize = optimize });
//!     exe.root_module.addImport("nanoui_controls", controls.module("nanoui_controls"));

const std = @import("std");

pub fn build(b: *std.Build) void {
    const target = b.standardTargetOptions(.{});
    const optimize = b.standardOptimizeOption(.{});
    const nanoui = b.dependency("nanoui", .{ .target = target, .optimize = optimize }).module("nanoui");

    const controls = b.addModule("nanoui_controls", .{
        .root_source_file = b.path("src/controls.zig"),
        .target = target,
        .optimize = optimize,
        .imports = &.{.{ .name = "nanoui", .module = nanoui }},
    });

    const tests = b.addTest(.{ .root_module = controls });
    const test_step = b.step("test", "Run the controls' tests");
    test_step.dependOn(&b.addRunArtifact(tests).step);

    // The guide's examples, compiled, and checked against the pages they
    // are on (tests/guide.zig), which it reads from the build's root.
    const guide = b.addTest(.{ .root_module = b.createModule(.{
        .root_source_file = b.path("tests/guide.zig"),
        .target = target,
        .optimize = optimize,
        .imports = &.{
            .{ .name = "nanoui", .module = nanoui },
            .{ .name = "nanoui_controls", .module = controls },
        },
    }) });
    const run_guide = b.addRunArtifact(guide);
    run_guide.setCwd(b.path("."));
    // The pages are read as it runs, so the build can't see them change.
    run_guide.has_side_effects = true;
    test_step.dependOn(&run_guide.step);

    // What the library's source is held to, read from `src/` as it runs
    // (tests/source.zig).
    const source = b.addTest(.{ .root_module = b.createModule(.{
        .root_source_file = b.path("tests/source.zig"),
        .target = target,
        .optimize = optimize,
    }) });
    const run_source = b.addRunArtifact(source);
    run_source.setCwd(b.path("."));
    run_source.has_side_effects = true;
    test_step.dependOn(&run_source.step);

    // The snapshot tests draw with nanoui's own text and CPU renderer, so
    // a drawing is the same on any machine (tests/snapshots.zig).
    const update = b.option(bool, "update-snapshots", "Write the snapshot tests' PNGs instead of comparing them") orelse false;
    const portable = b.dependency("nanoui", .{ .target = target, .optimize = optimize, .portable = true }).module("nanoui");
    const snapshot_options = b.addOptions();
    snapshot_options.addOption(bool, "update", update);
    const snapshots = b.addTest(.{ .root_module = b.createModule(.{
        .root_source_file = b.path("tests/snapshots.zig"),
        .target = target,
        .optimize = optimize,
        .imports = &.{
            .{ .name = "nanoui", .module = portable },
            .{ .name = "nanoui_controls", .module = b.createModule(.{
                .root_source_file = b.path("src/controls.zig"),
                .target = target,
                .optimize = optimize,
                .imports = &.{.{ .name = "nanoui", .module = portable }},
            }) },
        },
    }) });
    snapshots.root_module.addOptions("snapshot_options", snapshot_options);
    const run_snapshots = b.addRunArtifact(snapshots);
    run_snapshots.setCwd(b.path("."));
    // The PNGs are read at run time: a changed one runs the tests again.
    run_snapshots.has_side_effects = true;
    b.step("test-snapshots", "Compare the controls' drawings with tests/snapshots").dependOn(&run_snapshots.step);

    const docs = b.addObject(.{ .name = "nanoui_controls", .root_module = controls });
    const install_docs = b.addInstallDirectory(.{
        .source_dir = docs.getEmittedDocs(),
        .install_dir = .prefix,
        .install_subdir = "docs",
    });
    b.step("docs", "Build the API docs into zig-out/docs").dependOn(&install_docs.step);

    // The gallery of the controls: `zig build` builds it, `zig build
    // gallery` runs it.
    const gallery = b.addExecutable(.{
        .name = "gallery",
        .root_module = b.createModule(.{
            .root_source_file = b.path("examples/gallery/main.zig"),
            .target = target,
            .optimize = optimize,
            .imports = &.{
                .{ .name = "nanoui", .module = nanoui },
                .{ .name = "nanoui_controls", .module = controls },
            },
        }),
    });
    b.installArtifact(gallery);
    b.step("gallery", "Run the gallery of the controls").dependOn(&b.addRunArtifact(gallery).step);
}
