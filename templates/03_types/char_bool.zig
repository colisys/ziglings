//! 练习 10：字符与布尔（test 模式）
//!
//! 目标：掌握字符字面量（码点、\x 转义、\u{...} 码点）、
//!       字符与整数的关系，以及布尔运算 and / or / !。
//!
//! 测试方式（在项目根目录执行）：
//!   zig 0.17.1 test exercises/03_types/char_bool.zig
//!
//! 任务：
//!   下面把汉字字符 '我' 放进了 u8 变量。'我' 的码点是 25105（0x6211），
//!   u8 最大只有 255，编译报 `type 'u8' cannot represent integer value '25105'`。
//!   请换成能容纳该码点的整数类型（如 u21 或 u32），让断言通过。
//
// 提示：先读下面的「知识铺垫」并独立尝试；卡住时运行 `ziglings hint`，会按你的语言背景展示类比与引导式步骤。

// 知识铺垫（开始练习前先读）
// 在 Zig 里，字符字面量（单引号）表示的是一个 Unicode 码点，本质上是整数，并非“一个字节”；`'我'` 的码点是 25105（`0x6211`），远超 `u8` 的 255。字符串则是 UTF-8 字节序列，两者不要混在一起。布尔值只有 `true`/`false`，用 `and`/`or`/`!` 组合，需要时可借 `@intFromBool` 算出 0/1。
//
// 基本示例：
//   const cp: u21 = '我';               // 0x6211，即 25105
//   const a: u8 = 'a';                    // 97
//   const flag: u8 = @intFromBool(true);  // 1
//
// 要点：
//  - 字符字面量是一个码点（编译期整数）；给它的整数类型要能把码点装下，比如 Unicode 码点最多 21 位。
//  - 字符串是 UTF-8 字节序列，不等同于字符字面量：`'\x61'` 是单字节 `0x61`，`'\u{...}'` 是码点写法。
//  - 由多个码点组合成的 emoji 不能当作单个字符字面量。
//  - 布尔运算用 `and`/`or`/`!`，不是 `&&`/`||`；`@intFromBool(true)` 得 1、`false` 得 0。
//
// 运行 `ziglings hint` 可查看按你的语言背景（C/C++、Rust、零基础、其他语言）定制的类比。

const std = @import("std");

test "字符字面量与码点" {
    // TODO: '我' 的码点 25105 超出 u8 范围，换个够大的无符号整数类型。
    const me: u8 = '我';
    try std.testing.expectEqual(@as(u21, 0x6211), me);
    try std.testing.expectEqual(@as(u21, 25105), me);

    // ASCII 字符的码点，以及等价的十六进制转义
    try std.testing.expectEqual(@as(u8, 97), 'a');
    try std.testing.expectEqual('a', '\x61');

    // \u{...} 写 Unicode 码点
    try std.testing.expectEqual(@as(u21, 128169), '\u{1f4a9}');

    // 常见转义
    try std.testing.expectEqual(@as(u8, 10), '\n');
    try std.testing.expectEqual(@as(u8, 92), '\\');
}

test "布尔运算" {
    const t = true;
    const f = false;
    try std.testing.expect(t and !f);
    try std.testing.expect(t or f);
    try std.testing.expect(!(t and f));
    try std.testing.expectEqual(@as(u8, 1), @intFromBool(t));
}
