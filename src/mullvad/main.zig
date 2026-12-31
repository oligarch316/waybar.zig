//! Standalone program for trying out `Client` without waybar.

const std = @import("std");
const Client = @import("Client.zig");

pub fn main(init: std.process.Init) !void {
    var client: Client = undefined;
    try client.init(init.gpa, init.io);
    defer client.deinit();

    const tunnel = try client.getTunnelState(init.arena.allocator());
    const state = tunnel.state orelse return error.MissingState;

    std.log.info("state: {t}", .{ state });
}
