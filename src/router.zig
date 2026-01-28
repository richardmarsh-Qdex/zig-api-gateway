const std = @import("std");

pub const Router = struct {
    routes: std.ArrayList(Route),
    allocator: std.mem.Allocator,

    const Route = struct {
        path: []const u8,
        method: []const u8,
        handler: *const fn (*Request) Response,
    };

    pub fn init(allocator: std.mem.Allocator) Router {
        return Router{
            .routes = std.ArrayList(Route).init(allocator),
            .allocator = allocator,
        };
    }

    pub fn deinit(self: *Router) void {
        self.routes.deinit();
    }

    pub fn addRoute(self: *Router, path: []const u8, method: []const u8, handler: *const fn (*Request) Response) !void {
        try self.routes.append(Route{
            .path = path,
            .method = method,
            .handler = handler,
        });
    }
};
