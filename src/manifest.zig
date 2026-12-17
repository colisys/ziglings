const std = @import("std");
const Io = std.Io;
const Allocator = std.mem.Allocator;

pub const INFO_FILE = "info.json";
pub const MAX_INFO_BYTES: usize = 1 << 20;
pub const FORMAT_VERSION: u8 = 1;
pub const EXERCISES_PREFIX = "exercises/";

pub const Mode = enum { @"test", run, @"build-test" };

pub const Knowledge = struct {
    why: []const u8 = "",
    example: []const u8 = "",
    points: []const []const u8 = &.{},
};

pub const Analogies = struct {
    c_cpp: []const u8 = "",
    rust: []const u8 = "",
    beginner: []const u8 = "",
    other: []const u8 = "",
};

pub const ExerciseInfo = struct {
    name: []const u8,
    topic: []const u8,
    path: []const u8,
    mode: Mode = .@"test",
    expected_output: ?[]const u8 = null,
    hint: []const u8,
    entry: ?[]const u8 = null,
    build_dir: ?[]const u8 = null,
    knowledge: ?Knowledge = null,
    analogies: Analogies = .{},
};

pub const Manifest = struct {
    format_version: u8,
    welcome_message: []const u8 = "",
    final_message: []const u8 = "",
    exercises: []ExerciseInfo,
};

pub const Parsed = std.json.Parsed(Manifest);
pub const ParseError = std.json.ParseError(std.json.Scanner) || error{UnsupportedFormatVersion};

pub fn parse(gpa: Allocator, bytes: []const u8) ParseError!Parsed {
    var parsed = try std.json.parseFromSlice(Manifest, gpa, bytes, .{
        .ignore_unknown_fields = true,
        .allocate = .alloc_always,
    });
    errdefer parsed.deinit();
    if (parsed.value.format_version > FORMAT_VERSION) return error.UnsupportedFormatVersion;
    return parsed;
}

pub fn load(io: Io, gpa: Allocator, root_dir: Io.Dir) !Parsed {
    const bytes = try root_dir.readFileAlloc(io, INFO_FILE, gpa, .limited(MAX_INFO_BYTES));
    defer gpa.free(bytes);
    return parse(gpa, bytes);
}

pub const ValidationError = error{ InvalidManifest, UnsupportedFormatVersion };

pub const Diagnostic = struct {
    buf: [512]u8 = undefined,
    len: usize = 0,

    pub fn message(self: *const Diagnostic) []const u8 {
        return self.buf[0..self.len];
    }
};

fn fail(diag: ?*Diagnostic, err: ValidationError, comptime fmt: []const u8, args: anytype) ValidationError {
    if (diag) |d| {
        const written = std.fmt.bufPrint(&d.buf, fmt, args) catch blk: {
            const fallback = "invalid manifest";
            @memcpy(d.buf[0..fallback.len], fallback);
            break :blk d.buf[0..fallback.len];
        };
        d.len = written.len;
    }
    return err;
}

fn isBlank(s: []const u8) bool {
    return std.mem.trim(u8, s, " \t\r\n").len == 0;
}

pub fn trimTrailingSlashes(s: []const u8) []const u8 {
    var end = s.len;
    while (end > 1 and s[end - 1] == '/') : (end -= 1) {}
    return s[0..end];
}

fn isSafeRelPath(s: []const u8, allow_trailing_slash: bool) bool {
    if (s.len == 0) return false;
    if (std.fs.path.isAbsolute(s)) return false;
    if (s[0] == '/' or s[0] == '\\') return false;
    if (std.mem.indexOfScalar(u8, s, '\\') != null) return false;
    const text = if (allow_trailing_slash) trimTrailingSlashes(s) else s;
    if (text.len == 0) return false;
    var it = std.mem.splitScalar(u8, text, '/');
    while (it.next()) |segment| {
        if (segment.len == 0) return false;
        if (std.mem.eql(u8, segment, ".") or std.mem.eql(u8, segment, "..")) return false;
    }
    return true;
}

pub fn isDirectoryPath(path: []const u8) bool {
    return !std.mem.endsWith(u8, trimTrailingSlashes(path), ".zig");
}

