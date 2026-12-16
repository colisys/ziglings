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

const std = @import("std");

const Counter = struct {
    value: u32 = 0,

    pub fn addOne(self: *@This()) void {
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
