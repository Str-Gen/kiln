"""Start guards inactive and move them through both exit kinds."""

from std.testing import TestSuite, assert_equal, assert_raises
from std.traits.deinitable import deinit
from datastructures import (
    ScopeControl,
    on_scope_exit,
    on_scope_success,
    on_scope_fail,
)


def _case[mode: Int](initial: Bool, action: Int, fail: Bool) raises:
    var calls = 0

    def body() raises {mut calls, initial, action, fail}:
        def inc() {mut calls}:
            calls += 1

        def check(state: ScopeControl[_]) raises {initial, action, fail}:
            assert_equal(state.active(), initial)
            if action == 1:
                state.arm()
            elif action == 2:
                state.disarm()
            if fail:
                raise Error("event")

        comptime if mode == 0:
            var g = on_scope_exit(inc, active=initial)
            var moved = g^
            with moved as state:
                check(state)
        elif mode == 1:
            var g = on_scope_success(inc, active=initial)
            var moved = g^
            with moved as state:
                check(state)
        else:
            var g = on_scope_fail(inc, active=initial)
            var moved = g^
            with moved as state:
                check(state)

    if fail:
        with assert_raises(contains="event"):
            body()
    else:
        body()
    var enabled = initial if action == 0 else action == 1
    assert_equal(calls, Int(enabled and (mode == 0 or (mode == 2) == fail)))


def test_combined() raises:
    comptime for mode in range(3):
        for start in range(2):
            for cmd in range(3):
                for fail in range(2):
                    _case[mode](Bool(start), cmd, Bool(fail))


def test_unused() raises:
    var calls = 0

    def inc() {mut calls}:
        calls += 1

    deinit(on_scope_exit(inc, active=False))
    deinit(on_scope_success(inc, active=False))
    deinit(on_scope_fail(inc, active=False))
    assert_equal(calls, 0)
    var pending = on_scope_exit(inc, active=False)
    pending.arm()
    deinit(pending^)
    assert_equal(calls, 1)
    deinit(on_scope_exit(inc))
    assert_equal(calls, 2)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
