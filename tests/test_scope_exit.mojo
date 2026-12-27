from std.testing import (
    TestSuite,
    assert_equal,
    assert_true,
    assert_false,
    assert_raises,
)
from datastructures import on_scope_exit


def test_normal_and_disarm() raises:
    var seen = List[Int]()

    def add() {mut seen}:
        seen.append(1)

    with on_scope_exit(add) as control:
        assert_true(control.active())
    assert_equal(len(seen), 1)
    with on_scope_exit(add) as control:
        control.disarm()
        assert_false(control.active())
        control.disarm()
    assert_equal(len(seen), 1)
    with assert_raises(contains="exit"):
        with on_scope_exit(add):
            raise Error("exit")
    assert_equal(len(seen), 2)


def test_move_and_last_use() raises:
    var count = 0

    def increment() {mut count}:
        count += 1

    var g = on_scope_exit(increment)
    var h = g^
    var i = h^
    assert_true(i.active())
    _ = i^
    assert_equal(count, 1)
    var off = on_scope_exit(increment)
    off.disarm()
    _ = off^
    assert_equal(count, 1)


def test_last_in_first_out() raises:
    var events = List[Int]()

    def outer() {mut events}:
        events.append(1)

    def inner() {mut events}:
        events.append(2)

    with on_scope_exit(outer):
        with on_scope_exit(inner):
            pass
    assert_equal(len(events), 2)
    assert_equal(events[0], 2)
    assert_equal(events[1], 1)


def test_one_shot_on_reentry_and_loop_exits() raises:
    var count = 0

    def add() {mut count}:
        count += 1

    var g = on_scope_exit(add)
    with g as state:
        assert_true(state.active())
    with g as state:
        assert_false(state.active())
    assert_false(g.active())
    _ = g^
    assert_equal(count, 1)
    for i in range(13):
        with on_scope_exit(add):
            if i == 10:
                break
            if i % 2 == 1:
                continue
    assert_equal(count, 12)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
