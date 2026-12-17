// 知识铺垫（开始练习前先读）
// 稍大的项目会拆成多个包，还会希望把一些编译期配置（版本号、开关、常量）注入源码。Zig 用 `build.zig.zon` 声明依赖哪些包，用 `b.dependency(...)` 运行依赖的构建脚本并把它的模块取出来；用 `b.addOptions()` 造一个“构建选项模块”让源码 `@import("build_options")`。关键点是：源码里的每个 `@import("xxx")` 都必须在构建脚本里显式连好线，否则就是“找不到模块”。
//
// 基本示例：
//   const dep = b.dependency("pkg", .{ .target = target, .optimize = optimize });
//   const pkg_mod = dep.module("pkg"); // 名字来自依赖的 b.addModule("pkg", ...)
//   mod.addImport("pkg", pkg_mod);      // 源码 @import("pkg") 才能找到
//   const opts = b.addOptions();
//   opts.addOption(i32, "answer", 21);
//   mod.addOptions("build_options", opts); // 源码读 @import("build_options").answer
//
// 要点：
//  - `build.zig.zon` 的 `.dependencies` 列出包名和路径，`b.dependency("包名", .{ .target = ..., .optimize = ... })` 返回该依赖的构建结果。
//  - 依赖暴露哪些模块、模块叫什么名字，由依赖自己 `build.zig` 里的 `b.addModule("名字", ...)` 决定，不是默认的 `root`；要用 `dep.module("那个名字")` 取出来。
//  - 取出之后还得用 `你的模块.addImport("源码里 import 的名字", 依赖模块)` 挂上去，源码的 `@import("pkg")` 才认得。
//  - `b.addOptions()` 加 `opts.addOption(类型, "键名", 值)` 生成选项值，再用 `mod.addOptions("模块名", opts)` 注册成可导入模块；源码用 `.键名` 读取，且读出来的类型要和 `addOption` 的实参类型对得上。
//
// 运行 `ziglings hint` 可查看按你的语言背景（C/C++、Rust、零基础、其他语言）定制的类比。

const std = @import("std");

pub fn build(b: *std.Build) void {
    const target = b.standardTargetOptions(.{});
    const optimize = b.standardOptimizeOption(.{});

    // 从本地路径依赖 pkg 取构建结果。
    const dep = b.dependency("pkg", .{
        .target = target,
        .optimize = optimize,
    });

    // BUG 1: pkg/build.zig 暴露的模块名是 "pkg"，不是 "root"。
    const pkg_mod = dep.module("root");

    const mod = b.createModule(.{
        .root_source_file = b.path("src/main.zig"),
        .target = target,
        .optimize = optimize,
    });
    mod.addImport("pkg", pkg_mod);

    // 生成构建选项模块，源码里用 @import("build_options").answer 读取。
    const opts = b.addOptions();
    opts.addOption(i32, "answer", 21);

    // BUG 2: 缺少下面这行，src/main.zig 的 @import("build_options") 会报错。
    // mod.addOptions("build_options", opts);

    const tests = b.addTest(.{ .root_module = mod });
    const run_tests = b.addRunArtifact(tests);
    const test_step = b.step("test", "运行单元测试");
    test_step.dependOn(&run_tests.step);
}
