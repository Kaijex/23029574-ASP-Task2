// Task 1a: uses get_context and set_context to jump back to a saved
// point, so "a message" is printed twice.
const std = @import("std");
const ctx = @import("context.zig");

pub fn main() void {
    // 1. set x to 0 (a normal var, then a volatile pointer to it)
    var x: i32 = 0;
    const xp: *volatile i32 = &x;

    // an empty context to save into
    var c = ctx.Context{};

    // 2. save the current point into the context
    _ = ctx.get_context(&c);

    // 3. output "a message"
    std.debug.print("a message\n", .{});

    // 4. if x == 0 (read x through the volatile pointer)
    if (xp.* == 0) {
        // 5. add 1 to x (through the pointer)
        xp.* += 1;

        // 6. jump back to the saved context
        ctx.set_context(&c);
    }
}
