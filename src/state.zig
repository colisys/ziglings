const std = @import("std");
const Io = std.Io;
const Allocator = std.mem.Allocator;
const manifest = @import("manifest.zig");
const profile = @import("profile.zig");
const Project = @import("project.zig").Project;

pub const STATE_FILE = ".ziglings-state.json";
pub const STATE_TMP = ".ziglings-state.json.tmp";
pub const STATE_BAK = ".ziglings-state.json.bak";
pub const FORMAT_VERSION: u8 = 1;
pub const MAX_STATE_BYTES: usize = 1 << 20;

pub const State = struct {
    current: ?[]const u8 = null,
    done: std.StringHashMapUnmanaged(void) = .empty,
    background: ?profile.Background = null,
    /// Set when `current` is a gpa-owned duplicate created by `load`; callers
    /// may freely replace `current` with a borrowed slice.
    owned_current: ?[]const u8 = null,

    pub fn deinit(self: *State, gpa: Allocator) void {
        if (self.owned_current) |cur| gpa.free(cur);
        var it = self.done.keyIterator();
        while (it.next()) |key| gpa.free(key.*);
        self.done.deinit(gpa);
        self.* = .{};
    }

    pub fn isDone(self: *const State, name: []const u8) bool {
        return self.done.contains(name);
    }

    /// Remove all completion entries, freeing their keys.
    pub fn clearDone(self: *State, gpa: Allocator) void {
        var it = self.done.keyIterator();
        while (it.next()) |key| gpa.free(key.*);
        self.done.clearRetainingCapacity();
    }

    /// Returns true if membership changed. New keys are duplicated with `gpa`
    /// and owned by the state until `deinit`.
    pub fn setDone(self: *State, gpa: Allocator, name: []const u8, done: bool) Allocator.Error!bool {
        if (done) {
            if (self.done.contains(name)) return false;
            const key = try gpa.dupe(u8, name);
            errdefer gpa.free(key);
            try self.done.put(gpa, key, {});
            return true;
        }
        if (self.done.fetchRemove(name)) |kv| {
            gpa.free(kv.key);
            return true;
        }
        return false;
    }
};

pub const LoadStatus = enum { loaded, missing, corrupt };

pub const Loaded = struct {
    state: State,
    status: LoadStatus = .loaded,
    reason: ?[]const u8 = null,
};

pub const LoadError = error{UnsupportedFormatVersion} || Allocator.Error;

const StateWire = struct {
    format_version: u8 = FORMAT_VERSION,
    current: ?[]const u8 = null,
    done: []const []const u8 = &.{},
    background: ?[]const u8 = null,
};

fn parseWire(allocator: Allocator, bytes: []const u8) !std.json.Parsed(StateWire) {
    return std.json.parseFromSlice(StateWire, allocator, bytes, .{
        .ignore_unknown_fields = true,
        .allocate = .alloc_always,
    });
}

fn freshState(project: *const Project) State {
    var state: State = .{};
    if (project.manifest.exercises.len > 0) {
        state.current = project.manifest.exercises[0].name;
    }
    return state;
}

pub fn load(io: Io, gpa: Allocator, project: *const Project) LoadError!Loaded {
    const bytes = project.root_dir.readFileAlloc(io, STATE_FILE, gpa, .limited(MAX_STATE_BYTES)) catch |err| switch (err) {
        error.FileNotFound => return .{ .state = freshState(project), .status = .missing },
        error.OutOfMemory => return error.OutOfMemory,
        else => return .{ .state = freshState(project), .status = .corrupt, .reason = @errorName(err) },
    };
    defer gpa.free(bytes);

    var parsed = parseWire(gpa, bytes) catch |err| {
        return .{ .state = freshState(project), .status = .corrupt, .reason = @errorName(err) };
    };
    defer parsed.deinit();

    if (parsed.value.format_version > FORMAT_VERSION) return error.UnsupportedFormatVersion;

    var state: State = .{};
    errdefer state.deinit(gpa);

    if (parsed.value.current) |cur| {
        if (project.findExercise(cur) != null) {
            const owned = try gpa.dupe(u8, cur);
            state.current = owned;
            state.owned_current = owned;
        }
    }
    for (parsed.value.done) |name| {
        _ = try state.setDone(gpa, name, true);
    }
    if (parsed.value.background) |bg_wire| {
        if (profile.parse(bg_wire)) |bg| state.background = bg;
    }

    return .{ .state = state, .status = .loaded };
}

