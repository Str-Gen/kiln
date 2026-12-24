"""Strided references, checked composition and native SIMD packing."""

from std.collections import ImmSpan, MutSpan
from std.testing import TestSuite, assert_equal, assert_raises, assert_true
from datastructures import StridedView, ViewError, pack_strided


def test_positions_and_packing() raises:
    var cells: List[Int] = [-111]
    for n in range(66):
        for start in range(n + 1):
            for step in [1, 2, 3, 4, 7, 16, 97]:
                var a = StridedView[Int, _](
                    ImmSpan(cells)[1:], step, start=start
                )
                var expected = List[Int]()
                for p in range(start, n, step):
                    assert_equal(a.offset(len(expected)), p)
                    assert_equal(a[len(expected)], cells[1 + p])
                    expected.append(cells[1 + p])
                assert_equal(len(a), len(expected))
                assert_equal(a.step(), step)
                var actual = List[Int]()
                for v in a:
                    actual.append(v)
                assert_equal(actual, expected)
                comptime for w in [1, 2, 4, 8, 16]:
                    assert_equal(pack_strided[w](a), expected)
        cells.append(113 * n - 307)


def test_lanes_and_unaligned_tails() raises:
    comptime for dtype in [
        DType.uint8,
        DType.int16,
        DType.float32,
        DType.float64,
    ]:
        comptime T = Scalar[dtype]
        var x = List[T]()
        for j in range(319):
            x.append(T((3 * j + 1) % 97))
        for step in [1, 2, 3, 4, 5, 9, 10, 11]:
            var a = StridedView[T, _](ImmSpan(x)[1:318], step)
            comptime for w in [1, 2, 4, 8, 16]:
                var y = pack_strided[w](a)
                assert_equal(len(y), len(a))
                for i in range(len(a)):
                    assert_equal(y[i], x[1 + i * step])


def test_nested_mutation() raises:
    var data = List[Int]()
    for i in range(102):
        data.append(i)
    var a = StridedView[Int, _](MutSpan(data), 3, start=1)
    var b = a.every(2, start=1)
    var c = b.every(3)
    assert_equal(c.step(), 18)
    var d = c.copy()
    for i in range(len(c)):
        assert_equal(c.offset(i), 4 + 18 * i)
        c[i] += 400
        assert_equal(b[3 * i], 404 + 18 * i)
        assert_equal(d[i], c[i])
    assert_equal(len(b.every(5, start=len(b))), 0)
    for i in range(len(data)):
        assert_equal(data[i], i + (400 if i % 18 == 4 else 0))


@fieldwise_init
struct Ticket(Movable):
    var id: Int


def test_payloads_and_iteration_bounds() raises:
    var data = List[Ticket]()
    for i in range(13):
        data.append(Ticket(i))
    var a = StridedView[Ticket, _](MutSpan(data), 3, start=2)
    a[1].id = 100
    var i = 0
    for v in a:
        assert_equal(v.id, 100 if i == 1 else 2 + i * 3)
        i += 1
    assert_equal(i, 4)
    assert_equal(data[5].id, 100)
    var text: List[String] = ["zero", "one", "two", "three", "four"]
    var b = StridedView[String, _](ImmSpan(text), 2)
    var it = b.__iter__()
    for j in range(3):
        var (lower, upper) = it.bounds()
        assert_equal(lower, 3 - j)
        assert_equal(upper.value(), lower)
        assert_equal(next(it), text[j * 2])
    for _ in range(2):
        with assert_raises():
            _ = next(it)
        assert_equal(it.bounds()[0], 0)


def test_limits() raises:
    var cells: List[Int] = [7, 8, 9]
    var a = StridedView[Int, _](ImmSpan(cells), Int.max, start=1)
    assert_equal(len(a), 1)
    assert_equal(pack_strided[16](a), [8])
    assert_equal(a.every(1)[0], 8)
    var b = StridedView[Int, _](ImmSpan(cells), Int.max, start=3)
    assert_equal(len(b), 0)
    var overflow = False
    try:
        _ = a.every(2)
    except err:
        assert_equal(err, ViewError.step_overflow)
        overflow = True
    assert_true(overflow)
    for step in [Int.min, -1, 0]:
        with assert_raises():
            _ = StridedView[Int, _](ImmSpan(cells), step)
        with assert_raises():
            _ = a.every(step)
    for i in [Int.min, -1, 4, Int.max]:
        with assert_raises():
            _ = StridedView[Int, _](ImmSpan(cells), 1, start=i)
        with assert_raises():
            _ = a.every(1, start=i)
    for i in [-1, 1, Int.max]:
        with assert_raises():
            _ = a[i]
    with assert_raises():
        _ = b[0]


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
