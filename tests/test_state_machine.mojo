from std.testing import (
    TestSuite,
    assert_equal,
    assert_true,
    assert_false,
    assert_raises,
)
from datastructures import StateMachine, StateError, DispatchStatus
from chart_actions import Actions


def test_table_trace_and_self_transitions() raises:
    var machine = StateMachine(Actions())
    for i in range(7):
        assert_equal(machine.add_state(), i)
    for i in range(7):
        for j in range(3):
            assert_equal(machine.connect(i, j, (i * 5 + j) % 7), 3 * i + j)
    machine.start(0)
    var state = 0
    var s = UInt64(20261227)
    for _ in range(10001):
        s = s * 6364136223846793005 + 1442695040888963407
        var event = Int((s >> 17) % 4)
        machine.actions.log.clear()
        var report = machine.dispatch(event)
        if event == 3:
            assert_equal(report.status, DispatchStatus.unhandled)
            assert_equal(len(machine.actions.log), 1)
            assert_equal(machine.actions.log[0], 503)
        else:
            assert_equal(report.status, DispatchStatus.transitioned)
            var next = (5 * state + event) % 7
            var expected = [200 + state, 300 + 3 * state + event, 100 + next]
            assert_equal(machine.actions.log, expected)
            state = next
        assert_equal(machine.state().value(), state)
        assert_equal(report.replayed, 0)
    machine.stop()
    assert_false(Bool(machine.state()))
    assert_equal(machine.actions.log[len(machine.actions.log) - 1], 200 + state)


def test_configuration_and_restart() raises:
    with assert_raises(error=StateError.invalid_capacity):
        _ = StateMachine(Actions(), capacity=-1)
    var machine = StateMachine(Actions())
    with assert_raises(contains="not_started"):
        _ = machine.dispatch(0)
    var a = machine.add_state()
    var b = machine.add_state()
    with assert_raises(error=StateError.invalid_state):
        _ = machine.add_state(-1)
    with assert_raises(error=StateError.invalid_state):
        _ = machine.connect(a, 1, 2)
    with assert_raises(error=StateError.invalid_signal):
        _ = machine.connect(a, -1, b)
    with assert_raises(error=StateError.invalid_child):
        machine.set_initial(a, b)
    with assert_raises(contains="invalid_state"):
        machine.start(2)
    machine.start(b)
    with assert_raises(contains="already_started"):
        machine.start(a)
    with assert_raises(error=StateError.frozen):
        _ = machine.add_state()
    with assert_raises(contains="invalid_signal"):
        _ = machine.dispatch(-1)
    assert_true(machine.is_active(b))
    machine.stop()
    with assert_raises(error=StateError.frozen):
        _ = machine.connect(b, 0, a)
    machine.start(a)
    assert_true(machine.is_active(a))
    with assert_raises(error=StateError.invalid_state):
        _ = machine.is_active(6)


def test_failed_callbacks_do_not_change_active_state() raises:
    var machine = StateMachine(Actions())
    _ = machine.add_state()
    _ = machine.add_state()
    _ = machine.connect(0, 0, 1)
    machine.actions.fail_at = 100
    with assert_raises(contains="action failed"):
        machine.start(0)
    assert_false(Bool(machine.state()))
    machine.actions.fail_at = -1
    machine.start(0)
    for code in [200, 300, 101]:
        machine.actions.fail_at = code
        with assert_raises(contains="action failed"):
            _ = machine.dispatch(0)
        assert_true(machine.is_active(0))
    machine.actions.fail_at = 200
    with assert_raises(contains="action failed"):
        machine.stop()
    assert_true(machine.is_active(0))


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
