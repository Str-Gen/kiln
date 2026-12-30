"""Exercise the state flag independently of delivery and guard moves."""

from std.testing import TestSuite, assert_equal, assert_raises
from std.traits.deinitable import deinit
from datastructures import on_scope_exit, on_scope_success, on_scope_fail


def test_commands() raises:
    for code in range(6561):
        var count = 0

        def add() {mut count}:
            count += 1

        var source = on_scope_exit(add)
        var g = source^
        var expected = True
        var rest = code
        with g as state:
            var other = state
            for _ in range(8):
                var cmd = rest % 3
                rest //= 3
                if cmd == 1:
                    state.disarm()
                    expected = False
                elif cmd == 2:
                    other.arm()
                    expected = True
                assert_equal(state.active(), expected)
        assert_equal(g.active(), False)
        deinit(g^)
        assert_equal(count, Int(expected))


def test_reentry() raises:
    var count = 0

    def add() {mut count}:
        count += 1

    var g = on_scope_exit(add)
    for i in range(23):
        if i % 2 == 1:
            g.arm()
            g.arm()
        with g as state:
            assert_equal(state.active(), i == 0 or i % 2 == 1)
        assert_equal(g.active(), False)
    g.arm()
    var moved = g^
    deinit(moved^)
    assert_equal(count, 13)


def test_modes() raises:
    var events = List[Int]()

    def done() {mut events}:
        events.append(1)

    def rollback() {mut events}:
        events.append(2)

    var success = on_scope_success(done)
    var failure = on_scope_fail(rollback)
    with failure:
        with success:
            pass
    assert_equal(failure.active(), False)
    assert_equal(success.active(), False)
    failure.arm()
    success.arm()
    with assert_raises(contains="original"):
        with success:
            with failure as state:
                state.disarm()
                state.arm()
                raise Error("original")
    assert_equal(success.active(), False)
    assert_equal(failure.active(), False)
    success.arm()
    failure.arm()
    deinit(success^)
    deinit(failure^)
    assert_equal(events, [1, 2])


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
