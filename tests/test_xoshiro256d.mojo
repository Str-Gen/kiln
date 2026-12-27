from std.collections import Span
from std.math import iota, floor
from std.testing import TestSuite, assert_equal, assert_true
from datastructures import Xoshiro256


def test_exact_mantissas() raises:
    var stream = Xoshiro256[1](0)
    assert_equal(
        stream.next_double() * 9007199254740992.0, Float64(2287281698853580)
    )
    assert_equal(
        stream.next_double() * 9007199254740992.0, Float64(4249933876681536)
    )
    var second = Xoshiro256[1](1)
    assert_equal(
        second.next_double() * 9007199254740992.0, Float64(98365751617700)
    )


def test_rows_and_limits() raises:
    comptime for w in [1, 2, 4, 8]:
        var seeds = iota[.uint64, w](UInt64(0))
        var stream = Xoshiro256[w](seeds)
        var rows = List[SIMD[.float64, w]](
            length=1025, fill=SIMD[.float64, w](-1)
        )
        stream.fill_double(Span(rows)[:0])
        stream.fill_double(Span(rows)[:513])
        stream.fill_double(Span(rows)[513:])
        for lane in range(w):
            var unit = Xoshiro256[1](seeds[lane])
            for i in range(len(rows)):
                var x = rows[i][lane]
                assert_true(x >= 0 and x < 1)
                assert_equal(x, unit.next_double())
                var k = x * 9007199254740992.0
                assert_equal(k, floor(k))


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
