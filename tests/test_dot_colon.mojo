from std.testing import TestSuite, assert_equal
from datastructures import DOTLexer, DOTTokenKind

comptime K = DOTTokenKind


def _check[w: Int]() raises:
    for pad in range(70):
        var head = String("x") * pad + "λ"
        var prefix = String('"') + head + ':" + "0" /*:*/'
        var text = prefix + ':"a:b"//:\n:sw'
        var cursor = DOTLexer(text)
        var a = cursor.next[w]()
        assert_equal(a.value, head + ":0")
        var copy = cursor.copy()
        var b = cursor.next[w]()
        assert_equal(b.kind, K.colon)
        assert_equal(b.start, prefix.byte_length())
        assert_equal(b.end, b.start + 1)
        assert_equal(b.value, String(":"))
        assert_equal(copy.next().start, b.start)
        assert_equal(cursor.next[w]().value, String("a:b"))
        var c = cursor.next[w]()
        assert_equal(c.kind, K.colon)
        assert_equal(c.start, text.rfind(":").value())
        assert_equal(cursor.next[w]().value, String("sw"))
        assert_equal(cursor.next[w]().kind, K.end)


def test_separators() raises:
    comptime for w in [1, 2, 4, 8, 16, 32, 64]:
        _check[w]()


def test_neighbors() raises:
    var cursor = DOTLexer("::->::--")
    for kind in [K.colon, K.colon, K.arrow, K.colon, K.colon, K.dash, K.end]:
        assert_equal(cursor.next().kind, kind)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
