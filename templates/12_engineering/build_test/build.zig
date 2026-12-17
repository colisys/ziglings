// 知识铺垫（开始练习前先读）
// 要运行测试或产出程序，得有人告诉编译器“源码在哪、给什么目标平台、怎么优化”。Zig 的做法是让你在 `build.zig` 里用 Zig 语言本身写这份构建说明书：它是普通的 Zig 程序，用 `std.Build` 的 API 拼出构建图，再通过 `zig build 步骤名` 触发。0.17 重构了这个 API，把 target、optimize 这类设置统一挂到“模块”（module）对象上，`addTest` 只接收模块，旧写法就会编译报参数错误。
//
// 基本示例：
//   pub fn build(b: *std.Build) void {
//       const target = b.standardTargetOptions(.{});
//       const optimize = b.standardOptimizeOption(.{});
//       const mod = b.createModule(.{ .root_source_file = b.path("src/main.zig"), .target = target, .optimize = optimize });
//       const tests = b.addTest(.{ .root_module = mod });
//       const run = b.addRunArtifact(tests);
//       b.step("test", "运行测试").dependOn(&run.step);
//   }
//
// 要点：
//  - `build.zig` 的入口是 `pub fn build(b: *std.Build) void`；`b.standardTargetOptions(.{})` 和 `b.standardOptimizeOption(.{})` 让用户在命令行用 `-Dtarget`、`-Doptimize` 指定。
//  - 0.17 的心智模型是“先造模块，再交给产物”：`b.createModule(.{ .root_source_file = ..., .target = ..., .optimize = ... })` 产出模块，`b.addTest(.{ .root_module = 那个模块 })` 用它编测试。
//  - `b.addRunArtifact` 把编译产物包成“可运行”的步骤；`b.step("test", "说明")` 定义用户输入的步骤名；`dependOn` 把步骤连成依赖关系（`zig build test` 会沿着依赖去跑）。
//  - 源码位置用 `b.path(...)` 得到的是 `LazyPath`，不是普通字符串；读到字段类型不匹配的报错时，应当直接去看 `std.Build` 相关函数的签名，而不是猜。
//
// 运行 `ziglings hint` 可查看按你的语言背景（C/C++、Rust、零基础、其他语言）定制的类比。

const std = @import("std");

pub fn build(b: *std.Build) void {
    const target = b.standardTargetOptions(.{});
    const optimize = b.standardOptimizeOption(.{});

    // BUG: 0.17 的 addTest 不接受顶层 root_source_file / target / optimize，
    // 必须用 .root_module = b.createModule(.{...})。
    const tests = b.addTest(.{
        .root_source_file = b.path("src/main.zig"),
        .target = target,
        .optimize = optimize,
    });

    const run_tests = b.addRunArtifact(tests);
    const test_step = b.step("test", "运行单元测试");
    test_step.dependOn(&run_tests.step);
}
