"""Independent models and boundary checks for streaming algorithms."""

from std.iter import filter
from std.memory import ArcPointer, bitcast
from std.testing import TestSuite, assert_true, assert_equal, assert_raises
from std.collections import ImmSpan, Set
from datastructures import (
    ByteSet,
    compact_masked,
    transform_reduce,
    dot_product,
    Monoid,
    IntSum,
    IntMax,
    inclusive_scan,
    StreamError,
    segmented_inclusive_scan,
)


def _model(
    values: ImmSpan[Int, _], flags: ImmSpan[UInt8, _], seed: Int
) -> List[Int]:
    var result = List[Int]()
    for i in range(len(values)):
        var start = i
        while start and flags[start] == 0:
            start -= 1
        var total = seed
        for j in range(start, i + 1):
            total += values[j]
        result.append(total)
    return result^


def test_segment_masks() raises:
    for n in range(13):
        var values = List[Int]()
        for j in range(n):
            values.append((7 * j + 5) % 13 - 6)
        for mask in range(1 << n):
            var flags = List[UInt8]()
            for i in range(n):
                flags.append(UInt8(255 if (mask >> i) & 1 else 0))
            var expected = _model(values, flags, -7)
            var result = segmented_inclusive_scan[IntSum](values, flags, -7)
            assert_equal(result, expected)
            comptime for w in [2, 4, 8, 16]:
                assert_equal(
                    segmented_inclusive_scan[IntSum, w](values, flags, -7),
                    expected,
                )
            if not mask:
                assert_equal(result, inclusive_scan[IntSum](values, -7))


struct _Join(Monoid):
    comptime Value = String

    @staticmethod
    def identity() -> String:
        return String()

    @staticmethod
    def combine(a: String, b: String) -> String:
        return a + b


def test_segment_ownership_and_order() raises:
    var input: List[String] = ["a", "b", "bc", "c", "d", "e"]
    var reset: List[UInt8] = [0, 0, 1, 128, 0, 0]
    var seed = String(">")
    var expected: List[String] = [">a", ">ab", ">bc", ">c", ">cd", ">cde"]
    var out_data = segmented_inclusive_scan[_Join, 4](input, reset, seed)
    input[0] = "changed"
    assert_equal(out_data, expected)
    out_data[3] = "discarded"
    assert_equal(input[3], String("c"))
    assert_equal(seed, String(">"))
    assert_equal(out_data[5], String(">cde"))
    var nums: List[Int] = [4, 3, -2, 7, 2, 9]
    var peaks = segmented_inclusive_scan[IntMax](nums, reset)
    for i in range(len(nums)):
        var j = i
        while j and reset[j] == 0:
            j -= 1
        var copy = List[Int]()
        for v in nums[j : i + 1]:
            copy.append(v)
        sort(copy)
        assert_equal(peaks[i], copy[len(copy) - 1])


def test_segment_lengths() raises:
    var x: List[Int] = [1, 2]
    var flags: List[UInt8] = [0, 1]
    with assert_raises(error=StreamError.length_mismatch()):
        _ = segmented_inclusive_scan[IntSum](x, flags[:1])
    with assert_raises(error=StreamError.length_mismatch()):
        _ = segmented_inclusive_scan[IntSum](x[:1], flags)


def test_segment_blocks_and_tails() raises:
    var values = List[Int]()
    var flags = List[UInt8]()
    var state = UInt64(20261222)
    for i in range(144):
        state = state * 6364136223846793005 + 1442695040888963407
        values.append(Int(state >> 58) - 32)
        flags.append(
            UInt8(state >> 56) if i // 32 == 1
            or (i >= 64 and state >> 61 == 0) else 0
        )
    for n in range(128):
        var start = n % 16
        var a = values[start : start + n]
        var b = flags[15 - start : 15 - start + n]
        var expected = _model(a, b, 13)
        comptime for w in [1, 2, 4, 8, 16]:
            assert_equal(
                segmented_inclusive_scan[IntSum, w](a, b, 13), expected
            )
    var extremes: List[Int] = [Int.max, 1, -1, 1, 1, Int.max, 1, -1]
    var reset: List[UInt8] = [0, 0, 0, 0, 25, 0, 0, 0]
    var expected = _model(extremes, reset, -2)
    comptime for w in [1, 2, 4, 8, 16]:
        assert_equal(
            segmented_inclusive_scan[IntSum, w](extremes, reset, -2), expected
        )
    assert_true(expected[6] == Int.max)


