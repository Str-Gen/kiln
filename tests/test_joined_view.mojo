from std.collections import ImmSpan, MutSpan
from std.iter import chain
from std.testing import TestSuite, assert_equal, assert_raises
from datastructures import (
    JoinedView,
    sliced_view,
    ViewError,
    inclusive_scan,
    IntSum,
)


def test_chain_and_seam_at_every_position() raises:
    var a = List[Int]()
    var b = List[Int]()
    for i in range(24):
        a.append(i * 17 - 38)
        b.append(-9 * i)
    for n in range(20):
        for m in range(20):
            var x = ImmSpan(a)[1 : n + 1]
            var y = ImmSpan(b)[2 : m + 2]
            var v = JoinedView(x, y)
            assert_equal(len(v), n + m)
            var it = iter(v)
            var k = 0
            for z in chain(x, y):
                assert_equal(v[k], z)
                assert_equal(it.bounds()[0], n + m - k)
                assert_equal(next(it), z)
                k += 1
            assert_equal(k, n + m)
            for _ in range(2):
                with assert_raises():
                    _ = next(it)
                assert_equal(it.bounds()[1].value(), 0)
            for i in [-1, n + m, Int.max]:
                with assert_raises(error=ViewError.index_out_of_bounds):
                    _ = v[i]


def test_writes_aliases_and_mixed_mutability() raises:
    var a: List[Int] = [1, 2, 4, 8]
    var b: List[Int] = [3, 7]
    var view = JoinedView(MutSpan(a)[1:], MutSpan(b))
    var alias = view.copy()
    alias[2] = 9
    view[3] = 11
    assert_equal(view[2], 9)
    assert_equal(alias[3], 11)
    assert_equal(a[3], 9)
    assert_equal(b[0], 11)
    var mixed = JoinedView(ImmSpan(a), MutSpan(b))
    var cursor = iter(mixed)
    var expected: List[Int] = [1, 3, 7, 16, 27, 34]
    assert_equal(inclusive_scan[IntSum](cursor), expected)


@fieldwise_init
struct _Entry(Movable):
    var n: Int


def test_move_only_repeated_span() raises:
    var a = List[_Entry]()
    a.append(_Entry(7))
    var x = MutSpan(a)
    var both = JoinedView(x, x)
    for ref v in both:
        v.n += 1
    assert_equal(both[0].n, 9)
    assert_equal(both[1].n, 9)


def test_slicing_across_a_seam() raises:
    var a: List[Int] = [2, 3, 4]
    var b: List[Int] = [5, 6, 7, 8]
    var full = JoinedView(MutSpan(a), MutSpan(b))
    for lo in range(8):
        for hi in range(lo, 8):
            var part = sliced_view(full, lo, hi)
            assert_equal(len(part), hi - lo)
            var left, right = part.segments()
            assert_equal(len(left), min(hi, 3) - min(lo, 3))
            assert_equal(len(right), max(0, hi - 3) - max(0, lo - 3))
            for j in range(len(left)):
                assert_equal(left[j], part[j])
            for j in range(len(right)):
                assert_equal(right[j], part[len(left) + j])
            for i in range(len(part)):
                assert_equal(part[i], 2 + lo + i)
    var cross = sliced_view(full, 1, 6)
    cross[1] += 3
    cross[2] += 5
    assert_equal(a[2], 7)
    assert_equal(b[0], 10)
    with assert_raises(error=ViewError.index_out_of_bounds):
        _ = sliced_view(full, 7, 8)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
