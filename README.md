# Fibers in Zig: Advanced Systems Programming Task B

**Name:** Campbell Clark
**Student number:** 23029574
**Module:** Advanced Systems Programming (UFCFWR-15-3)
**Partner:** Solo

A small cooperative fiber library written in Zig, built on the provided
`get_context` / `set_context` / `swap_context` assembly library. It covers
Tasks 1 to 3 of the assignment: context switching, a Fiber type and scheduler,
and yield.

## Overview

A fiber is a lightweight thread of execution that the program schedules
itself, rather than the operating system. Each fiber has its own stack and a
saved context (the instruction pointer, stack pointer and callee-saved
registers). Switching between fibers just means saving one context and loading
another, so it is very cheap and needs no system calls.

The scheduler keeps a first-in, first-out queue of fibers and runs them one
after another. Scheduling is cooperative: a fiber keeps running until it
either finishes (`fiber_exit`) or chooses to step aside (`yield`). Nothing
interrupts a fiber.

## Building and running

Requires csctcloud (Zig 0.18.0-dev) and the provided context library at
`/opt/asp/libcontext.a`.

| Command | Demonstrates |
|---|---|
| `zig build task1a` | Task 1a: get_context / set_context ("a message" twice) |
| `zig build task1b` | Task 1b: foo on its own stack |
| `zig build task1c` | Task 1b extended: foo then goo, each on its own stack |
| `zig build task2a` | Task 2: the foo example using the Fiber type |
| `zig build task2b` | Task 2: scheduler running two fibers in order |
| `zig build task2c` | Task 2: get_data with shared data |
| `zig build task3a` | Task 3: yield |
| `zig build task3b` | Task 3: producer/consumer using yield and get_data |
| `zig build test` | All unit tests |

## Project structure

| File | Contents |
|---|---|
| `src/context.zig` | Zig bindings for the context assembly library |
| `src/fiber.zig` | `makeContext` and the `Fiber` type |
| `src/queue.zig` | `FiberQueue`, a fixed-size ring buffer of fiber pointers |
| `src/scheduler.zig` | `Scheduler` and the global API: `spawn`, `do_it`, `fiber_exit`, `get_data`, `yield` |
| `src/task1_message.zig` | Task 1a example |
| `src/task1_stack.zig` | Task 1b example |
| `src/task1_goo.zig` | Task 1b extended with goo |
| `src/task2_fiber.zig` | Task 2 Fiber example |
| `src/task2_scheduler.zig` | Task 2 scheduler example |
| `src/task2_data.zig` | Task 2 get_data example |
| `src/task3_yield.zig` | Task 3 yield example |
| `src/task3_producer_consumer.zig` | Task 3 producer/consumer example |
| `src/tests.zig` | Unit tests |

## Task 1: contexts and stacks

### Task 1a: get_context and set_context

`get_context` saves the current point of execution into a `Context`.
`set_context` loads a saved context, so execution jumps to wherever it was
saved. This means `get_context` effectively "returns twice": once normally,
and again when `set_context` jumps back to it. The program prints
"a message", jumps back, prints it again, and the second time `x` is 1, so it
stops.

`x` is read and written through a volatile pointer. Without it, the compiler
could keep `x` in a register. `set_context` restores the registers saved at
the `get_context` call, when `x` was 0, so `x` would reset every time and the
program would loop forever. A volatile access always goes to memory, which the
jump does not roll back.

```
$ zig build task1a
a message
a message
```

### Task 1b: a function on its own stack

foo runs on its own stack: a 4096-byte array. The context's `rsp` is set to
the top of the array, because stacks grow downwards, and its `rip` to the
address of foo. The stack pointer is prepared in four steps:

1. Start at the end of the array.
2. Align down to 16 bytes (AND with -16), as the System V ABI requires.
3. Move down 128 bytes to stay clear of the red zone, which the ABI lets
   functions use below the stack pointer without reserving it.
4. Move down a further 8 bytes. The ABI's 16-byte rule applies at the point a
   function is *called*: a normal `call` pushes an 8-byte return address, so
   on entry to a function the stack pointer is expected to be 8 bytes off a
   multiple of 16. Jumping into foo with `set_context` skips that push, so the
   8 bytes are taken off by hand. Without this, instructions that need an
   aligned stack (such as aligned SSE moves) can crash.

foo cannot `return`, because its new stack holds no return address. It ends
the program itself with `std.process.exit(0)`, and is declared `noreturn` so
the compiler rejects an accidental return.

```
$ zig build task1b
you called foo
```

### Task 1b extended: foo and goo

**Where does control pass to goo?** At the end of foo. Instead of exiting, foo
calls `set_context` with goo's context. goo then runs on its own stack and
exits the program. foo decides when goo runs, which is cooperative scheduling.
goo's context and both stacks are global variables so that foo can reach them.

