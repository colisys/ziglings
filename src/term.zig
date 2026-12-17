const std = @import("std");
const Io = std.Io;
const builtin = @import("builtin");
const cli = @import("cli.zig");
const manifest = @import("manifest.zig");
const profile = @import("profile.zig");
const verify = @import("verify.zig");

const Allocator = std.mem.Allocator;

pub const Output = struct {
    io: Io,
    file_writer: Io.File.Writer,
    mode: Io.Terminal.Mode,
    tty: bool,
    color: bool,

    pub fn initStdout(
        io: Io,
        buffer: []u8,
        cli_color: cli.ColorMode,
        environ: ?*const std.process.Environ.Map,
    ) !Output {
        return initForFile(io, Io.File.stdout(), buffer, cli_color, environ);
    }

    pub fn initForFile(
        io: Io,
        file: Io.File,
        buffer: []u8,
        cli_color: cli.ColorMode,
        environ: ?*const std.process.Environ.Map,
    ) !Output {
        const no_color_env = envFlag(environ, "NO_COLOR");
        const force_env = envFlag(environ, "CLICOLOR_FORCE");
        const detected = try Io.Terminal.Mode.detect(io, file, no_color_env, force_env);
        const mode: Io.Terminal.Mode = switch (cli_color) {
            .auto => detected,
            .always => if (detected == .no_color) .escape_codes else detected,
            .never => .no_color,
        };
        const tty = try file.isTty(io);
        const color = switch (mode) {
            .no_color => false,
            else => true,
        };
        return .{
            .io = io,
            .file_writer = file.writerStreaming(io, buffer),
            .mode = mode,
            .tty = tty,
            .color = color,
        };
    }

    pub fn terminal(self: *Output) Io.Terminal {
        return .{ .writer = &self.file_writer.interface, .mode = self.mode };
    }

    pub fn setColor(self: *Output, color: Io.Terminal.Color) !void {
        var t = self.terminal();
        try t.setColor(color);
    }

    pub fn reset(self: *Output) !void {
        try self.setColor(.reset);
    }

    pub fn print(self: *Output, comptime fmt: []const u8, args: anytype) !void {
        try self.file_writer.interface.print(fmt, args);
    }

    pub fn write(self: *Output, bytes: []const u8) !void {
        try self.file_writer.interface.writeAll(bytes);
    }

    pub fn flush(self: *Output) !void {
        try self.file_writer.interface.flush();
    }

    pub fn clearScreen(self: *Output) !void {
        if (!self.tty) return;
        try self.write("\x1b[2J\x1b[H");
    }

    pub fn clearLine(self: *Output) !void {
        if (!self.tty) return;
        try self.write("\r\x1b[2K");
    }

    pub fn width(self: *Output, io: Io) usize {
        if (!self.tty) return 80;
        return termWidth(io);
    }

    pub fn heading(self: *Output, text: []const u8) !void {
        if (self.color) try self.setColor(.bold);
        try self.write(text);
        if (self.color) try self.setColor(.reset);
    }

    /// Writes a progress bar when stdout is a TTY and enough columns are
    /// available; otherwise prints plain `done/total (pct%)`.
    /// `width` is the number of columns available for the bar and its suffix.
    pub fn progressBar(self: *Output, done: usize, total: usize, cols: usize) !void {
        const pct: usize = if (total == 0) 0 else (done * 100) / total;
        if (!self.tty or cols < 24) {
            try self.print("{d}/{d} ({d}%)", .{ done, total, pct });
            return;
        }
        var suffix_buf: [64]u8 = undefined;
        const suffix = std.fmt.bufPrint(&suffix_buf, " {d}/{d} ({d}%)", .{ done, total, pct }) catch {
            try self.print("{d}/{d} ({d}%)", .{ done, total, pct });
            return;
        };
        if (cols < suffix.len + 2 + 4) {
            try self.print("{d}/{d} ({d}%)", .{ done, total, pct });
            return;
        }
        var cells: usize = cols - suffix.len - 2;
        if (cells > 80) cells = 80;
        if (cells < 4) {
            try self.print("{d}/{d} ({d}%)", .{ done, total, pct });
            return;
        }

        const finished = total > 0 and done >= total;
        var filled: usize = if (total == 0) 0 else (done * cells) / total;
        if (filled > cells) filled = cells;
        if (!finished and filled >= cells) filled = cells - 1;

        try self.setColor(.dim);
        try self.write("[");
        try self.setColor(.green);
        var i: usize = 0;
        while (i < filled) : (i += 1) try self.write("#");
        if (finished) {
            while (i < cells) : (i += 1) try self.write("#");
            try self.setColor(.dim);
            try self.write("]");
            try self.setColor(.reset);
        } else {
            try self.setColor(.yellow);
            try self.write(">");
            try self.setColor(.red);
            var j: usize = filled + 1;
            while (j < cells) : (j += 1) try self.write("-");
            try self.setColor(.dim);
            try self.write("]");
            try self.setColor(.reset);
        }
        try self.write(suffix);
    }
};

