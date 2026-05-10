const std = @import("std");

pub fn build(b: *std.Build) void {
    const target = b.standardTargetOptions(.{});
    const optimize = b.standardOptimizeOption(.{});
    const mod = b.addModule("boids", .{
        .root_source_file = b.path("src/root.zig"),
        .target = target,
    });

    const exe = b.addExecutable(.{
        .name = "boids",
        .root_module = b.createModule(.{
            .root_source_file = b.path("src/main.zig"),
            .target = target,
            .optimize = optimize,
            .imports = &.{
                .{ .name = "boids", .module = mod },
            },
        }),
    });

    const raylib_header = b.addTranslateC(.{
        .optimize = optimize,
        .root_source_file = b.path("libs/raylib/include/raylib.h"),
        .link_libc = true,
        .target = target,
    });

    const raylib_math_header = b.addTranslateC(.{
        .optimize = optimize,
        .root_source_file = b.path("libs/raylib/include/raymath.h"),
        .link_libc = true,
        .target = target,
    });

    const raygui_header = b.addTranslateC(.{
        .optimize = optimize,
        .root_source_file = b.path("libs/raygui/raygui.h"),
        .link_libc = true,
        .target = target,
    });

    raygui_header.addIncludePath(b.path("libs/raylib/include/"));

    const raylib = raylib_header.createModule();
    const raylib_math = raylib_math_header.createModule();
    const raygui = raygui_header.createModule();

    if (target.result.os.tag == .linux) {
        exe.root_module.linkSystemLibrary("GL", .{});
        exe.root_module.linkSystemLibrary("rt", .{});
        exe.root_module.linkSystemLibrary("dl", .{});
        exe.root_module.linkSystemLibrary("m", .{});
        exe.root_module.linkSystemLibrary("X11", .{});
    } else if (target.result.os.tag == .windows) {
        exe.root_module.linkSystemLibrary("winmm", .{});
        exe.root_module.linkSystemLibrary("gdi32", .{});
        exe.root_module.linkSystemLibrary("opengl32", .{});
    } else {
        std.debug.print("Currently nto supported OS Target\n", .{});
    }

    exe.root_module.addObjectFile(b.path("libs/raylib/lib/libraylib.a"));
    exe.root_module.addCSourceFile(.{ .file = b.path("libs/raygui/raygui.c") });
    exe.root_module.addIncludePath(b.path("libs/raylib/include/"));

    exe.root_module.addImport("rl", raylib);
    exe.root_module.addImport("rlm", raylib_math);
    exe.root_module.addImport("rlg", raygui);

    b.installArtifact(exe);

    const run_step = b.step("run", "Run the app");

    const run_cmd = b.addRunArtifact(exe);
    run_step.dependOn(&run_cmd.step);
    run_cmd.step.dependOn(b.getInstallStep());

    if (b.args) |args| {
        run_cmd.addArgs(args);
    }

    const mod_tests = b.addTest(.{
        .root_module = mod,
    });

    const run_mod_tests = b.addRunArtifact(mod_tests);

    const exe_tests = b.addTest(.{
        .root_module = exe.root_module,
    });

    const run_exe_tests = b.addRunArtifact(exe_tests);

    const test_step = b.step("test", "Run tests");
    test_step.dependOn(&run_mod_tests.step);
    test_step.dependOn(&run_exe_tests.step);
}
