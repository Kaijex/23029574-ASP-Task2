// Task 2a: the foo example from Task 1, reworked to use the Fiber type.
// f is declared first and initialised in place, so it never moves and the
// stack pointer in its context stays valid.
const std = @import("std");
const ctx = @import("context.zig");
const Fiber = @import("fiber.zig").Fiber;

fn foo() noreturn {
    std.debug.print("you called foo\n", .{});

    // foo's stack has no return address, so it must end the program itself
    std.process.exit(0);
}

pub fn main() void {
    // set f by creating fiber with foo
    var f: Fiber = undefined;
    f.init(&foo, null);

    // set c calling method get_context from f
    const c = f.getContext();

    // call set_context with c
    ctx.set_context(c);
}