def test_paired_order() raises:
    var indices: List[Int] = [2, 0, 1, 3]
    var names: List[String] = ["r", "a", "b", "t"]
    var calls = ArcPointer[String](String())

    def pair(x: Int, s: String) {calls} -> String:
        calls[].write(x)
        return s + String(x)

    def join(acc: String, s: String) {calls} -> String:
        calls[].write(".")
        return acc + s

    var result = transform_reduce(indices, names, String("#"), pair, join)
    assert_equal(result, String("#r2a0b1t3"))
    assert_equal(calls[], String("2.0.1.3."))
    names[0] = "changed"
    assert_equal(result, String("#r2a0b1t3"))
    assert_equal(
        transform_reduce(indices[:0], names[:0], String("old"), pair, join),
        String("old"),
    )
    with assert_raises(error=StreamError.length_mismatch()):
        _ = transform_reduce(indices[:3], names, String("#"), pair, join)
    assert_equal(calls[], String("2.0.1.3."))


def test_paired_materialization() raises:
    var a = List[Int]()
    var b = List[UInt8]()
    var state = UInt64(20261222)
    for _ in range(258):
        var terms = List[Int]()
        for x, y in zip(a, b):
            terms.append(x - Int(y))
        var acc = String("P")
        for t in terms:
            acc.write("|", t)

        def pair(x: Int, y: UInt8) -> Int:
            return x - Int(y)

        def join(acc: String, t: Int) -> String:
            return acc + "|" + String(t)

        assert_equal(transform_reduce(a, b, String("P"), pair, join), acc)
        state = state * 6364136223846793005 + 1442695040888963407
        a.append(Int(state >> 55))
        b.append(UInt8(state >> 16))


def test_dot_order() raises:
    var a: List[Float64] = [1e16, 1, -1e16, 1]
    var b: List[Float64] = [1, 1, 1, 1]
    assert_equal(dot_product(a, b), Float64(1))
    assert_equal(dot_product(b, b, -4), Float64(0))
    assert_equal(dot_product(a[:0], b[:0], -7), Float64(-7))
    with assert_raises(error=StreamError.length_mismatch()):
        _ = dot_product(a, b[:3])
    # The two rounded products are both units with opposite signs.
    var p = Float64(1) + Float64(1) / 134217728
    var q = Float64(1) - Float64(1) / 134217728
    var c: List[Float64] = [-1, p]
    var d: List[Float64] = [1, q]
    assert_equal(dot_product(c, d), Float64(0))


def _lane_model(
    a: ImmSpan[Float64, _], b: ImmSpan[Float64, _], seed: Float64, width: Int
) -> Float64:
    var products = List[Float64]()
    for x, y in zip(a, b):
        products.append(x * y)
    var total = seed
    var blocks = len(a) // width if width > 1 else 0
    if blocks:
        for i in range(width):
            var acc = Float64(0)
            for k in range(blocks):
                acc += products[k * width + i]
            total += acc
    for j in range(blocks * width, len(a)):
        total += products[j]
    return total


def test_reordered_dot() raises:
    var a: List[Float64] = [1e16, 1, -1e16, 1]
    var b: List[Float64] = [1, 1, 1, 1]
    assert_equal(dot_product[2](a, b), Float64(2))
    assert_equal(dot_product[4](a, b), Float64(1))
    with assert_raises(error=StreamError.length_mismatch()):
        _ = dot_product[4](a[:3], b)
    var state = UInt64(20261222)
    for _ in range(271):
        state = state * 6364136223846793005 + 1442695040888963407
        a.append(Float64(Int(state >> 39) - 16777216) / 113)
        b.append(Float64(Int((state >> 8) & 65535) - 32768) / 17)
    for n in range(259):
        var x = a[1 : 1 + n]
        var start = n % 16
        var y = b[start : start + n]
        var seed = Float64(-0.0) if n == 0 else Float64(0.125)
        comptime for w in [1, 2, 4, 8, 16]:
            var actual = dot_product[w](x, y, seed)
            assert_equal(
                bitcast[.uint64](actual),
                bitcast[.uint64](_lane_model(x, y, seed, w)),
            )