/// Returns the relative build directory for a `build-test` exercise.
/// Directory paths are the build directory directly; file paths fall back to
/// `build_dir` or the file's parent directory.
pub fn buildDirRel(arena: Allocator, ex: *const ExerciseInfo) Allocator.Error![]const u8 {
    _ = arena;
    const path = trimTrailingSlashes(ex.path);
    if (isDirectoryPath(path)) return path;
    if (ex.build_dir) |dir| return trimTrailingSlashes(dir);
    return std.fs.path.dirname(path) orelse path;
}

/// Validates only structural manifest rules (no filesystem access).
pub fn validateHard(m: *const Manifest) ValidationError!void {
    return check(m, null);
}

pub fn validateHardDiag(m: *const Manifest, diag: *Diagnostic) ValidationError!void {
    return check(m, diag);
}

pub fn check(m: *const Manifest, diag: ?*Diagnostic) ValidationError!void {
    if (m.format_version > FORMAT_VERSION) {
        return fail(diag, error.UnsupportedFormatVersion, "format_version {d} is newer than supported ({d})", .{ m.format_version, FORMAT_VERSION });
    }
    if (m.exercises.len == 0) {
        return fail(diag, error.InvalidManifest, "manifest must contain at least one exercise", .{});
    }

    for (m.exercises, 0..) |ex, i| {
        if (isBlank(ex.name)) {
            return fail(diag, error.InvalidManifest, "exercises[{d}].name must not be empty", .{i});
        }
        if (isBlank(ex.topic)) {
            return fail(diag, error.InvalidManifest, "exercises[{d}].topic must not be empty", .{i});
        }
        if (isBlank(ex.hint)) {
            return fail(diag, error.InvalidManifest, "exercises[{d}].hint must not be empty", .{i});
        }

        const path_trimmed = trimTrailingSlashes(ex.path);
        if (!isSafeRelPath(ex.path, true) or
            !std.mem.startsWith(u8, path_trimmed, EXERCISES_PREFIX) or
            path_trimmed.len <= EXERCISES_PREFIX.len)
        {
            return fail(
                diag,
                error.InvalidManifest,
                "exercises[{d}].path \"{s}\" must be a relative path under exercises/ without \"..\" segments",
                .{ i, ex.path },
            );
        }
        const dir_path = isDirectoryPath(path_trimmed);

        switch (ex.mode) {
            .run => {
                if (dir_path) {
                    return fail(diag, error.InvalidManifest, "exercises[{d}].mode \"run\" requires a .zig file path", .{i});
                }
                if (ex.expected_output == null) {
                    return fail(diag, error.InvalidManifest, "exercises[{d}].mode \"run\" requires expected_output", .{i});
                }
            },
            .@"test", .@"build-test" => {
                if (ex.expected_output != null) {
                    return fail(diag, error.InvalidManifest, "exercises[{d}].expected_output is only valid when mode is \"run\"", .{i});
                }
            },
        }

        if (ex.entry) |entry| {
            if (!isSafeRelPath(entry, false) or !std.mem.endsWith(u8, entry, ".zig")) {
                return fail(
                    diag,
                    error.InvalidManifest,
                    "exercises[{d}].entry \"{s}\" must be a relative .zig file path without \"..\" segments",
                    .{ i, entry },
                );
            }
        }
        if (ex.mode == .@"test" and dir_path and ex.entry == null) {
            return fail(diag, error.InvalidManifest, "exercises[{d}].mode \"test\" with a directory path requires entry", .{i});
        }

        if (ex.build_dir) |dir| {
            if (!isSafeRelPath(dir, true)) {
                return fail(
                    diag,
                    error.InvalidManifest,
                    "exercises[{d}].build_dir \"{s}\" must be a relative path without \"..\" segments",
                    .{ i, dir },
                );
            }
        }

        for (m.exercises[0..i], 0..) |prev, j| {
            if (std.mem.eql(u8, prev.name, ex.name)) {
                return fail(
                    diag,
                    error.InvalidManifest,
                    "exercises[{d}].name \"{s}\" duplicates exercises[{d}]",
                    .{ i, ex.name, j },
                );
            }
            if (std.mem.eql(u8, trimTrailingSlashes(prev.path), path_trimmed)) {
                return fail(
                    diag,
                    error.InvalidManifest,
                    "exercises[{d}].path \"{s}\" duplicates exercises[{d}]",
                    .{ i, ex.path, j },
                );
            }
        }
    }
}

