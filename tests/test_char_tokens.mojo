"""Character-set tokenization with explicit kept and dropped separators."""
from std.collections import ImmSpan
from std.testing import TestSuite, assert_equal
from datastructures import (
    ByteRange,
    ByteSeparators,
    char_tokens,
    SeparatorPolicy,
    ByteSet,
)
from token_ranges import check_ranges


def _model(x: ImmSpan[UInt8, _], keep: Bool) -> List[ByteRange]:
    var result = List[ByteRange]()
    var start = 0
    for i in range(len(x)):
        if x[i] == 0 or x[i] == 255:
            if keep or start < i:
                result.append(ByteRange(start, i))
            if x[i] == 255:
                result.append(ByteRange(i, i + 1))
            start = i + 1
    if start < len(x) or (keep and len(x) > 0):
        result.append(ByteRange(start, len(x)))
    return result^


def _check[keep: Bool](x: ImmSpan[UInt8, _]) raises:
    var dropped: List[UInt8] = [0, 0]
    var kept: List[UInt8] = [255, 255]
    var sep = ByteSeparators(dropped, kept)
    var want = _model(x, keep)
    comptime for w in [1, 8, 16, 32, 64]:
        check_ranges(char_tokens[w, keep](x, sep.copy()), want)


def test_class_triples() raises:
    var cases = 1
    for n in range(9):
        for code in range(cases):
            var x: List[UInt8] = [99]
            var z = code
            for _ in range(n):
                x.append(UInt8(255 if z % 3 == 2 else z % 3))
                z //= 3
            _check[True](x[1:])
            _check[False](x[1:])
        cases *= 3


@fieldwise_init
struct _Edges(SeparatorPolicy):
    var end: UInt8

    def classify[
        w: Int
    ](self, x: SIMD[.uint8, w]) -> Tuple[SIMD[.bool, w], SIMD[.bool, w]]:
        return x.eq(0), x.eq(self.end)


def test_disjoint_and_overlapping_sets() raises:
    var data: List[UInt8] = [99]
    for i in range(259):
        data.append(UInt8(255 if i % 7 == 0 else i % 5))
    var dropped: List[UInt8] = [0, 255]
    var kept: List[UInt8] = [255]
    var both = ByteSeparators(dropped, kept)
    dropped.clear()
    kept.clear()
    for n in range(259):
        var x = data[1 : n + 1]
        comptime for empties in [False, True]:
            var expected = _model(x, empties)
            comptime for w in [1, 8, 16, 32, 64]:
                check_ranges(char_tokens[w, empties](x, both.copy()), expected)
                check_ranges(char_tokens[w, empties](x, _Edges(255)), expected)


def test_all_byte_memberships() raises:
    for step in [1, 2, 7, 11, 16, 29, 127, 255, 256]:
        var members = List[UInt8]()
        for j in range(0, 256, step):
            members.append(UInt8(j))
        var word = ByteSet(members)
        comptime for w in [1, 8, 16, 32, 64]:
            for base in range(0, 256, w):
                var x = SIMD[.uint8, w](0)
                for k in range(w):
                    x[k] = UInt8(base + k)
                var mask = word.matches[w](x)
                for k in range(w):
                    assert_equal(mask[k], (base + k) % step == 0)
                    assert_equal(mask[k], x[k] in word)


def test_stdlib_shared_split() raises:
    var sep = ByteSeparators(
        StringSpan(",").as_bytes(), StringSpan("").as_bytes()
    )
    for s in [",", ",a,,b,", "é,東京,β,🔥", "one,\x00,two", "a"]:
        var row = StringSpan(s)
        var expect = row.split(",")
        var count = 0
        for field in char_tokens[16, True](row.as_bytes(), sep.copy()):
            var bytes = row.as_bytes()[field.start : field.stop]
            assert_equal(String(from_utf8=bytes), String(expect[count]))
            count += 1
        assert_equal(count, len(expect))


def test_kept_pending_on_final_lane() raises:
    var x = List[UInt8](length=129, fill=1)
    x[63] = 255
    x[64] = 255
    x[128] = 255
    var iter = char_tokens[64, True](x, _Edges(255))
    assert_equal(next(iter), ByteRange(0, 63))
    assert_equal(next(iter), ByteRange(63, 64))
    assert_equal(next(iter), ByteRange(64, 64))
    assert_equal(next(iter), ByteRange(64, 65))
    assert_equal(next(iter), ByteRange(65, 128))
    assert_equal(next(iter), ByteRange(128, 129))
    assert_equal(next(iter), ByteRange(129, 129))


def test_drop_blocks_across_pending_boundaries() raises:
    var row = List[UInt8](length=521, fill=0)
    _check[True](row[1:])
    _check[False](row[1:])
    for i in [1, 32, 64, 129, 193, 288, 320, 415, 507, 520]:
        row[i] = UInt8(255 if i % 3 else 1)
        _check[False](row[1:])
        _check[True](row[1:])


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
