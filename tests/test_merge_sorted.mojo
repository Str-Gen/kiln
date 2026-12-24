"""Compare stable merging to the pinned stdlib stable sort."""
from std.memory import bitcast
from std.collections import ImmSpan
from std.testing import TestSuite, assert_equal, assert_true
from datastructures import merge_sorted


@fieldwise_init
struct Job(Copyable, Equatable, Movable):
    var rank: Int
    var tag: String

    def __eq__(self, other: Self) -> Bool:
        return self.rank == other.rank and self.tag == other.tag


def _tagged(a: List[Job], b: List[Job], descending: Bool) raises:
    def before(x: Job, y: Job) {descending} -> Bool:
        return x.rank > y.rank if descending else x.rank < y.rank

    var left = a.copy()
    var right = b.copy()
    sort[stable=True](left, before)
    sort[stable=True](right, before)
    var want = left.copy()
    want.extend(right.copy())
    sort[stable=True](want, before)
    var calls = 0

    def count(x: Job, y: Job) {mut calls, descending} -> Bool:
        calls += 1
        return x.rank > y.rank if descending else x.rank < y.rank

    var actual = merge_sorted(left, right, count)
    assert_true(calls <= max(0, len(want) - 1))
    assert_true(actual == want)
    left.clear()
    right.clear()
    assert_true(actual == want)


def test_merge_sorted_stability_and_bound() raises:
    var a = List[Job]()
    for n in range(24):
        var b = List[Job]()
        for m in range(24):
            _tagged(a, b, False)
            _tagged(a, b, True)
            b.append(Job((m * 971) % 7, String("b", m)))
        a.append(Job((n * 67) % 7, String("a", n)))


def _check(a: ImmSpan[Int, _], b: ImmSpan[Int, _]) raises:
    var want = List[Int]()
    want.extend(a)
    want.extend(b)
    sort[stable=True](want)
    assert_equal(merge_sorted(a, b), want)
    comptime for w in [1, 2, 4, 8, 16]:
        assert_equal(merge_sorted[w](a, b), want)


def test_merge_sorted_numeric_all_small_pairs() raises:
    for mode in range(5):
        var a: List[Int] = [-1]
        var b: List[Int] = [-3, -2, -1]
        for i in range(43):
            if mode == 0:
                a.append(i * 2)
                b.append(i * 2 + 1)
            elif mode == 1:
                a.append(i)
                b.append(200 + i)
            elif mode == 2:
                a.append(i // 2)
                b.append(i // 3)
            elif mode == 3:
                a.append(i * i)
                b.append(7 * i)
            else:
                a.append(1)
                b.append(1)
        for n in range(42):
            for m in range(42):
                var x = Span(a)[1 : 1 + n]
                var y = Span(b)[3 : 3 + m]
                _check(x, y)
                _check(y, x)


def test_merge_sorted_aliases_and_ends() raises:
    var values: List[Int] = [Int.min, -1]
    for i in range(1027):
        values.append(i // 4)
    values.append(Int.max)
    var input = Span(values)
    _check(input, input)
    _check(input[1:19], input[3:])
    _check(input[:1], input)
    _check(input, input[len(input) - 1 :])
    _check(input[3:955], input[317:1001])


def test_merge_sorted_zero_ties_preserve_bits() raises:
    var left: List[Float64] = [-2.0, -0.0, 0.0, -0.0, 0.0, 2.0, 4.0, 6.0]
    var right: List[Float64] = [-1.0, 0.0, -0.0, 0.0, -0.0, 1.0, 3.0, 5.0]
    var expected = left.copy()
    expected.extend(right.copy())
    sort[stable=True](expected)
    comptime for w in [1, 2, 4, 8]:
        var out = merge_sorted[w](left, right)
        assert_equal(len(out), len(expected))
        for i in range(len(out)):
            assert_equal(
                bitcast[.uint64](out[i]), bitcast[.uint64](expected[i])
            )


def test_merge_sorted_strings() raises:
    var a: List[String] = ["a", "amy", "z"]
    var b: List[String] = ["", "amy", "ben"]
    var want: List[String] = ["", "a", "amy", "amy", "ben", "z"]
    var got = merge_sorted(a, b)
    assert_equal(got, want)
    got[0] = "changed"
    assert_equal(b[0], "")


def test_merge_sorted_alternating_boundaries_and_last_tie() raises:
    for n in [8, 9, 16, 17, 33, 129]:
        for gap in [1, 2, 4, 8, 16]:
            var a = List[Int]()
            var b = List[Int]()
            for i in range(n):
                a.append(4 * i)
                # The last right record of a proposed group may
                # tie the next left record just beyond the block.
                b.append(4 * i + (4 if i == gap - 1 else 1))
            _check(a, b)
            _check(b, a)


def test_merge_sorted_tie_with_first_unloaded_record() raises:
    for gap in [2, 4, 8, 16, 32, 64]:
        var left = List[Float64]()
        var right = List[Float64]()
        for i in range(gap):
            left.append(Float64(2 * (i - gap) + 1))
            right.append(Float64(2 * (i - gap) + 2))
        left.append(-0.0)
        right.append(1.0)
        var positive = bitcast[.uint64](Float64(0.0))
        var negative = bitcast[.uint64](Float64(-0.0))
        comptime for w in [1, 2, 4, 8, 16, 32, 64]:
            var merged = merge_sorted[w](left, right)
            assert_equal(bitcast[.uint64](merged[2 * gap - 1]), negative)
            assert_equal(bitcast[.uint64](merged[2 * gap]), positive)
            var reversed = merge_sorted[w](right, left)
            assert_equal(bitcast[.uint64](reversed[2 * gap - 1]), positive)
            assert_equal(bitcast[.uint64](reversed[2 * gap]), negative)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