def _compact_check[
    width: Int
](
    a: ImmSpan[Int, _], flags: ImmSpan[UInt8, _], start: Int, capacity: Int
) raises:
    var indices = List[Int]()
    for i in range(start, len(a)):
        indices.append(i)
    var selected = List[Int]()
    for j in filter(indices, lambda (i: Int) {flags} -> Bool: flags[i] != 0):
        selected.append(j)
    var dest = List[Int](length=capacity + 2, fill=-6)
    var (pos, count) = compact_masked[width](
        a, flags, dest[1 : capacity + 1], start
    )
    assert_equal(count, min(len(selected), capacity))
    assert_equal(pos, len(a) if count == len(selected) else selected[count])
    assert_equal(dest[0], -6)
    for k in range(capacity + 1):
        assert_equal(dest[k + 1], a[selected[k]] if k < count else -6)
    var tail = List[Int](length=len(a), fill=-1)
    var (end, remaining) = compact_masked[width](a, flags, tail, pos)
    assert_equal(end, len(a))
    assert_equal(remaining + count, len(selected))
    for k in range(remaining):
        assert_equal(tail[k], a[selected[count + k]])


def test_all_compaction_masks_and_capacities() raises:
    for n in range(11):
        var a = List[Int]()
        for i in range(n):
            a.append(10 + 3 * i)
        for mask in range(1 << n):
            var flags = List[UInt8]()
            for i in range(n):
                flags.append(UInt8(1 + i if (mask >> i) & 1 else 0))
            for capacity in range(n + 2):
                comptime for w in [1, 8, 16, 32, 64]:
                    _compact_check[w](a, flags, 0, capacity)


def test_compaction_failure_and_ownership() raises:
    var a: List[String] = ["one", "two", "three", "four"]
    var b: List[UInt8] = [255, 0, 128, 0]
    var dest: List[String] = ["old", "keep", "more"]
    var before = dest.copy()
    with assert_raises(error=StreamError.length_mismatch()):
        _ = compact_masked(a, b[:3], dest)
    for invalid in [-1, 5, Int.max]:
        with assert_raises(error=StreamError.invalid_start()):
            _ = compact_masked(a, b, dest, invalid)
    assert_equal(dest, before)
    var (pos, n) = compact_masked(a, b, dest, 1)
    assert_equal(pos, 4)
    assert_equal(n, 1)
    a[2] = "replaced"
    assert_equal(dest[0], String("three"))
    assert_equal(dest[1], String("keep"))
    assert_equal(dest[2], String("more"))
    var (at, count) = compact_masked(a, b, dest[:0], 1)
    assert_equal(at, 2)
    assert_equal(count, 0)


def test_compaction_blocks_and_resume() raises:
    var values = List[Int]()
    var flags = List[UInt8]()
    var state = UInt64(20261222)
    for i in range(321):
        state = state * 6364136223846793005 + 1442695040888963407
        values.append(3 * i + 1)
        flags.append(
            UInt8(
                255 if i
                < 75 else 0 if i
                < 142 else state >> 56 if state >> 63 else 0
            )
        )
    for n in range(259):
        var offset = n % 63
        var a = values[offset : n + offset]
        var b = flags[1 : 1 + n]
        var start = (13 * n) % (n + 1)
        for capacity in [0, 1, 7, 8, 31, 62, 64, n]:
            comptime for w in [1, 8, 16, 32, 64]:
                _compact_check[w](a, b, start, capacity)


