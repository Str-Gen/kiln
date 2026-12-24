"""Partition preconditions, halving bounds and first-violation offsets."""
from std.testing import TestSuite, assert_equal, assert_true
from datastructures import partition_point, partitioned_until, lower_bound
from sequence_cases import EqualsByte, flags


def test_all_short_patterns() raises:
    for n in range(12):
        for bits in range(1 << n):
            var data = flags(n, bits)
            var a = data[1 : n + 1]
            var point = 0
            while point < n and a[point] == 1:
                point += 1
            var stop = point
            while stop < n and a[stop] == 0:
                stop += 1
            var calls = 0

            def test(x: UInt8) {mut calls} -> Bool:
                calls += 1
                return x == 1

            assert_equal(partitioned_until(a, test), stop)
            assert_equal(calls, stop + Int(stop < n))
            assert_equal(partition_point(a[:stop], lambda x: x == 1), point)
            comptime for w in [1, 2, 4, 8, 16, 32, 64]:
                var p = EqualsByte(1)
                assert_equal(partitioned_until[w](a, p), stop)
                assert_equal(partition_point[w](a[:stop], p), point)


def test_halving_on_every_split() raises:
    for n in [
        0,
        1,
        2,
        3,
        5,
        7,
        8,
        15,
        17,
        31,
        33,
        63,
        64,
        65,
        127,
        129,
        513,
        1024,
    ]:
        var data = List[UInt8](length=n + 2, fill=1)
        var bound = 0
        var left = n
        while left:
            bound += 1
            left //= 2
        for split in range(n + 1):
            if split:
                data[split] = 0
            var a = data[1 : n + 1]
            var calls = 0

            def zero(x: UInt8) {mut calls} -> Bool:
                calls += 1
                return x == 0

            assert_equal(partition_point(a, zero), split)
            assert_true(calls <= bound)
            assert_equal(lower_bound(a, UInt8(1)), split)
            comptime for w in [1, 2, 4, 8, 16, 32, 64]:
                assert_equal(partition_point[w](a, EqualsByte(0)), split)
                assert_equal(partitioned_until[w](a, EqualsByte(0)), n)


def test_bit_63_and_group_seams() raises:
    var a = List[UInt8](length=261, fill=1)
    for i in range(258):
        a[i + 1] = 0
        for gap in [1, 2, 4, 13, 63, 64, 65, 129]:
            if gap > 259 - i:
                break
            for j in range(gap):
                a[1 + i + j] = 0
            comptime for w in [1, 2, 4, 8, 16, 32, 64]:
                assert_equal(
                    partitioned_until[w](a[1:260], EqualsByte(1)), i + gap
                )
        for j in range(min(129, 259 - i)):
            a[i + 1 + j] = 1


def test_partition_is_weaker_than_key_order() raises:
    var xs: List[String] = ["z", "a", "m", "ddd", "aa"]
    var length = 2
    assert_equal(
        partition_point(xs, lambda x {length}: x.byte_length() < length), 3
    )
    assert_equal(
        partitioned_until(xs, lambda x {length}: x.byte_length() < length), 5
    )
    xs.append("x")
    assert_equal(
        partitioned_until(xs, lambda x {length}: x.byte_length() < length), 5
    )


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