The stack setup is shared by both fibers in one helper, `makeContext(stack,
func)`, rather than written out twice.

```
$ zig build task1c
you called foo
you called goo
```

### Interesting variants of get_context and set_context

The same save-and-jump idea can be used for:

- **Generators:** a function that pauses after producing each value and
  resumes from the same point when the next value is asked for.
- **Non-local error handling:** save a context before risky work, and jump
  back to it on an error, similar to `setjmp`/`longjmp` in C or exceptions.
- **Async I/O:** a fiber starts a slow operation, switches away, and is
  switched back in when the result is ready, so one thread can serve many
  connections.
- **Simulations and games:** each entity runs as its own fiber with
  straight-line code, yielding once per tick.

## Task 2: the Fiber type and the scheduler

### The Fiber type

A `Fiber` bundles a stack, a context and an optional data pointer into one
struct. Each Fiber's stack is 64 KiB (see the stack overflow bug under
Testing for why it is not 4096 bytes like Task 1).

`init` sets the fiber up in place through a pointer (`self: *Fiber`) instead
of returning a new Fiber by value. Returning by value would copy the struct to
a new location, but the context's `rsp` would still point into the old copy's
stack, which would no longer exist. Setting it up in place means the fiber
never moves after `init`. `getContext` returns a pointer to the fiber's
context, because `set_context` needs the real context, not a copy.

```
$ zig build task2a
you called foo
```

### The scheduler

The `Scheduler` holds a `FiberQueue` and its own context, which acts as a
bookmark. `do_it` loops without a `while`, using the same trick as Task 1a:

```zig
pub fn do_it(self: *Scheduler) void {
    // bookmark: each fiber_exit comes back to this point
    _ = ctx.get_context(&self.context);

    // run the next fiber; if the queue is empty, fall through and return
    if (self.fibers.pop()) |f| {
        self.current = f;
        ctx.set_context(f.getContext());
    }

    // queue empty: no fiber is running any more
    self.current = null;
}
```

1. `get_context` saves a bookmark into the scheduler's context.
2. If a fiber can be popped from the queue, `set_context` jumps into it.
3. When that fiber finishes, `fiber_exit` jumps back to the bookmark, so
   execution comes out of `get_context` again and pops the next fiber.
4. When the queue is empty, nothing is popped and `do_it` returns.

The scheduler `s` is a single global, so that `fiber_exit` (and later
`get_data` and `yield`), which are called from inside fibers, can reach it
without being passed a pointer. The spec's API functions (`spawn`, `do_it`,
`fiber_exit`, `get_data`, `yield`) simply call into `s`.

```
$ zig build task2b
fiber 1
fiber 2
```

### get_data

`get_data` works by tracking which fiber is running. Just before `do_it` jumps
into a fiber, it sets `current` to that fiber. `get_data` returns
`current`'s data pointer, or null if no fiber is running. The data is stored as
`?*anyopaque` (a pointer to anything, or nothing), and each fiber casts it back
to the real type with `@ptrCast(@alignCast(...))`. In the example, both fibers
are given a pointer to the same global `d`. fiber 1 prints 10 and adds 1, then
fiber 2 prints 11, showing they share the same data.

```
$ zig build task2c
fiber 1: 10
fiber 2: 11
```

## Task 3: yield

`yield` lets a fiber pause part way through, let other fibers run, and later
carry on where it left off:

```zig
pub fn yield(self: *Scheduler) void {
    const f = self.current.?; // yield only makes sense inside a fiber
    self.fibers.push(f);
    ctx.swap_context(f.getContext(), &self.context);
}
```

1. Push the current fiber onto the back of the queue, so it gets another turn.
2. Save the fiber's current position into its own context.
3. Jump back to the scheduler's bookmark, so `do_it` pops the next fiber.

Steps 2 and 3 are done together with `swap_context`. Doing them separately
with `get_context` then `set_context` would not work: when the fiber was
resumed, it would come back out of `get_context`, run the `set_context` line
again and jump straight back to the scheduler, forever. With `swap_context`, a
resumed fiber comes back out of the `swap_context` call and carries on with
the next line.

```
$ zig build task3a
fiber 1 before
fiber 2
fiber 1 after
```

### Producer/consumer: yield with get_data and shared data

Both fibers get a pointer to the same one-item `Mailbox` (a value plus `full`
and `done` flags) through `get_data`. The producer puts each number from 1 to
5 in the mailbox and yields. The consumer takes each one out, prints it and
yields. Each side yields while it has to wait: the producer while the mailbox
is full, the consumer while it is empty. When the producer has finished it
sets `done`, so the consumer knows to exit instead of waiting forever.

```
$ zig build task3b
produced 1
consumed 1
produced 2
consumed 2
produced 3
consumed 3
produced 4
consumed 4
produced 5
consumed 5
```

## Testing

