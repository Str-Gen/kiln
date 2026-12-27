from std.collections import Span
from std.math import iota
from std.testing import TestSuite, assert_equal
from datastructures import Xoshiro256


def test_interleaved_transforms() raises:
    var stream = Xoshiro256[1](0)
    var a = stream.copy()
    assert_equal(stream.next_ss(), UInt64(14040295379643350087))
    assert_equal(stream.next_ss(), UInt64(7892947067208704660))
    assert_equal(a.next_pp(), UInt64(17450895675982700094))
    assert_equal(a.next_ss(), UInt64(7892947067208704660))
    assert_equal(stream.next_double(), a.next_double())
    assert_equal(a.next_ss(), UInt64(15087027250050031174))


def test_star_star() raises:
    comptime for w in [1, 2, 4, 8]:
        var seeds = iota[.uint64, w](UInt64(91))
        var stream = Xoshiro256[w](seeds)
        var rows = List[SIMD[.uint64, w]](length=31, fill=SIMD[.uint64, w](0))
        stream.fill_ss(Span(rows)[1:30])
        for lane in range(w):
            var unit = Xoshiro256[1](seeds[lane])
            assert_equal(rows[0][lane], 0)
            for i in range(1, 30):
                assert_equal(rows[i][lane], unit.next_ss())
            assert_equal(rows[30][lane], 0)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