pub const Spinner = struct {
    out: *Output,
    prefix: []const u8,
    command: []const u8,
    target: []const u8,
    frame: usize = 0,
    drawn: bool = false,
    last_draw_ms: u64 = 0,

    pub fn init(out: *Output, prefix: []const u8, command: []const u8, target: []const u8) Spinner {
        return .{
            .out = out,
            .prefix = prefix,
            .command = command,
            .target = target,
        };
    }

    pub fn progress(self: *Spinner) verify.Progress {
        return .{ .ctx = self, .tick = tickCallback };
    }

    fn tickCallback(ctx: ?*anyopaque, elapsed_ms: u64) void {
        const self: *Spinner = @ptrCast(@alignCast(ctx orelse return));
        self.tick(elapsed_ms) catch {};
    }

    pub fn tick(self: *Spinner, elapsed_ms: u64) !void {
        if (!self.out.tty) return;
        if (!self.drawn and elapsed_ms < 120) return;
        if (self.drawn and elapsed_ms >= self.last_draw_ms and elapsed_ms - self.last_draw_ms < 80) return;
        self.drawn = true;
        self.last_draw_ms = elapsed_ms;
        const frames = if (comptime builtin.os.tag == .windows)
            [_][]const u8{ "|", "/", "-", "\\" }
        else
            [_][]const u8{ "⠋", "⠙", "⠹", "⠸", "⠼", "⠴", "⠦", "⠧", "⠇", "⠏" };
        const frame = frames[self.frame % frames.len];
        self.frame += 1;

        var time_buf: [32]u8 = undefined;
        const time = formatElapsed(&time_buf, elapsed_ms);

        try self.out.clearLine();
        try self.out.write(self.prefix);
        try self.out.setColor(.cyan);
        try self.out.write(frame);
        try self.out.setColor(.reset);
        try self.out.print(" 正在验证 {s}（{s}）", .{ self.target, self.command });
        try self.out.setColor(.dim);
        try self.out.print(" · {s}", .{time});
        try self.out.setColor(.reset);
        try self.out.flush();
    }

    pub fn finish(self: *Spinner) void {
        if (!self.out.tty or !self.drawn) return;
        self.drawn = false;
        self.out.clearLine() catch {};
        self.out.flush() catch {};
    }
};

pub fn modeCommand(mode: manifest.Mode) []const u8 {
    return switch (mode) {
        .@"test" => "zig test",
        .run => "zig run",
        .@"build-test" => "zig build test",
    };
}

pub fn formatElapsed(buf: []u8, elapsed_ms: u64) []const u8 {
    if (elapsed_ms < 1000) {
        return std.fmt.bufPrint(buf, "{d}ms", .{elapsed_ms}) catch "?";
    }
    if (elapsed_ms < 60_000) {
        return std.fmt.bufPrint(buf, "{d}.{d}s", .{ elapsed_ms / 1000, (elapsed_ms % 1000) / 100 }) catch "?";
    }
    return std.fmt.bufPrint(buf, "{d}m{d}s", .{ elapsed_ms / 60_000, (elapsed_ms % 60_000) / 1000 }) catch "?";
}

const HintStyle = enum { plain, code, bold };