@fieldwise_init
struct _Ticket(Copyable, Movable):
    var value: Int
    var copies: ArcPointer[Int]
    var drops: ArcPointer[Int]

    def __init__(out self, *, copy: Self):
        self.value = copy.value
        self.copies = copy.copies.copy()
        self.drops = copy.drops.copy()
        self.copies[] += 1

    def __deinit__(deinit self):
        self.drops[] += 1


def _check_ticket_lifetimes(
    copies: ArcPointer[Int], drops: ArcPointer[Int]
) raises:
    var source = List[_Ticket]()
    var out_data = List[_Ticket]()
    var flags = List[UInt8]()
    for i in range(35):
        source.append(_Ticket(i, copies.copy(), drops.copy()))
        flags.append(UInt8(i < 16 or i % 2 == 0))
    for i in range(21):
        out_data.append(_Ticket(-i, copies.copy(), drops.copy()))
    var (next, count) = compact_masked[16](source, flags, out_data)
    assert_equal(next, 26)
    assert_equal(count, 21)
    assert_equal(copies[], 21)
    assert_equal(drops[], 21)
    assert_equal(out_data[20].value, 24)
    assert_equal(source[26].value, 26)


def test_compaction_copy_and_drop() raises:
    var copies = ArcPointer[Int](0)
    var drops = ArcPointer[Int](0)
    _check_ticket_lifetimes(copies, drops)
    assert_equal(copies[], 21)
    assert_equal(drops[], 56 + 21)


def _nested_find(
    data: ImmSpan[UInt8, _], needles: ImmSpan[UInt8, _], start: Int
) -> Optional[Int]:
    for i in range(start, len(data)):
        for b in needles:
            if data[i] == b:
                return i
    return None


def test_single_byte_queries() raises:
    var all_bytes = List[UInt8]()
    for i in range(256):
        all_bytes.append(UInt8((i * 71) % 256))
    for k in range(256):
        var one: List[UInt8] = [UInt8(k), UInt8(k)]
        var matcher = ByteSet(one)
        assert_equal(len(matcher), 1)
        one[0] = 0
        one[1] = 0
        for b in all_bytes:
            assert_equal(b in matcher, b == UInt8(k))
        for start in range(257):
            var expected = all_bytes.try_index(UInt8(k), start=start)
            comptime for w in [1, 8, 16, 32, 64]:
                assert_equal(matcher.find_first[w](all_bytes, start), expected)


def test_byte_sets_against_nested_model() raises:
    var data = List[UInt8]()
    var state = UInt64(20261222)
    for _ in range(401):
        state = state * 6364136223846793005 + 1442695040888963407
        data.append(UInt8(state >> 56))
    for n in [0, 1, 2, 3, 7, 15, 16, 31, 32, 63, 64, 127, 128, 255, 256, 512]:
        var needles = List[UInt8]()
        var unique = Set[UInt8]()
        for k in range(n):
            var value = UInt8((k * 73 + 255) % 256)
            needles.append(value)
            unique.add(value)
        var matcher = ByteSet(needles)
        assert_equal(len(matcher), len(unique))
        for k in range(256):
            assert_equal(UInt8(k) in matcher, UInt8(k) in unique)
        for size in range(322):
            var offset = size % 64
            var window = data[offset : offset + size]
            var start = size // 3
            var expected = _nested_find(window, needles, start)
            comptime for w in [1, 8, 16, 32, 64]:
                assert_equal(matcher.find_first[w](window, start), expected)
        for start in [-1, 402, Int.max]:
            with assert_raises(error=StreamError.invalid_start()):
                _ = matcher.find_first(data, start)


def test_byte_set_full_block_extremes() raises:
    for size in [8, 16, 32, 64]:
        var bytes = List[UInt8](length=size + 2, fill=16)
        var needles: List[UInt8] = [0, 255, 1, 15, 32, 48, 127, 254]
        var matcher = ByteSet(needles)
        for k in range(size):
            bytes[1 + k] = 255
            comptime for w in [1, 8, 16, 32, 64]:
                var result = matcher.find_first[w](bytes[1 : size + 1])
                assert_equal(result, Optional[Int](k))
            bytes[1 + k] = 16


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
