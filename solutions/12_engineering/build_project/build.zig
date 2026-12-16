const std = @import("std");

pub fn build(b: *std.Build) void {
    const target = b.standardTargetOptions(.{});
    const optimize = b.standardOptimizeOption(.{});

    // 从本地路径依赖 pkg 取构建结果。
    const dep = b.dependency("pkg", .{
        .target = target,
        .optimize = optimize,
    });

    // pkg/build.zig 通过 b.addModule("pkg", ...) 暴露的模块名是 "pkg"。
    const pkg_mod = dep.module("pkg");

    const mod = b.createModule(.{
        .root_source_file = b.path("src/main.zig"),
        .target = target,
        .optimize = optimize,
    });
    mod.addImport("pkg", pkg_mod);

    // 生成构建选项模块，源码里用 @import("build_options").answer 读取。
    const opts = b.addOptions();
    opts.addOption(i32, "answer", 21);
    mod.addOptions("build_options", opts);

    const tests = b.addTest(.{ .root_module = mod });
    const run_tests = b.addRunArtifact(tests);
    const test_step = b.step("test", "运行单元测试");
    test_step.dependOn(&run_tests.step);
}
