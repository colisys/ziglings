//! 练习 strings_utf8：字符串字面量是 UTF-8 字节数组的哨兵指针
//
// 任务说明：
//  show() 的参数类型写成了 `[]u8`，测试用字符串字面量 "hello" 调用它，
//  编译报 expected type '[]u8', found '*const [5:0]u8'（丢弃 const 限定）。
//  字符串字面量不可变，请把参数类型改成 `[]const u8`。
//
// 要点：
//  - 字符串字面量是 UTF-8 编码 + 0 哨兵的常量数组指针，类型 `*const [N:0]u8`。
//  - 索引字符串得到的是一个字节（u8），不是“字符”。
//  - "\x41" 是原始字节 0x41，"\u{1f4a9}" 是 Unicode 码点；
//    多行字符串每行以 `\\` 开头；"a" ++ "b" 在编译期拼接。
//
// 修好后运行：
//     zig test exercises/06_pointers/string_utf8.zig

// 知识铺垫（开始练习前先读）
// 在 Zig 里字符串就是“一段 UTF-8 字节”，字面量还会在末尾自动补一个 0，所以它的真实类型是 `*const [N:0]u8`：只读、长度编译期已知、带哨兵。把它传给要求可写的 `[]u8` 参数会丢掉 const 与长度/哨兵信息，因此编译失败。先弄清“字符串是字节数组、索引得到的是一个字节而不是一个字”，文本处理才不会闹笑话。
//
// 基本示例：
//   const msg = "世界";
//   const bytes: []const u8 = msg; // *const [6:0]u8 可转为只读切片
//   // len 是 UTF-8 字节数 6，不是字符数 2。
//
// 要点：
//  - 字符串字面量是 `*const [N:0]u8`：常量、长度为 N、末尾 0 哨兵；只读的数据不能传给要求可写的 `[]u8`。
//  - 只读地使用字符串时，参数类型写成 `[]const u8` 是惯用法；`*const [N:0]u8` 可以隐式转换成长度更宽松的 `[]const u8`。
//  - 索引字符串得到的是一个**字节**（`u8`），不是一个字符：UTF-8 里一个汉字通常 3 字节、一个 emoji 4 字节，所以 `.len` 数的是字节数；`\xNN` 是原始字节、`\u{...}` 是码点。
//  - 看到报错里出现 `found '*const [N:0]u8'`，先判断是“丢了 const”还是“长度/哨兵细节不匹配”，通常调参数类型就能接收字面量。
//
// 运行 `ziglings hint` 可查看按你的语言背景（C/C++、Rust、零基础、其他语言）定制的类比。

const std = @import("std");

/// 返回消息长度（bug：字符串字面量不能传给 []u8，需要 []const u8）
fn show(msg: []u8) usize {
    return msg.len;
}

test "字符串字面量的类型" {
    const bytes = "hello";
    try std.testing.expect(@TypeOf(bytes) == *const [5:0]u8);
    try std.testing.expectEqual(@as(usize, 5), bytes.len);
    try std.testing.expectEqual(@as(u8, 0), bytes[5]); // 末尾哨兵

    try std.testing.expectEqual(@as(usize, 5), show("hello"));
}

test "UTF-8 字节" {
    const s = "Hello 世界";
    try std.testing.expectEqual(@as(usize, 12), s.len); // 6 个 ASCII + 2 个汉字的 6 字节
    // "世" 的 UTF-8 编码是 E4 B8 96，从索引 6 开始
    try std.testing.expectEqual(@as(u8, 0xE4), s[6]);
    try std.testing.expectEqual(@as(u8, 0xB8), s[7]);
    try std.testing.expectEqual(@as(u8, 0x96), s[8]);

    // 单个 emoji 码点占 4 个字节
    try std.testing.expectEqual(@as(usize, 4), "💯".len);
}

test "转义、多行字符串与拼接" {
    try std.testing.expectEqual(@as(u8, 'A'), @as(u8, '\x41'));
    try std.testing.expectEqual(@as(u21, 128169), @as(u21, '\u{1f4a9}'));

    const multi =
        \\line1
        \\line2
    ;
    try std.testing.expectEqualStrings("line1\nline2", multi);

    const joined = "hello" ++ " world";
    try std.testing.expectEqual(@as(usize, 11), joined.len);
}
