"""Compare the rollback log with independent dictionary snapshots."""

from std.testing import TestSuite, assert_equal, assert_raises
from datastructures import DOTDefaults, DOTScope, DOTError, read_dot_attributes

comptime S = DOTScope
comptime D = Dict[String, String]


def test_groups_and_last_value() raises:
    var text = String(
        '/*z*/ [] [α = "é" ; x=2, x=red]["node"=a x="a"+"b",][""=""]'
    )
    var expected = D()
    expected["α"] = "é"
    expected["x"] = "ab"
    expected["node"] = "a"
    expected[""] = ""
    comptime for w in [1, 2, 4, 8, 16, 32, 64]:
        assert_equal(read_dot_attributes[w](text), expected)
    var d = DOTDefaults()
    d.apply(S.graph, expected)
    expected["x"] = "no"
    var g = d.attributes(S.graph)
    assert_equal(g["x"], String("ab"))
    assert_equal(len(d.attributes(S.node)), 0)
    assert_equal(len(d.attributes(S.edge)), 0)
    assert_equal(len(read_dot_attributes("[][]")), 0)


def test_failed_attributes() raises:
    var bad: List[String] = [
        "",
        "[",
        "[x]",
        "[x=]",
        "[,x=y]",
        "[x=y,,]",
        "[node=x]",
        "[x=NODE]",
        "[]a",
        "[x=y",
    ]
    var offset = [0, 1, 2, 3, 1, 5, 1, 3, 2, 4]
    for i in range(len(bad)):
        with assert_raises(error=DOTError.syntax(offset[i])):
            _ = read_dot_attributes(bad[i])


def test_nested_edits() raises:
    var d = DOTDefaults()
    var saved = List[D]()
    var model = D()
    var x = UInt32(20261230)
    for i in range(5000):
        x = x * 1664525 + 1013904223
        var k = String(Int(x) % 23)
        var v = String(i) if i % 7 else String()
        if x % 5 == 0 and len(saved) < 100:
            saved.append(model.copy())
            d.enter()
        elif x % 5 == 1 and saved:
            model = saved.pop()
            d.leave()
        else:
            d.set(S.node, k, v)
            model[k^] = v^
        assert_equal(d.depth(), len(saved))
        assert_equal(d.attributes(S.node), model)
    while saved:
        model = saved.pop()
        d.leave()
        assert_equal(d.attributes(S.node), model)
    with assert_raises(error=DOTError.no_parent()):
        d.leave()
    assert_equal(d.attributes(S.node), model)


def test_deep_settings_and_copy() raises:
    var d = DOTDefaults()
    d.set(S.edge, "k", "base")
    for i in range(20000):
        d.enter()
        d.set(S.edge, "k", "")
        d.set(S.edge, "k", String(i))
    var other = d.copy()
    for i in range(20000):
        var a = d.attributes(S.edge)
        assert_equal(a["k"], String(19999 - i))
        d.leave()
    var root = d.attributes(S.edge)
    assert_equal(root["k"], String("base"))
    assert_equal(other.depth(), 20000)
    var b = other.attributes(S.edge)
    assert_equal(b["k"], String(19999))


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
