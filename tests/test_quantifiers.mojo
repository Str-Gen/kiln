"""Truth tables, early exits and iterator ownership."""
from std.iter import Iterator, StopIteration
from std.testing import TestSuite, assert_equal, assert_true, assert_false
from datastructures import all_of, any_of, none_of, one_of
from sequence_cases import EqualsByte, flags


def test_all_short_patterns() raises:
    for n in range(11):
        for bits in range(1 << n):
            var data = flags(n, bits)
            var a = data[1 : n + 1]
            var count = 0
            var truth = List[Bool]()
            for i in range(n):
                count += Int(a[i])
                truth.append(a[i] == 1)
            assert_equal(all_of(a, lambda x: x != 0), all(truth))
            assert_equal(any_of(a, lambda x: x != 0), any(truth))
            assert_equal(none_of(a, lambda x: x != 0), count == 0)
            assert_equal(one_of(a, lambda x: x != 0), count == 1)
            comptime for w in [1, 2, 4, 8, 16, 32, 64]:
                var p = EqualsByte(1)
                assert_equal(all_of[w](a, p), count == n)
                assert_equal(any_of[w](a, p), count > 0)
                assert_equal(none_of[w](a, p), count == 0)
                assert_equal(one_of[w](a, p), count == 1)


def test_second_match_before_at_and_after_a_seam() raises:
    comptime for w in [1, 2, 4, 8, 16, 32, 64]:
        var a = List[UInt8](length=3 * w + 3, fill=0)
        var p = EqualsByte(1)
        for last in range(1, len(a)):
            a[last] = 1
            assert_true(one_of[w](a[1:], p))
            assert_false(all_of[w](a[1:], p))
            for first in range(1, last):
                a[first] = 1
                assert_false(one_of[w](a[1:], p))
                a[first] = 0
            a[last] = 0
        assert_true(none_of[w](a[1:], p))
        assert_true(all_of[w](a[1:], EqualsByte(0)))


@fieldwise_init
struct _Item(Movable):
    var i: Int


@fieldwise_init
struct _Source(Iterator):
    comptime Element = _Item
    var index: Int
    var calls: Int
    var limit: Int

    def __next__(mut self) raises StopIteration -> _Item:
        self.calls += 1
        if self.index == self.limit:
            raise StopIteration()
        self.index += 1
        return _Item(self.index - 1)


def test_exact_pulls_even_for_move_only_results() raises:
    var s = _Source(0, 0, 12)
    var seen = List[Int]()

    def hit(x: _Item) {mut seen} -> Bool:
        seen.append(x.i)
        return x.i % 3 == 2

    assert_true(any_of(s, hit))
    assert_equal(s.calls, 3)
    assert_false(all_of(s, hit))
    assert_equal(s.calls, 4)
    assert_false(one_of(s, hit))
    assert_equal(s.calls, 9)
    assert_false(none_of(s, hit))
    assert_equal(s.calls, 12)
    assert_true(none_of(s, hit))
    assert_equal(s.calls, 13)
    for i in range(12):
        assert_equal(seen[i], i)
    assert_equal(len(seen), 12)
    var single = _Source(0, 0, 5)
    assert_true(one_of(single, lambda v: v.i == 0))
    assert_equal(single.calls, 6)
    var empty = _Source(0, 0, 0)
    assert_true(all_of(empty, hit))
    assert_false(any_of(empty, hit))
    assert_false(one_of(empty, hit))
    assert_equal(empty.calls, 3)


def test_span_callback_stops_at_decision() raises:
    var a: List[String] = ["skip", "yes", "yes", "later"]
    var calls = 0

    def take(x: String) {mut calls} -> Bool:
        calls += 1
        return x == "yes"

    assert_false(one_of(a, take))
    assert_equal(calls, 3)
    assert_false(all_of(a, take))
    assert_equal(calls, 4)
    assert_true(any_of(a, take))
    assert_equal(calls, 6)
    assert_false(none_of(a, take))
    assert_equal(calls, 8)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