fn backupCorruptIfNeeded(io: Io, arena: Allocator, project: *const Project) void {
    const bytes = project.root_dir.readFileAlloc(io, STATE_FILE, arena, .limited(MAX_STATE_BYTES)) catch return;
    var parsed = parseWire(arena, bytes) catch {
        project.root_dir.rename(STATE_FILE, project.root_dir, STATE_BAK, io) catch {};
        return;
    };
    parsed.deinit();
}

pub fn save(io: Io, arena: Allocator, project: *const Project, state: *const State) !void {
    backupCorruptIfNeeded(io, arena, project);

    var done_names: std.ArrayList([]const u8) = .empty;
    for (project.manifest.exercises) |ex| {
        if (state.isDone(ex.name)) try done_names.append(arena, ex.name);
    }

    const current: ?[]const u8 = if (state.current) |cur| blk: {
        if (project.findExercise(cur) != null) break :blk cur;
        break :blk null;
    } else null;

    const wire: StateWire = .{
        .format_version = FORMAT_VERSION,
        .current = current,
        .done = done_names.items,
        .background = if (state.background) |bg| profile.wireName(bg) else null,
    };

    var aw: std.Io.Writer.Allocating = .init(arena);
    try std.json.Stringify.value(wire, .{}, &aw.writer);
    const json = aw.written();

    project.root_dir.writeFile(io, .{ .sub_path = STATE_TMP, .data = json }) catch |err| {
        project.root_dir.deleteFile(io, STATE_TMP) catch {};
        return err;
    };
    project.root_dir.rename(STATE_TMP, project.root_dir, STATE_FILE, io) catch {
        // Fallback for filesystems/platforms where replace-by-rename is unavailable.
        project.root_dir.writeFile(io, .{ .sub_path = STATE_FILE, .data = json }) catch |werr| {
            project.root_dir.deleteFile(io, STATE_TMP) catch {};
            return werr;
        };
        project.root_dir.deleteFile(io, STATE_TMP) catch {};
    };
}

pub fn countDone(project: *const Project, state: *const State) usize {
    var count: usize = 0;
    for (project.manifest.exercises) |ex| {
        if (state.isDone(ex.name)) count += 1;
    }
    return count;
}

/// Index of `state.current` if it names a pending exercise, else null.
pub fn currentIndex(project: *const Project, state: *const State) ?usize {
    const cur = state.current orelse return null;
    const idx = project.findExercise(cur) orelse return null;
    if (state.isDone(project.manifest.exercises[idx].name)) return null;
    return idx;
}

/// The exercise targeted by commands without an explicit name:
/// `current` if pending, else the first pending exercise in manifest order.
pub fn selectionIndex(project: *const Project, state: *const State) ?usize {
    if (currentIndex(project, state)) |idx| return idx;
    for (project.manifest.exercises, 0..) |ex, i| {
        if (!state.isDone(ex.name)) return i;
    }
    return null;
}

/// First pending exercise after `from_exclusive`, wrapping around the manifest.
pub fn nextPendingAfter(project: *const Project, state: *const State, from_exclusive: usize) ?usize {
    const exercises = project.manifest.exercises;
    if (exercises.len == 0) return null;
    var offset: usize = 1;
    while (offset <= exercises.len) : (offset += 1) {
        const idx = (from_exclusive + offset) % exercises.len;
        if (!state.isDone(exercises[idx].name)) return idx;
    }
    return null;
}

