from std.testing import (
    TestSuite,
    assert_equal,
    assert_true,
    assert_false,
    assert_raises,
)
from datastructures import DOTEndpoint, DOTPort, DOTError, read_dot_endpoint


def test_forms() raises:
    var bare = read_dot_endpoint('"a:b"')
    assert_equal(bare.name, String("a:b"))
    assert_false(Bool(bare.port))
    var blank = read_dot_endpoint('"":"" : ""')
    assert_equal(blank.name, String(""))
    assert_equal(blank.port.value().name, String(""))
    assert_equal(blank.port.value().compass.value(), String(""))
    for d in ["n", "ne", "e", "se", "s", "sw", "w", "nw", "c", "_", "other"]:
        var single = read_dot_endpoint("v:" + d)
        assert_equal(single.port.value().name, d)
        assert_false(Bool(single.port.value().compass))
        var e = read_dot_endpoint[16](
            String('"α" + ":z" : /*x*/ "edge" : ') + d
        )
        assert_equal(e.name, String("α:z"))
        assert_equal(e.port.value().name, String("edge"))
        assert_equal(e.port.value().compass.value(), d)
        var clone = e.copy()
        clone.port.value().name += "x"
        assert_equal(e.port.value().name, String("edge"))
    var direct = DOTEndpoint("a", DOTPort("b", None))
    assert_true(Bool(direct.port))


def _bad(text: StringSpan, i: Int) raises:
    with assert_raises(error=DOTError.syntax(i)):
        _ = read_dot_endpoint(text)


def test_missing() raises:
    _bad("", 0)
    _bad(":p", 0)
    _bad("a:", 2)
    _bad("a::w", 2)
    _bad("a:p:", 4)
    _bad("a:p:n:w", 5)
    _bad("a:edge", 2)
    _bad("a -> b", 2)
    _bad("a:x y", 4)
    _bad("α:;", 3)
    with assert_raises(error=DOTError.unterminated_string(2)):
        _ = read_dot_endpoint('a:"')


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
