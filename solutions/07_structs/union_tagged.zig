//! 07_structs / union_tagged：带标签联合 `union(enum)`、switch 捕获与 `@unionInit`。
//!
//! 任务：让下面的测试全部通过。
//!
//! 要点：
//!   - `union(enum) { circle: f32, rect: ..., none }` 会自动生成标签枚举。
//!   - `switch (u)` 必须覆盖所有变体，否则报 `switch must handle all possibilities`。
//!   - 捕获默认是值副本（只读）：要修改载荷就用指针捕获 `|*r|`。
//!   - `@unionInit(Shape, "circle", 1.5)` 按字段名构造；`@tagName(s)` 取当前标签名。
//!
//! 修复要点：补 `.none => {}` 分支，并把 `.rect` 的值捕获改为指针捕获 `|*r|`。

const std = @import("std");

const Shape = union(enum) {
    circle: f32,
    rect: struct { w: f32, h: f32 },
    none,
};

fn grow(shape: *Shape) void {
    switch (shape.*) {
        .rect => |*r| r.w += 1,
        .circle => |*c| c.* += 0.5,
        .none => {},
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
