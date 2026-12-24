"""Independent numeric ordering, exact tie bits and record movement."""
from std.math import isnan
from std.memory import bitcast
from std.testing import TestSuite, assert_equal
from datastructures import float_sort


def _check[dtype: DType, bits: DType](data: List[Scalar[bits]]) raises:
    var raw = List[Scalar[dtype]]()
    for x in data:
        raw.append(bitcast[dtype](x))
    var want = raw.copy()

    def before(a: Scalar[dtype], b: Scalar[dtype]) -> Bool:
        if isnan(a):
            return False
        return isnan(b) or a < b

    sort[stable=True](want, before)
    comptime for w in [1, 2, 4, 8, 16]:
        var a = List[Scalar[dtype]](length=3, fill=55)
        a.extend(raw.copy())
        a.append(-55)
        float_sort[width=w](Span(a)[3 : 3 + len(raw)])
        assert_equal(a[2], Scalar[dtype](55))
        assert_equal(a[len(a) - 1], Scalar[dtype](-55))
        for i in range(len(data)):
            assert_equal(bitcast[bits](a[i + 3]), bitcast[bits](want[i]))


def test_sign_zero_subnormals_infinities_and_nan_bits() raises:
    var a: List[UInt32] = [
        0x7FC00001,
        0x80000000,
        0xFF800001,
        0xBF800000,
        0x7F800000,
        0xFFFFFFFF,
        0,
        0xFF800000,
        1,
        0x80000001,
        0x7F7FFFFF,
        0xFF7FFFFF,
        0x7F800001,
        0x80000000,
        0,
        0x7FFFFFFF,
        0x3F800000,
    ]
    var b: List[UInt64] = [
        0x7FF8000000000001,
        0x8000000000000000,
        0xFFF0000000000001,
        0xBFF0000000000000,
        0x7FF0000000000000,
        0xFFFFFFFFFFFFFFFF,
        0,
        0xFFF0000000000000,
        1,
        0x8000000000000001,
        0x7FEFFFFFFFFFFFFF,
        0xFFEFFFFFFFFFFFFF,
        0x7FF0000000000001,
        0x8000000000000000,
        0,
        0x7FFFFFFFFFFFFFFF,
        0x3FF0000000000000,
    ]
    for _ in range(4):
        _check[.float32, .uint32](a)
        _check[.float64, .uint64](b)
        a.extend(a.copy())
        b.extend(b.copy())


def test_random_bits_and_tails() raises:
    var state = UInt64(0x9E3779B97F4A7C15)
    for n in [
        0,
        1,
        2,
        3,
        7,
        8,
        9,
        15,
        16,
        17,
        31,
        32,
        33,
        63,
        64,
        65,
        257,
        4099,
    ]:
        var a = List[UInt32]()
        var b = List[UInt64]()
        for _ in range(n):
            state ^= state << 13
            state ^= state >> 7
            state ^= state << 17
            a.append(UInt32(state))
            b.append(state)
        _check[.float32, .uint32](a)
        _check[.float64, .uint64](b)


def test_already_ordered_reverse_and_duplicates() raises:
    comptime for dtype in [DType.float32, DType.float64]:
        for step in [0, 1, -1, 257]:
            var a = List[Scalar[dtype]]()
            for i in range(1031):
                a.append(Scalar[dtype](step * (i // 3 - 157)) / 16)
            var want = a.copy()
            sort(want)
            float_sort(Span(a))
            assert_equal(a, want)


@fieldwise_init
struct _Reading(Movable):
    var score: Float64
    var ordinal: Int
    var name: String


def test_projection_order_and_stability() raises:
    for n in [0, 1, 2, 17, 32, 33, 257]:
        var seen = List[Int]()
        var rows = List[_Reading]()
        var scores = List[Float64]()
        var want = List[Int]()
        for i in range(n):
            var x = Float64((17 * i) % 9 - 4)
            if i % 7 == 0:
                x = bitcast[.float64](UInt64(0x7FF8000000000001) + UInt64(i))
            scores.append(x)
            rows.append(_Reading(x, i, String(i)))
            want.append(i)

        def project(r: _Reading) {mut seen} -> Float64:
            seen.append(r.ordinal)
            return r.score

        def before(i: Int, j: Int) {scores} -> Bool:
            return not isnan(scores[i]) and (
                isnan(scores[j]) or scores[i] < scores[j]
            )

        sort[stable=True](want, before)
        float_sort[width=4](Span(rows), project)
        assert_equal(len(seen), n if n > 1 else 0)
        for i in range(len(seen)):
            assert_equal(seen[i], i)
        for i in range(n):
            assert_equal(rows[i].ordinal, want[i])
            assert_equal(rows[i].name, String(want[i]))
            assert_equal(
                bitcast[.uint64](rows[i].score),
                bitcast[.uint64](scores[want[i]]),
            )


def test_single_varying_digit_and_last_inversion() raises:
    for shift in range(0, 56, 8):
        var bits = List[UInt64]()
        for i in range(65):
            bits.append(
                UInt64(0x3FF0000000000000)
                ^ (UInt64((59 * i) % 13) << UInt64(shift))
            )
        _check[.float64, .uint64](bits)
    var a = List[UInt32](length=98, fill=0x3F800000)
    a[97] = 0x3F7FFFFF
    _check[.float32, .uint32](a)
    a[97] = 0x3F800000
    a[16] = 0x3F800001
    _check[.float32, .uint32](a)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
