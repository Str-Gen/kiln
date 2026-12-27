# Wall time and progress

## Accumulating intervals

[Start and read](../examples/wall_timer.mojo) · [Pause and resume](../examples/resume_timer.mojo)

Supply signed `Int` nanosecond readings from a single monotonic clock.
For example, use `Int(perf_counter_ns())` from `std.time`.
`WallTimer(now)` starts at zero. `elapsed(now)` returns the total
duration of running intervals including the current one. It leaves
the timer unchanged. `stop(now)` freezes the total and `resume(now)`
opens another interval, excluding time spent paused. `is_stopped()`
reports the state. `restart(now)` discards all intervals and starts
again. Copies evolve independently.

Reading a paused timer, stopping it again or resuming a running timer
ignores the supplied tick. A running interval cannot end before its
start and a resume cannot precede the last stop. A query does not
advance this boundary. `TimerError.backwards` and `TimerError.overflow`
leave the timer unchanged. All operations take constant time and space.
The caller chooses the clock. Process CPU usage is outside the API.

## Printing seconds

[Format a duration](../examples/format_elapsed.mojo)

`format_elapsed(nanoseconds, places, pattern)` returns an owned string.
The defaults are six fractional places and `"%w"`. Each `%w` is replaced
by decimal seconds rounded to nearest, ties to even. For example,
1,500,000,000 ns at zero places gives `2`. Every other byte is preserved.
Pass a nonnegative duration and 0–9 places. Invalid values raise
`negative_duration` or `precision`. Work is linear in input plus output
length with bounded scratch.

## Reporting progress

[Writer example](../examples/progress_display.mojo)

`ProgressDisplay(total, writer)` and `restart(total, writer)` emit a
scale and set the count to zero. `advance(writer, delta)` defaults to
one unit. It prints each newly reached multiple of 2%, then one extra
star and a newline on completion. A zero increment emits nothing.
`count()` and `expected_count()` return exact integers. Each writer is
borrowed for that call only. Use the same stream for one continuous
display. No automatic flush is requested.

A nonpositive total raises `total`. A negative step or one that exceeds
the remaining count raises `increment`. Errors leave the display and
writer unchanged. Each advance writes at most 52 bytes and takes
constant time and space apart from the writer.

Run `pixi run test-wall-timer` or `pixi run test-progress-display`.
See [wave 51](f-series/review-wave51.md) for Boost.Timer differences.
