const std = @import("std");

pub fn build(b: *std.Build) void {
    // -------------------------------------------------------------------------
    // Options
    // -------------------------------------------------------------------------
    const option_target = b.standardTargetOptions(.{});
    const option_optimize = b.standardOptimizeOption(.{});

    // -------------------------------------------------------------------------
    // Dependencies
    // -------------------------------------------------------------------------
    const dependency_cffi = b.dependency("cffi", .{});

    // -------------------------------------------------------------------------
    // Translated
    // -------------------------------------------------------------------------
    const translated_cffi = blk: {
        const source = dependency_cffi.path("resources/custom_modules/cffi_example/waybar_cffi_module.h");
        const translated = b.addTranslateC(.{
            .root_source_file = source,
            .target = option_target,
            .optimize = option_optimize,
            .link_libc = true,
        });
        translated.linkSystemLibrary("gtk+-3.0", .{});
        break :blk translated;
    };

    // -------------------------------------------------------------------------
    // Modules
    // -------------------------------------------------------------------------
    const module_cffi = translated_cffi.addModule("cffi");

    const module_waybar = b.addModule("waybar", .{
        .root_source_file = b.path("src/root.zig"),
        .target = option_target,
        .optimize = option_optimize,
        .imports = &.{
            .{ .name = "cffi", .module = module_cffi },
        },
    });

    const module_goodbye = b.addModule("goodbye", .{
        .root_source_file = b.path("src/module/Goodbye.zig"),
        .target = option_target,
        .optimize = option_optimize,
        .imports = &.{
            .{ .name = "cffi", .module = module_cffi },
            .{ .name = "waybar", .module = module_waybar },
        },
    });

    const module_hello = b.addModule("hello", .{
        .root_source_file = b.path("src/module/Hello.zig"),
        .target = option_target,
        .optimize = option_optimize,
        .imports = &.{
            .{ .name = "cffi", .module = module_cffi },
            .{ .name = "waybar", .module = module_waybar },
        },
    });

    // -------------------------------------------------------------------------
    // Artifacts
    // -------------------------------------------------------------------------
    const artifact_cffi = b.addInstallFile(translated_cffi.getOutput(), "translated/cffi.zig");

    const artifact_goodbye = blk: {
        const library = b.addLibrary(.{ .name = "goodbye", .linkage = .dynamic, .root_module = module_goodbye });
        break :blk b.addInstallArtifact(library, .{});
    };

    const artifact_hello = blk: {
        const library = b.addLibrary(.{ .name = "hello", .linkage = .dynamic, .root_module = module_hello });
        break :blk b.addInstallArtifact(library, .{});
    };

    // -------------------------------------------------------------------------
    // Steps
    // -------------------------------------------------------------------------
    const step_install_cffi = b.step("install-cffi", "Install the translated cffi bindings");
    step_install_cffi.dependOn(&artifact_cffi.step);

    const step_install_goodbye = b.step("install-goodbye", "Install the goodbye library");
    step_install_goodbye.dependOn(&artifact_goodbye.step);

    const step_install_hello = b.step("install-hello", "Install the hello library");
    step_install_hello.dependOn(&artifact_hello.step);

    const step_install = b.getInstallStep();
    step_install.dependOn(step_install_goodbye);
    step_install.dependOn(step_install_hello);
}