const testing = std.testing;

test "state: membership helpers" {
    var state: State = .{};
    defer state.deinit(testing.allocator);

    try testing.expect(!state.isDone("a"));
    try testing.expect(try state.setDone(testing.allocator, "a", true));
    try testing.expect(state.isDone("a"));
    try testing.expect(!try state.setDone(testing.allocator, "a", true));
    try testing.expect(try state.setDone(testing.allocator, "a", false));
    try testing.expect(!state.isDone("a"));
    try testing.expect(!try state.setDone(testing.allocator, "a", false));

    try testing.expect(try state.setDone(testing.allocator, "b", true));
    try testing.expect(state.isDone("b"));
    try testing.expectEqual(@as(usize, 1), state.done.count());
}

test "state: clearDone removes all completion keys" {
    var state: State = .{};
    defer state.deinit(testing.allocator);

    _ = try state.setDone(testing.allocator, "a", true);
    _ = try state.setDone(testing.allocator, "b", true);
    try testing.expectEqual(@as(usize, 2), state.done.count());
    state.clearDone(testing.allocator);
    try testing.expectEqual(@as(usize, 0), state.done.count());
    try testing.expect(!state.isDone("a"));
    try testing.expect(!state.isDone("b"));
}

test "state: selection and progress helpers" {
    var exercises = [_]manifest.ExerciseInfo{
        .{ .name = "a", .topic = "t", .path = "exercises/t/a.zig", .hint = "h" },
        .{ .name = "b", .topic = "t", .path = "exercises/t/b.zig", .hint = "h" },
        .{ .name = "c", .topic = "t", .path = "exercises/t/c.zig", .hint = "h" },
        .{ .name = "d", .topic = "t", .path = "exercises/t/d.zig", .hint = "h" },
    };
    var project: Project = .{
        .io = testing.io,
        .root_dir = Io.Dir.cwd(),
        .root_path = "/root",
        .manifest = .{ .format_version = 1, .exercises = &exercises },
        .parsed = null,
    };

    var state: State = .{};
    defer state.deinit(testing.allocator);

    try testing.expectEqual(@as(?usize, null), currentIndex(&project, &state));
    try testing.expectEqual(@as(?usize, 0), selectionIndex(&project, &state));
    try testing.expectEqual(@as(?usize, 1), nextPendingAfter(&project, &state, 0));
    try testing.expectEqual(@as(?usize, 0), nextPendingAfter(&project, &state, 3));
    try testing.expectEqual(@as(usize, 0), countDone(&project, &state));

    state.current = "c";
    try testing.expectEqual(@as(?usize, 2), currentIndex(&project, &state));
    try testing.expectEqual(@as(?usize, 2), selectionIndex(&project, &state));

    state.current = "ghost";
    try testing.expectEqual(@as(?usize, null), currentIndex(&project, &state));
    try testing.expectEqual(@as(?usize, 0), selectionIndex(&project, &state));

    _ = try state.setDone(testing.allocator, "a", true);
    _ = try state.setDone(testing.allocator, "ghost", true);
    try testing.expectEqual(@as(usize, 1), countDone(&project, &state));
    try testing.expectEqual(@as(?usize, 1), selectionIndex(&project, &state));
    try testing.expectEqual(@as(?usize, 1), nextPendingAfter(&project, &state, 0));
    try testing.expectEqual(@as(?usize, 1), nextPendingAfter(&project, &state, 3));

    state.current = "a";
    try testing.expectEqual(@as(?usize, null), currentIndex(&project, &state));
    try testing.expectEqual(@as(?usize, 1), selectionIndex(&project, &state));

    _ = try state.setDone(testing.allocator, "b", true);
    _ = try state.setDone(testing.allocator, "c", true);
    _ = try state.setDone(testing.allocator, "d", true);
    try testing.expectEqual(@as(usize, 4), countDone(&project, &state));
    try testing.expectEqual(@as(?usize, null), selectionIndex(&project, &state));
    try testing.expectEqual(@as(?usize, null), nextPendingAfter(&project, &state, 0));

    _ = try state.setDone(testing.allocator, "b", false);
    _ = try state.setDone(testing.allocator, "c", false);
    _ = try state.setDone(testing.allocator, "d", false);
    try testing.expectEqual(@as(?usize, 1), selectionIndex(&project, &state));
    try testing.expectEqual(@as(?usize, 1), nextPendingAfter(&project, &state, 0));
    try testing.expectEqual(@as(?usize, 1), nextPendingAfter(&project, &state, 3));
    try testing.expectEqual(@as(?usize, 2), nextPendingAfter(&project, &state, 1));
}

