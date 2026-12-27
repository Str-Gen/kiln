from std.collections import Span
from std.math import iota
from std.testing import TestSuite, assert_equal
from datastructures import random_bits, Xoshiro256


def test_pinned_first_words() raises:
    var stream = Xoshiro256[1](0)
    assert_equal(stream.next_pp(), UInt64(17450895675982700094))
    assert_equal(stream.next_pp(), UInt64(10731909750659170918))
    var b = Xoshiro256[1](1)
    assert_equal(random_bits[64](b), UInt64(14971601782005023387))
    var c = Xoshiro256[1](UInt64.max)
    assert_equal(c.next_pp(), UInt64(6254647548650071986))


def test_columns_and_resumption() raises:
    comptime for w in [1, 2, 4, 8]:
        var seeds = iota[.uint64, w](UInt64(0))
        var stream = Xoshiro256[w](seeds)
        var rows = List[SIMD[.uint64, w]](length=109, fill=SIMD[.uint64, w](0))
        stream.fill_pp(Span(rows)[:3])
        stream.fill_pp(Span(rows)[3:3])
        stream.fill_pp(Span(rows)[3:])
        var after = stream.next_pp()
        for lane in range(w):
            var plain = Xoshiro256[1](seeds[lane])
            for i in range(len(rows)):
                assert_equal(rows[i][lane], plain.next_pp())
            assert_equal(after[lane], plain.next_pp())


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
