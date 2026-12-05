// Task 1c: two fibers, foo and goo, each running on its own 4096-byte stack.

const std = @import("std");
const ctx = @import("context.zig");

// globals so both main and foo can reach them.
// each fiber gets its own stack so they dont overwrite each other
var foo_stack: [4096]u8 = undefined;
var goo_stack: [4096]u8 = undefined;
var foo_ctx = ctx.Context{};
var goo_ctx = ctx.Context{};

// builds context that will start running func on stack
fn makeContext(stack: []u8, func: *const fn () noreturn) ctx.Context {
    var sp: [*]u8 = stack.ptr + stack.len;

    // align sp to 16 bytes
    sp = @ptrFromInt(@intFromPtr(sp) & ~@as(usize, 15));

    // move sp down 128
    sp -= 128;

    var c = ctx.Context{};
    c.rip = @ptrFromInt(@intFromPtr(func));
    c.rsp = @ptrCast(sp);
    return c;
}

fn foo() noreturn {
    std.debug.print("you called foo\n", .{});

    // hand control to goo
    ctx.set_context(&goo_ctx);
    unreachable;
}

fn goo() noreturn {
    std.debug.print("you called goo\n", .{});

    // goo is the last fiber so it ends the program
    std.process.exit(0);
}

pub fn main() void {
    foo_ctx = makeContext(&foo_stack, &foo);
    goo_ctx = makeContext(&goo_stack, &goo);

    ctx.set_context(&foo_ctx);
}
