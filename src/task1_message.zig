// Task 1a: uses get_context and set_context to jump back to a saved point, so (a message) is printed twice
const std = @import("std");
const ctx = @import("context.zig");

pub fn main() void {
    // 1. set x to 0
    var x: i32 = 0;
    const xp: *volatile i32 = &x;

    var c = ctx.Context{};

    _ = ctx.get_context(&c);

    std.debug.print("a message\n", .{});

    if (xp.* == 0) {
        xp.* += 1;

        ctx.set_context(&c);
    }
}
