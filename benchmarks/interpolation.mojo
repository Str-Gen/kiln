"""Separate construction and lookup costs on checked scalar interpolants."""

from std.benchmark import keep, black_box
from std.testing import assert_equal, assert_true
from std.memory import bitcast
from std.time import perf_counter_ns
from datastructures import (
    BarycentricRational,
    UniformCubicSpline,
    BilinearGrid,
    CubicHermite,
)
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


def _spline_data(n: Int, variant: Int) -> List[Float64]:
    var y = _knots(n, variant)
    for i in range(n):
        y[i] /= 32768
    return y^


def _spline_keys(n: Int, ordered: Bool) -> List[Tuple[Float64, Int]]:
    var state = UInt64(20261222)
    var keys = List[Tuple[Float64, Int]](capacity=4096)
    for i in range(4096):
        state = state * 6364136223846793005 + 1442695040888963407
        var point = Int(state >> 32) % (64 * (n - 1) + 1)
        if ordered:
            point = i * 64 * (n - 1) // 4095
        keys.append((Float64(point) / 128 - 1, min(n - 2, point // 64)))
    return keys^


def _spline(data: List[Float64]) raises -> UniformCubicSpline:
    return UniformCubicSpline(data, 0.5, -1, Float64(0.25), Float64(-0.75))


def _spline_setup(n: Int) raises:
    var y = _spline_data(n, 0)
    var alternate = _spline_data(n, 1)
    for variant in [0, 1]:
        var v = _spline_data(n, variant)
        var f = _spline(v)
        var m = List[Float64]()
        for k in range(n):
            var x = Float64(k) / 2 - 1
            assert_equal(f.value(x), v[k])
            m.append(f.derivative(x))
        assert_equal(m[0], 0.25)
        assert_equal(m[n - 1], -0.75)
        for k in range(1, n - 1):
            var residual = (
                m[k - 1] + 4 * m[k] + m[k + 1] - 6 * (v[k + 1] - v[k - 1])
            )
            assert_true(abs(residual) < 1e-13)
    var builds = max(2, min(512, 32768 // n))
    for sample in range(-2, 7):
        var checksum = 0
        var start = perf_counter_ns()
        for i in range(builds):
            var data = Span(y) if i % 2 == 0 else Span(alternate)
            keep(data)
            var f = UniformCubicSpline(
                data, 0.5, -1, Float64(0.25), Float64(-0.75)
            )
            keep(f)
            checksum += Int((f.value(-1) + 16) * 65536 + 0.5)
        var elapsed = perf_counter_ns() - start
        report("spline-build", n, "scalar", sample, builds, elapsed, checksum)


def _spline_lookup[
    prime: Bool
](n: Int, ordered: Bool, label: StringSpan) raises:
    var data = _spline_data(n, 0)
    var f = _spline(data)
    var keys = _spline_keys(n, ordered)
    for pair in keys:
        var (q, k) = pair
        var start = Float64(k) / 2 - 1
        var left = f.derivative(start)
        var right = f.derivative(start + 0.5)
        var t = q - start
        var secant = 2 * (data[k + 1] - data[k])
        var c = 2 * (3 * secant - 2 * left - right)
        var d = 4 * (left + right - 2 * secant)
        assert_true(
            abs(f.value(q) - (data[k] + t * (left + t * (c + t * d)))) < 1e-13
        )
        assert_true(
            abs(f.derivative(q) - (left + t * (2 * c + 3 * t * d))) < 1e-13
        )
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
            checksum += Int((result + 16) * 65536 + 0.5)
        var elapsed = perf_counter_ns() - start
        report(label, n, "scalar", sample, queries, elapsed, checksum)


def _rational_keys(x: List[Float64]) -> List[Float64]:
    var keys = List[Float64](capacity=256)
    var state = UInt64(20261222)
    for i in range(256):
        state = state * 6364136223846793005 + 1442695040888963407
        var k = Int(state >> 32) % (len(x) - 1)
        if i % 4 == 0:
            keys.append(bitcast[.float64](bitcast[.uint64](x[k]) + 1))
        elif i % 4 == 1:
            keys.append(x[k])
        else:
            keys.append(
                x[k]
                + Float64(1 + Int(UInt32(state)) % 63) * (x[k + 1] - x[k]) / 64
            )
    return keys^


def _rational(n: Int, d: Int, suffix: StringSpan) raises:
    var x = _hermite_knots(n)
    var y = _spline_data(n, 0)
    var other = _spline_data(n, 1)
    var keys = _rational_keys(x)
    for variant in [0, 1]:
        var v = _spline_data(n, variant)
        var r = BarycentricRational(x, v, d)
        for i in range(n):
            assert_equal(r.value(x[i]), v[i])
        for q in keys:
            var a = r.value(q)
            var b = r._query[True](q)
            assert_true(abs(a - b) <= 1e-11 * max(Float64(1), abs(b)))
    var builds = max(2, min(256, 16384 // (n * (d + 1))))
    for sample in range(-2, 7):
        var checksum = 0
        var start = perf_counter_ns()
        for i in range(builds):
            var data = Span(y) if i % 2 == 0 else Span(other)
            keep(data)
            var r = BarycentricRational(x, data, d)
            keep(r)
            checksum += Int((r.value(x[0]) + 16) * 65536 + 0.5)
        var elapsed = perf_counter_ns() - start
        report(
            String("rational-build-") + suffix,
            n,
            "scalar",
            sample,
            builds,
            elapsed,
            checksum,
        )
    var f = BarycentricRational(x, y, d)
    var queries = 256 * max(1, 256 // n)
    comptime for scaled in [False, True]:
        for sample in range(-2, 7):
            var checksum = 0
            var start = perf_counter_ns()
            for i in range(queries):
                var q = black_box(keys[i % 256])
                var value: Float64
                comptime if scaled:
                    value = f._query[True](q)
                else:
                    value = f.value(q)
                keep(value)
                checksum += Int((value + 16) * 65536 + 0.5)
            var elapsed = perf_counter_ns() - start
            report(
                String("rational-query-") + suffix,
                n,
                "scaled" if scaled else "scalar",
                sample,
                queries,
                elapsed,
                checksum,
            )


def _batch_queries(xs: List[Float64], mode: Int, variant: Int) -> List[Float64]:
    var n = len(xs)
    var count = [1, 17, 4096, 4096][mode]
    var qs = List[Float64](capacity=count)
    for i in range(count):
        var pos = 64 * (n - 1) - variant
        if mode == 1 or mode == 2:
            pos = min(64 * (n - 1), 64 * (n - 1) * i // (count - 1) + variant)
        elif mode == 3:
            pos = 64 * min(n - 1, (n - 1) * (i // 64) // 63 + variant)
        var k = min(n - 2, pos // 64)
        qs.append(xs[k] + Float64(pos - 64 * k) * (xs[k + 1] - xs[k]) / 64)
    return qs^


def _binary_batch(f: CubicHermite, qs: List[Float64]) raises -> List[Float64]:
    var result = List[Float64](capacity=len(qs))
    for i in range(len(qs)):
        if i and qs[i] < qs[i - 1]:
            raise "decreasing query"
        result.append(f.value(qs[i]))
    return result^


def _batch[
    method: Int
](n: Int, mode: Int, label: StringSpan, name: StringSpan) raises:
    var xs = _hermite_knots(n)
    var y = _knots(n, 0)
    var slopes = _knots(n, 1)
    var f = CubicHermite(xs, y, slopes)
    var inputs = List[List[Float64]]()
    for v in range(2):
        var qs = _batch_queries(xs, mode, v)
        var expected = _binary_batch(f, qs)
        assert_equal(f.values_sorted(qs), expected)
        assert_equal(f._sorted[False, False](qs), expected)
        inputs.append(qs^)
    var count = max(2, min(256, min(8192 // len(inputs[0]), 65536 // n)))
    for sample in range(-2, 7):
        var check = 0
        var start = perf_counter_ns()
        for i in range(count):
            ref q = inputs[i % 2]
            keep(q)
            var values: List[Float64]
            comptime if method == 0:
                values = f.values_sorted(q)
            elif method == 1:
                values = f._sorted[False, False](q)
            elif method == 2:
                values = _binary_batch(f, q)
            else:
                var curve = CubicHermite(xs, y, slopes)
                values = curve.values_sorted(q)
            keep(values)
            check += Int(1048576 * values[len(values) // 2]) + Int(
                1048576 * values[len(values) - 1]
            )
        report(label, n, name, sample, count, perf_counter_ns() - start, check)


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
    for n in [3, 17, 257, 4097, 65537]:
        _spline_setup(n)
        _spline_lookup[False](n, False, "spline-value")
        _spline_lookup[True](n, False, "spline-derivative")
        _spline_lookup[False](n, True, "spline-ordered")
    for n in [8, 31, 256, 4097]:
        _rational(n, 0, "d0")
        _rational(n, 3, "d3")
        _rational(n, 7, "d7")
    for n in [2, 17, 257, 4097, 65537]:
        for mode in range(4):
            var label = [
                "batch-single",
                "batch-sparse",
                "batch-spread",
                "batch-knots",
            ][mode]
            _batch[0](n, mode, label, "scalar")
            _batch[1](n, mode, label, "linear")
            _batch[2](n, mode, label, "binary")
            _batch[3](n, mode, label, "rebuild")
