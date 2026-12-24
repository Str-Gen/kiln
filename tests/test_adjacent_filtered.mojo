"""Compare neighbors in input order, including across skipped elements."""

from std.collections import ImmSpan
from std.iter import filter
from std.testing import TestSuite, assert_equal, assert_raises
from datastructures import (
    adjacent_filtered,
    adjacent_filter_lanes,
    LanePairPredicate,
    StridedView,
)


def test_skips_and_partial_order() raises:
    var data: List[Int] = [9, 2, 1, 4, 3, 5, 6, 1]
    var calls = List[Int]()

    def up(a: Int, b: Int) {mut calls} -> Bool:
        calls.append(10 * a + b)
        return a < b

    var it = adjacent_filtered(ImmSpan(data), up^)
    assert_equal(it.bounds()[0], 1)
    assert_equal(it.bounds()[1].value(), 8)
    assert_equal(next(it), 9)
    assert_equal(len(calls), 0)
    assert_equal(next(it), 4)
    assert_equal(calls, [92, 21, 14])
    assert_equal(it.bounds()[1].value(), 4)
    assert_equal(it.collect(), [5, 6])
    assert_equal(calls, [92, 21, 14, 43, 35, 56, 61])
    for _ in range(2):
        with assert_raises():
            _ = next(it)
        assert_equal(len(it.collect()), 0)
        assert_equal(len(calls), 7)


def test_generic_neighbors() raises:
    var text: List[String] = ["A", "twelve", "one", "two", "done", "!", "??"]

    def longer(a: String, b: String) -> Bool:
        return b.byte_length() > a.byte_length()

    var indexes = List[Int]()
    for i in range(1, len(text)):
        indexes.append(i)

    def keep(i: Int) {imm text} -> Bool:
        return longer(text[i - 1], text[i])

    var expected = List[String]()
    for i in filter(indexes, keep^):
        expected.append(text[i].copy())
    var j = 0
    for s in adjacent_filtered[False](ImmSpan(text), longer):
        assert_equal(s, expected[j])
        j += 1
    assert_equal(j, len(expected))
    var v = StridedView[String, _](ImmSpan(text), 2).reversed()
    var it = adjacent_filtered(v, longer)
    var wanted: List[String] = ["??", "done"]
    assert_equal(it.collect(), wanted)


@fieldwise_init
struct _Rise(Copyable, LanePairPredicate):
    comptime dtype = DType.int16
    var delta: Int16

    def matches[
        w: Int
    ](self, a: SIMD[.int16, w], b: SIMD[.int16, w]) -> SIMD[.bool, w]:
        return b.gt(a + self.delta)


def _check[
    w: Int, first: Bool
](a: ImmSpan[Int16, _], expected: ImmSpan[Int16, _]) raises:
    for count in [0, 1, 2, 7, 9, 16, 63, len(expected)]:
        var it = adjacent_filter_lanes[w, first](a, _Rise(1))
        var k = min(count, len(expected))
        for i in range(k):
            assert_equal(next(it), expected[i])
        assert_equal(it.collect(), expected[k:])
        assert_equal(it.bounds()[0], 0)
        assert_equal(it.bounds()[1].value(), 0)
        with assert_raises():
            _ = next(it)


def test_group_seams_and_both_first_rules() raises:
    var data: List[Int16] = [456]
    for n in range(135):
        var a = ImmSpan(data)[1:]
        var expected = List[Int16]()
        for i in range(n):
            if i == 0 or a[i] > a[i - 1] + 1:
                expected.append(a[i])
        var tail = expected[min(n, 1) :]
        comptime for w in [1, 2, 4, 8, 16, 32, 64]:
            _check[w, True](a, expected)
            _check[w, False](a, tail)
        data.append(Int16((n * 91) % 73))


def test_strided_downhill() raises:
    var data = List[Int16]()
    for i in range(257):
        data.append(Int16(i % 71))

    def downhill(x: Int16, y: Int16) -> Bool:
        return y > x - 1

    for step in [1, 2, 3, 7, 16, Int.max]:
        var v = StridedView[Int16, _](ImmSpan(data), step).reversed()
        var scalar = adjacent_filtered[False](v, downhill)
        var packed = adjacent_filter_lanes[8, False](v, _Rise(-1))
        assert_equal(packed.collect(), scalar.collect())


def test_each_possible_single_match() raises:
    for index in range(1, 133):
        var data = List[Int16](length=133, fill=0)
        data[index] = 9
        var it = adjacent_filter_lanes[64, False](ImmSpan(data), _Rise(0))
        assert_equal(next(it), 9)
        assert_equal(len(it.collect()), 0)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