const testing = std.testing;

fn expectInvalid(m: *const Manifest, needle: []const u8) !void {
    var diag: Diagnostic = .{};
    try testing.expectError(error.InvalidManifest, validateHardDiag(m, &diag));
    try testing.expect(std.mem.indexOf(u8, diag.message(), needle) != null);
}

test "manifest: parse full manifest with defaults and unknown fields" {
    const json =
        \\{
        \\  "format_version": 1,
        \\  "welcome_message": "welcome",
        \\  "final_message": "final",
        \\  "unknown_top": 42,
        \\  "exercises": [
        \\    {
        \\      "name": "01_hello",
        \\      "topic": "basics",
        \\      "path": "exercises/01_basics/01_hello.zig",
        \\      "hint": "hint one",
        \\      "unknown_field": true
        \\    },
        \\    {
        \\      "name": "02_output",
        \\      "topic": "basics",
        \\      "path": "exercises/01_basics/02_output.zig",
        \\      "mode": "run",
        \\      "expected_output": "hello ziglings\n",
        \\      "hint": "hint two"
        \\    },
        \\    {
        \\      "name": "03_multifile",
        \\      "topic": "projects",
        \\      "path": "exercises/03_projects/multifile",
        \\      "mode": "test",
        \\      "entry": "main.zig",
        \\      "hint": "hint three"
        \\    },
        \\    {
        \\      "name": "04_build_project",
        \\      "topic": "projects",
        \\      "path": "exercises/03_projects/03_build_project",
        \\      "mode": "build-test",
        \\      "build_dir": "exercises/03_projects/03_build_project",
        \\      "hint": "hint four"
        \\    }
        \\  ]
        \\}
    ;
    var parsed = try parse(testing.allocator, json);
    defer parsed.deinit();
    const m = parsed.value;
    try testing.expectEqual(@as(u8, 1), m.format_version);
    try testing.expectEqualStrings("welcome", m.welcome_message);
    try testing.expectEqualStrings("final", m.final_message);
    try testing.expectEqual(@as(usize, 4), m.exercises.len);

    try testing.expectEqualStrings("01_hello", m.exercises[0].name);
    try testing.expectEqual(Mode.@"test", m.exercises[0].mode);
    try testing.expectEqual(@as(?[]const u8, null), m.exercises[0].expected_output);
    try testing.expectEqual(@as(?[]const u8, null), m.exercises[0].entry);
    try testing.expectEqual(@as(?[]const u8, null), m.exercises[0].build_dir);

    try testing.expectEqualStrings("02_output", m.exercises[1].name);
    try testing.expectEqual(Mode.run, m.exercises[1].mode);
    try testing.expectEqualStrings("hello ziglings\n", m.exercises[1].expected_output.?);

    try testing.expectEqual(Mode.@"test", m.exercises[2].mode);
    try testing.expectEqualStrings("main.zig", m.exercises[2].entry.?);

    try testing.expectEqual(Mode.@"build-test", m.exercises[3].mode);
    try testing.expectEqualStrings("exercises/03_projects/03_build_project", m.exercises[3].build_dir.?);
    try testing.expectEqualStrings("", m.exercises[3].expected_output orelse "");

    try validateHard(&m);
}

test "manifest: parse minimal manifest and defaults" {
    const json =
        \\{"format_version":1,"exercises":[{"name":"a","topic":"t","path":"exercises/t/a.zig","hint":"h"}]}
    ;
    var parsed = try parse(testing.allocator, json);
    defer parsed.deinit();
    try testing.expectEqualStrings("", parsed.value.welcome_message);
    try testing.expectEqualStrings("", parsed.value.final_message);
    try validateHard(&parsed.value);
}

