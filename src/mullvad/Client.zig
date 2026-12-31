//! Client for the mullvad daemon's management interface.
//! Knows nothing about waybar or GTK.

const std = @import("std");
const grpc = @import("grpc");
const interface = @import("mullvadrpc").management;

// -----------------------------------------------------------------------------

const Client = @This();

const socket_path = "/var/run/mullvad-vpn";
const service_name = "mullvad_daemon.management_interface.ManagementService";

rpc: grpc.Client,

/// Initializes in place: `rpc` must not be moved afterwards.
pub fn init(self: *Client, gpa: std.mem.Allocator, io: std.Io) !void {
    const address: std.Io.net.UnixAddress = try .init(socket_path);
    const socket = try address.connect(io);
    errdefer socket.close(io);

    try self.rpc.init(gpa, io, socket);
}

pub fn deinit(self: *Client) void {
    self.rpc.deinit();
}

/// The result's strings are allocated from `arena`.
pub fn getTunnelState(self: *Client, arena: std.mem.Allocator) !interface.TunnelState {
    var buffer: [16 * 1024]u8 = undefined;

    const response = try self.rpc.unary(.{
        .authority = "localhost",
        .service = service_name,
        .method = "GetTunnelState",
        .message = &.{}, // The request type is Empty, which encodes to zero bytes
        .timeout = .fromSecondsComptime(5),
    }, &buffer);

    if (response.status.code != .ok) return error.CallFailed;

    var reader: std.Io.Reader = .fixed(response.message);
    return .decode(&reader, arena);
}
