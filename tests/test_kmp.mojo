from std.testing import assert_equal, assert_false, assert_true, TestSuite
from std.collections import Span
from datastructures import (
    KMPPattern,
    KMPStringPattern,
    compute_prefix_function,
)


def naive_matches[
    T: Copyable & Deinitable & Equatable
](corpus: List[T], pattern: List[T]) -> List[Int]:
    var result = List[Int]()
    for start in range(len(corpus) - len(pattern) + 1):
        var matches = True
        for j in range(len(pattern)):
            if corpus[start + j] != pattern[j]:
                matches = False
                break
        if matches:
            result.append(start)
    return result^


def binary_sequence(bits: Int, length: Int) -> List[Int]:
    var result = List[Int]()
    for i in range(length):
        result.append((bits >> i) & 1)
    return result^


def test_exhaustive_binary_model() raises:
    for m in range(6):
        for pattern_bits in range(1 << m):
            var pattern = binary_sequence(pattern_bits, m)
            var compiled = KMPPattern[Int](pattern)
            assert_equal(len(compiled), m)
            for n in range(8):
                for corpus_bits in range(1 << n):
                    var corpus = binary_sequence(corpus_bits, n)
                    var expected = naive_matches(corpus, pattern)
                    assert_equal(compiled.find_all(corpus), expected)
                    var first = compiled.find_first(corpus)
                    assert_equal(Bool(first), len(expected) > 0)
                    if first:
                        assert_equal(first.value(), expected[0])


def test_utf8_and_boundaries() raises:
    assert_equal(KMPStringPattern("ana").find_all("banana"), [1, 3])
    assert_equal(KMPStringPattern("aaa").find_all("aaaaa"), [0, 1, 2])
    assert_equal(KMPStringPattern("é").find_all("é🙂é"), [0, 6])
    assert_equal(len(KMPStringPattern("🙂")), 4)
    assert_equal(KMPStringPattern("").find_all("é"), [0, 1, 2])
    assert_equal(KMPStringPattern("").find_all(""), [0])
    assert_equal(KMPStringPattern("").find_first("").value(), 0)
    assert_false(KMPStringPattern("x").find_first(""))
    assert_false(KMPStringPattern("é").find_first("é"))
    assert_equal(KMPStringPattern("\0b").find_all("a\0b\0b"), [1, 3])
    assert_equal(KMPStringPattern("end").find_first("the end").value(), 4)
    var source = String("needle")
    var compiled = KMPStringPattern(source)
    source = "changed"
    assert_equal(source, "changed")
    var copied = compiled.copy()
    assert_equal(copied.find_first("needle").value(), 0)


def test_owned_elements_views_and_results() raises:
    var pattern = List[String](capacity=4096)
    pattern.append("a")
    pattern.append("bb")
    var compiled = KMPPattern[String](Span(pattern))
    var copied = compiled.copy()
    pattern[0] = "changed"
    var corpus: List[String] = ["a", "bb", "a", "bb"]
    var view = Span(corpus)
    assert_equal(compiled.find_all(view), [0, 2])
    assert_equal(copied.find_first(view).value(), 0)
    var result = copied.find_all(view)
    result[0] = 99
    assert_equal(copied.find_all(view), [0, 2])
    assert_true(compiled._pattern.capacity() < 4096)
    assert_equal(corpus[0], "a")
    assert_equal(compiled.find_first(view[1:]).value(), 1)


def test_long_fallback_chains() raises:
    var corpus = List[Int](length=20000, fill=1)
    var pattern = List[Int](length=1000, fill=1)
    pattern[999] = 2
    var compiled = KMPPattern[Int](pattern)
    assert_false(compiled.find_first(corpus))
    assert_equal(len(compiled.find_all(corpus)), 0)
    corpus[19999] = 2
    assert_equal(compiled.find_all(corpus), [19000])
    var periodic = KMPStringPattern("ababaca")
    assert_equal(periodic.find_all("ababababacababaca"), [4, 10])


def test_prefix_function_model() raises:
    for m in range(11):
        for bits in range(1 << m):
            var pattern = binary_sequence(bits, m)
            var table = compute_prefix_function(Span(pattern))
            assert_equal(len(table), m)
            for i in range(m):
                var longest = 0
                for k in range(1, i + 1):
                    var equal = True
                    for j in range(k):
                        equal = equal and pattern[j] == pattern[i + 1 - k + j]
                    if equal:
                        longest = k
                assert_equal(table[i], longest)
            var compiled = KMPPattern[Int](pattern)
            assert_equal(len(compiled.prefix_function()), m)
            for i in range(m):
                assert_equal(compiled.prefix_function()[i], table[i])
    # The example pattern of CLRS 32.4.
    assert_equal(
        compute_prefix_function(StringSpan("ababaca").as_bytes()),
        [0, 0, 1, 2, 3, 0, 1],
    )


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
