//! 09_comptime/reflection.zig — 编译期反射（0.17 数组结构体风格）
//
// 学习目标：
// 1. `@typeInfo(T).@"struct"` 用并列切片描述字段：`field_names` / `field_types` /
//    `field_attrs`，另外 `decl_names` 列出结构体声明名（旧地址 `.fields` 已不存在）。
// 2. `inline for (field_names, field_types) |name, T|` 同时遍历名字和类型。
// 3. `@hasDecl` 在 0.17 只对 pub 声明返回 true（同文件里的私有声明也是 false）。
// 4. `@hasField`、`@field`、`@fieldParentPtr` 做字段层面的动态访问。
//
// 任务（两处）：
// (a) 下面的 `info.fields` / `f.name` / `f.type` 是旧 API，0.17 编译报
//     `no field named 'fields' in struct 'lang.Type.Struct'`，请改写为 field_names/field_types。
// (b) `secret` 没有 `pub`，所以 `@hasDecl(Config, "secret")` 实际是 false；给它加上 `pub`。

// 知识铺垫（开始练习前先读）
// 有时你想写一个“不管传进来什么结构体，都能逐个处理它字段”的函数（比如打印、序列化、比较）。要做到这一步，程序得在编译时偷看类型的内部结构。`@typeInfo` 就是这扇门：它把类型的描述交成一个可以检查的值，让“按字段来写代码”变成可能。
//
// 基本示例：
//   const Config = struct { host: []const u8, port: u16 };
//   const info = @typeInfo(Config).@"struct";
//   inline for (info.field_names, info.field_types) |name, T| {
//       _ = name; // 字段名，例如 "port"
//       _ = T;    // 同一索引对应的字段类型，如 u16
//   }
//   // 还有与字段等长的 info.field_attrs。
//
// 要点：
//  - `@typeInfo(T)` 交出的是一个按类别分支的值，结构体只是其中一支；0.17 里结构体这一支采用**数组风格**：字段名、字段类型、字段属性各自放在并列的切片里。
//  - 因为信息分在并列切片中，同一索引上的条目才对应同一个字段；想同时拿到名字和类型，就让一个循环同时遍历两个切片（`inline for` 支持多个操作数）。
//  - 这些都是编译期值：只能在编译期语境里用，或靠 `inline for` 展开，不能在运行时像“遍历一个运行时数组”那样遍历——所以反射代码长得像个循环，实际是展开。
//  - 可见性是反射的一道门槛：`@hasDecl` 只看 `pub` 声明，私有声明在外面（包括反射）看起来就像不存在；想被看见，就给它加可见性修饰。
//
// 运行 `ziglings hint` 可查看按你的语言背景（C/C++、Rust、零基础、其他语言）定制的类比。

const std = @import("std");

const Config = struct {
    host: []const u8 = "localhost",
    port: u16 = 8080,
    debug: bool = false,

    pub fn describe() []const u8 {
        return "config";
    }

    // 错误 (b)：没有 pub，@hasDecl 看不见它
    fn secret() u8 {
        return 7;
    }
};

const Point = struct { x: i32 = 0, y: i32 = 0 };

test "reflection: struct fields" {
    const info = @typeInfo(Config).@"struct";

    // 错误 (a)：0.17 的结构体信息里没有 .fields
    try std.testing.expectEqual(@as(usize, 3), info.fields.len);
    try std.testing.expectEqualStrings("host", info.fields[0].name);
    try std.testing.expectEqualStrings("port", info.fields[1].name);
    try std.testing.expectEqualStrings("debug", info.fields[2].name);
    try std.testing.expectEqual(@as(type, u16), info.fields[1].type);
    // field_attrs 与字段一一对应（0.17 的名字，长度相同）
    try std.testing.expectEqual(info.fields.len, info.field_attrs.len);

    // 错误 (a)：info.fields 的元素没有 .name/.type
    var found_debug = false;
    inline for (info.fields) |f| {
        if (std.mem.eql(u8, f.name, "debug")) {
            try comptime std.testing.expect(f.type == bool);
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
    // 错误 (b)：非 pub 声明让 @hasDecl 返回 false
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
