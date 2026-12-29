"""Independent ordered sums and exact fixtures across intersecting supports."""

from std.math import isfinite, ldexp
from std.memory import bitcast
from std.sys import simd_width_of
from std.testing import TestSuite, assert_equal, assert_raises
from datastructures import (
    BigRational,
    MatrixError,
    SparseVector,
    SparseVectorEntry as Entry,
)


def _check(
    a: SparseVector, b: SparseVector, exact: Float64, ordered: Float64
) raises:
    assert_equal(bitcast[.uint64](a.dot(b)), bitcast[.uint64](exact))
    comptime for width in [1, 2, 4, 8, simd_width_of[Float64]()]:
        assert_equal(bitcast[.uint64](a.dot[width](b)), bitcast[.uint64](exact))
        assert_equal(
            bitcast[.uint64](a.dot[width, exact=False](b)),
            bitcast[.uint64](ordered),
        )


def test_blocks_offsets_and_tails() raises:
    for count in range(34):
        for offset in range(4):
            var left = List[Entry]()
            var right = List[Entry]()
            for i in range(offset):
                left.append(Entry(i, 1e300))
            right.append(Entry(4, 1e300))
            var expected = 0
            for i in range(count):
                var a = i % 7 + 1
                var b = 1 - 2 * (i % 2)
                left.append(Entry(5 + i * 2, Float64(a)))
                right.append(Entry(5 + i * 2, Float64(b)))
                expected += a * b
            left.append(Entry(Int.max - 1, 1e300))
            var x = SparseVector(Int.max, left)
            var y = SparseVector(Int.max, right)
            _check(x, y, Float64(expected), Float64(expected))
            _check(y, x, Float64(expected), Float64(expected))


def test_sparse_against_dense() raises:
    for n in [0, 1, 13, 63, 64, 65, 257]:
        for step in [1, 2, 3, 5, 19]:
            var a = List[Entry]()
            var b = List[Entry]()
            var dot = Float64(0)
            var norm = Float64(0)
            for i in range(n):
                var x = Float64(i % 11 - 5) / 8 if i % step == 0 else Float64(0)
                var y = Float64(i % 17 - 8) / 4 if i % 3 else Float64(0)
                a.append(Entry(i, x))
                b.append(Entry(i, y))
                dot += x * y
                norm += x * x
            var left = SparseVector(n, a)
            var right = SparseVector(n, b)
            _check(left, right, dot, dot)
            _check(left, left, norm, norm)
            _check(left, SparseVector(n), 0, 0)


def test_order_and_rounding() raises:
    var a = List[Entry]()
    var b = List[Entry]()
    for i in range(33):
        a.append(Entry(i, 1))
        b.append(Entry(i, 1))
    a[0].value = 1e30
    a[31].value = -1e30
    _check(SparseVector(33, a), SparseVector(33, b), 31, 1)
    var tiny = bitcast[.float64](UInt64(1))
    var eps = ldexp(Float64(1), -52)
    var c: List[Entry] = [Entry(0, tiny), Entry(1, tiny)]
    var d: List[Entry] = [Entry(0, 0.5), Entry(1, 0.5)]
    _check(SparseVector(2, c), SparseVector(2, d), tiny, 0)
    d[0].value = -0.25
    d[1].value = -0.25
    _check(SparseVector(2, c), SparseVector(2, d), -0.0, 0)
    c[0].value = -1
    d[0].value = 1
    c[1].value = 1 + eps
    d[1].value = 1 - eps
    _check(SparseVector(2, c), SparseVector(2, d), -eps * eps, 0)


def _finite(mut state: UInt64) -> Float64:
    state = state * 6364136223846793005 + 1442695040888963407
    var raw = state
    if (raw >> 52) & 2047 == 2047:
        raw ^= UInt64(1) << 52
    return bitcast[.float64](raw)


def test_rational_product_model() raises:
    var state = UInt64(20261230)
    for count in range(1, 18):
        for _ in range(7):
            var a = List[Entry]()
            var b = List[Entry]()
            var model = BigRational()
            var ordered = Float64(0)
            for i in range(count):
                var x = _finite(state)
                var y = _finite(state)
                a.append(Entry(i, x))
                b.append(Entry(i, y))
                model = model + BigRational.from_float64(
                    x
                ) * BigRational.from_float64(y)
                ordered += x * y
            var left = SparseVector(count, a)
            var right = SparseVector(count, b)
            var expected = model.to_float64()
            if isfinite(expected):
                assert_equal(
                    bitcast[.uint64](left.dot[8](right)),
                    bitcast[.uint64](expected),
                )
            else:
                with assert_raises(error=MatrixError.arithmetic_failure()):
                    _ = left.dot[8](right)
            if isfinite(ordered):
                assert_equal(
                    bitcast[.uint64](left.dot[4, exact=False](right)),
                    bitcast[.uint64](ordered),
                )
            else:
                with assert_raises(error=MatrixError.arithmetic_failure()):
                    _ = left.dot[4, exact=False](right)


def test_checked_products() raises:
    var a: List[Entry] = [Entry(0, 1e308), Entry(1, -1e308)]
    var b: List[Entry] = [Entry(0, 2), Entry(1, 2)]
    var x = SparseVector(2, a)
    var y = SparseVector(2, b)
    assert_equal(x.dot(y), Float64(0))
    with assert_raises(error=MatrixError.arithmetic_failure()):
        _ = x.dot[2, exact=False](y)
    with assert_raises(error=MatrixError.arithmetic_failure()):
        _ = x.dot(x)
    with assert_raises(error=MatrixError.incompatible_shapes()):
        _ = x.dot(SparseVector(0))
    var items = List[Entry]()
    var units = List[Entry]()
    for i in range(9):
        items.append(Entry(i, 1e308 if i < 4 else -1e308))
        units.append(Entry(i, 1))
    var p = SparseVector(9, items)
    var q = SparseVector(9, units)
    assert_equal(p.dot[8](q), Float64(-1e308))
    with assert_raises(error=MatrixError.arithmetic_failure()):
        _ = p.dot[8, exact=False](q)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