test "manifest: parse rejects newer format_version" {
    const json =
        \\{"format_version":2,"exercises":[{"name":"a","topic":"t","path":"exercises/t/a.zig","hint":"h"}]}
    ;
    try testing.expectError(error.UnsupportedFormatVersion, parse(testing.allocator, json));
}

test "manifest: parse rejects missing fields and bad json" {
    try testing.expectError(error.MissingField, parse(testing.allocator, "{\"format_version\":1}"));
    try testing.expectError(error.MissingField, parse(testing.allocator, "{\"exercises\":[]}"));
    try testing.expectError(error.MissingField, parse(testing.allocator, "{\"format_version\":1,\"exercises\":[{\"name\":\"a\",\"topic\":\"t\",\"path\":\"exercises/t/a.zig\"}]}"));
    try testing.expectError(error.InvalidEnumTag, parse(testing.allocator, "{\"format_version\":1,\"exercises\":[{\"name\":\"a\",\"topic\":\"t\",\"path\":\"exercises/t/a.zig\",\"hint\":\"h\",\"mode\":\"bogus\"}]}"));
    try testing.expectError(error.SyntaxError, parse(testing.allocator, "{not json"));
}

test "manifest: validateHard accepts all supported shapes" {
    var exercises = [_]ExerciseInfo{
        .{ .name = "a", .topic = "t1", .path = "exercises/t1/a.zig", .hint = "h" },
        .{ .name = "b", .topic = "t1", .path = "exercises/t1/b.zig", .mode = .run, .expected_output = "ok", .hint = "h" },
        .{ .name = "c", .topic = "t2", .path = "exercises/t2/multifile", .mode = .@"test", .entry = "main.zig", .hint = "h" },
        .{ .name = "d", .topic = "t2", .path = "exercises/t2/multifile2", .mode = .@"test", .entry = "src/other.zig", .hint = "h" },
        .{ .name = "e", .topic = "t3", .path = "exercises/t3/build_test", .mode = .@"build-test", .hint = "h" },
        .{ .name = "f", .topic = "t3", .path = "exercises/t3/build_test2/", .mode = .@"build-test", .build_dir = "exercises/t3/build_test2/", .hint = "h" },
        .{ .name = "g", .topic = "t3", .path = "exercises/t3/project/main.zig", .mode = .@"build-test", .build_dir = "exercises/t3/project", .hint = "h" },
        .{ .name = "h", .topic = "t3", .path = "exercises/t3/project2/main.zig", .mode = .@"build-test", .hint = "h" },
        .{ .name = "i", .topic = "t4", .path = "exercises/t4/a.zig", .hint = "h", .entry = "ignored.zig" },
    };
    const m: Manifest = .{ .format_version = 1, .exercises = &exercises };
    try validateHard(&m);
}

test "manifest: validateHard rejects empty exercises" {
    const m: Manifest = .{ .format_version = 1, .exercises = &.{} };
    try expectInvalid(&m, "at least one exercise");
}

test "manifest: validateHard rejects newer format_version" {
    var exercises = [_]ExerciseInfo{.{ .name = "a", .topic = "t", .path = "exercises/t/a.zig", .hint = "h" }};
    const m: Manifest = .{ .format_version = 2, .exercises = &exercises };
    var diag: Diagnostic = .{};
    try testing.expectError(error.UnsupportedFormatVersion, validateHardDiag(&m, &diag));
    try testing.expect(std.mem.indexOf(u8, diag.message(), "format_version 2") != null);
}

test "manifest: validateHard rejects blank required fields" {
    var blank_name = [_]ExerciseInfo{.{ .name = "  ", .topic = "t", .path = "exercises/t/a.zig", .hint = "h" }};
    try expectInvalid(&.{ .format_version = 1, .exercises = &blank_name }, "name must not be empty");

    var blank_topic = [_]ExerciseInfo{.{ .name = "a", .topic = "", .path = "exercises/t/a.zig", .hint = "h" }};
    try expectInvalid(&.{ .format_version = 1, .exercises = &blank_topic }, "topic must not be empty");

    var blank_hint = [_]ExerciseInfo{.{ .name = "a", .topic = "t", .path = "exercises/t/a.zig", .hint = "\n\t" }};
    try expectInvalid(&.{ .format_version = 1, .exercises = &blank_hint }, "hint must not be empty");
}

