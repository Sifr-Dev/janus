// janus prototype entry point (the terminal).
// prototype entry point for janus
const std = @import("std");
pub fn main() !void { try std.io.getStdOut().writer().print("janus: prototype ready\n", .{}); }