const HintGlyph = struct {
    text: []const u8,
    cp: u21,
    style: HintStyle,
    width: u8,
};

pub fn charDisplayWidth(cp: u21) usize {
    if (cp == 0) return 0;
    if (cp < 0x20 or (cp >= 0x7f and cp < 0xa0)) return 0;
    if (cp < 0x1100) return 1;
    if ((cp >= 0x1100 and cp <= 0x115f) or
        (cp >= 0x2e80 and cp <= 0xa4cf) or
        (cp >= 0xac00 and cp <= 0xd7a3) or
        (cp >= 0xf900 and cp <= 0xfaff) or
        (cp >= 0xfe30 and cp <= 0xfe6f) or
        (cp >= 0xff00 and cp <= 0xff60) or
        (cp >= 0xffe0 and cp <= 0xffe6) or
        (cp >= 0x1f300 and cp <= 0x1faff) or
        (cp >= 0x20000 and cp <= 0x3fffd))
    {
        return 2;
    }
    return 1;
}

pub fn displayWidth(s: []const u8) usize {
    var total: usize = 0;
    var i: usize = 0;
    while (i < s.len) {
        var len: usize = 1;
        var cp: u21 = @as(u21, s[i]);
        const seq_len = std.unicode.utf8ByteSequenceLength(s[i]) catch 0;
        if (seq_len > 0) {
            const su: usize = seq_len;
            if (i + su <= s.len) {
                if (std.unicode.utf8Decode(s[i .. i + su])) |decoded| {
                    cp = decoded;
                    len = su;
                } else |_| {}
            }
        }
        total += charDisplayWidth(cp);
        i += len;
    }
    return total;
}

fn parseInline(content: []const u8, glyphs: []HintGlyph) usize {
    var count: usize = 0;
    var i: usize = 0;
    var in_code = false;
    var in_bold = false;
    while (i < content.len) {
        if (content[i] == '`') {
            in_code = !in_code;
            i += 1;
            continue;
        }
        if (!in_code and content[i] == '*' and i + 1 < content.len and content[i + 1] == '*') {
            in_bold = !in_bold;
            i += 2;
            continue;
        }
        var len: usize = 1;
        var cp: u21 = @as(u21, content[i]);
        const seq_len = std.unicode.utf8ByteSequenceLength(content[i]) catch 0;
        if (seq_len > 0) {
            const su: usize = seq_len;
            if (i + su <= content.len) {
                if (std.unicode.utf8Decode(content[i .. i + su])) |decoded| {
                    cp = decoded;
                    len = su;
                } else |_| {}
            }
        }
        const style: HintStyle = if (in_code) .code else if (in_bold) .bold else .plain;
        if (count < glyphs.len) {
            glyphs[count] = .{
                .text = content[i .. i + len],
                .cp = cp,
                .style = style,
                .width = @intCast(@min(@as(usize, 2), charDisplayWidth(cp))),
            };
            count += 1;
        }
        i += len;
    }
    return count;
}

fn isBreakOpportunity(g: HintGlyph) bool {
    if (g.cp == ' ') return true;
    if (g.style == .code) return false;
    return charDisplayWidth(g.cp) == 2;
}

fn writeGlyphs(out: *Output, glyphs: []const HintGlyph) !void {
    var current: ?HintStyle = null;
    for (glyphs) |g| {
        if (current == null or current.? != g.style) {
            if (current) |cur| {
                if (cur != .plain) try out.setColor(.reset);
            }
            switch (g.style) {
                .plain => {},
                .code => try out.setColor(.cyan),
                .bold => try out.setColor(.bold),
            }
            current = g.style;
        }
        try out.write(g.text);
    }
    if (current) |cur| {
        if (cur != .plain) try out.setColor(.reset);
    }
}

fn effectivePageWidth(out: *Output) usize {
    const raw_width = out.width(out.io);
    return if (raw_width < 40) 40 else if (raw_width > 110) 110 else raw_width;
}

