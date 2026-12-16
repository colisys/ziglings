const std = @import("std");
const project_mod = @import("project.zig");
const state_mod = @import("state.zig");
const profile = @import("profile.zig");
const term = @import("term.zig");

const TopicEpithet = struct {
    topic: []const u8,
    title: []const u8,
};

const topic_epithets = [_]TopicEpithet{
    .{ .topic = "01_intro", .title = "破晓之门的 Hello 敲钟人" },
    .{ .topic = "02_variables", .title = "变量星轨的命名官" },
    .{ .topic = "03_types", .title = "类型矩阵的测绘师" },
    .{ .topic = "04_functions", .title = "函数契约的召唤师" },
    .{ .topic = "05_control_flow", .title = "控制流河道的引路人" },
    .{ .topic = "06_pointers", .title = "指针与切片的驯兽师" },
    .{ .topic = "07_structs", .title = "结构体与联合的建筑师" },
    .{ .topic = "08_optionals_errors", .title = "可选与错误的预言家" },
    .{ .topic = "09_comptime", .title = "编译期时光的编织者" },
    .{ .topic = "10_memory", .title = "内存疆域的守序者" },
    .{ .topic = "11_concurrency", .title = "并发星海的领航员" },
    .{ .topic = "12_engineering", .title = "工程熔炉的铸造师" },
    .{ .topic = "13_advanced", .title = "C 互操作与汇编星界的破壁者" },
};

fn epithetFor(topic: []const u8) ?[]const u8 {
    for (topic_epithets) |item| {
        if (std.mem.eql(u8, item.topic, topic)) return item.title;
    }
    return null;
}

fn rankFor(done: usize) []const u8 {
    if (done >= 64) return "Ziglings 全通传说 · 驾驭 0.17 星象的终焉主宰";
    if (done >= 50) return "Zig 圣殿前沿的执灯朝圣者";
    if (done >= 40) return "并发与工程秘境的破界者";
    if (done >= 30) return "Comptime 与内存星图的解码者";
    if (done >= 20) return "类型与指针星域的征服者";
    if (done >= 10) return "Zig 语法森林的穿行者";
    if (done >= 5) return "初阶符文吟唱者";
    if (done >= 1) return "叩响 Zig 之门的挑战者";
    return "尚未入门的旅人";
}

fn backgroundHonorific(bg: ?profile.Background) []const u8 {
    return switch (bg orelse .other) {
        .c_cpp => "以 C/C++ 古法火种照亮 Zig 新径的跨界行者",
        .rust => "握紧所有权火炬、跨越锈色星门的旅人",
        .beginner => "从零开始、无所畏惧的编程新星",
        .other => "携异世界语言星图探索 Zig 大陆的旅人",
    };
}

fn append(buf: []u8, len: *usize, text: []const u8) void {
    if (text.len == 0) return;
    const available = buf.len - len.*;
    const copy_len = @min(available, text.len);
    if (copy_len == 0) return;
    @memcpy(buf[len.* .. len.* + copy_len], text[0..copy_len]);
    len.* += copy_len;
}

fn buildTag(
    buf: []u8,
    project: *const project_mod.Project,
    state: *const state_mod.State,
) []const u8 {
    const total = project.manifest.exercises.len;
    const done = state_mod.countDone(project, state);

    var len: usize = 0;
    append(buf, &len, "「");
    append(buf, &len, rankFor(done));
    append(buf, &len, " · ");
    append(buf, &len, backgroundHonorific(state.background));
    append(buf, &len, " · 永不向 UB 低头的守序者 · 拒绝隐式转换的清醒者 · 在迭代中燃烧不灭的符文师");

    var last_topic: ?[]const u8 = null;
    for (project.manifest.exercises) |ex| {
        if (last_topic) |lt| {
            if (std.mem.eql(u8, lt, ex.topic)) continue;
        }
        last_topic = ex.topic;
        var topic_done = false;
        for (project.manifest.exercises) |other| {
            if (std.mem.eql(u8, other.topic, ex.topic) and state.isDone(other.name)) {
                topic_done = true;
                break;
            }
        }
        if (!topic_done) continue;
        if (epithetFor(ex.topic)) |epithet| {
            append(buf, &len, " · ");
            append(buf, &len, epithet);
        }
    }

    if (total > 0 and done == total) {
        append(buf, &len, " · 64/64 全通 · 以凡人之躯驾驭内存与并发的传说级工程师 · 九千九百九十九重符文加冕的 Zig 圣殿永世守护者");
    }
    append(buf, &len, "」");
    return buf[0..len];
}

pub fn render(out: *term.Output, project: *const project_mod.Project, state: *const state_mod.State) !void {
    var buf: [8192]u8 = undefined;
    const tag = buildTag(&buf, project, state);

    try out.write("\n");
    try out.setColor(.bright_yellow);
    try out.write("************************************************************\n");
    try out.write("★ 成就解锁 · 你的最新称号 ★\n");
    try out.write("************************************************************\n");
    try out.setColor(.reset);
    try term.renderFormattedText(out, tag);
}

const testing = std.testing;

test "achievements: rank and epithet helpers" {
    try testing.expectEqualStrings("破晓之门的 Hello 敲钟人", epithetFor("01_intro").?);
    try testing.expectEqual(@as(?[]const u8, null), epithetFor("unknown"));
    try testing.expect(std.mem.indexOf(u8, rankFor(64), "全通传说") != null);
    try testing.expect(std.mem.indexOf(u8, rankFor(1), "挑战者") != null);
    try testing.expect(std.mem.indexOf(u8, backgroundHonorific(.rust), "所有权") != null);
    try testing.expect(std.mem.indexOf(u8, backgroundHonorific(null), "异世界") != null);

    var buf: [64]u8 = undefined;
    var len: usize = 0;
    append(&buf, &len, "abc");
    append(&buf, &len, "def");
    try testing.expectEqualStrings("abcdef", buf[0..len]);
}
