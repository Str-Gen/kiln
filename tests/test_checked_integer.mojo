"""Exhaustive byte arithmetic, signed division and first-error selection."""

from std.testing import TestSuite, assert_equal, assert_true, assert_raises
from datastructures import (
    CheckedOp,
    CheckedLanes,
    checked_integer,
    checked_lanes,
    checked_integers,
    IntegerArithmeticError,
)


def _small[op: CheckedOp](a: Int, b: Int) -> Int:
    comptime if op == CheckedOp.add:
        return a + b
    elif op == CheckedOp.subtract:
        return a - b
    elif op == CheckedOp.multiply:
        return a * b
    elif op == CheckedOp.floor_divide:
        return a // b
    elif op == CheckedOp.modulo:
        return a % b
    else:
        var q = abs(a) // abs(b)
        if (a < 0) != (b < 0):
            q = -q
        comptime if op == CheckedOp.trunc_divide:
            return q
        else:
            return a - q * b


def _exhaust[dtype: DType, op: CheckedOp]() raises:
    comptime T = Scalar[dtype]
    comptime V = SIMD[dtype, 16]
    comptime division = op != CheckedOp.add and op != CheckedOp.subtract and op != CheckedOp.multiply
    for i in range(256):
        var a = V(T(i))
        for j in range(0, 256, 16):
            var b = V(0)
            var mask = SIMD[.bool, 16](fill=False)
            for k in range(16):
                b[k] = T(j + k)
                mask[k] = (i + j + k) % 3 != 0
            var all = checked_lanes[op](a, b)
            var active = checked_lanes[op](a, b, mask)
            for k in range(16):
                var x = Int(a[k])
                var y = Int(b[k])
                var zero = division and y == 0
                var z = x if zero else _small[op](x, y)
                var overflow = z < Int(T.min) or z > Int(T.max)
                var expected = T(x if overflow else z)
                assert_equal(Bool(all.overflow[k]), overflow)
                assert_equal(Bool(all.division_by_zero[k]), zero)
                assert_equal(all.values[k], expected)
                assert_equal(
                    Bool(active.overflow[k]), overflow and Bool(mask[k])
                )
                assert_equal(
                    Bool(active.division_by_zero[k]), zero and Bool(mask[k])
                )
                assert_equal(active.values[k], expected if mask[k] else a[k])
                if not zero and not overflow:
                    assert_equal(checked_integer[op](a[k], b[k]), expected)


def test_all_byte_arithmetic_and_lane_masks() raises:
    comptime for op in [
        CheckedOp.add,
        CheckedOp.subtract,
        CheckedOp.multiply,
        CheckedOp.trunc_divide,
        CheckedOp.trunc_remainder,
        CheckedOp.floor_divide,
        CheckedOp.modulo,
    ]:
        _exhaust[.int8, op]()
        _exhaust[.uint8, op]()


def _edges[dtype: DType]() raises:
    comptime T = Scalar[dtype]
    assert_equal(checked_integer[CheckedOp.add](T.max, T(0)), T.max)
    assert_equal(checked_integer[CheckedOp.multiply](T.min, T(1)), T.min)
    assert_equal(checked_integer[CheckedOp.multiply](T.max, T(0)), T(0))
    with assert_raises(error=IntegerArithmeticError.overflow(0)):
        _ = checked_integer[CheckedOp.add](T.max, T(1))
    with assert_raises(error=IntegerArithmeticError.overflow(0)):
        _ = checked_integer[CheckedOp.subtract](T.min, T(1))
    with assert_raises(error=IntegerArithmeticError.overflow(0)):
        _ = checked_integer[CheckedOp.multiply](T.max, T.max)
    with assert_raises(error=IntegerArithmeticError.division_by_zero(0)):
        _ = checked_integer[CheckedOp.trunc_divide](T.max, T(0))
    with assert_raises(error=IntegerArithmeticError.division_by_zero(0)):
        _ = checked_integer[CheckedOp.modulo](T(0), T(0))
    comptime if dtype.is_signed():
        with assert_raises(error=IntegerArithmeticError.overflow(0)):
            _ = checked_integer[CheckedOp.trunc_divide](T.min, T(-1))
        with assert_raises(error=IntegerArithmeticError.overflow(0)):
            _ = checked_integer[CheckedOp.floor_divide](T.min, T(-1))
        with assert_raises(error=IntegerArithmeticError.overflow(0)):
            _ = checked_integer[CheckedOp.multiply](T.min, T(-1))
        assert_equal(
            checked_integer[CheckedOp.trunc_remainder](T.min, T(-1)), T(0)
        )
        assert_equal(checked_integer[CheckedOp.modulo](T.min, T(-1)), T(0))
        assert_equal(
            checked_integer[CheckedOp.trunc_remainder](T.min, T.min), T(0)
        )
        assert_equal(
            checked_integer[CheckedOp.trunc_divide](T.min, T.min), T(1)
        )
        for n in [T.min, T(-97), T(-4), T(0), T(7), T.max]:
            for d in [T.min, T(-7), T(-2), T(1), T(3), T.max]:
                assert_equal(
                    checked_integer[CheckedOp.floor_divide](n, d), n // d
                )
                assert_equal(checked_integer[CheckedOp.modulo](n, d), n % d)
                assert_equal(
                    checked_integer[CheckedOp.trunc_divide](n, d), n / d
                )
    else:
        assert_equal(
            checked_integer[CheckedOp.trunc_divide](T.max, T(3)), T.max // T(3)
        )
        assert_equal(
            checked_integer[CheckedOp.trunc_remainder](T.max, T(3)),
            T.max % T(3),
        )


