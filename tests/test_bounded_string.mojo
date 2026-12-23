from std.testing import (
    TestSuite,
    assert_equal,
    assert_raises,
    assert_true,
    assert_false,
)
from datastructures import BoundedString


def test_strings() raises:
    var z = BoundedString[0]()
    z.append("".as_bytes())
    with assert_raises():
        z.append("a".as_bytes())
    var s = BoundedString[8]()
    s.append("a\0bc".as_bytes())
    s.replace_slice(1, 2, 0, 4)
    var expected = String("aa\0bcbc")
    for i in range(len(s)):
        assert_equal(s[i], expected.as_bytes()[i])
    s.append("!".as_bytes())
    with assert_raises():
        s.replace(0, 0, "z".as_bytes())
    with assert_raises():
        s.erase(-1, 1)
    with assert_raises():
        _ = s.slice(1, 9)
    with assert_raises():
        _ = s[8]
    var snap = s.slice(1, 5)
    s.erase(0, 8)
    assert_equal(len(s), 0)
    assert_equal(snap[1], UInt8(0))


def test_list_model() raises:
    var s = BoundedString[32]()
    var model = List[UInt8]()
    var seed = UInt64(17)
    for i in range(2000):
        seed = seed * 6364136223846793005 + 1442695040888963407
        var a = Int(seed % UInt64(len(model) + 1))
        var b = a + Int((seed >> 8) % UInt64(len(model) - a + 1))
        var data = List[UInt8](length=i % 12, fill=UInt8(seed))
        if len(model) - (b - a) + len(data) > 32:
            with assert_raises():
                s.replace(a, b, Span(data))
        else:
            s.replace(a, b, Span(data))
            var next = List(model[:a])
            next.extend(Span(data))
            next.extend(model[b:])
            model = next^
        assert_equal(len(s), len(model))
        for j in range(len(model)):
            assert_equal(s[j], model[j])


def test_all_overlap_edits() raises:
    for size in range(9):
        var source = List[UInt8]()
        for i in range(size):
            source.append(UInt8(i * 35))
        var s = BoundedString[8]()
        s.append(Span(source))
        for a in range(size + 1):
            for b in range(a, size + 1):
                for i in range(size + 1):
                    for j in range(i, size + 1):
                        var actual = s.copy()
                        var expected = source.copy()
                        if size - (b - a) + j - i > 8:
                            with assert_raises():
                                actual.replace_slice(a, b, i, j)
                        else:
                            actual.replace_slice(a, b, i, j)
                            expected = List(source[:a])
                            expected.extend(source[i:j])
                            expected.extend(source[b:])
                        assert_equal(len(actual), len(expected))
                        for k in range(len(expected)):
                            assert_equal(actual[k], expected[k])


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