fn testProject(dir: Io.Dir, exercises: []manifest.ExerciseInfo) Project {
    return .{
        .io = testing.io,
        .root_dir = dir,
        .root_path = "/tmp/ziglings-state-test",
        .manifest = .{ .format_version = 1, .exercises = exercises },
        .parsed = null,
    };
}

test "state: save and load roundtrip in temp dir" {
    const io = testing.io;
    const gpa = testing.allocator;
    var arena_state = std.heap.ArenaAllocator.init(gpa);
    defer arena_state.deinit();
    const arena = arena_state.allocator();

    var exercises = [_]manifest.ExerciseInfo{
        .{ .name = "a", .topic = "t", .path = "exercises/t/a.zig", .hint = "h" },
        .{ .name = "b", .topic = "t", .path = "exercises/t/b.zig", .hint = "h" },
        .{ .name = "c", .topic = "t", .path = "exercises/t/c.zig", .hint = "h" },
    };
    var tmp = testing.tmpDir(.{});
    defer tmp.cleanup();
    const project = testProject(tmp.dir, &exercises);

    // Missing state file.
    var missing = try load(io, gpa, &project);
    defer missing.state.deinit(gpa);
    try testing.expectEqual(LoadStatus.missing, missing.status);
    try testing.expectEqualStrings("a", missing.state.current.?);
    try testing.expectEqual(@as(usize, 0), countDone(&project, &missing.state));

    // Save and reload.
    _ = try missing.state.setDone(gpa, "b", true);
    missing.state.current = "b";
    missing.state.background = .rust;
    try save(io, arena, &project, &missing.state);

    const saved_bytes = try tmp.dir.readFileAlloc(io, STATE_FILE, arena, .limited(4096));
    try testing.expect(std.mem.indexOf(u8, saved_bytes, "\"format_version\":1") != null);
    try testing.expect(std.mem.indexOf(u8, saved_bytes, "\"current\":\"b\"") != null);
    try testing.expect(std.mem.indexOf(u8, saved_bytes, "\"done\":[\"b\"]") != null);
    try testing.expect(std.mem.indexOf(u8, saved_bytes, "\"background\":\"rust\"") != null);
    try testing.expectError(error.FileNotFound, tmp.dir.statFile(io, STATE_TMP, .{}));

    var loaded = try load(io, gpa, &project);
    defer loaded.state.deinit(gpa);
    try testing.expectEqual(LoadStatus.loaded, loaded.status);
    try testing.expectEqualStrings("b", loaded.state.current.?);
    try testing.expectEqual(@as(?profile.Background, .rust), loaded.state.background);
    try testing.expect(loaded.state.isDone("b"));
    try testing.expect(!loaded.state.isDone("a"));
    try testing.expectEqual(@as(usize, 1), countDone(&project, &loaded.state));

    // Save writes done in manifest order and filters unknown names.
    _ = try loaded.state.setDone(gpa, "ghost", true);
    _ = try loaded.state.setDone(gpa, "c", true);
    _ = try loaded.state.setDone(gpa, "a", true);
    loaded.state.current = "a";
    try save(io, arena, &project, &loaded.state);

    const ordered_bytes = try tmp.dir.readFileAlloc(io, STATE_FILE, arena, .limited(4096));
    try testing.expect(std.mem.indexOf(u8, ordered_bytes, "\"done\":[\"a\",\"b\",\"c\"]") != null);
    try testing.expect(std.mem.indexOf(u8, ordered_bytes, "ghost") == null);

    var loaded2 = try load(io, gpa, &project);
    defer loaded2.state.deinit(gpa);
    try testing.expectEqual(LoadStatus.loaded, loaded2.status);
    try testing.expectEqualStrings("a", loaded2.state.current.?);
    try testing.expectEqual(@as(usize, 3), countDone(&project, &loaded2.state));
    try testing.expect(!loaded2.state.isDone("ghost"));
}