def test_every_integer_width_and_stdlib_division() raises:
    comptime for dtype in [
        DType.int8,
        DType.uint8,
        DType.int16,
        DType.uint16,
        DType.int32,
        DType.uint32,
        DType.int64,
        DType.uint64,
    ]:
        _edges[dtype]()


def test_each_first_failure_and_error_priority() raises:
    for first in range(35):
        var left = List[Int64](length=39, fill=16)
        var right = List[Int64](length=39, fill=2)
        var live = List[Bool](length=39, fill=True)
        left[first + 1] = Int64.min
        right[first + 1] = -1
        right[first + 2] = 0
        comptime for w in [1, 2, 4, 8, 16]:
            with assert_raises(error=IntegerArithmeticError.overflow(first)):
                _ = checked_integers[CheckedOp.trunc_divide, w](
                    left[1:], right[1:]
                )
            live[first + 1] = False
            with assert_raises(
                error=IntegerArithmeticError.division_by_zero(first + 1)
            ):
                _ = checked_integers[CheckedOp.trunc_divide, w](
                    left[1:], right[1:], live[1:]
                )
            live[first + 2] = False
            var a = checked_integers[CheckedOp.trunc_divide, w](
                left[1:], right[1:], live[1:]
            )
            assert_equal(len(a), 38)
            assert_equal(a[first], Int64.min)
            assert_equal(a[first + 1], Int64(16))
            assert_equal(a[first + 2], Int64(8))
            live[first + 1] = True
            live[first + 2] = True
        assert_equal(left[first + 1], Int64.min)
        assert_equal(right[first + 2], Int64(0))


def test_batch_tails_offsets_and_length_checks() raises:
    var a = List[UInt16]()
    var b = List[UInt16]()
    var live = List[Bool]()
    for i in range(105):
        a.append(UInt16(i))
        b.append(UInt16(100 - i % 80))
        live.append(i % 5 != 1)
    for n in [0, 1, 2, 3, 7, 8, 9, 15, 16, 17, 31, 32, 33, 99]:
        var x = a[1 : n + 1]
        var y = b[2 : n + 2]
        var mask = live[3 : n + 3]
        comptime for w in [1, 2, 4, 8, 16]:
            var prod = checked_integers[CheckedOp.multiply, w](x, y, mask)
            var sum = checked_integers[CheckedOp.add, w](x, y)
            assert_equal(len(prod), n)
            for i in range(n):
                assert_equal(sum[i], x[i] + y[i])
                assert_equal(prod[i], x[i] * y[i] if mask[i] else x[i])
    with assert_raises(error=IntegerArithmeticError.length_mismatch()):
        _ = checked_integers[CheckedOp.subtract, 4](a, b[:1])
    with assert_raises(error=IntegerArithmeticError.length_mismatch()):
        _ = checked_integers[CheckedOp.subtract, 4](a, b, live[:0])


def test_scalar_and_grouped_checked_cast_reference() raises:
    var x = SIMD[.int16, 4](1, 2, 3, 4)
    var y = SIMD[.int16, 4](30000, 200, 30, -100)
    var exact = x.cast[.int32]() * y.cast[.int32]()
    var q = checked_lanes[CheckedOp.multiply](x, y)
    assert_equal(q.values, exact.try_cast[.int16]())
    y[3] = Int16.max
    with assert_raises():
        _ = (x.cast[.int32]() * y.cast[.int32]()).try_cast[.int16]()
    var bad = checked_lanes[CheckedOp.multiply](x, y)
    assert_true(bad.overflow[3])
    assert_equal(bad.values[3], x[3])


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
