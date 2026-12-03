// Task 1b: runs foo on its own 4096-byte stack using set_context.
// The context's rsp is pointed at the top of a byte array (aligned to 16 and
// moved below the 128-byte red zone) and its rip at foo. foo cannot return,
// because its new stack holds no return address, so it exits the program.
const std = @import("std");
const ctx = @import("context.zig");

fn foo() noreturn {
    // output "you called foo"
    std.debug.print("you called foo\n", .{});

    // call exit (returning would crash: there is nothing to return to)
    std.process.exit(0);
}

pub fn main() void {
    // data is an array of 4096 bytes (foo's stack)
    var data: [4096]u8 = undefined;

    // sp points to the END of data (stacks grow downwards)
    var sp: [*]u8 = &data;
    sp += data.len;

    // align sp to 16 bytes (AND -16)
    sp = @ptrFromInt(@intFromPtr(sp) & ~@as(usize, 15));

    // move sp down 128 (red zone)
    sp -= 128;

    // create an empty context c
    var c = ctx.Context{};

    // set rip of c to foo
    c.rip = @ptrFromInt(@intFromPtr(&foo));

    // set rsp of c to sp
    c.rsp = @ptrCast(sp);

    // call set_context with c
    ctx.set_context(&c);
}