test "state: unknown current is dropped on save and load" {
    const io = testing.io;
    const gpa = testing.allocator;
    var arena_state = std.heap.ArenaAllocator.init(gpa);
    defer arena_state.deinit();
    const arena = arena_state.allocator();

    var exercises = [_]manifest.ExerciseInfo{
        .{ .name = "a", .topic = "t", .path = "exercises/t/a.zig", .hint = "h" },
        .{ .name = "b", .topic = "t", .path = "exercises/t/b.zig", .hint = "h" },
    };
    var tmp = testing.tmpDir(.{});
    defer tmp.cleanup();
    const project = testProject(tmp.dir, &exercises);

    try tmp.dir.writeFile(io, .{ .sub_path = STATE_FILE, .data = "{\"current\":\"ghost\",\"done\":[\"a\",\"a\",\"ghost\"]}" });
    var loaded = try load(io, gpa, &project);
    defer loaded.state.deinit(gpa);
    try testing.expectEqual(LoadStatus.loaded, loaded.status);
    try testing.expectEqual(@as(?[]const u8, null), loaded.state.current);
    try testing.expect(loaded.state.isDone("a"));
    try testing.expectEqual(@as(?usize, null), currentIndex(&project, &loaded.state));
    try testing.expectEqual(@as(?usize, 1), selectionIndex(&project, &loaded.state));
    try testing.expectEqual(@as(usize, 1), countDone(&project, &loaded.state));

    try save(io, arena, &project, &loaded.state);
    const bytes = try tmp.dir.readFileAlloc(io, STATE_FILE, arena, .limited(4096));
    try testing.expect(std.mem.indexOf(u8, bytes, "\"current\":null") != null);
    try testing.expect(std.mem.indexOf(u8, bytes, "\"done\":[\"a\"]") != null);
}

test "state: corrupt state falls back to missing and is backed up on save" {
    const io = testing.io;
    const gpa = testing.allocator;
    var arena_state = std.heap.ArenaAllocator.init(gpa);
    defer arena_state.deinit();
    const arena = arena_state.allocator();

    var exercises = [_]manifest.ExerciseInfo{
        .{ .name = "a", .topic = "t", .path = "exercises/t/a.zig", .hint = "h" },
        .{ .name = "b", .topic = "t", .path = "exercises/t/b.zig", .hint = "h" },
    };
    var tmp = testing.tmpDir(.{});
    defer tmp.cleanup();
    const project = testProject(tmp.dir, &exercises);

    try tmp.dir.writeFile(io, .{ .sub_path = STATE_FILE, .data = "{not valid json" });
    var corrupt = try load(io, gpa, &project);
    defer corrupt.state.deinit(gpa);
    try testing.expectEqual(LoadStatus.corrupt, corrupt.status);
    try testing.expect(corrupt.reason != null);
    try testing.expect(corrupt.reason.?.len > 0);
    try testing.expectEqualStrings("a", corrupt.state.current.?);
    try testing.expectEqual(@as(usize, 0), countDone(&project, &corrupt.state));

    _ = try corrupt.state.setDone(gpa, "b", true);
    try save(io, arena, &project, &corrupt.state);

    const backup = try tmp.dir.readFileAlloc(io, STATE_BAK, arena, .limited(4096));
    try testing.expectEqualStrings("{not valid json", backup);
    const fresh_bytes = try tmp.dir.readFileAlloc(io, STATE_FILE, arena, .limited(4096));
    try testing.expect(std.mem.indexOf(u8, fresh_bytes, "\"done\":[\"b\"]") != null);

    var reloaded = try load(io, gpa, &project);
    defer reloaded.state.deinit(gpa);
    try testing.expectEqual(LoadStatus.loaded, reloaded.status);
    try testing.expect(reloaded.state.isDone("b"));
}

