from std.testing import (
    TestSuite,
    assert_equal,
    assert_raises,
    assert_true,
    assert_false,
)
from datastructures import StringPool, StringID


def collide(x: String) -> UInt64:
    return 0


def test_equivalence() raises:
    var pool = StringPool[collide]()
    var other = StringPool[collide]()
    var model = Dict[String, StringID]()
    for i in range(3000):
        var s = String((37 * i) % 219)
        var id = pool.intern(s)
        if s in model:
            assert_true(id == model[s])
        else:
            model[s] = id.copy()
        var saved = s.copy()
        s += "changed"
        assert_equal(pool.resolve(id), saved)
        assert_equal(len(pool), len(model))
    var a = pool.intern("a\0b")
    var b = other.intern("a\0b")
    assert_false(a == b)
    with assert_raises():
        _ = other.resolve(a)
    var moved = pool^
    assert_equal(moved.resolve(a), String("a\0b"))
    for s in model:
        assert_equal(moved.resolve(model[s]), s)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
