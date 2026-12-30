//! TODO: Document

const std = @import("std");
const cffi = @import("cffi");

// -----------------------------------------------------------------------------

const cffi_version: usize = 2;
const c_allocator = std.heap.c_allocator;

// -----------------------------------------------------------------------------

pub const Context = struct {
    host: Host,
    arena: *std.heap.ArenaAllocator,
    gpa: std.mem.Allocator,
};

pub const Host = struct {
    const Internal = struct {
        module: *cffi.wbcffi_module,
        queue_update: *const fn (?*cffi.wbcffi_module) callconv(.c) void,
    };

    root: *cffi.GtkContainer,
    version: []const u8,
    internal: Internal,

    pub fn queueUpdate(self: Host) void {
        self.internal.queue_update(self.internal.module);
    }
};

pub const Signal = u8;

// -----------------------------------------------------------------------------

pub const Options = struct {
    name: @EnumLiteral(),
    Action: type = enum {},
    Config: type = struct {},
};

pub fn Interface(comptime T: type, comptime options: Options) type {
    return struct {
        init: fn (*T, Context, options.Config) anyerror!void,
        deinit: fn (*T) void,
        update: fn (*T) anyerror!void,
        handleSignal: fn (*T, Signal) anyerror!void,
        handleAction: fn (*T, options.Action) anyerror!void,
    };
}

pub fn Module(comptime T: type, comptime options: Options) type {
    return struct {
        const Self = @This();

        const dispatch: Interface(T, options) = .{
            .init = T.init,
            .deinit = T.deinit,
            .update = T.update,
            .handleSignal = T.handleSignal,
            .handleAction = T.handleAction,
        };

        pub const log = std.log.scoped(options.name);
        pub const Action = options.Action;
        pub const Config = options.Config;

        arena: std.heap.ArenaAllocator,
        instance: T,

        pub fn exportSymbols() void {
            @export(&cffi_version, .{ .name = "wbcffi_version" });
            @export(&init, .{ .name = "wbcffi_init" });
            @export(&deinit, .{ .name = "wbcffi_deinit" });
            @export(&update, .{ .name = "wbcffi_update" });
            @export(&refresh, .{ .name = "wbcffi_refresh" });
            @export(&doaction, .{ .name = "wbcffi_doaction" });
        }

        // ---------------------------------------------------------------------

        fn init(raw_info: *const cffi.wbcffi_init_info, raw_entries: [*]const cffi.wbcffi_config_entry, len: usize) callconv(.c) ?*Self {
            const self = load(raw_info, raw_entries[0..len]) catch |err| {
                log.err("init error: {t}", .{ err });
                return null;
            };

            return self;
        }

        fn deinit(self: *Self) callconv(.c) void {
            dispatch.deinit(&self.instance);
            self.arena.deinit();
            c_allocator.destroy(self);
        }

        fn update(self: *Self) callconv(.c) void {
            dispatch.update(&self.instance) catch |err| log.err("update error: {t}", .{ err });
        }

        fn refresh(self: *Self, raw_signal: c_int) callconv(.c) void {
            const signal = loadSignal(raw_signal) catch |err| {
                log.err("refresh error: signal {d}: {t}", .{ raw_signal, err });
                return;
            };

            dispatch.handleSignal(&self.instance, signal) catch |err| log.err("refresh error: {t}", .{ err });
        }

        fn doaction(self: *Self, raw_action: [*:0]const u8) callconv(.c) void {
            const action = loadAction(raw_action) catch |err| {
                log.err("doaction error: action: {s}: {t}", .{ raw_action, err });
                return;
            };

            dispatch.handleAction(&self.instance, action) catch |err| log.err("doaction error: {t}", .{ err });
        }

        // ---------------------------------------------------------------------

        fn load(raw_info: *const cffi.wbcffi_init_info, entries: []const cffi.wbcffi_config_entry) !*Self {
            const self = try c_allocator.create(Self);
            errdefer c_allocator.destroy(self);

            self.arena = .init(c_allocator);
            errdefer self.arena.deinit();

            const host = try loadHost(raw_info);
            const config = try loadConfig(self.arena.allocator(), entries);

            const context: Context = .{ .host = host, .arena = &self.arena, .gpa = c_allocator };
            try dispatch.init(&self.instance, context, config);

            return self;
        }

        fn loadHost(raw: *const cffi.wbcffi_init_info) !Host {
            const version = std.mem.span(raw.waybar_version);
            const module = raw.obj orelse return error.MissingModuleHandle;
            const queue_update = raw.queue_update orelse return error.MissingQueueUpdate;
            const get_root_widget = raw.get_root_widget orelse return error.MissingGetRootWidget;
            const root: *cffi.GtkContainer = get_root_widget(module) orelse return error.GetRootWidgetFailed;

            return .{
                .root = root,
                .version = version,
                .internal = .{ .module = module, .queue_update = queue_update },
            };
        }

        fn loadConfig(arena: std.mem.Allocator, entries: []const cffi.wbcffi_config_entry) !Config {
            const Field = std.meta.FieldEnum(Config);
            const info = @typeInfo(Config).@"struct";
            const json_opts: std.json.ParseOptions = .{ .allocate = .alloc_always };

            var config: Config = undefined;
            var visited: std.EnumSet(Field) = .empty;

            for (entries) |entry| {
                const entry_key = std.mem.span(entry.key);
                const entry_value = std.mem.span(entry.value);

                // TODO: If not a config field, check against known waybar keys and warn if unknown
                const field = std.meta.stringToEnum(Field, entry_key) orelse continue;

                switch (field) {
                    inline else => |f| {
                        const name = @tagName(f);
                        const Value = @FieldType(Config, name);
                        const value = std.json.parseFromSliceLeaky(Value, arena, entry_value, json_opts) catch |err| {
                            log.err("parse config error: invalid value for key '{s}': {t}", .{ entry_key, err });
                            return error.InvalidConfigValue;
                        };

                        @field(config, name) = value;
                    }
                }

                visited.insert(field);
            }

            inline for (info.field_names, info.field_types, info.field_attrs) |name, Value, attrs| blk: {
                const field = @field(Field, name);
                if (visited.contains(field)) break :blk;

                const value = attrs.defaultValue(Value) orelse {
                    log.err("parse config error: missing key '{s}'", .{ name });
                    return error.MissingConfigKey;
                };

                @field(config, name) = value;
            }

            return config;
        }

        fn loadSignal(raw: c_int) !Signal {
            const offset = raw - std.posix.sigrtmin();
            return std.math.cast(Signal, offset) orelse error.InvalidSignal;
        }

        fn loadAction(raw: [*:0]const u8) !Action {
            const name = std.mem.span(raw);
            return std.meta.stringToEnum(Action, name) orelse error.InvalidAction;
        }
    };
}
