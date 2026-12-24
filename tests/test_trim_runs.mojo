"""Byte-exact run compression with independent scalar parsing."""

from std.collections import ImmSpan
from std.testing import TestSuite, assert_equal, assert_raises
from datastructures.byte_replace import _replace_size
from datastructures import BytePredicate, TextError, trim_runs, trim_fill


def _check(x: ImmSpan[UInt8, _], fill: ImmSpan[UInt8, _]) raises:
    var heads = List[UInt8]()
    var changed = List[UInt8]()
    var run = -1
    for i in range(len(x)):
        if (x[i] >= 9 and x[i] <= 13) or x[i] == 32:
            if run < 0:
                run = i
        else:
            if len(heads) > 0 and run >= 0:
                heads.append(x[run])
                changed.extend(fill)
            run = -1
            heads.append(x[i])
            changed.append(x[i])
    comptime for w in [1, 8, 16, 32, 64]:
        assert_equal(trim_runs[w](x), heads)
        assert_equal(trim_fill[w](x, fill), changed)


def test_seams() raises:
    var x: List[UInt8] = [99]
    var fill: List[UInt8] = [0, 255, 1, 2, 3]
    for n in range(198):
        for k in range(len(fill) + 1):
            _check(x[1:], fill[:k])
        x.append(UInt8(9 + n % 5 if n % 67 > 3 else n % 3))


struct _Binary(BytePredicate):
    @staticmethod
    def matches[width: Int](x: SIMD[.uint8, width]) -> SIMD[.bool, width]:
        return x.eq(0) | x.eq(255)


def test_predicate_and_overlapping_fill() raises:
    var data: List[UInt8] = [0, 255, 65, 255, 0, 255, 66, 0, 67, 255]
    var short: List[UInt8] = [65, 255, 66, 0, 67]
    var extended: List[UInt8] = [65, 0, 255, 65, 66, 0, 255, 65, 67]
    var original = data.copy()
    comptime for w in [1, 8, 16, 32, 64]:
        assert_equal(trim_runs[w, _Binary](data), short)
        var got = trim_fill[w, _Binary](data, data[:3])
        assert_equal(got, extended)
    assert_equal(data, original)
    var owned = trim_runs[16, _Binary](data)
    data.clear()
    assert_equal(owned, short)


def test_full_masks_and_alternation() raises:
    for n in [0, 1, 7, 8, 9, 15, 16, 17, 31, 32, 33, 63, 64, 65, 143, 8195]:
        var data = List[UInt8](length=n, fill=32)
        var fill: List[UInt8] = [124, 0, 124]
        _check(data, fill)
        for i in range(n):
            data[i] = 65
        _check(data, fill)
        for i in range(1, n, 2):
            data[i] = 9
        _check(data, fill)


def test_stdlib_edges_and_split() raises:
    for s in ["", "  ", "abc", " green ", "\tred    \tblue\n", "  α   β   γ  "]:
        var x = StringSpan(s)
        var space = StringSpan(" ")
        var expected = String()
        for word in x.split():
            if len(expected.as_bytes()):
                expected += " "
            expected += String(word)
        var result = trim_fill[32](x.as_bytes(), space.as_bytes())
        assert_equal(String(from_utf8=Span(result)), expected)
        if not len(expected.as_bytes()) or not expected.find(" "):
            var got = trim_runs[16](x.as_bytes())
            assert_equal(String(from_utf8=Span(got)), String(x.strip()))


def test_overflow_without_allocation() raises:
    assert_equal(_replace_size(3, 0, (Int.max - 3) // 2, 2), Int.max)
    with assert_raises(error=TextError.size_overflow):
        _ = _replace_size(3, 0, (Int.max - 3) // 2 + 1, 2)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
