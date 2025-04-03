// janus prototype entry point (the terminal).
const std = @import("std");
pub fn main() !void {
    var args = std.process.args();
    _ = args.skip();
    const out = std.io.getStdOut().writer();
    if (args.next()) |a| {
        if (std.mem.eql(u8, a, "--version")) {
            try out.print("janus 0.1.0-proto\n", .{});
            return;
        }
    }
    try out.print("janus: prototype ready\n", .{});
}
