"""Benchmark duration formatting, incremental progress and injected ticks."""
from std.benchmark import keep
from datastructures import format_elapsed, WallTimer, ProgressDisplay
from value_timing import header, measure


def _case(n: Int) raises:
    def render() raises {n} -> UInt64:
        var count = UInt64(0)
        for i in range(n):
            var ticks = 123457 + (i % 997) * 1000000
            var value = format_elapsed(ticks, i % 10, "in %w s (%w)")
            keep(value)
            count += UInt64(value.byte_length())
        return count

    def progress() raises {n} -> UInt64:
        var output = String()
        var bar = ProgressDisplay(n, output)
        for _ in range(n):
            bar.advance(output)
        keep(output)
        return UInt64(output.byte_length() + bar.count())

    def elapsed() raises {n} -> UInt64:
        var timer = WallTimer(0)
        var now = 0
        for i in range(n):
            timer.resume(now)
            now += i % 17
            timer.stop(now)
            keep(timer)
            now += 3
        return UInt64(timer.elapsed(now))

    for j in range(-2, 7):
        measure(0, n, 1, j, render)
        measure(1, n, 1, j, progress)
        measure(2, n, 1, j, elapsed)


def main() raises:
    header()
    for n in [1, 17, 257, 4096, 65539]:
        _case(n)