fn renderFormattedLine(out: *Output, raw_line: []const u8, page_width: usize, force_bullet: ?bool) !void {
    const line = std.mem.trim(u8, raw_line, " \t\r");
    if (line.len == 0) {
        try out.write("\n");
        return;
    }

    var content = line;
    var bullet = false;
    if (std.mem.startsWith(u8, line, "- ") or std.mem.startsWith(u8, line, "* ") or std.mem.startsWith(u8, line, "+ ")) {
        bullet = true;
        content = line[2..];
    } else if (std.mem.startsWith(u8, line, "• ")) {
        bullet = true;
        content = line["• ".len..];
    }
    if (force_bullet) |fb| bullet = fb;

    var glyph_buf: [2048]HintGlyph = undefined;
    const count = parseInline(content, &glyph_buf);
    if (count == 0) {
        try out.write("\n");
        return;
    }

    const first_width: usize = if (bullet) 4 else 2;
    const cont_width: usize = if (bullet) 4 else 2;
    const first_limit: usize = if (page_width > first_width + 12) page_width - first_width else 20;
    const cont_limit: usize = if (page_width > cont_width + 12) page_width - cont_width else 20;

    var pos: usize = 0;
    var first_line = true;
    while (pos < count) {
        while (pos < count and glyph_buf[pos].cp == ' ') pos += 1;
        if (pos >= count) break;
        const width_limit = if (first_line) first_limit else cont_limit;
        var end = pos;
        var used: usize = 0;
        var last_break: ?usize = null;
        while (end < count) {
            const g = glyph_buf[end];
            if (end > pos and used + g.width > width_limit) break;
            used += g.width;
            end += 1;
            if (isBreakOpportunity(g)) last_break = end;
        }
        var break_at = end;
        if (end < count) {
            if (last_break) |lb| {
                if (lb > pos) break_at = lb;
            }
        }
        var out_end = break_at;
        while (out_end > pos and glyph_buf[out_end - 1].cp == ' ') out_end -= 1;

        if (first_line) {
            if (bullet) {
                try out.setColor(.yellow);
                try out.write("  • ");
                try out.setColor(.reset);
            } else {
                try out.write("  ");
            }
        } else {
            try out.write(if (bullet) "    " else "  ");
        }
        try writeGlyphs(out, glyph_buf[pos..out_end]);
        try out.write("\n");

        pos = break_at;
        while (pos < count and glyph_buf[pos].cp == ' ') pos += 1;
        first_line = false;
    }
}

pub fn renderFormattedText(out: *Output, text: []const u8) !void {
    const page_width = effectivePageWidth(out);
    var lines = std.mem.splitScalar(u8, text, '\n');
    var prev_blank = false;
    while (lines.next()) |raw_line| {
        const line = std.mem.trim(u8, raw_line, " \t\r");
        if (line.len == 0) {
            if (!prev_blank) try out.write("\n");
            prev_blank = true;
            continue;
        }
        prev_blank = false;
        try renderFormattedLine(out, line, page_width, null);
    }
}

fn renderCodeBlock(out: *Output, text: []const u8) !void {
    const page_width = effectivePageWidth(out);
    const limit = if (page_width > 8) page_width - 4 else 36;
    var lines = std.mem.splitScalar(u8, text, '\n');
    while (lines.next()) |raw_line| {
        const line = std.mem.trimEnd(u8, raw_line, "\r");
        if (line.len == 0) {
            try out.write("\n");
            continue;
        }
        try out.write("    ");
        var pos: usize = 0;
        var width: usize = 0;
        while (pos < line.len) {
            const seq_len = std.unicode.utf8ByteSequenceLength(line[pos]) catch 1;
            const end = @min(pos + @as(usize, seq_len), line.len);
            const seq = line[pos..end];
            const cp: u21 = std.unicode.utf8Decode(seq) catch @as(u21, line[pos]);
            const w = charDisplayWidth(cp);
            if (width > 0 and width + w > limit) {
                try out.write("\n    ");
                width = 0;
            }
            try out.write(seq);
            width += w;
            pos = end;
        }
        try out.write("\n");
    }
}

