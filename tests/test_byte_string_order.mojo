"""Stable unsigned-byte permutations, variable lengths and projected keys."""
from std.testing import TestSuite, assert_equal
from std.collections import ImmSpan
from datastructures import byte_string_order, ByteStringKeys, apply_permutation


def _before(x: List[UInt8], y: List[UInt8]) -> Bool:
    for i in range(min(len(x), len(y))):
        if x[i] != y[i]:
            return x[i] < y[i]
    return len(x) < len(y)


def _check(keys: List[List[UInt8]]) raises:
    var guarded = List[List[UInt8]]()
    guarded.append(List[UInt8](length=3, fill=87))
    guarded.extend(keys.copy())
    guarded.append(List[UInt8](length=1, fill=0))
    var want = List[Int]()
    for i in range(len(keys)):
        want.append(i)

    def before(i: Int, j: Int) {keys} -> Bool:
        return _before(keys[i], keys[j])

    sort[stable=True](want, before)
    comptime for width in [1, 8, 16, 32, 64]:
        var actual = byte_string_order[width](Span(guarded)[1 : 1 + len(keys)])
        assert_equal(actual, want)
        var copied = keys.copy()
        apply_permutation(Span(copied), actual)
        for i in range(len(keys)):
            assert_equal(copied[i], keys[want[i]])
    for i in range(len(keys)):
        assert_equal(guarded[i + 1], keys[i])


def test_exhaustive_small_keys_and_stability() raises:
    var data = List[List[UInt8]]()
    _check(data)
    for n in range(6):
        var count = 1
        for _ in range(n):
            count *= 3
        for k in range(count):
            var x = List[UInt8]()
            var v = count - 1 - k
            for _ in range(n):
                x.append(UInt8(255 if v % 3 == 2 else v % 3))
                v //= 3
            data.append(x^)
        _check(data)
    var dup = data.copy()
    data.reverse()
    data.extend(dup^)
    _check(data)


def test_all_digits_and_distinct_termination() raises:
    var data = List[List[UInt8]]()
    for i in range(255, -1, -1):
        var a: List[UInt8] = [255, UInt8(i), 0]
        var b: List[UInt8] = [255, UInt8(i)]
        data.append(a^)
        data.append(b^)
    data.append(List[UInt8](length=1, fill=255))
    data.append(List[UInt8]())
    _check(data)


def test_equal_keys_and_partial_groups() raises:
    for n in [1, 7, 8, 9, 15, 16, 17, 31, 32, 33, 63, 64, 65, 257]:
        var data = List[List[UInt8]]()
        for i in range(n):
            var key = List[UInt8](length=n, fill=0)
            if i % 7:
                key.append(UInt8(i % 11))
            data.append(key^)
        _check(data)
    var identical = List[List[UInt8]](
        length=43, fill=List[UInt8](length=193, fill=255)
    )
    _check(identical)


def test_long_prefix_and_nested_prefixes() raises:
    var data = List[List[UInt8]]()
    for i in range(41):
        var key = List[UInt8](length=131073, fill=71)
        if i % 3 != 0:
            key.append(UInt8(255 - i))
        data.append(key^)
    _check(data)
    data.clear()
    for i in range(504, -1, -1):
        data.append(List[UInt8](length=i, fill=0))
    _check(data)


def test_strings_match_stable_stdlib_order() raises:
    var names: List[String] = [
        "ß",
        "A",
        "a",
        "A\x00",
        "\x00",
        "",
        "A",
        "aa",
        "東京都",
        "é",
        "é",
    ]
    for i in range(75):
        names.append(String(i % 13))
    var order = byte_string_order(names)
    var a = names.copy()
    apply_permutation(Span(a), order)
    sort[stable=True](names)
    assert_equal(a, names)


@fieldwise_init
struct _Suffixes(ByteStringKeys):
    var data: List[UInt8]

    def __len__(self) -> Int:
        return len(self.data) + 1

    def byte_count(self, index: Int) -> Int:
        return len(self.data) - index

    def load[width: Int](self, index: Int, offset: Int) -> SIMD[.uint8, width]:
        var x = SIMD[.uint8, width](0)
        comptime for lane in range(width):
            x[lane] = self.data[index + offset + lane]
        return x


def test_virtual_suffixes() raises:
    var a = List[UInt8]()
    a.extend(StringSpan("mississippi").as_bytes())
    var s = _Suffixes(a^)
    var want: List[Int] = [11, 10, 7, 4, 1, 0, 9, 8, 6, 3, 5, 2]
    assert_equal(byte_string_order[8](s), want)
    var b = List[UInt8](length=137, fill=42)
    var many = _Suffixes(b^)
    var order = byte_string_order[32](many)
    for i in range(len(order)):
        assert_equal(order[i], 137 - i)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
