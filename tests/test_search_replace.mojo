"""Direct prefix scans and independent search models."""

from std.testing import TestSuite, assert_equal, assert_true, assert_raises
from std.collections import ImmSpan, Deque
from datastructures import (
    WildcardPattern,
    rotation_offsets,
    z_array,
    SearchError,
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


def _rotate_model(a: ImmSpan[Int, _], b: ImmSpan[Int, _]) -> List[Int]:
    var out_data = List[Int]()
    if len(a) != len(b):
        return out_data^
    if not a:
        out_data.append(0)
        return out_data^
    var items = Deque[Int]()
    for x in a:
        items.append(x)
    for k in range(len(a)):
        var equal = True
        for j in range(len(a)):
            if items[j] != b[j]:
                equal = False
                break
        if equal:
            out_data.append(k)
        items.rotate(-1)
    return out_data^


def test_rotation_positions() raises:
    for n in range(8):
        for i in range(1 << n):
            var a = _word(n, i)
            for j in range(1 << n):
                var b = _word(n, j)
                assert_equal(rotation_offsets(a, b), _rotate_model(a, b))
            if n:
                assert_equal(len(rotation_offsets(a, a[: n - 1])), 0)
                assert_equal(len(rotation_offsets(a[: n - 1], a)), 0)
    var names: List[String] = ["a", "b", "a", "b"]
    var target: List[String] = ["b", "a", "b", "a"]
    var expected: List[Int] = [1, 3]
    assert_equal(rotation_offsets(names, target), expected)
    assert_equal(names[0], "a")


def test_rotations_periodic_budget() raises:
    var n = 65536
    var a = List[Int](capacity=n)
    var b = List[Int](capacity=n)
    for i in range(n):
        a.append(i % 4)
        b.append(4 + (i + 3) % 4)
    var calls = 0

    def equal(x: Int, y: Int) {mut calls} -> Bool:
        calls += 1
        return x % 4 == y % 4

    var offsets = rotation_offsets(a, b, equal)
    assert_true(calls <= 6 * n - 2)
    assert_equal(len(offsets), n // 4)
    for i in range(len(offsets)):
        assert_equal(offsets[i], 4 * i + 3)
    calls = 0
    assert_equal(len(rotation_offsets(a[:0], b, equal)), 0)
    assert_equal(calls, 0)


def _pattern_word(n: Int, var code: Int) -> String:
    var symbols: List[Int] = [97, 98, 63, 42, 92]
    var word = String()
    for _ in range(n):
        word.write(chr(symbols[code % 5]))
        code //= 5
    return word^


def _expand(p: ImmSpan[UInt8, _], text: ImmSpan[UInt8, _]) -> Bool:
    if not p:
        return len(text) == 0
    if p[0] == 42:
        for i in range(len(text) + 1):
            if _expand(p[1:], text[i:]):
                return True
        return False
    if not text:
        return False
    if p[0] == 92:
        return p[1] == text[0] and _expand(p[2:], text[1:])
    return (p[0] == 63 or p[0] == text[0]) and _expand(p[1:], text[1:])


def test_wildcards_exhaustive() raises:
    var texts = List[String]()
    var count = 1
    for n in range(4):
        for i in range(count):
            texts.append(_pattern_word(n, i))
        count *= 5
    count = 1
    for n in range(6):
        for i in range(count):
            var pattern = _pattern_word(n, i)
            var bytes = StringSpan(pattern).as_bytes()
            var j = n
            while j and bytes[j - 1] == 92:
                j -= 1
            if (n - j) % 2:
                with assert_raises(error=SearchError.dangling_escape(n - 1)):
                    _ = WildcardPattern(pattern)
                continue
            var compiled = WildcardPattern(pattern)
            for text in texts:
                assert_equal(
                    compiled.matches(text),
                    _expand(bytes, StringSpan(text).as_bytes()),
                )
        count *= 5


def test_wildcards_scalars_and_reuse() raises:
    var pattern = String("**é?\\*\\?\\\\***")
    var compiled = WildcardPattern(pattern)
    pattern = String("changed")
    assert_true(compiled.matches("é😀*?\\"))
    assert_true(compiled.matches("\0é\n*?\\rest"))
    assert_true(not compiled.matches("ée\u0301*?\\"))
    assert_true(WildcardPattern("?").matches("😀"))
    assert_true(not WildcardPattern("?").matches("e\u0301"))
    with assert_raises(error=SearchError.dangling_escape(4)):
        _ = WildcardPattern("😀\\")
    var prefix = WildcardPattern("é世*")
    var suffix = WildcardPattern("*é世")
    var inside = WildcardPattern("*é世*")
    var literal = WildcardPattern("é世")
    for text in [
        String("é世"),
        String("é世a"),
        String("bé世"),
        String("b世a"),
        String("aé世b"),
    ]:
        assert_equal(prefix.matches(text), text.startswith("é世"))
        assert_equal(suffix.matches(text), text.endswith("é世"))
        assert_equal(inside.matches(text), Bool(text.find("é世")))
        assert_equal(literal.matches(text), text == "é世")
    var stars = String()
    for _ in range(65539):
        stars.write("*")
    var all_text = WildcardPattern(stars)
    assert_equal(all_text.token_count(), 1)
    assert_true(all_text.matches(stars))


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