Each task has an example program whose output was checked by hand (shown
above), plus unit tests in `src/tests.zig`, run with
`zig build test --summary all`. Fibers cannot easily hand back their output,
so the test fibers record a number into a global log when they run, and each
test checks the log after `do_it()` returns.

| Test | What it proves |
|---|---|
| Context is 64 bytes, `rip` at offset 0, `rsp` at offset 8 | The `extern struct` matches the layout the assembly reads |
| makeContext alignment and `rip` | The stack pointer meets the ABI rule, and the fiber starts at the right function |
| Queue pops in push order | The queue is first in, first out |
| Queue pop on empty returns null | The scheduler can detect when there is nothing left to run |
| Scheduler runs fibers in spawn order | `do_it` runs every fiber, in order, and returns |
| get_data returns the pointer given | Each fiber can reach the data it was created with |
| yield gives before, other, after | A yielding fiber lets others run and resumes where it left off |
| Producer/consumer passes 1 to 5 in order | yield, get_data and shared data work together |

### Bug found: stack overflow

When I first ran Task 2b, it printed "fiber 1" and then crashed with a
segfault at address 0x8 (Task 2c crashed the same way, at -8). Those addresses
come from a zeroed frame pointer, which told me the scheduler's saved context
had been corrupted.

The cause was a stack overflow. In a Debug build, `std.debug.print` needs more
than 4 KiB of stack, so the fiber ran off the bottom of its 4096-byte array
and overwrote the memory next to it, including the scheduler's bookmark. When
the fiber called `fiber_exit` and jumped back to that bookmark, it loaded
garbage and crashed.

It never showed up in Task 1, because foo exits straight after printing, so
the damaged memory was never used again. In Task 2, the fiber has to jump back
to the scheduler afterwards, which exposed it.

The fix was to give each Fiber a 64 KiB stack. After that, both examples
worked and all the tests pass. The underlying problem remains a limitation:
nothing detects a stack overflow, it just corrupts memory.

## Design decisions

- **Ring buffer queue with no allocator.** The queue is a fixed array of 64
  fiber pointers, with indices wrapping round using `%`. This keeps the library
  free of heap allocation, and lets slots be reused as fibers are repeatedly
  re-queued by `yield`. An assert catches pushing onto a full queue.
- **Fibers set up in place.** `init` takes `*Fiber` so a fiber never moves
  after it is set up (see Task 2).
- **Fibers and shared data as globals in the examples.** Globals never move and
  outlive every function, so the stack pointers in their contexts stay valid.
- **Fiber functions are `noreturn`.** A fiber has no return address on its
  stack, so returning would crash. `noreturn` makes the compiler reject it.
- **One shared `makeContext`.** The stack setup is written once in
  `fiber.zig` and reused by every fiber, instead of being copied into each
  example.
- **`current` reset to null.** When the queue empties, `do_it` sets `current`
  back to null, so `get_data` never returns data for a fiber that has
  finished, and `yield` outside a fiber fails clearly (it unwraps `current`
  with `.?`).

## Limitations

- **Fixed 64 KiB stack per fiber, with no overflow detection.** A fiber that
  uses more stack than it has silently overwrites the memory next to its
  stack, as happened in the bug above.
- **At most 64 queued fibers**, because of the fixed-size queue.
- **Cooperative only.** A fiber that never yields or exits stops every other
  fiber from running.
- **Fiber functions must end with `fiber_exit`.** They cannot simply return.
- **One global scheduler, single-threaded.** There is no support for multiple
  schedulers or running fibers across threads.
- **x86-64 System V only**, because the context library and the stack setup
  depend on that ABI.

## References

- The Advanced Systems Programming Task B assignment specification (UWE).
- graphitemaster, "Fibers, Oh My!", credited in the provided `context.h`:
  https://graphitemaster.github.io/fibers/
- System V Application Binary Interface, AMD64 Architecture Processor
  Supplement: https://gitlab.com/x86-psABIs/x86-64-ABI
- Zig language reference: https://ziglang.org/documentation/master/

## Use of AI

I used Claude (Anthropic) as a tutor and support tool throughout this
assignment. In that chat, Claude:

- explained the harder concepts: CPU contexts and registers, how
  get_context / set_context / swap_context work, why each fiber needs its
  own stack, System V stack alignment and the red zone, how the scheduler
  loops using a saved context, and how yield works with swap_context;
- broke each task into steps and explained the Zig features needed
  (extern struct, volatile pointers, pointer casts, function pointers,
  optionals, test blocks);
- wrote the build setup in build.zig and corrected the Zig bindings in
  context.zig from the API given in the specification;
- helped me debug build errors and diagnose the stack overflow in Task 2;
- reviewed my code and README and pointed out problems for me to fix.

I have reviewed all of the code and documentation, run every example and
test myself, and can explain how each part works.