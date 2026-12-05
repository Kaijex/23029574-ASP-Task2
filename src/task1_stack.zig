// Task 1b
const std = @import("std");
const ctx = @import("context.zig");

fn foo() noreturn {
    std.debug.print("you called foo\n", .{});

    std.process.exit(0);
}

pub fn main() void {
    var data: [4096]u8 = undefined;

    var sp: [*]u8 = &data;
    sp += data.len;

    sp = @ptrFromInt(@intFromPtr(sp) & ~@as(usize, 15));

    sp -= 128;

    var c = ctx.Context{};

    c.rip = @ptrFromInt(@intFromPtr(&foo));

    c.rsp = @ptrCast(sp);

    ctx.set_context(&c);
}
