from std.testing import TestSuite, assert_equal, assert_true
from datastructures import (
    XorCombineEngine,
    LinearCongruentialEngine,
    MT19937,
    RandomWordEngine,
)


def _model[
    E1: RandomWordEngine & Copyable & Deinitable,
    E2: RandomWordEngine & Copyable & Deinitable,
    //,
    s1: Int,
    s2: Int,
](var a: E1, var b: E2) raises:
    var engine = XorCombineEngine[E1, E2, s1, s2](a.copy(), b.copy())
    for _ in range(1024):
        var expected = (a.next_word() << UInt64(s1)) ^ (
            b.next_word() << UInt64(s2)
        )
        var value = engine.next_word()
        assert_equal(value, expected)
        assert_true(value <= XorCombineEngine[E1, E2, s1, s2].max_word)
    var copy = engine.copy()
    copy.discard(123)
    for _ in range(123):
        _ = engine.next_word()
    for _ in range(128):
        assert_equal(copy.next_word(), engine.next_word())


def test_model() raises:
    comptime E = LinearCongruentialEngine[
        6364136223846793005, 1442695040888963407, 0
    ]
    _model[0, 0](E(1), E(2))
    _model[63, 1](E(0), MT19937(1))
    _model[2, 5](LinearCongruentialEngine[3, 5, 31](1), MT19937(2))


def test_same_stream_and_draw_count() raises:
    var a = XorCombineEngine[MT19937, MT19937, 3, 3](MT19937(1), MT19937(1))
    var model = MT19937(1)
    for _ in range(128):
        assert_equal(a.next_word(), UInt64(0))
        _ = model.next_word()
    var first = a.first().copy()
    var second = a.second().copy()
    var expected = model.next_word()
    assert_equal(first.next_word(), expected)
    assert_equal(second.next_word(), expected)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