pub fn renderKnowledge(out: *Output, ex: *const manifest.ExerciseInfo, background: ?profile.Background) !void {
    const k = ex.knowledge orelse return;
    const why = std.mem.trim(u8, k.why, " \t\r\n");
    const bg = background orelse .other;
    const analogy = std.mem.trim(u8, switch (bg) {
        .c_cpp => ex.analogies.c_cpp,
        .rust => ex.analogies.rust,
        .beginner => ex.analogies.beginner,
        .other => ex.analogies.other,
    }, " \t\r\n");
    if (why.len == 0 and k.points.len == 0 and analogy.len == 0 and k.example.len == 0) return;

    try sectionHeading(out, "知识铺垫");
    if (why.len > 0) try renderFormattedText(out, why);
    if (k.example.len > 0) {
        try out.write("\n");
        if (out.color) try out.setColor(.bold);
        try out.write("  基本示例：\n");
        if (out.color) try out.setColor(.reset);
        try renderCodeBlock(out, k.example);
    }
    if (k.points.len > 0) {
        if (why.len > 0 or k.example.len > 0) try out.write("\n");
        for (k.points) |point| {
            const p = std.mem.trim(u8, point, " \t\r\n");
            if (p.len == 0) continue;
            try renderFormattedLine(out, p, effectivePageWidth(out), true);
        }
    }
    if (analogy.len > 0) {
        try out.write("\n");
        try out.setColor(.bold);
        try out.print("  {s}：\n", .{profile.analogyLabel(bg)});
        try out.setColor(.reset);
        try renderFormattedText(out, analogy);
    }
}

fn envFlag(environ: ?*const std.process.Environ.Map, name: []const u8) bool {
    const env = environ orelse return false;
    const value = env.get(name) orelse return false;
    return value.len != 0;
}

pub fn termWidth(io: Io) usize {
    if (comptime builtin.os.tag == .windows) return 80;
    var ws: std.posix.winsize = .{ .row = 0, .col = 0, .xpixel = 0, .ypixel = 0 };
    const rc = (io.operate(.{ .device_io_control = .{
        .file = Io.File.stdout(),
        .code = std.posix.T.IOCGWINSZ,
        .arg = &ws,
    } }) catch return 80).device_io_control;
    if (rc >= 0 and ws.col > 0) return @intCast(ws.col);
    return 80;
}

fn sectionHeading(out: *Output, title: []const u8) !void {
    try out.heading(title);
    try out.write("\n");
    if (out.color) try out.setColor(.dim);
    var i: usize = 0;
    while (i < title.len) : (i += 1) try out.write("-");
    if (out.color) try out.setColor(.reset);
    try out.write("\n");
}

fn section(out: *Output, title: []const u8, body: []const u8) !void {
    try sectionHeading(out, title);
    try out.write(body);
    if (body.len == 0 or body[body.len - 1] != '\n') try out.write("\n");
}

fn sectionOrEmpty(out: *Output, title: []const u8, body: []const u8) !void {
    try sectionHeading(out, title);
    if (body.len == 0) {
        if (out.color) try out.setColor(.dim);
        try out.write("(empty)");
        if (out.color) try out.setColor(.reset);
        try out.write("\n");
        return;
    }
    try out.write(body);
    if (body[body.len - 1] != '\n') try out.write("\n");
}

pub fn writeTiming(out: *Output, elapsed_ms: u64) !void {
    var buf: [32]u8 = undefined;
    const text = formatElapsed(&buf, elapsed_ms);
    if (out.color) try out.setColor(.dim);
    try out.print(" · {s}", .{text});
    if (out.color) try out.setColor(.reset);
}

fn writeFailureReason(out: *Output, result: *const verify.VerifyResult) !void {
    if (result.failure) |failure| {
        switch (failure) {
            .timeout => {
                try out.print("timed out after {d} ms", .{result.timeout_ms});
                return;
            },
            .output_mismatch => {
                try out.write("expected output mismatch");
                return;
            },
            .spawn_failed => {
                try out.write("failed to run zig");
                return;
            },
            .compile_or_run_error => {
                if (result.term == null) {
                    try out.write("compile or run error");
                    return;
                }
            },
            .test_failed, .nonzero_exit => {},
        }
    }
    if (result.term) |term| {
        switch (term) {
            .exited => |code| try out.print("exit code {d}", .{code}),
            .signal => |sig| try out.print("terminated with signal {t}", .{sig}),
            .stopped => |sig| try out.print("stopped with signal {t}", .{sig}),
            .unknown => |value| try out.print("unknown status {d}", .{value}),
        }
        return;
    }
    try out.write("failed to run zig");
}

