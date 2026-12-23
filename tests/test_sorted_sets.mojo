"""Unique keys via Set, multiplicity via Dict, identity via labeled runs."""

from std.collections import ImmSpan, Set
from std.memory import ArcPointer
from std.testing import TestSuite, assert_equal, assert_true
from datastructures import (
    set_union,
    set_intersection,
    set_difference,
    set_symmetric_difference,
)


def _sorted(values: Set[Int]) -> List[Int]:
    var result = List[Int]()
    for x in values:
        result.append(x)
    sort(result)
    return result^


def _unique(mask: Int) -> List[Int]:
    var values = List[Int]()
    for i in range(6):
        if mask & (1 << i):
            values.append(i - 3)
    return values^


def test_unique_against_set() raises:
    for i in range(64):
        var left = _unique(i)
        var a = Set[Int](left)
        for j in range(64):
            var right = _unique(j)
            var b = Set[Int](right)
            assert_equal(set_union(left, right), _sorted(a.union(b)))
            assert_equal(
                set_intersection(left, right), _sorted(a.intersection(b))
            )
            assert_equal(set_difference(left, right), _sorted(a.difference(b)))
            assert_equal(
                set_symmetric_difference(left, right),
                _sorted(a.symmetric_difference(b)),
            )


def _frequencies(data: ImmSpan[Int, _]) -> Dict[Int, Int]:
    var counts = Dict[Int, Int]()
    for value in data:
        counts[value] = counts.get(value, 0) + 1
    return counts^


def _match(actual: List[Int], expected: List[Int]) raises:
    assert_equal(actual, expected)
    assert_true(len(actual) <= actual.capacity())
    assert_true(actual.capacity() < 2 * len(actual) or actual.capacity() == 0)


def _check(left: ImmSpan[Int, _], right: ImmSpan[Int, _]) raises:
    var a = _frequencies(left)
    var b = _frequencies(right)
    var keys = Set[Int]()
    for x in left:
        keys.add(x)
    for x in right:
        keys.add(x)
    var combined = List[Int]()
    var intersection = List[Int]()
    var difference = List[Int]()
    var symmetric = List[Int]()
    for x in _sorted(keys):
        var l = a.get(x, 0)
        var r = b.get(x, 0)
        for _ in range(max(l, r)):
            combined.append(x)
        for _ in range(min(l, r)):
            intersection.append(x)
        for _ in range(max(0, l - r)):
            difference.append(x)
        for _ in range(abs(l - r)):
            symmetric.append(x)
    _match(set_union(left, right), combined)
    _match(set_intersection(left, right), intersection)
    _match(set_intersection[gallop=True](left, right), intersection)
    _match(set_difference(left, right), difference)
    _match(set_symmetric_difference(left, right), symmetric)


def _generate(mut lists: List[List[Int]], mut data: List[Int], start: Int):
    lists.append(data.copy())
    if len(data) < 6:
        for i in range(start, 3):
            data.append(2 * i - 2)
            _generate(lists, data, i)
            _ = data.pop()


def test_exhaustive_multisets() raises:
    var lists = List[List[Int]]()
    var data = List[Int]()
    _generate(lists, data, 0)
    assert_equal(len(lists), 84)
    for left in lists:
        for right in lists:
            _check(left, right)


@fieldwise_init
struct Row(Copyable, Movable):
    var key: Int
    var tag: String


def _tags(rows: List[Row]) -> List[String]:
    var result = List[String]()
    for row in rows:
        result.append(row.tag.copy())
    return result^


