"""Deep, shallow and ordinary transitions with reentry and callback failure."""
from std.testing import (
    TestSuite,
    assert_equal,
    assert_raises,
    assert_true,
    assert_false,
)
from datastructures import StateMachine, StateHistory, DispatchStatus
from chart_actions import Actions


def _machine() raises -> StateMachine[Actions]:
    var m = StateMachine(Actions())
    _ = m.add_state()
    for parent in [0, 1, 1, 0]:
        _ = m.add_state(parent)
    _ = m.add_state()
    _ = m.connect(2, 0, 3)
    _ = m.connect(3, 0, 2)
    _ = m.connect(1, 1, 4)
    _ = m.connect(4, 1, 1)
    _ = m.connect(0, 2, 5)
    _ = m.connect(5, 3, 0)
    _ = m.connect(5, 4, 0, history=StateHistory.shallow)
    _ = m.connect(5, 5, 0, history=StateHistory.deep)
    return m^


def test_independent_trace() raises:
    var m = _machine()
    m.start(0, history=StateHistory.deep)
    var expected = 2
    var saved = 2
    var x = UInt64(20261230)
    for _ in range(32768):
        x = x * 6364136223846793005 + 1442695040888963407
        var command = Int(x >> 33) % 6
        var before = expected
        if expected == 5:
            if command == 3:
                expected = 2
            elif command == 4:
                expected = 4 if saved == 4 else 2
            elif command == 5:
                expected = saved
        elif command == 0 and expected != 4:
            expected = 5 - expected
        elif command == 1:
            expected = 2 if expected == 4 else 4
        elif command == 2:
            saved = expected
            expected = 5
        var report = m.dispatch(command)
        assert_equal(
            report.status == DispatchStatus.transitioned, before != expected
        )
        assert_equal(m.state().value(), expected)
    m.stop()


def test_restore_boundaries() raises:
    var m = _machine()
    _ = m.connect(3, 6, 0, history=StateHistory.deep)
    _ = m.connect(1, 7, 1, history=StateHistory.deep)
    _ = m.connect(5, 8, 1, history=StateHistory.deep, guarded=True)
    m.start(5)
    _ = m.dispatch(5)
    assert_true(m.is_active(2))
    _ = m.dispatch(1)
    _ = m.dispatch(1)
    _ = m.dispatch(0)
    assert_equal(m.remembered(0).value(), 4)
    m.actions.log.clear()
    _ = m.dispatch(6)
    assert_equal(m.actions.log, [203, 201, 200, 308, 100, 101, 103])
    assert_equal(m.remembered(0).value(), 3)
    m.actions.log.clear()
    _ = m.dispatch(7)
    assert_equal(m.actions.log, [203, 201, 309, 101, 103])
    _ = m.dispatch(2)
    assert_equal(m.dispatch(8).status, DispatchStatus.unhandled)
    m.actions.accepted = 10
    _ = m.dispatch(8)
    assert_true(m.is_active(3))
    m.stop()
    m.start(0, history=StateHistory.deep)
    assert_true(m.is_active(3))
    m.stop()
    m.start(0, history=True)
    assert_true(m.is_active(2))


def test_restore_replay_and_retry() raises:
    var m = _machine()
    m.defer_event(5, 7)
    _ = m.connect(3, 7, 4)
    m.start(3)
    _ = m.dispatch(2)
    _ = m.dispatch(17)
    m.actions.fail_at = 103
    with assert_raises(contains="action failed"):
        _ = m.dispatch(5)
    assert_equal(m.pending(), 1)
    assert_equal(m.ready(), 0)
    assert_true(m.is_active(5))
    assert_equal(m.remembered(0).value(), 3)
    m.actions.fail_at = -1
    assert_equal(m.dispatch(5).replayed, 1)
    assert_true(m.is_active(4))
    assert_equal(m.pending(), 0)
    m.stop()
    m.actions.fail_at = 104
    with assert_raises(contains="action failed"):
        m.start(0, history=StateHistory.deep)
    assert_false(Bool(m.state()))
    assert_equal(m.remembered(0).value(), 4)


def test_iterative_restore() raises:
    var m = StateMachine(Actions())
    _ = m.add_state()
    for i in range(4096):
        _ = m.add_state(i)
    var leaf = m.add_state(4095)
    m.start(leaf)
    m.stop()
    m.start(0, history=StateHistory.deep)
    assert_equal(m.state().value(), leaf)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
