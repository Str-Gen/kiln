from std.collections import ImmSpan
from std.testing import TestSuite, assert_equal, assert_raises
from datastructures import replace_bytes, BoyerMoorePattern, TextError
from datastructures.byte_replace import _replace_size


def _model(
    a: ImmSpan[UInt8, _], b: ImmSpan[UInt8, _], replacement: ImmSpan[UInt8, _]
) -> List[UInt8]:
    var out = List[UInt8]()
    var i = 0
    while i < len(a):
        var j = 0
        while i + j < len(a) and j < len(b) and a[i + j] == b[j]:
            j += 1
        if j and j == len(b):
            out.extend(replacement)
            i += j
        else:
            out.append(a[i])
            i += 1
    return out^


def test_stdlib_when_old_is_nonempty() raises:
    for literal in [
        "",
        "a",
        "aa",
        "aaaaa",
        "ababa",
        "ééa\0β",
        "字字😂",
        "1234567890123456789",
    ]:
        var text = StringSpan(literal)
        for old in ["a", "aa", "aba", "é", "字", "\0", "x", "123"]:
            for new in ["", "z", "aaa", "🔥", "\0"]:
                var before = StringSpan(old)
                var after = StringSpan(new)
                var expected = text.replace(before, after)
                var actual = replace_bytes[8](
                    text.as_bytes(), before.as_bytes(), after.as_bytes()
                )
                assert_equal(String(from_utf8=Span(actual)), expected)


def test_empty_pattern_ownership_and_aliasing() raises:
    var data: List[UInt8] = [0, 255, 0, 255, 0]
    var snapshot = data.copy()
    var no_op = replace_bytes(data, Span(data)[:0], data)
    var got = replace_bytes[16](data, Span(data)[:2], Span(data)[1:])
    var expected: List[UInt8] = [255, 0, 255, 0, 255, 0, 255, 0, 0]
    assert_equal(data, snapshot)
    data.clear()
    assert_equal(no_op, snapshot)
    assert_equal(got, expected)


def test_precompiled_and_one_shot() raises:
    var seed = UInt64(20261224)
    for i in range(600):
        var data = List[UInt8]()
        var n = i % 131
        for _ in range(n + 80):
            seed = seed * 6364136223846793005 + 1442695040888963407
            data.append(UInt8((seed >> 40) % UInt64(1 + i % 19)))
        var offset = i % 9
        var a = Span(data)[offset : offset + n]
        var b = Span(data)[offset : offset + i % 71]
        var c = Span(data)[1 : 1 + i % 13]
        var p = BoyerMoorePattern(b)
        var expected = _model(a, b, c)
        comptime for w in [1, 8, 16, 32, 64]:
            assert_equal(replace_bytes[w](a, b, c), expected)
            assert_equal(replace_bytes[w](a, p, c), expected)


def test_dense_replacement_and_deletion() raises:
    var data = List[UInt8](length=1029, fill=0)
    var triple = Span(data)[:3]
    var replacement: List[UInt8] = [0, 0, 0, 1]
    var out = replace_bytes[32](data, triple, replacement)
    assert_equal(len(out), 1372)
    assert_equal(out[1371], 1)
    assert_equal(len(replace_bytes[16](data, triple, triple[:0])), 0)
    for len1 in range(133):
        var a = Span(data)[1 : len1 + 1]
        var changed = replace_bytes[64](a, triple[:1], Span(replacement)[3:])
        assert_equal(changed, List[UInt8](length=len1, fill=1))


def test_checked_output_length() raises:
    assert_equal(_replace_size(Int.max, 1, 1, Int.max), Int.max)
    assert_equal(_replace_size(9, 3, Int.max, 0), 9)
    assert_equal(_replace_size(4, 4, Int.max, 1), Int.max)
    with assert_raises(error=TextError.size_overflow):
        _ = _replace_size(Int.max, 1, 2, 1)
    with assert_raises(error=TextError.size_overflow):
        _ = _replace_size(4, 2, Int.max // 2 + 1, 2)


def test_short_pattern_masks_do_not_reuse_consumed_bytes() raises:
    for m in range(1, 10):
        var pattern = List[UInt8](length=m, fill=97)
        var p = BoyerMoorePattern(pattern)
        var replacement: List[UInt8] = [97, 98]
        var raw = List[UInt8](length=311, fill=97)
        raw[67] = 33
        raw[137] = 0
        for start in range(16):
            var data = Span(raw)[start : start + 269]
            var expected = _model(data, pattern, replacement)
            comptime for w in [1, 8, 16, 32, 64]:
                assert_equal(replace_bytes[w](data, p, replacement), expected)


def test_direct_short_matches_alias_the_input() raises:
    for m in range(1, 10):
        for step in [1, 2, 3, 5, 11]:
            var raw: List[UInt8] = [255]
            for i in range(207):
                raw.append(UInt8((i % step) * 23))
            var before = raw.copy()
            var data = Span(raw)[1:]
            var pattern = data[2 : 2 + m]
            var replacement = data[3 : 3 + 2 * m]
            var want = _model(data, pattern, replacement)
            comptime for width in [1, 8, 16, 32, 64]:
                assert_equal(
                    replace_bytes[width](data, pattern, replacement), want
                )
            assert_equal(raw, before)


def test_gaps_and_aliases_around_copy_boundaries() raises:
    for gap in [
        0,
        1,
        2,
        3,
        4,
        5,
        7,
        8,
        9,
        15,
        16,
        17,
        31,
        32,
        33,
        63,
        64,
        65,
        257,
    ]:
        var data: List[UInt8] = [187]
        for j in range(10):
            for i in range(gap):
                data.append(UInt8((i + j) % 255))
            data.append(255)
            data.append(0)
        var a = Span(data)[1:]
        var b = a[gap : gap + 2]
        var p = BoyerMoorePattern(b)
        for size in [0, 1, 2, 3, 4, 5, 7, 8, 9, 15, 16, 17, 31, 32, 33, 65]:
            var r = a[2 : 2 + min(size, len(a) - 2)]
            var want = _model(a, b, r)
            comptime for w in [1, 8, 16, 32, 64]:
                assert_equal(replace_bytes[w](a, b, r), want)
                assert_equal(replace_bytes[w](a, p, r), want)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
