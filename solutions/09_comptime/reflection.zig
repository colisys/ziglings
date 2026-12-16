//! 09_comptime/reflection.zig — 编译期反射（0.17 数组结构体风格）
//
// 学习目标：
// 1. `@typeInfo(T).@"struct"` 用并列切片描述字段：`field_names` / `field_types` /
//    `field_attrs`，另外 `decl_names` 列出结构体声明名（旧地址 `.fields` 已不存在）。
// 2. `inline for (field_names, field_types) |name, T|` 同时遍历名字和类型。
// 3. `@hasDecl` 在 0.17 只对 pub 声明返回 true（同文件里的私有声明也是 false）。
// 4. `@hasField`、`@field`、`@fieldParentPtr` 做字段层面的动态访问。

const std = @import("std");

const Config = struct {
    host: []const u8 = "localhost",
    port: u16 = 8080,
    debug: bool = false,

    pub fn describe() []const u8 {
        return "config";
    }

    pub fn secret() u8 {
        return 7;
    }
};

const Point = struct { x: i32 = 0, y: i32 = 0 };

test "reflection: struct fields" {
    const info = @typeInfo(Config).@"struct";

    try std.testing.expectEqual(@as(usize, 3), info.field_names.len);
    try std.testing.expectEqualStrings("host", info.field_names[0]);
    try std.testing.expectEqualStrings("port", info.field_names[1]);
    try std.testing.expectEqualStrings("debug", info.field_names[2]);
    try std.testing.expectEqual(@as(type, u16), info.field_types[1]);
    // field_attrs 与字段一一对应（默认值等在 field_attrs[i] 里）
    try std.testing.expectEqual(info.field_names.len, info.field_attrs.len);

    // inline for 同时遍历字段名与字段类型
    var found_debug = false;
    inline for (info.field_names, info.field_types) |name, T| {
        if (std.mem.eql(u8, name, "debug")) {
            try comptime std.testing.expect(T == bool);
            found_debug = true;
        }
    }
    try std.testing.expect(found_debug);

    // decl_names 列出结构体的声明（不含字段名）
    var found_describe = false;
    for (info.decl_names) |name| {
        if (std.mem.eql(u8, name, "describe")) found_describe = true;
    }
    try std.testing.expect(found_describe);
}

test "reflection: decls and field access" {
    try std.testing.expect(@hasDecl(Config, "describe"));
    try std.testing.expect(@hasDecl(Config, "secret"));
    try std.testing.expect(!@hasDecl(Config, "nope"));

    var p = Point{ .x = 1, .y = 2 };
    @field(p, "x") = 10;
    try std.testing.expectEqual(@as(i32, 10), p.x);

    try std.testing.expect(@hasField(Point, "y"));
    try std.testing.expect(!@hasField(Point, "z"));

    const back: *Point = @fieldParentPtr("x", &p.x);
    try std.testing.expectEqual(@as(i32, 10), back.x);
    try std.testing.expectEqual(@as(i32, 2), back.y);
}
