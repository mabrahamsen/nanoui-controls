//! An app that uses the library as an app does: only its published module
//! and nanoui, which the app makes with an option of its own (`portable`)
//! and hands to the library, so both share one copy of nanoui.
const std = @import("std");

pub fn build(b: *std.Build) void {
    const target = b.standardTargetOptions(.{});
    const optimize = b.standardOptimizeOption(.{});
    const nanoui = b.dependency("nanoui", .{ .target = target, .optimize = optimize, .portable = true }).module("nanoui");
    const controls = b.dependency("nanoui_controls", .{ .target = target, .optimize = optimize }).module("nanoui_controls");
    controls.addImport("nanoui", nanoui);

    const tests = b.addTest(.{ .root_module = b.createModule(.{
        .root_source_file = b.path("src/main.zig"),
        .target = target,
        .optimize = optimize,
        .imports = &.{
            .{ .name = "nanoui", .module = nanoui },
            .{ .name = "nanoui_controls", .module = controls },
        },
    }) });
    b.step("test", "Build and run the app's test").dependOn(&b.addRunArtifact(tests).step);
}
