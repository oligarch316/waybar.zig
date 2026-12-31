const std = @import("std");

pub fn build(b: *std.Build) void {
    // -------------------------------------------------------------------------
    // Options
    // -------------------------------------------------------------------------
    const options = .{
        .optimize = b.standardOptimizeOption(.{}),
        .target = b.standardTargetOptions(.{}),
    };

    // -------------------------------------------------------------------------
    // Dependencies
    // -------------------------------------------------------------------------
    const dependencies = .{
        .cffi = b.dependency("cffi", .{}),
        .grpc = b.dependency("grpc", .{ .target = options.target, .optimize = options.optimize }),
        .mullvad = b.dependency("mullvad", .{}),
        .protobuf = b.dependency("protobuf", .{ .target = options.target, .optimize = options.optimize }),
    };

    // -------------------------------------------------------------------------
    // Generated
    // -------------------------------------------------------------------------
    const generated = generated_blk: {
        const protoc_mullvad = blk: {
            const plugin = dependencies.protobuf.artifact("protoc-gen-zig");
            const proto_directory = dependencies.mullvad.path("mullvad-management-interface/proto");
            const proto_file = proto_directory.path(b, "management_interface.proto");

            const run_protoc = b.addSystemCommand(&.{"protoc"});
            run_protoc.setName("protoc mullvad");
            run_protoc.addArtifactArg2(plugin, .{ .prefix = "--plugin=protoc-gen-zig=" });
            run_protoc.addDirectoryArg2(proto_directory, .{ .prefix = "--proto_path=" });
            const output_protoc = run_protoc.addOutputDirectoryArg2("mullvad", .{ .prefix = "--zig_out=" });
            run_protoc.addFileArg2(proto_file, .{});

            // Workaround: zig-protobuf 7.0.0 refers to a message nested in this same file through a name it
            // never declares (the ShadowsocksCiphers rpc). Dropping the prefix makes the reference valid.
            const run_patch = b.addSystemCommand(&.{ "sed", "s/ErrorSet!mullvad_daemon_management_interface\\./ErrorSet!/" });
            run_patch.setName("patch mullvad bindings");
            run_patch.addFileArg2(output_protoc.path(b, "mullvad_daemon/management_interface.pb.zig"), .{});
            const output_patch = run_patch.captureStdOut(.{});

            const output = b.addWriteFiles();
            _ = output.addCopyDirectory(output_protoc.path(b, "google"), "google", .{});
            _ = output.addCopyFile(output_patch, "mullvad_daemon/management_interface.pb.zig");
            _ = output.add("root.zig",
                \\pub const management = @import("mullvad_daemon/management_interface.pb.zig");
                \\
            );

            break :blk output;
        };

        const translatec_cffi = blk: {
            const source = dependencies.cffi.path("resources/custom_modules/cffi_example/waybar_cffi_module.h");
            const translatec = b.addTranslateC(.{
                .root_source_file = source,
                .target = options.target,
                .optimize = options.optimize,
                .link_libc = true,
            });

            translatec.linkSystemLibrary("gtk+-3.0", .{});
            break :blk translatec;
        };

        break :generated_blk .{
            .protoc = .{ .mullvad = protoc_mullvad },
            .translatec = .{ .cffi = translatec_cffi },
        };
    };

    // -------------------------------------------------------------------------
    // Modules
    // -------------------------------------------------------------------------
    const modules = modules_blk: {
        const cffi = generated.translatec.cffi.addModule("cffi");
        const grpc = dependencies.grpc.module("grpc");
        const protobuf = dependencies.protobuf.module("protobuf");

        const mullvadrpc = b.createModule(.{
            .root_source_file = generated.protoc.mullvad.getDirectory().path(b, "root.zig"),
            .target = options.target,
            .optimize = options.optimize,
            .imports = &.{
                .{ .name = "protobuf", .module = protobuf },
            },
        });

        const waybar = b.addModule("waybar", .{
            .root_source_file = b.path("src/root.zig"),
            .target = options.target,
            .optimize = options.optimize,
            .imports = &.{
                .{ .name = "cffi", .module = cffi },
            },
        });

        const goodbye = b.addModule("goodbye", .{
            .root_source_file = b.path("src/module/Goodbye.zig"),
            .target = options.target,
            .optimize = options.optimize,
            .imports = &.{
                .{ .name = "cffi", .module = cffi },
                .{ .name = "waybar", .module = waybar },
            },
        });

        const hello = b.addModule("hello", .{
            .root_source_file = b.path("src/module/Hello.zig"),
            .target = options.target,
            .optimize = options.optimize,
            .imports = &.{
                .{ .name = "cffi", .module = cffi },
                .{ .name = "waybar", .module = waybar },
            },
        });

        break :modules_blk .{
            .cffi = cffi, .grpc = grpc, .protobuf = protobuf,
            .mullvadrpc = mullvadrpc,
            .waybar = waybar,
            .goodbye = goodbye,
            .hello = hello,
        };
    };

    // TODO
    const module_mullvad_client = b.addModule("mullvad_client", .{
        .root_source_file = b.path("src/mullvad/main.zig"),
        .target = options.target,
        .optimize = options.optimize,
        .imports = &.{
            .{ .name = "grpc", .module = modules.grpc },
            .{ .name = "mullvadrpc", .module = modules.mullvadrpc },
        },
    });

    // -------------------------------------------------------------------------
    // Artifacts
    // -------------------------------------------------------------------------
    const artifacts = .{
        .executables = .{}, // TODO
        .libraries = .{
            .goodbye = b.addLibrary(.{ .name = "goodbye", .linkage = .dynamic, .root_module = modules.goodbye }),
            .hello = b.addLibrary(.{ .name = "hello", .linkage = .dynamic, .root_module = modules.hello }),
        },
    };

    // TODO
    const artifact_mullvad_client = b.addExecutable(.{ .name = "mullvad-client", .root_module = module_mullvad_client });

    // -------------------------------------------------------------------------
    // Installs
    // -------------------------------------------------------------------------
    const installs = installs_blk: {
        const protoc_mullvad = b.addInstallDirectory(.{
            .source_dir = generated.protoc.mullvad.getDirectory(),
            .install_dir = .prefix,
            .install_subdir = "gen/protoc/mullvad",
        });

        const translatec_cffi = b.addInstallFile(generated.translatec.cffi.getOutput(), "gen/translatec/cffi.zig");

        break :installs_blk .{
            .executables = .{}, // TODO
            .libraries = .{
                .goodbye = b.addInstallArtifact(artifacts.libraries.goodbye, .{}),
                .hello = b.addInstallArtifact(artifacts.libraries.hello, .{}),
            },
            .protoc = .{ .mullvad = protoc_mullvad },
            .translatec = .{ .cffi = translatec_cffi },
        };
    };

    // -------------------------------------------------------------------------
    // Steps
    // -------------------------------------------------------------------------
    {
        const builder: StepBuilder = .{ .b = b };

        const generate_translatec_cffi = builder.create("generate-translatec-cffi", "TODO description", &.{ &installs.translatec.cffi.step });
        const generate_protoc_mullvad = builder.create("generate-protoc-mullvad", "TODO description", &.{ &installs.protoc.mullvad.step });
        builder.add("generate", "TODO description", &.{ generate_translatec_cffi, generate_protoc_mullvad });

        const install_library_goodbye = builder.create("install-library-goodbye", "TODO description", &.{ &installs.libraries.goodbye.step });
        const install_library_hello = builder.create("install-library-hello", "TODO description", &.{ &installs.libraries.hello.step });
        const install_libraries = builder.create("install-libraries", "TODO description", &.{ install_library_goodbye, install_library_hello });
        builder.linkInstall(&.{ install_libraries });
    }

    // TODO
    const step_run_mullvad_client = b.step("run-mullvad-client", "Run the standalone mullvad client");
    step_run_mullvad_client.dependOn(&b.addRunArtifact(artifact_mullvad_client).step);
}

const StepBuilder = struct {
    b: *std.Build,

    fn add(self: StepBuilder, name: []const u8, description: []const u8, deps: []const *std.Build.Step) void {
        _ = self.create(name, description, deps);
    }

    fn create(self: StepBuilder, name: []const u8, description: []const u8, deps: []const *std.Build.Step) *std.Build.Step {
        const step = self.b.step(name, description);
        link(step, deps);
        return step;
    }

    fn linkInstall(self: StepBuilder, deps: []const *std.Build.Step) void {
        link(self.b.getInstallStep(), deps);
    }

    fn link(step: *std.Build.Step, deps: []const *std.Build.Step) void {
        for (deps) |dep| step.dependOn(dep);
    }
};