def test_equivalence_survivors_and_ownership() raises:
    var left: List[Row] = [
        Row(91, "a"),
        Row(47, "b"),
        Row(40, "c"),
        Row(43, "d"),
        Row(28, "e"),
        Row(10, "f"),
    ]
    var right: List[Row] = [
        Row(50, "g"),
        Row(42, "h"),
        Row(44, "i"),
        Row(22, "j"),
        Row(24, "k"),
        Row(20, "l"),
    ]
    var bucket = 10

    def before(x: Row, y: Row) {bucket} -> Bool:
        return x.key // bucket > y.key // bucket

    var combined = set_union(left, right, before)
    assert_equal(_tags(combined), ["a", "g", "b", "c", "d", "e", "k", "l", "f"])
    assert_equal(_tags(set_intersection(left, right, before)), ["b", "c", "e"])
    assert_equal(
        _tags(set_intersection[gallop=True](left, right, before)),
        ["b", "c", "e"],
    )
    assert_equal(_tags(set_difference(left, right, before)), ["a", "d", "f"])
    assert_equal(
        _tags(set_symmetric_difference(left, right, before)),
        ["a", "g", "d", "k", "l", "f"],
    )
    combined[0].tag += "!"
    assert_equal(left[0].tag, "a")
    right[0].tag = "new"
    assert_equal(combined[1].tag, "g")
    assert_equal(_tags(left), ["a", "b", "c", "d", "e", "f"])
    assert_equal(_tags(right), ["new", "h", "i", "j", "k", "l"])


def test_overlapping_subspans_and_extremes() raises:
    var data = [123, Int.min, -2, -2, 0, 0, 0, 3, 5, Int.max, -7]
    var before = data.copy()
    var values = Span(data)[1:10]
    for i in range(10):
        for j in range(10):
            _check(values[:i], values[j:])
    _check(values, values)
    assert_equal(data, before)


def test_long_runs_and_sparse_intersection() raises:
    var a = List[Int](length=65539, fill=7)
    a[0] = 0
    a[65538] = 8
    for n in [0, 1, 7, 8, 9, 16, 17, 257, 2051, 65536]:
        var b = List[Int](length=n, fill=7)
        b.append(8)
        b.append(10)
        _check(a, b)
        _check(b, a)
    var c = List[Int](length=65537, fill=9)
    _match(set_intersection(a, c), List[Int]())
    c[0] = 8
    _match(set_intersection(a, c), [8])


@fieldwise_init
struct Counted(Copyable, Movable):
    var key: Int
    var copies: ArcPointer[Int]

    def __init__(out self, *, copy: Self):
        self.key = copy.key
        self.copies = copy.copies.copy()
        self.copies[] += 1


def test_one_copy_per_result_and_linear_comparisons() raises:
    var copies = ArcPointer[Int](0)
    var left = List[Counted]()
    var right = List[Counted]()
    for i in range(257):
        left.append(Counted(2 * i, copies.copy()))
        right.append(Counted(3 * i, copies.copy()))
    var calls = 0

    def less(a: Counted, b: Counted) {mut calls} -> Bool:
        calls += 1
        return a.key < b.key

    comptime for op in range(4):
        calls = 0
        copies[] = 0
        var output: List[Counted]
        comptime if op == 0:
            output = set_union(left, right, less)
        elif op == 1:
            output = set_intersection(left, right, less)
        elif op == 2:
            output = set_difference(left, right, less)
        else:
            output = set_symmetric_difference(left, right, less)
        assert_equal(copies[], len(output))
        assert_true(0 < calls and calls <= 2 * (len(left) + len(right) - 1))


def test_gallop_skips_only_strictly_earlier_records() raises:
    var left = List[Int]()
    for i in range(65539):
        left.append(65538 - i)
    var right = [65538, 65537, 9217, 9217, 7, 2, 1, 0, -1]
    var expected: List[Int] = [65538, 65537, 9217, 7, 2, 1, 0]
    var calls = 0

    def before(x: Int, y: Int) {mut calls} -> Bool:
        calls += 1
        return x > y

    _match(set_intersection(left, right, before), expected)
    assert_true(calls >= len(left))
    calls = 0
    _match(set_intersection[gallop=True](left, right, before), expected)
    assert_true(calls < 128)
    calls = 0
    _match(set_intersection[gallop=True](right, left, before), expected)
    assert_true(calls < 128)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
