"""Direct prefix scans and independent search models."""

from std.testing import TestSuite, assert_equal, assert_true, assert_raises
from std.collections import ImmSpan, Deque
from datastructures import (
    TextEdit,
    apply_text_edits,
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
    assert_true(not compiled.matches(pattern))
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


def _wildcard_rows(pattern: List[Int], text: List[Int]) -> Bool:
    # Reachable pattern positions after each scalar. -1 is '?', -2 is '*'.
    var row = List[Bool](length=len(pattern) + 1, fill=False)
    row[0] = True
    for j in range(len(pattern)):
        row[j + 1] = row[j] and pattern[j] == -2
    for value in text:
        var next = List[Bool](length=len(pattern) + 1, fill=False)
        for j in range(len(pattern)):
            if pattern[j] == -2:
                next[j + 1] = next[j] or row[j + 1]
            else:
                next[j + 1] = row[j] and pattern[j] in (-1, value)
        row = next^
    return row[len(pattern)]


def test_wildcards_long_repetitive_pieces() raises:
    # Few distinct scalars of every UTF-8 width make long partial matches.
    var alphabet: List[Int] = [97, 0xE9, 0x4E16, 0x1F600]
    var seed = UInt64(8301)

    def draw(bound: Int) {mut seed} -> Int:
        seed = seed * 6364136223846793005 + 1442695040888963407
        return Int((seed >> 33) % UInt64(bound))

    var hits = 0
    for trial in range(6000):
        var symbols = 1 + trial % 4
        var tokens = List[Int]()
        var pattern = String()
        for _ in range(draw(14)):
            var kind = draw(8)
            if kind == 0:
                tokens.append(-1)
                pattern.write("?")
            elif kind <= 2:
                tokens.append(-2)
                pattern.write("*")
            else:
                var value = alphabet[draw(symbols)]
                tokens.append(value)
                pattern.write(chr(value))
        var compiled = WildcardPattern(pattern)
        for _ in range(4):
            var values = List[Int]()
            var text = String()
            for _ in range(draw(24)):
                var value = alphabet[draw(symbols)]
                values.append(value)
                text.write(chr(value))
            var expected = _wildcard_rows(tokens, values)
            hits += Int(expected)
            assert_equal(compiled.matches(text), expected)
    assert_true(1000 < hits and hits < 23000)
    # Overlapping fixed ends, and long borders that fail at the last symbol.
    assert_true(not WildcardPattern("aba*ba").matches("abab"))
    assert_true(WildcardPattern("aba*ba").matches("ababa"))
    var run = String("é") * 5000
    assert_true(WildcardPattern("*" + run + "*").matches(run))
    assert_true(not WildcardPattern("*" + run + "a*").matches(run + run))
    assert_true(WildcardPattern("*" + run + "a*").matches(run + run + "a"))
    assert_true(not WildcardPattern("*" + run + "?*").matches(run))


def _spliced(source: String, edits: ImmSpan[TextEdit, _]) -> String:
    var current = source.copy()
    for i in range(len(edits) - 1, -1, -1):
        ref edit = edits[i]
        var changed = String()
        changed.write(StringSpan(current)[byte = : edit.start])
        changed.write(edit.replacement)
        changed.write(StringSpan(current)[byte = edit.stop :])
        current = changed^
    return current^


def test_edits_exhaustive() raises:
    for n in range(9):
        var source = String()
        for i in range(n):
            source.write(chr(97 + i))
        for a in range(n + 1):
            for b in range(a, n + 1):
                for c in range(b, n + 1):
                    for d in range(c, n + 1):
                        for op in range(3):
                            var edits = List[TextEdit]()
                            edits.append(
                                TextEdit(a, b, String("é" if op else ""))
                            )
                            edits.append(
                                TextEdit(c, d, String("😀\0" if op != 1 else ""))
                            )
                            var expected = _spliced(source, edits)
                            var text = source.copy()
                            apply_text_edits(
                                text, edits, expected.byte_length()
                            )
                            assert_equal(text, expected)
                            if expected.byte_length():
                                var guarded = source.copy()
                                with assert_raises(
                                    error=SearchError.output_limit()
                                ):
                                    apply_text_edits(
                                        guarded,
                                        edits,
                                        expected.byte_length() - 1,
                                    )
                                assert_equal(guarded, source)
    var text = String("hé😀")
    var edits: List[TextEdit] = [
        TextEdit(1, 1, "A"),
        TextEdit(1, 1, "B"),
        TextEdit(1, 3, "C"),
        TextEdit(3, 7, ""),
        TextEdit(7, 7, "!"),
    ]
    apply_text_edits(text, edits)
    assert_equal(text, "hABC!")
    text = String("cat cat cat")
    var expected = text.replace("cat", "dog")
    edits.clear()
    for pos in [0, 4, 8]:
        edits.append(TextEdit(pos, pos + 3, "dog"))
    apply_text_edits(text, edits)
    assert_equal(text, expected)


def test_edits_rejection() raises:
    var text = String("aé😀b")
    var edits = List[TextEdit]()
    apply_text_edits(text, edits)
    assert_equal(text, "aé😀b")
    with assert_raises(error=SearchError.output_limit()):
        apply_text_edits(text, edits, -1)
    edits.append(TextEdit(0, 1, "gone"))
    for bad in [
        TextEdit(-1, 0, ""),
        TextEdit(0, 0, ""),
        TextEdit(2, 3, ""),
        TextEdit(1, 2, ""),
        TextEdit(3, 4, ""),
        TextEdit(5, 5, ""),
        TextEdit(7, 3, ""),
        TextEdit(8, 9, ""),
        TextEdit(Int.max, Int.max, ""),
    ]:
        edits.append(bad.copy())
        with assert_raises(error=SearchError.invalid_edit(1)):
            apply_text_edits(text, edits)
        assert_equal(text, "aé😀b")
        _ = edits.pop()
    edits.clear()
    edits.append(TextEdit(0, 8, ""))
    apply_text_edits(text, edits, 0)
    assert_equal(text, "")


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
