"""Preserve first representatives, maximality and complete coverage."""
from std.memory import bitcast
from std.math import nan
from std.collections import ImmSpan
from std.testing import TestSuite, assert_equal, assert_true
from datastructures import AdjacentRun, adjacent_runs


def _verify(input: ImmSpan[Int, _], runs: List[AdjacentRun[Int]]) raises:
    var i = 0
    var expanded = List[Int]()
    for run in runs:
        assert_true(run.count > 0)
        assert_true(i < len(input))
        assert_true(i == 0 or input[i - 1] != run.representative)
        for _ in range(run.count):
            expanded.append(run.representative)
        i += run.count
    assert_equal(i, len(input))
    for j in range(i):
        assert_equal(expanded[j], input[j])


def _check(input: ImmSpan[Int, _]) raises:
    _verify(input, adjacent_runs(input))
    comptime for width in [1, 2, 4, 8, 16]:
        _verify(input, adjacent_runs[width](input))


def test_adjacent_runs_exhaustive() raises:
    var size = 1
    for n in range(9):
        for code in range(size):
            var data: List[Int] = [22]
            var x = code
            for _ in range(n):
                data.append(x % 3)
                x //= 3
            data.append(24)
            _check(Span(data)[1 : n + 1])
        size *= 3


def test_adjacent_runs_boundaries() raises:
    for k in [1, 2, 3, 7, 8, 9, 15, 16, 17, 127, 1024]:
        var data = List[Int]()
        for i in range(533):
            data.append(i // k)
        for j in range(9):
            _check(Span(data)[j : 513 + j])


def test_adjacent_runs_custom_representatives() raises:
    var data: List[String] = ["x", "y", "ab", "cd", "xy", "x", "yz"]
    var want: List[String] = ["x", "ab", "x", "yz"]
    var lengths: List[Int] = [2, 3, 1, 1]
    var calls = 0

    def same(a: String, b: String) {mut calls} -> Bool:
        calls += 1
        return a.byte_length() == b.byte_length()

    var runs = adjacent_runs(data, same)
    assert_equal(calls, len(data) - 1)
    data.clear()
    assert_equal(len(runs), len(want))
    for i in range(len(want)):
        assert_equal(runs[i].representative, want[i])
        assert_equal(runs[i].count, lengths[i])
    assert_equal(len(adjacent_runs(data, same)), 0)
    assert_equal(calls, 6)


def test_adjacent_runs_float_bits() raises:
    var invalid = nan[.float64]()
    var data: List[Float64] = [
        -0.0,
        0.0,
        invalid,
        invalid,
        3.0,
        3.0,
        3.0,
        invalid,
        -0.0,
        0.0,
    ]
    var offsets: List[Int] = [0, 2, 3, 4, 7, 8]
    var lengths: List[Int] = [2, 1, 1, 3, 1, 2]
    comptime for w in [1, 2, 4, 8]:
        var runs = adjacent_runs[w](data)
        assert_equal(len(runs), len(offsets))
        for i in range(len(runs)):
            assert_equal(
                bitcast[.uint64](runs[i].representative),
                bitcast[.uint64](data[offsets[i]]),
            )
            assert_equal(runs[i].count, lengths[i])


def test_adjacent_runs_byte_masks() raises:
    var data = List[UInt8]()
    for i in range(779):
        data.append(UInt8((i // (1 + i % 67)) & 255))
    for j in range(65):
        var input = Span(data)[j : j + 699]
        var expected = adjacent_runs(input)
        comptime for w in [1, 8, 16, 32, 64]:
            var got = adjacent_runs[w](input)
            assert_equal(len(got), len(expected))
            for i in range(len(got)):
                assert_equal(got[i].representative, expected[i].representative)
                assert_equal(got[i].count, expected[i].count)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
