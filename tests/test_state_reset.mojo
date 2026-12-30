"""Independent direct-child and leaf records across explicit clears."""
from std.testing import (
    TestSuite,
    assert_equal,
    assert_true,
    assert_false,
    assert_raises,
)
from datastructures import StateMachine, StateHistory
from chart_actions import Actions


def _machine() raises -> StateMachine[Actions]:
    var m = StateMachine(Actions())
    _ = m.add_state()
    for parent in [0, 0, 2, 2]:
        _ = m.add_state(parent)
    _ = m.add_state()
    _ = m.connect(4, 0, 0, history=StateHistory.deep)
    _ = m.connect(0, 1, 5)
    _ = m.connect(5, 2, 0, history=StateHistory.shallow)
    _ = m.connect(5, 3, 0, history=StateHistory.deep)
    return m^


def test_record_matrix() raises:
    for mask in range(8):
        for shallow in range(2):
            var m = _machine()
            m.clear_history()
            m.clear_history(0)
            m.start(4)
            _ = m.dispatch(1)
            var callbacks = len(m.actions.log)
            for _ in range(2):
                if mask & 1:
                    m.clear_history(0, StateHistory.shallow)
                if mask & 2:
                    m.clear_history(0, StateHistory.deep)
                if mask & 4:
                    m.clear_history(2)
            assert_equal(len(m.actions.log), callbacks)
            assert_equal(
                m.remembered(0, StateHistory.shallow).or_else(-1),
                -1 if mask & 1 else 2,
            )
            assert_equal(m.remembered(0).or_else(-1), -1 if mask & 2 else 4)
            assert_equal(m.remembered(2).or_else(-1), -1 if mask & 4 else 4)
            _ = m.dispatch(2 if shallow else 3)
            var leaf = 3 if shallow else 4
            if mask & (1 if shallow else 2):
                leaf = 1
            assert_true(m.is_active(leaf))
            m.stop()
            assert_equal(m.remembered(0).value(), leaf)


def test_reentry_and_pending() raises:
    var m = _machine()
    m.defer_event(0, 4)
    m.start(4)
    _ = m.dispatch(0)
    _ = m.dispatch(4)
    m.clear_history()
    assert_true(m.is_active(4))
    assert_equal(m.pending(), 1)
    assert_false(Bool(m.remembered(0)))
    _ = m.dispatch(0, replay_limit=0)
    assert_true(m.is_active(4))
    assert_equal(m.remembered(0).value(), 4)
    assert_equal(m.ready(), 1)
    m.clear_history(0)
    assert_equal(m.replay(1), 1)
    assert_equal(m.pending(), 1)
    assert_false(Bool(m.remembered(0)))
    m.stop()
    m.clear_history()
    for i in range(6):
        assert_false(Bool(m.remembered(i)))
        assert_false(Bool(m.remembered(i, StateHistory.shallow)))
    m.start(0, history=StateHistory.deep)
    assert_true(m.is_active(1))


def test_invalid_and_nested() raises:
    var m = StateMachine(Actions())
    m.clear_history()
    with assert_raises(contains="invalid_state"):
        m.clear_history(0)
    m = _machine()
    m.start(4)
    m.stop()
    for bad in [-1, 6, Int.max]:
        with assert_raises(contains="invalid_state"):
            m.clear_history(bad, StateHistory.shallow)
        with assert_raises(contains="invalid_state"):
            m.clear_history(bad)
    assert_equal(m.remembered(0).value(), 4)
    m.clear_history(0)
    assert_equal(m.remembered(2).value(), 4)
    m.start(2, history=StateHistory.deep)
    assert_true(m.is_active(4))


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