pub fn renderVerify(out: *Output, ex: *const manifest.ExerciseInfo, result: *const verify.VerifyResult) !void {
    const ex_path = manifest.trimTrailingSlashes(ex.path);
    if (result.passed) {
        if (ex.mode == .run) {
            const stdout_trimmed = verify.normalizeOutput(result.stdout);
            if (stdout_trimmed.len > 0) {
                try section(out, "Output", stdout_trimmed);
                try out.write("\n");
            }
        }
        try out.setColor(.green);
        try out.write("✓");
        try out.setColor(.reset);
        try out.write(" Successfully ran ");
        try out.setColor(.cyan);
        try out.write(ex_path);
        try out.setColor(.reset);
        try writeTiming(out, result.elapsed_ms);
        try out.write("\n");
        return;
    }

    const stdout_trimmed = verify.normalizeOutput(result.stdout);
    const stderr_trimmed = verify.normalizeOutput(result.stderr);

    if (stdout_trimmed.len > 0) {
        try section(out, "Output", stdout_trimmed);
        try out.write("\n");
    }
    if (result.failure == .output_mismatch) {
        const expected = verify.normalizeOutput(ex.expected_output orelse "");
        try sectionOrEmpty(out, "Expected output", expected);
        try out.write("\n");
        try sectionOrEmpty(out, "Actual output", stdout_trimmed);
        try out.write("\n");
    }
    if (stderr_trimmed.len > 0) {
        try section(out, "Errors", stderr_trimmed);
        try out.write("\n");
    }

    try out.setColor(.red);
    try out.write("✗ Ran ");
    try out.write(ex_path);
    try out.write(" with errors (");
    try writeFailureReason(out, result);
    try out.write(")");
    try out.setColor(.reset);
    try writeTiming(out, result.elapsed_ms);
    try out.write("\n");
}

pub fn renderHint(out: *Output, ex: *const manifest.ExerciseInfo) !void {
    const hint = std.mem.trim(u8, ex.hint, " \t\r\n");
    try sectionHeading(out, "Hint");
    if (hint.len == 0) return;
    try renderFormattedText(out, hint);
}

pub fn renderFinalMessage(out: *Output, message: []const u8) !void {
    const trimmed = std.mem.trim(u8, message, " \t\r\n");
    if (trimmed.len == 0) {
        try out.write("All exercises done!\n");
        return;
    }
    try out.write(trimmed);
    try out.write("\n");
}

const testing = std.testing;

test "term: plain output and color override" {
    const io = testing.io;
    var tmp = testing.tmpDir(.{});
    defer tmp.cleanup();

    {
        const file = try tmp.dir.createFile(io, "plain.txt", .{});
        var buf: [1024]u8 = undefined;
        var out = try Output.initForFile(io, file, &buf, .never, null);
        try out.print("hello {s}\n", .{"world"});
        try out.setColor(.green);
        try out.write("green\n");
        try out.reset();
        try out.flush();
        file.close(io);
    }
    const plain = try tmp.dir.readFileAlloc(io, "plain.txt", testing.allocator, .limited(4096));
    defer testing.allocator.free(plain);
    try testing.expectEqualStrings("hello world\ngreen\n", plain);

    {
        const file = try tmp.dir.createFile(io, "color.txt", .{});
        var buf: [1024]u8 = undefined;
        var out = try Output.initForFile(io, file, &buf, .always, null);
        try out.setColor(.cyan);
        try out.write("cyan\n");
        try out.reset();
        try out.flush();
        file.close(io);
    }
    const colored = try tmp.dir.readFileAlloc(io, "color.txt", testing.allocator, .limited(4096));
    defer testing.allocator.free(colored);
    try testing.expect(std.mem.indexOf(u8, colored, "\x1b[36m") != null);
    try testing.expect(std.mem.indexOf(u8, colored, "\x1b[0m") != null);
}

