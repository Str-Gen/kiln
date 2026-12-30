"""Check lazy predicates before cleanup with success, failure and moves."""

from std.memory import ArcPointer
from std.testing import TestSuite, assert_equal, assert_raises
from std.traits.deinitable import deinit
from datastructures import on_scope_exit, on_scope_success, on_scope_fail


def test_lazy_and_reusable() raises:
    var live = ArcPointer(False)
    var events = ArcPointer(List[Int]())

    def ready() {live, events} -> Bool:
        events[].append(1)
        return live[]

    def act() {events}:
        events[].append(2)

    var pending = on_scope_exit(act, active=False, condition=ready)
    var g = pending^
    with g as state:
        assert_equal(state.active(), False)
    assert_equal(len(events[]), 0)
    g.arm()
    assert_equal(g.active(), True)
    assert_equal(len(events[]), 0)
    with g:
        pass
    assert_equal(g.active(), False)
    assert_equal(events[], [1])
    with g as state:
        state.arm()
        live[] = True
    assert_equal(events[], [1, 1, 2])
    g.arm()
    deinit(g^)
    assert_equal(events[], [1, 1, 2, 1, 2])


def test_modes() raises:
    var events = ArcPointer(List[Int]())

    def check() {events} -> Bool:
        events[].append(7)
        return True

    def success() {events}:
        events[].append(1)

    def failure() {events}:
        events[].append(2)

    with on_scope_success(success, condition=check):
        with on_scope_fail(failure, condition=check):
            pass
    with assert_raises(contains="original"):
        with on_scope_success(success, condition=check):
            with on_scope_fail(failure, condition=check):
                raise Error("original")
    deinit(on_scope_fail(failure, condition=check))
    deinit(on_scope_success(success, condition=check))
    assert_equal(events[], [7, 1, 7, 2])


def test_suppressed_action_preserves_error() raises:
    var checks = 0
    var actions = 0

    def disabled() {mut checks} -> Bool:
        checks += 1
        return False

    def apply() {mut actions}:
        actions += 1

    with assert_raises(contains="original"):
        with on_scope_fail(apply, condition=disabled):
            raise Error("original")
    with on_scope_exit(apply, condition=disabled) as state:
        state.disarm()
    assert_equal(checks, 1)
    assert_equal(actions, 0)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
