"""Separate construction and lookup costs on checked scalar interpolants."""

from std.benchmark import keep, black_box
from std.testing import assert_equal, assert_true
from std.time import perf_counter_ns
from datastructures import BilinearGrid, CubicHermite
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


def _hermite_knots(n: Int) -> List[Float64]:
    var x = List[Float64](capacity=n)
    var a = Float64(1)
    for i in range(n):
        x.append(a)
        a += Float64(1 << (i % 3)) * 0.5
    return x^


def _hermite_keys(x: List[Float64], ordered: Bool) -> List[Tuple[Float64, Int]]:
    var keys = List[Tuple[Float64, Int]](capacity=4096)
    var state = UInt64(20261222)
    for i in range(4096):
        state = state * 6364136223846793005 + 1442695040888963407
        var k = Int(state >> 32) % (len(x) - 1)
        var j = Int(UInt32(state)) % 65
        if ordered:
            var pos = i * 64 * (len(x) - 1) // 4096
            k = pos // 64
            j = pos % 64
        keys.append((x[k] + Float64(j) * (x[k + 1] - x[k]) / 64, k))
    return keys^


def _curve_setup(n: Int) raises:
    var x = _hermite_knots(n)
    var y = _knots(n, 0)
    var slopes = _knots(n, 1)
    var alternate = _knots(n, 2)
    for variant in [0, 2]:
        var v = _knots(n, variant)
        var curve = CubicHermite(x, v, slopes)
        for k in range(n):
            assert_equal(curve.value(x[k]), v[k])
            assert_equal(curve.derivative(x[k]), slopes[k])
    var builds = max(2, min(512, 32768 // n))
    for sample in range(-2, 7):
        var checksum = 0
        var start = perf_counter_ns()
        for i in range(builds):
            var data = Span(y) if i % 2 == 0 else Span(alternate)
            keep(data)
            var f = CubicHermite(x, data, slopes)
            keep(f)
            checksum += Int(f.value(x[0]))
        var elapsed = perf_counter_ns() - start
        report("hermite-build", n, "scalar", sample, builds, elapsed, checksum)


def _curve_lookup[prime: Bool](n: Int, ordered: Bool, label: StringSpan) raises:
    var x = _hermite_knots(n)
    var y = _knots(n, 0)
    var slopes = _knots(n, 1)
    var f = CubicHermite(x, y, slopes)
    var keys = _hermite_keys(x, ordered)
    for pair in keys:
        var (q, k) = pair
        var t = q - x[k]
        var h = x[k + 1] - x[k]
        var s = (y[k + 1] - y[k]) / h
        var c = (3 * s - 2 * slopes[k] - slopes[k + 1]) / h
        var d = (slopes[k] + slopes[k + 1] - 2 * s) / (h * h)
        assert_equal(f.value(q), y[k] + t * (slopes[k] + t * (c + t * d)))
        assert_equal(f.derivative(q), slopes[k] + t * (2 * c + 3 * t * d))
    var queries = 4 * len(keys)
    for sample in range(-2, 7):
        var checksum = 0
        var start = perf_counter_ns()
        for i in range(queries):
            var q = black_box(keys[i % len(keys)][0])
            var result: Float64
            comptime if prime:
                result = f.derivative(q)
            else:
                result = f.value(q)
            keep(result)
            checksum += Int(result * 1048576)
        var elapsed = perf_counter_ns() - start
        report(label, n, "scalar", sample, queries, elapsed, checksum)


def main() raises:
    header()
    for n in [2, 9, 33, 129, 513]:
        _grid_setup(n)
        _grid_lookup(n, 0, "bilinear-random")
        _grid_lookup(n, 1, "bilinear-row")
        _grid_lookup(n, 2, "bilinear-boundary")
    for n in [2, 17, 257, 4097, 65537]:
        _curve_setup(n)
        _curve_lookup[False](n, False, "hermite-value")
        _curve_lookup[True](n, False, "hermite-derivative")
        _curve_lookup[False](n, True, "hermite-ordered")