test "term: progress bar falls back to plain when not a tty" {
    const io = testing.io;
    var tmp = testing.tmpDir(.{});
    defer tmp.cleanup();
    const file = try tmp.dir.createFile(io, "bar.txt", .{});
    var buf: [1024]u8 = undefined;
    var out = try Output.initForFile(io, file, &buf, .never, null);
    try out.progressBar(3, 64, 80);
    try out.write("\n");
    try out.flush();
    file.close(io);
    const data = try tmp.dir.readFileAlloc(io, "bar.txt", testing.allocator, .limited(4096));
    defer testing.allocator.free(data);
    try testing.expectEqualStrings("3/64 (4%)\n", data);
}

test "term: renderFinalMessage trims and has fallback" {
    const io = testing.io;
    var tmp = testing.tmpDir(.{});
    defer tmp.cleanup();
    const file = try tmp.dir.createFile(io, "final.txt", .{});
    var buf: [1024]u8 = undefined;
    var out = try Output.initForFile(io, file, &buf, .never, null);
    try renderFinalMessage(&out, "  hello\n\n");
    try renderFinalMessage(&out, "   ");
    try out.flush();
    file.close(io);
    const data = try tmp.dir.readFileAlloc(io, "final.txt", testing.allocator, .limited(4096));
    defer testing.allocator.free(data);
    try testing.expectEqualStrings("hello\nAll exercises done!\n", data);
}

test "term: CJK display width" {
    try testing.expectEqual(@as(usize, 4), displayWidth("你好"));
    try testing.expectEqual(@as(usize, 3), displayWidth("a中"));
    try testing.expectEqual(@as(usize, 0), charDisplayWidth('\n'));
}

test "term: hint formatter strips markup, wraps CJK, and colors inline code" {
    const io = testing.io;
    var tmp = testing.tmpDir(.{});
    defer tmp.cleanup();
    const ex: manifest.ExerciseInfo = .{
        .name = "demo",
        .topic = "01_intro",
        .path = "exercises/demo.zig",
        .mode = .run,
        .hint = "先看 `std.debug.print` 写到哪个流。\n\n- 用 `std.Io.File.stdout()` 写出结果，这里的说明故意写得很长很长用来验证自动换行和悬挂缩进是否正确工作而不会超过终端宽度。\n- **重点**：不要混用两种 writer。",
    };

    {
        const file = try tmp.dir.createFile(io, "hint.txt", .{});
        var buf: [4096]u8 = undefined;
        var out = try Output.initForFile(io, file, &buf, .never, null);
        try renderHint(&out, &ex);
        try out.flush();
        file.close(io);
    }
    const plain = try tmp.dir.readFileAlloc(io, "hint.txt", testing.allocator, .limited(16384));
    defer testing.allocator.free(plain);
    try testing.expect(std.mem.indexOf(u8, plain, "Hint\n----\n") != null);
    try testing.expect(std.mem.indexOf(u8, plain, "  • ") != null);
    try testing.expect(std.mem.indexOfScalar(u8, plain, '`') == null);
    try testing.expect(std.mem.indexOf(u8, plain, "**") == null);
    try testing.expect(std.mem.indexOf(u8, plain, "std.debug.print") != null);
    var lines = std.mem.splitScalar(u8, plain, '\n');
    while (lines.next()) |line| {
        try testing.expect(displayWidth(line) <= 80);
    }

    {
        const file = try tmp.dir.createFile(io, "hint_color.txt", .{});
        var buf: [4096]u8 = undefined;
        var out = try Output.initForFile(io, file, &buf, .always, null);
        try renderHint(&out, &ex);
        try out.flush();
        file.close(io);
    }
    const colored = try tmp.dir.readFileAlloc(io, "hint_color.txt", testing.allocator, .limited(16384));
    defer testing.allocator.free(colored);
    try testing.expect(std.mem.indexOf(u8, colored, "\x1b[36mstd.debug.print") != null);
    try testing.expect(std.mem.indexOf(u8, colored, "\x1b[1m重点\x1b[0m") != null);
}
