//! # 风格与命名（style guide）
//!
//! Zig 官方风格指南的命名约定：
//! - 类型 / 命名空间：`TitleCase`（例如 `Counter`）
//! - 函数 / 方法：`camelCase`（例如 `addOne`）
//! - 变量 / 字段 / 常量 / 文件名：`snake_case`
//!
//! 任务：
//! 1. 模板把类型命名为 `counter`、方法命名为 `add_one`，不符合测试里的约定。
//! 2. 将类型改名为 `Counter`，方法改名为 `addOne`。
//! 3. 运行 `zig test exercises/12_engineering/style_naming.zig`。

// 知识铺垫（开始练习前先读）
// 一份代码里如果同一个概念一会儿叫 `Counter`、一会儿叫 `counter_t`、方法一会儿 `add_one`、一会儿 `addOne`，读起来就很费劲。Zig 官方风格指南按“这是什么种类的东西”统一了大小写写法。加上 Zig 的编译期内省能力（能问一个类型“叫什么名字、有没有这个声明、有没有这个字段”），命名规范甚至可以被测试自动验证。
//
// 基本示例：
//   const Counter = struct {                 // 类型：TitleCase
//       value: u32 = 0,                      // 字段：snake_case
//       pub fn addOne(self: *@This()) void { // 方法：camelCase
//           self.value += 1;
//       }
//   };
//   const has_add_one = @hasDecl(Counter, "addOne"); // true
//
// 要点：
//  - 约定是：类型和命名空间用 `TitleCase`（如 `Counter`），函数和方法用 `camelCase`（如 `addOne`），变量、字段、常量、文件名用 `snake_case`。
//  - 大小写不是编译器强制的语法规则，但风格指南和社区一致遵守；类型首字母大写还让它们在代码里和变量一眼可分。
//  - `@typeName(T)` 给出类型的完整名字（含命名空间路径），测试用 `endsWith` 检查后缀；`@hasDecl(T, "x")` 查容器是否有某声明；`@hasField` 查结构体字段。
//  - 改名要彻底：定义和所有调用点一起改，旧名字必须消失（测试专门断言旧名字不存在），而不是新旧并存留个别名。
//
// 运行 `ziglings hint` 可查看按你的语言背景（C/C++、Rust、零基础、其他语言）定制的类比。

const std = @import("std");

// BUG: 类型名应使用 TitleCase（Counter），方法名应使用 camelCase（addOne）。
const counter = struct {
    value: u32 = 0,

    pub fn add_one(self: *@This()) void {
        self.value += 1;
    }
};

test "类型名使用 TitleCase" {
    try std.testing.expect(std.mem.endsWith(u8, @typeName(Counter), "Counter"));
    try std.testing.expect(@hasDecl(Counter, "addOne"));
    try std.testing.expect(!@hasDecl(Counter, "add_one"));
    try std.testing.expect(@hasField(Counter, "value"));
}

test "变量与字段使用 snake_case" {
    var my_counter: Counter = .{};
    my_counter.addOne();
    my_counter.addOne();
    try std.testing.expectEqual(@as(u32, 2), my_counter.value);
}
