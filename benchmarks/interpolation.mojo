"""Separate construction and lookup costs on checked scalar interpolants."""

from std.benchmark import keep, black_box
from std.testing import assert_equal, assert_true
from std.time import perf_counter_ns
from datastructures import BilinearGrid
from timing import header, report


def _knots(n: Int, variant: Int) -> List[Float64]:
    var data = List[Float64](capacity=n)
    var state = UInt64(20261222 + 17 * variant)
    for _ in range(n):
        state = state * 6364136223846793005 + 1442695040888963407
        data.append(Float64(Int(state >> 48) - 32768))
    return data^


def _grid_keys(n: Int, mode: Int) -> List[Tuple[Float64, Float64]]:
    var outkeys = List[Tuple[Float64, Float64]](capacity=4096)
    var state = UInt64(20261222)
    for i in range(4096):
        state = state * 6364136223846793005 + 1442695040888963407
        var a = Int(state >> 32) % (16 * n + 1)
        var b = Int(UInt32(state)) % (16 * (n - 1) + 1)
        if mode == 1:
            a = i % (16 * n + 1)
            b = i // (16 * n + 1) % (16 * (n - 1) + 1)
        elif mode == 2:
            if i % 2 == 0:
                a = 16 * n if i % 4 == 0 else 0
            else:
                b = 16 * (n - 1) if i % 4 == 1 else 0
        outkeys.append((Float64(a) / 32 - 3, Float64(b) / 8 + 5))
    return outkeys^


def _grid(values: List[Float64], n: Int) raises -> BilinearGrid:
    return BilinearGrid(values, n, n + 1, dx=0.5, dy=2, x0=-3, y0=5)


def _grid_setup(n: Int) raises:
    var size = n * (n + 1)
    var a = _knots(size, 0)
    var b = _knots(size, 1)
    for variant in range(2):
        var values = _knots(size, variant)
        var grid = _grid(values, n)
        for i in range(size):
            var x = Float64(i % (n + 1)) / 2 - 3
            var y = Float64(i // (n + 1)) * 2 + 5
            assert_equal(grid.value(x, y), values[i])
    var builds = max(2, min(512, 65536 // size))
    for sample in range(-2, 7):
        var checksum = 0
        var start = perf_counter_ns()
        for i in range(builds):
            var data = Span(a) if i % 2 == 0 else Span(b)
            keep(data)
            var grid = BilinearGrid(data, n, n + 1, dx=0.5, dy=2, x0=-3, y0=5)
            keep(grid)
            checksum += Int(grid.value(-3, 5))
        var elapsed = perf_counter_ns() - start
        report("bilinear-build", n, "scalar", sample, builds, elapsed, checksum)


def _grid_lookup(n: Int, mode: Int, name: StringSpan) raises:
    var values = _knots(n * (n + 1), 0)
    var grid = _grid(values, n)
    var keys = _grid_keys(n, mode)
    for pair in keys:
        var (x, y) = pair
        var a = Int((x + 3) * 32)
        var b = Int((y - 5) * 8)
        var i = min(n - 1, a // 16)
        var j = min(n - 2, b // 16)
        var u = a - 16 * i
        var v = b - 16 * j
        var k = j * (n + 1) + i
        var model = (
            Int(values[k]) * (16 - u) * (16 - v)
            + Int(values[k + 1]) * u * (16 - v)
            + Int(values[k + n + 1]) * (16 - u) * v
            + Int(values[k + n + 2]) * u * v
        )
        assert_equal(grid.value(x, y), Float64(model) / 256)
    var queries = 4 * len(keys)
    for sample in range(-2, 7):
        var checksum = 0
        var start = perf_counter_ns()
        for i in range(queries):
            var (x, y) = black_box(keys[i % len(keys)])
            var outvalue = grid.value(x, y)
            keep(outvalue)
            checksum += Int(outvalue * 256)
        var elapsed = perf_counter_ns() - start
        report(name, n, "scalar", sample, queries, elapsed, checksum)


def main() raises:
    header()
    for n in [2, 9, 33, 129, 513]:
        _grid_setup(n)
        _grid_lookup(n, 0, "bilinear-random")
        _grid_lookup(n, 1, "bilinear-row")
        _grid_lookup(n, 2, "bilinear-boundary")
