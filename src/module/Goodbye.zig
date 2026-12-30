//! TODO: Document

const cffi = @import("cffi");
const waybar = @import("waybar");

// -----------------------------------------------------------------------------

const Goodbye = @This();

const Module = waybar.Module(Goodbye, .{
    .name = .goodbye,
    .Action = Action,
    .Config = Config,
});

comptime { Module.exportSymbols(); }

// -----------------------------------------------------------------------------

const Action = enum { shake, rattle, roll };
const Config = struct {
    mode: enum { tortoise, hare } = .tortoise,
    signal: ?waybar.Signal = null,
};

host: waybar.Host,
config: Config,
label: *cffi.GtkWidget,

pub fn init(self: *Goodbye, context: waybar.Context, config: Config) !void {
    Module.log.info("init: host.version: {s}", .{ context.host.version });
    Module.log.info("init: config.mode: {t}", .{ config.mode });
    Module.log.info("init: config.signal: {?d}", .{ config.signal });

    const label: *cffi.GtkWidget = cffi.gtk_label_new("Goodbye") orelse return error.LabelCreateFailure;
    cffi.gtk_container_add(context.host.root, label);

    self.* = .{
        .host = context.host,
        .config = config,
        .label = label,
    };
}

pub fn deinit(_: *Goodbye) void {
    Module.log.info("deinit", .{});
}

pub fn update(_: *Goodbye) !void {
    Module.log.info("update", .{});
}

pub fn handleSignal(_: *Goodbye, signal: waybar.Signal) !void {
    Module.log.info("handleSignal: signal: {d}", .{ signal });
}

pub fn handleAction(_: *Goodbye, action: Action) !void {
    Module.log.info("handleAction: action: {t}", .{ action });
}
