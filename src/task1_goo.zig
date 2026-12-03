// Task 1c: two fibers, foo and goo, each running on its own 4096-byte stack.
// main switches to foo with set_context. At the end of foo, foo hands control
// to goo with set_context (cooperative scheduling: foo decides when goo runs).
// goo exits the program, since neither fiber has anything to return to.
const std = @import("std");
const ctx = @import("context.zig");

// Globals, so both main and foo can reach them.
// Each fiber gets its own stack so they don't overwrite each other.
var foo_stack: [4096]u8 = undefined;
var goo_stack: [4096]u8 = undefined;
var foo_ctx = ctx.Context{};
var goo_ctx = ctx.Context{};

// Builds a context that will start running `func` on `stack`.
fn makeContext(stack: []u8, func: *const fn () noreturn) ctx.Context {
    // sp points to the END of the stack (stacks grow downwards)
    var sp: [*]u8 = stack.ptr + stack.len;

    // align sp to 16 bytes (AND -16)
    sp = @ptrFromInt(@intFromPtr(sp) & ~@as(usize, 15));

    // move sp down 128 (red zone)
    sp -= 128;

    var c = ctx.Context{};
    c.rip = @ptrFromInt(@intFromPtr(func));
    c.rsp = @ptrCast(sp);
    return c;
}

fn foo() noreturn {
    std.debug.print("you called foo\n", .{});

    // hand control to goo instead of exiting
    ctx.set_context(&goo_ctx);
    unreachable;
}

fn goo() noreturn {
    std.debug.print("you called goo\n", .{});

    // goo is the last fiber, so it ends the program
    std.process.exit(0);
}

pub fn main() void {
    foo_ctx = makeContext(&foo_stack, &foo);
    goo_ctx = makeContext(&goo_stack, &goo);

    // start foo; foo will pass control on to goo
    ctx.set_context(&foo_ctx);
}