test "state: corrupt variants and unsupported format version" {
    const io = testing.io;
    const gpa = testing.allocator;
    var exercises = [_]manifest.ExerciseInfo{
        .{ .name = "a", .topic = "t", .path = "exercises/t/a.zig", .hint = "h" },
    };
    var tmp = testing.tmpDir(.{});
    defer tmp.cleanup();
    const project = testProject(tmp.dir, &exercises);

    try tmp.dir.writeFile(io, .{ .sub_path = STATE_FILE, .data = "" });
    var empty = try load(io, gpa, &project);
    defer empty.state.deinit(gpa);
    try testing.expectEqual(LoadStatus.corrupt, empty.status);
    try testing.expect(empty.reason != null);

    try tmp.dir.writeFile(io, .{ .sub_path = STATE_FILE, .data = "{\"format_version\":1,\"current\":42}" });
    var wrong_type = try load(io, gpa, &project);
    defer wrong_type.state.deinit(gpa);
    try testing.expectEqual(LoadStatus.corrupt, wrong_type.status);

    try tmp.dir.writeFile(io, .{ .sub_path = STATE_FILE, .data = "{\"format_version\":1,\"done\":\"a\"}" });
    var wrong_done = try load(io, gpa, &project);
    defer wrong_done.state.deinit(gpa);
    try testing.expectEqual(LoadStatus.corrupt, wrong_done.status);

    try tmp.dir.writeFile(io, .{ .sub_path = STATE_FILE, .data = "{\"format_version\":2,\"current\":\"a\",\"done\":[]}" });
    try testing.expectError(error.UnsupportedFormatVersion, load(io, gpa, &project));

    try tmp.dir.writeFile(io, .{ .sub_path = STATE_FILE, .data = "{\"format_version\":255,\"done\":[]}" });
    try testing.expectError(error.UnsupportedFormatVersion, load(io, gpa, &project));
}

test "state: multiple saves replace atomically" {
    const io = testing.io;
    const gpa = testing.allocator;
    var arena_state = std.heap.ArenaAllocator.init(gpa);
    defer arena_state.deinit();
    const arena = arena_state.allocator();

    var exercises = [_]manifest.ExerciseInfo{
        .{ .name = "a", .topic = "t", .path = "exercises/t/a.zig", .hint = "h" },
        .{ .name = "b", .topic = "t", .path = "exercises/t/b.zig", .hint = "h" },
    };
    var tmp = testing.tmpDir(.{});
    defer tmp.cleanup();
    const project = testProject(tmp.dir, &exercises);

    var state: State = .{};
    defer state.deinit(gpa);
    state.current = "a";
    try save(io, arena, &project, &state);
    _ = try state.setDone(gpa, "a", true);
    state.current = "b";
    try save(io, arena, &project, &state);
    _ = try state.setDone(gpa, "b", true);
    state.current = null;
    try save(io, arena, &project, &state);

    const bytes = try tmp.dir.readFileAlloc(io, STATE_FILE, arena, .limited(4096));
    try testing.expect(std.mem.indexOf(u8, bytes, "\"done\":[\"a\",\"b\"]") != null);
    try testing.expect(std.mem.indexOf(u8, bytes, "\"current\":null") != null);
    try testing.expectError(error.FileNotFound, tmp.dir.statFile(io, STATE_TMP, .{}));
}
