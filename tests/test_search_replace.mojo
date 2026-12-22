"""Direct prefix scans and independent search models."""

from std.testing import TestSuite, assert_equal, assert_true
from std.collections import ImmSpan
from datastructures import (
    z_array,
)


def _word(n: Int, var code: Int, base: Int = 2) -> List[Int]:
    var a = List[Int](capacity=n)
    for _ in range(n):
        a.append(code % base)
        code //= base
    return a^


def _literal[T: Equatable](data: ImmSpan[T, _]) -> List[Int]:
    var out_data = List[Int]()
    for i in range(len(data)):
        var j = 0
        while j < len(data) - i and data[j] == data[i + j]:
            j += 1
        out_data.append(j)
    return out_data^


def test_z_exhaustive() raises:
    var count = 1
    for n in range(10):
        for code in range(count):
            var word = _word(n, code, 3)
            assert_equal(z_array(word), _literal(word))
        count *= 3
    var names: List[String] = ["a", "ab", "a", "ab", "a", "abc", "a"]
    var got = z_array(names)
    assert_equal(got, _literal(names))
    names.clear()
    assert_equal(got[2], 3)
    var text = String("abababaabaababa")
    var data = StringSpan(text).as_bytes()
    var result = z_array(data)
    for i in range(len(data)):
        var suffix = StringSpan(from_utf8=data[i:])
        for j in range(len(data) - i + 1):
            assert_equal(
                suffix.startswith(StringSpan(from_utf8=data[:j])),
                j <= result[i],
            )


def test_z_comparison_budget() raises:
    var n = 65539
    for period in [1, 2, 3, 7, 32, n]:
        var data = List[Int](capacity=n)
        for i in range(n):
            data.append((i % period) + i * period)
        var calls = 0

        def same(a: Int, b: Int) {period, mut calls} -> Bool:
            calls += 1
            return a % period == b % period

        var got = z_array(data, same)
        assert_true(calls <= 2 * (n - 1))
        for i in range(n):
            assert_equal(got[i], n - i if i % period == 0 else 0)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