test "manifest: validateHard rejects bad paths" {
    var no_prefix = [_]ExerciseInfo{.{ .name = "a", .topic = "t", .path = "t/a.zig", .hint = "h" }};
    try expectInvalid(&.{ .format_version = 1, .exercises = &no_prefix }, "under exercises/");

    var dotdot = [_]ExerciseInfo{.{ .name = "a", .topic = "t", .path = "exercises/../t/a.zig", .hint = "h" }};
    try expectInvalid(&.{ .format_version = 1, .exercises = &dotdot }, "under exercises/");

    var dotdot2 = [_]ExerciseInfo{.{ .name = "a", .topic = "t", .path = "exercises/t/../a.zig", .hint = "h" }};
    try expectInvalid(&.{ .format_version = 1, .exercises = &dotdot2 }, "under exercises/");

    var dot = [_]ExerciseInfo{.{ .name = "a", .topic = "t", .path = "exercises/./a.zig", .hint = "h" }};
    try expectInvalid(&.{ .format_version = 1, .exercises = &dot }, "under exercises/");

    var empty_seg = [_]ExerciseInfo{.{ .name = "a", .topic = "t", .path = "exercises//a.zig", .hint = "h" }};
    try expectInvalid(&.{ .format_version = 1, .exercises = &empty_seg }, "under exercises/");

    var just_dir = [_]ExerciseInfo{.{ .name = "a", .topic = "t", .path = "exercises/", .hint = "h" }};
    try expectInvalid(&.{ .format_version = 1, .exercises = &just_dir }, "under exercises/");

    var abs_path = [_]ExerciseInfo{.{ .name = "a", .topic = "t", .path = "/exercises/a.zig", .hint = "h" }};
    try expectInvalid(&.{ .format_version = 1, .exercises = &abs_path }, "under exercises/");

    var backslash = [_]ExerciseInfo{.{ .name = "a", .topic = "t", .path = "exercises\\a.zig", .hint = "h" }};
    try expectInvalid(&.{ .format_version = 1, .exercises = &backslash }, "under exercises/");
}

test "manifest: validateHard enforces mode and expected_output" {
    var run_missing = [_]ExerciseInfo{.{ .name = "a", .topic = "t", .path = "exercises/t/a.zig", .mode = .run, .hint = "h" }};
    try expectInvalid(&.{ .format_version = 1, .exercises = &run_missing }, "requires expected_output");

    var run_dir = [_]ExerciseInfo{.{ .name = "a", .topic = "t", .path = "exercises/t/dir", .mode = .run, .expected_output = "x", .hint = "h" }};
    try expectInvalid(&.{ .format_version = 1, .exercises = &run_dir }, "requires a .zig file path");

    var test_with_expected = [_]ExerciseInfo{.{ .name = "a", .topic = "t", .path = "exercises/t/a.zig", .mode = .@"test", .expected_output = "x", .hint = "h" }};
    try expectInvalid(&.{ .format_version = 1, .exercises = &test_with_expected }, "only valid when mode is \"run\"");

    var build_with_expected = [_]ExerciseInfo{.{ .name = "a", .topic = "t", .path = "exercises/t/build_test", .mode = .@"build-test", .expected_output = "x", .hint = "h" }};
    try expectInvalid(&.{ .format_version = 1, .exercises = &build_with_expected }, "only valid when mode is \"run\"");
}

