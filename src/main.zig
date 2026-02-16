const std = @import("std");
const http = std.http;
const net = std.net;

const Allocator = std.mem.Allocator;

const Route = struct {
    path: []const u8,
    method: []const u8,
    handler: *const fn (*Request) Response,
};

const Request = struct {
    method: []const u8,
    path: []const u8,
    headers: std.StringHashMap([]const u8),
    body: []const u8,
    allocator: Allocator,
};

const Response = struct {
    status: u16,
    headers: std.StringHashMap([]const u8),
    body: []const u8,
};

var gpa = std.heap.GeneralPurposeAllocator(.{}){};
const allocator = gpa.allocator();

var routes = std.ArrayList(Route).init(allocator);

pub fn main() !void {
    defer routes.deinit();

    // Register routes
    try routes.append(Route{
        .path = "/",
        .method = "GET",
        .handler = handleRoot,
    });
    try routes.append(Route{
        .path = "/api/health",
        .method = "GET",
        .handler = handleHealth,
    });
    try routes.append(Route{
        .path = "/api/proxy",
        .method = "POST",
        .handler = handleProxy,
    });

    const address = try net.Address.parseIp4("127.0.0.1", 3000);
    var server = net.StreamServer.init(.{ .reuse_address = true });
    defer server.deinit();

    try server.listen(address);

    std.log.info("API Gateway listening on http://127.0.0.1:3000", .{});

    while (true) {
        var connection = try server.accept();
        defer connection.stream.close();

        handleConnection(connection.stream) catch |err| {
            std.log.err("Error handling connection: {}", .{err});
        };
    }
}

fn handleConnection(stream: net.StreamServer.Connection.Stream) !void {
    var buffer: [4096]u8 = undefined;
    const bytes_read = try stream.read(&buffer);

    var request = try parseRequest(buffer[0..bytes_read]);
    defer request.headers.deinit();

    const response = try routeRequest(&request);
    defer allocator.free(response.body);

    try sendResponse(stream, response);
}

fn parseRequest(data: []const u8) !Request {
    var headers = std.StringHashMap([]const u8).init(allocator);
    errdefer headers.deinit();

    var lines = std.mem.split(u8, data, "\r\n");
    const request_line = lines.next() orelse return error.InvalidRequest;

    var parts = std.mem.split(u8, request_line, " ");
    const method = parts.next() orelse return error.InvalidRequest;
    const path = parts.next() orelse return error.InvalidRequest;

    while (lines.next()) |line| {
        if (line.len == 0) break;
        if (std.mem.indexOf(u8, line, ":")) |idx| {
            const key = line[0..idx];
            const value = std.mem.trim(u8, line[idx + 1..], " ");
            try headers.put(key, value);
        }
    }

    return Request{
        .method = method,
        .path = path,
        .headers = headers,
        .body = "",
        .allocator = allocator,
    };
}

fn routeRequest(request: *Request) !Response {
    for (routes.items) |route| {
        if (std.mem.eql(u8, route.path, request.path) and
            std.mem.eql(u8, route.method, request.method))
        {
            return route.handler(request);
        }
    }

    return Response{
        .status = 404,
        .headers = std.StringHashMap([]const u8).init(allocator),
        .body = "Not Found",
    };
}

fn handleRoot(request: *Request) Response {
    _ = request;
    var headers = std.StringHashMap([]const u8).init(allocator);
    return Response{
        .status = 200,
        .headers = headers,
        .body = "API Gateway",
    };
}

fn handleHealth(request: *Request) Response {
    _ = request;
    var headers = std.StringHashMap([]const u8).init(allocator);
    const body = "{\"status\":\"ok\"}";
    return Response{
        .status = 200,
        .headers = headers,
        .body = body,
    };
}

fn handleProxy(request: *Request) Response {
    _ = request;
    var headers = std.StringHashMap([]const u8).init(allocator);
    const body = "{\"message\":\"Proxy request processed\"}";
    return Response{
        .status = 200,
        .headers = headers,
        .body = body,
    };
}

fn sendResponse(stream: net.StreamServer.Connection.Stream, response: Response) !void {
    const status_text = switch (response.status) {
        200 => "OK",
        404 => "Not Found",
        else => "Unknown",
    };

    var writer = stream.writer();
    try writer.print("HTTP/1.1 {} {}\r\n", .{ response.status, status_text });
    try writer.print("Content-Length: {}\r\n", .{response.body.len});
    try writer.print("Content-Type: application/json\r\n", .{});
    try writer.print("\r\n", .{});
    try writer.writeAll(response.body);
}
