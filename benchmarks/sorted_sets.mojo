"""Owned merges, unique Set results, and skewed posting-list intersections."""

from std.benchmark import black_box, keep
from std.collections import ImmSpan, Set
from std.testing import assert_equal
from datastructures import (
    set_union,
    set_intersection,
    set_difference,
    set_symmetric_difference,
)
from timing import header, measure


@inline(.never)
def _run[
    op: Int, gallop: Bool
](left: ImmSpan[Int, _], right: ImmSpan[Int, _]) -> List[Int]:
    comptime match op:
        case 0:
            return set_union(left, right)
        case 1:
            return set_intersection[gallop=gallop](left, right)
        case 2:
            return set_difference(left, right)
        case _:
            return set_symmetric_difference(left, right)


@inline(.never)
def _stdlib[op: Int](a: Set[Int], b: Set[Int]) -> List[Int]:
    var keys: Set[Int]
    comptime match op:
        case 0:
            keys = a.union(b)
        case 1:
            keys = a.intersection(b)
        case 2:
            keys = a.difference(b)
        case _:
            keys = a.symmetric_difference(b)
    var result = List[Int](capacity=len(keys))
    for value in keys:
        result.append(value)
    sort(result)
    return result^


def _consume(values: List[Int], i: Int) -> Int:
    keep(values)
    return len(values) + (values[i % len(values)] if len(values) else 0)


def _batch(n: Int) -> Int:
    return max(2, min(2048, 131072 // max(1, n)))


def _bench[
    op: Int
](
    left: ImmSpan[Int, _],
    right: ImmSpan[Int, _],
    label: StringSpan,
    expected: List[Int],
) raises:
    var n = max(len(left), len(right))
    comptime for g in range(2 if op == 1 else 1):
        assert_equal(_run[op, Bool(g)](left, right), expected)

        def merge(i: Int) {left, right} -> Int:
            return _consume(
                _run[op, Bool(g)](black_box(left), black_box(right)), i
            )

        measure(label, n, "gallop" if g else "scalar", _batch(n), merge)


def _unique[
    op: Int
](left: List[Int], right: List[Int], label: StringSpan) raises:
    var a = Set[Int](left)
    var b = Set[Int](right)
    var expected = _stdlib[op](a, b)
    _bench[op](left, right, label, expected)

    def run(i: Int) {a, b} -> Int:
        return _consume(_stdlib[op](a, b), i)

    measure(label, len(left), "stdlib", _batch(len(left)), run)


def _skew(n: Int, ratio: Int, mode: Int, label: StringSpan) raises:
    var a = List[Int](capacity=n)
    for i in range(n):
        a.append(2 * (i // 9 if mode == 3 else i))
    var b = List[Int]()
    var expected = List[Int]()
    var state = UInt64(20261221)
    for i in range(n // ratio):
        state = state * 6364136223846793005 + 1442695040888963407
        var key = 2 * i * ratio + i % 2
        if mode == 1:
            key = 2 * i * ratio + Int(state >> 32) % (2 * ratio)
        elif mode == 2:
            key = 2 * i
        elif mode == 3:
            # Eleven queries per run with only nine copies in the postings.
            key = 2 * (i // 11) * ratio
        b.append(key)
        if key % 2 == 0 and (mode != 3 or i % 11 < 9):
            expected.append(key)
    _bench[1](a, b, label, expected)


def main() raises:
    header()
    for n in [0, 17, 4099, 65539]:
        var left = List[Int](capacity=n)
        var right = List[Int](capacity=n)
        for i in range(n):
            left.append(2 * i)
            right.append(3 * i)
        _unique[0](left, right, "union")
        _unique[1](left, right, "intersection")
        _unique[2](left, right, "difference")
        _unique[3](left, right, "symmetric")
    for n in [4099, 65539, 1048579]:
        _skew(n, 16, 0, "stride16")
        _skew(n, 64, 0, "stride64")
        _skew(n, 1024, 0, "stride1024")
        _skew(n, 64, 1, "jitter64")
        _skew(n, 1024, 1, "jitter1024")
        _skew(n, 1024, 2, "front1024")
        _skew(n, 1024, 3, "runs1024")