test "manifest: validateHard enforces entry and build_dir rules" {
    var dir_test_no_entry = [_]ExerciseInfo{.{ .name = "a", .topic = "t", .path = "exercises/t/multifile", .mode = .@"test", .hint = "h" }};
    try expectInvalid(&.{ .format_version = 1, .exercises = &dir_test_no_entry }, "directory path requires entry");

    var bad_entry_dotdot = [_]ExerciseInfo{.{ .name = "a", .topic = "t", .path = "exercises/t/multifile", .entry = "../main.zig", .hint = "h" }};
    try expectInvalid(&.{ .format_version = 1, .exercises = &bad_entry_dotdot }, "entry");

    var bad_entry_ext = [_]ExerciseInfo{.{ .name = "a", .topic = "t", .path = "exercises/t/multifile", .entry = "main", .hint = "h" }};
    try expectInvalid(&.{ .format_version = 1, .exercises = &bad_entry_ext }, "entry");

    var bad_entry_abs = [_]ExerciseInfo{.{ .name = "a", .topic = "t", .path = "exercises/t/multifile", .entry = "/main.zig", .hint = "h" }};
    try expectInvalid(&.{ .format_version = 1, .exercises = &bad_entry_abs }, "entry");

    var bad_build_dir = [_]ExerciseInfo{.{ .name = "a", .topic = "t", .path = "exercises/t/build_test", .mode = .@"build-test", .build_dir = "../build", .hint = "h" }};
    try expectInvalid(&.{ .format_version = 1, .exercises = &bad_build_dir }, "build_dir");
}

test "manifest: validateHard rejects duplicate names and paths" {
    var dup_name = [_]ExerciseInfo{
        .{ .name = "same", .topic = "t", .path = "exercises/t/a.zig", .hint = "h" },
        .{ .name = "same", .topic = "t", .path = "exercises/t/b.zig", .hint = "h" },
    };
    try expectInvalid(&.{ .format_version = 1, .exercises = &dup_name }, "duplicates exercises[0]");

    var dup_path = [_]ExerciseInfo{
        .{ .name = "a", .topic = "t", .path = "exercises/t/a.zig", .hint = "h" },
        .{ .name = "b", .topic = "t", .path = "exercises/t/a.zig", .hint = "h" },
    };
    try expectInvalid(&.{ .format_version = 1, .exercises = &dup_path }, "duplicates exercises[0]");

    var dup_path_slash = [_]ExerciseInfo{
        .{ .name = "a", .topic = "t", .path = "exercises/t/multifile", .entry = "main.zig", .hint = "h" },
        .{ .name = "b", .topic = "t", .path = "exercises/t/multifile/", .entry = "main.zig", .hint = "h" },
    };
    try expectInvalid(&.{ .format_version = 1, .exercises = &dup_path_slash }, "duplicates exercises[0]");
}

test "manifest: buildDirRel resolves files and directories" {
    var arena = std.heap.ArenaAllocator.init(testing.allocator);
    defer arena.deinit();
    const a = arena.allocator();

    const file_no_override: ExerciseInfo = .{ .name = "a", .topic = "t", .path = "exercises/t/build_project/main.zig", .mode = .@"build-test", .hint = "h" };
    try testing.expectEqualStrings("exercises/t/build_project", try buildDirRel(a, &file_no_override));

    const file_with_override: ExerciseInfo = .{ .name = "a", .topic = "t", .path = "exercises/t/foo/main.zig", .mode = .@"build-test", .build_dir = "exercises/t/custom/", .hint = "h" };
    try testing.expectEqualStrings("exercises/t/custom", try buildDirRel(a, &file_with_override));

    const dir_path: ExerciseInfo = .{ .name = "a", .topic = "t", .path = "exercises/t/build_test/", .mode = .@"build-test", .build_dir = "exercises/t/ignored", .hint = "h" };
    try testing.expectEqualStrings("exercises/t/build_test", try buildDirRel(a, &dir_path));

    const root_file: ExerciseInfo = .{ .name = "a", .topic = "t", .path = "exercises/a.zig", .mode = .@"build-test", .hint = "h" };
    try testing.expectEqualStrings("exercises", try buildDirRel(a, &root_file));
}

test "manifest: isDirectoryPath and trimTrailingSlashes" {
    try testing.expect(!isDirectoryPath("exercises/a/b.zig"));
    try testing.expect(isDirectoryPath("exercises/a/b"));
    try testing.expect(isDirectoryPath("exercises/a/b/"));
    try testing.expectEqualStrings("exercises/a/b", trimTrailingSlashes("exercises/a/b///"));
    try testing.expectEqualStrings("", trimTrailingSlashes(""));
    try testing.expectEqualStrings("/", trimTrailingSlashes("/"));
}
