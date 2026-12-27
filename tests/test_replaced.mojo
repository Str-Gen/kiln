from std.collections import ImmSpan
from std.iter import map
from std.testing import TestSuite, assert_equal, assert_raises, assert_true
from datastructures import replaced, generated, ReplaceValue, transform_lanes
from std.math import nan, isnan


def test_against_map() raises:
    var x = List[Int]()
    for k in range(75):
        var it = replaced(x, -2, 119)
        assert_equal(it.bounds()[0], k)
        var expect = List[Int]()
        for y in map(x, lambda (v: Int) -> Int: 119 if v == -2 else v):
            expect.append(y)
        assert_equal(it.collect(), expect)
        assert_equal(it.bounds()[1].value(), 0)
        with assert_raises():
            _ = next(it)
        x.append(k % 9 - 5)


def test_nontrivial_strings_and_remaining() raises:
    var x: List[String] = ["", "abc", "", "n"]
    var a = replaced(ImmSpan(x), String(), String("missing"))
    var first = next(a)
    first += "!"
    assert_equal(first, "missing!")
    var expected: List[String] = ["abc", "missing", "n"]
    assert_equal(a.collect(), expected)
    assert_equal(x[0], "")
    assert_equal(x[2], "")


def test_owns_iterator_and_values() raises:
    var source = generated(9, lambda () -> Int: 7)
    var a = replaced(source^, 7, -1)
    assert_equal(next(a), -1)
    assert_equal(a.collect(), List[Int](length=8, fill=-1))
    assert_equal(len(a.collect()), 0)


def test_equal_zeros_and_unordered_target() raises:
    var q = nan[DType.float64]()
    var values: List[Float64] = [0.0, -0.0, q, 1, 0, q, -0.0, 3, 0]
    comptime for w in [1, 2, 4, 8, 16]:
        var a = transform_lanes[w](
            ImmSpan(values), ReplaceValue(Float64(0), Float64(4))
        )
        var b = transform_lanes[w](ImmSpan(values), ReplaceValue(q, Float64(5)))
        assert_equal(next(a), 4.0)
        var tail = a.collect()
        for i in range(len(values)):
            var y = next(b)
            if isnan(values[i]):
                assert_true(isnan(y))
                assert_true(isnan(tail[i - 1]))
            else:
                assert_equal(y, values[i])
                if i:
                    assert_equal(tail[i - 1], 4.0 if y == 0 else y)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
