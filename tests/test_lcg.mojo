from std.testing import TestSuite, assert_equal, assert_true
from datastructures import RandomWordEngine, LinearCongruentialEngine


struct UserEngine(RandomWordEngine):
    comptime min_word = UInt64(0)
    comptime max_word = UInt64(3)
    var _state: UInt64

    def __init__(out self):
        self._state = 0

    def next_word(mut self) -> UInt64:
        var value = self._state
        self._state = (self._state + 1) % 4
        return value


def _next[E: RandomWordEngine](mut e: E) raises -> UInt64:
    var value = e.next_word()
    assert_true(E.min_word <= value <= E.max_word)
    return value


def test_small_and_golden() raises:
    var engine = LinearCongruentialEngine[48271, 0, 2147483647](1)
    for value in [UInt64(48271), 182605794, 1291394886, 1914720637, 2078669041]:
        assert_equal(_next(engine), value)
    engine.seed(0)
    assert_equal(engine.next_word(), UInt64(48271))
    var custom = UserEngine()
    for i in range(16):
        assert_equal(_next(custom), UInt64(i % 4))
    for seed in range(62):
        var e = LinearCongruentialEngine[3, 5, 31](UInt64(seed))
        var state = UInt64(seed % 31)
        for _ in range(128):
            state = (3 * state + 5) % 31
            assert_equal(_next(e), state)


def test_skip_and_copy() raises:
    for count in range(128):
        var a = LinearCongruentialEngine[48271, 0, 2147483647](20261223)
        var b = a
        for _ in range(count):
            _ = a.next_word()
        b.discard(UInt64(count))
        assert_equal(a.state(), b.state())
        assert_equal(a.next_word(), b.next_word())
    var a = LinearCongruentialEngine[
        6364136223846793005, 1442695040888963407, 0
    ](20261223)
    var b = a
    var state = UInt64(20261223)
    for _ in range(1024):
        state = state * 6364136223846793005 + 1442695040888963407
        assert_equal(a.next_word(), state)
    b.discard(1024)
    assert_equal(a.state(), b.state())
    a.discard(UInt64(1) << 40)
    a.discard(17)
    b.discard((UInt64(1) << 40) + 17)
    assert_equal(a.next_word(), b.next_word())


def _mod_add(a: UInt64, b: UInt64, m: UInt64) -> UInt64:
    return a - (m - b) if a >= m - b else a + b


def _mod_mul(a: UInt64, var b: UInt64, m: UInt64) -> UInt64:
    var value = UInt64(0)
    var factor = a
    while b != 0:
        if b & 1:
            value = _mod_add(value, factor, m)
        factor = _mod_add(factor, factor, m)
        b >>= 1
    return value


def test_wide_modulus() raises:
    var boundary = LinearCongruentialEngine[4294967295, 4294967295, 4294967296](
        4294967295
    )
    var state = UInt64(4294967295)
    for _ in range(128):
        state = (UInt64(4294967295) * state + 4294967295) & UInt64(4294967295)
        assert_equal(boundary.next_word(), state)
    comptime m = UInt64(18446744073709551557)
    comptime a = UInt64(6364136223846793005)
    comptime c = UInt64(1442695040888963407)
    var e = LinearCongruentialEngine[a, c, m](UInt64.max)
    var model = UInt64.max % m
    for _ in range(1024):
        model = _mod_add(_mod_mul(a, model, m), c, m)
        assert_equal(e.next_word(), model)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
