//! 07_structs / union_tagged：带标签联合 `union(enum)`、switch 捕获与 `@unionInit`。
//!
//! 任务：让下面的测试全部通过。
//!
//! 要点：
//!   - `union(enum) { circle: f32, rect: ..., none }` 会自动生成标签枚举。
//!   - `switch (u) { .circle => |r| ... }` 必须覆盖所有变体，否则报
//!     `switch must handle all possibilities`。
//!   - 捕获默认是**值副本**（只读）：`|r|` 里改字段会报 `cannot assign to constant`；
//!     要修改载荷就用指针捕获 `|*r|`（switch 的操作数需要是可寻址的左值）。
//!   - `@unionInit(Shape, "circle", 1.5)` 按字段名构造；`@tagName(s)` 取当前标签名。
//!
// 提示：先读下面的「知识铺垫」并独立尝试；卡住时运行 `ziglings hint`，会按你的语言背景展示类比与引导式步骤。

// 知识铺垫（开始练习前先读）
// 同一件东西在不同时刻可能是不同形态：一个形状要么是圆、要么是矩形、要么什么都没有。把几种可能塞进同一个类型，并且随时记得「现在装的是哪一种」，就是带标签联合。Zig 的 `union(enum)` 把标签和各形态的载荷焊在一起，于是用 switch 处理它时你可以直接按标签取载荷，编译器还会逼你把每种形态都照顾到，想忘也忘不了。
//
// 基本示例：
//   const Shape = union(enum) {
//       circle: f32,
//       rect: struct { w: f32, h: f32 },
//       none,
//   };
//   fn grow(shape: *Shape) void {
//       switch (shape.*) {
//           .rect => |*r| r.w += 1,      // 指针捕获才能改载荷
//           .circle => |*c| c.* += 0.5,
//           .none => {},
//       }
//   }
//
// 要点：
//  - `union(enum)` 会自动生成一个内部标签枚举；不带 `enum` 的裸 `union` 没有标签，编译器不知道当前装着哪一份，属于底层工具，初学先别碰。
//  - 每个变体名就是标签，switch 里的 `|r|` 把当前变体的载荷取出来；没有载荷的变体（表示「什么都没有」那种）也必须有一条分支。
//  - 捕获默认拿到**值副本**：改它不影响原值，还会因为只读而报错；要就地修改载荷必须用指针捕获 `|*r|`，而指针捕获要求操作数是可寻址左值，所以常写 `switch (shape.*)`。
//  - 同一时刻只有一个变体有效，赋新变体就覆盖旧的；`@unionInit(类型, "标签名", 值)` 在编译期按名字构造，`@tagName(x)` 取当前标签名。
//
// 运行 `ziglings hint` 可查看按你的语言背景（C/C++、Rust、零基础、其他语言）定制的类比。

const std = @import("std");

const Shape = union(enum) {
    circle: f32,
    rect: struct { w: f32, h: f32 },
    none,
};

fn grow(shape: *Shape) void {
    switch (shape.*) {
        // TODO(2): 值捕获 |r| 是只读副本，改字段会报 `cannot assign to constant`，
        // 请改成指针捕获 `|*r|`。
        .rect => |r| r.w += 1,
        .circle => |*c| c.* += 0.5,
        // TODO(1): 请补上 `.none` 分支（它没有载荷，直接 `{}` 即可）
    }
}

test "union(enum) 的标签与载荷" {
    const c: Shape = @unionInit(Shape, "circle", 1.5);
    try std.testing.expectEqualStrings("circle", @tagName(c));
    switch (c) {
        .circle => |r| try std.testing.expect(r > 1.4 and r < 1.6),
        else => return error.TestUnexpectedResult,
    }
    try std.testing.expect(c.circle > 1.4 and c.circle < 1.6);
}

test "指针捕获修改载荷" {
    var s: Shape = .{ .rect = .{ .w = 2, .h = 3 } };
    try std.testing.expectEqualStrings("rect", @tagName(s));
    grow(&s);
    try std.testing.expectEqual(@as(f32, 3), s.rect.w);
    try std.testing.expectEqual(@as(f32, 3), s.rect.h);

    var s2: Shape = .{ .none = {} };
    try std.testing.expectEqualStrings("none", @tagName(s2));
    grow(&s2);
    try std.testing.expectEqualStrings("none", @tagName(s2));

    var s3: Shape = .{ .circle = 2.0 };
    grow(&s3);
    try std.testing.expect(s3.circle > 2.4 and s3.circle < 2.6);
}
