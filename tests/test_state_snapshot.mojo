"""Committed departure records are independent of current configuration."""
from std.testing import (
    TestSuite,
    assert_equal,
    assert_raises,
    assert_true,
    assert_false,
)
from datastructures import StateMachine, StateHistory, StateError
from chart_actions import Actions


def test_departure_scope() raises:
    var m = StateMachine(Actions())
    with assert_raises(error=StateError.invalid_state):
        _ = m.remembered(0)
    _ = m.add_state()
    _ = m.add_state(0)
    _ = m.add_state(1)
    _ = m.add_state(1)
    _ = m.add_state(0)
    _ = m.add_state()
    _ = m.connect(2, 1, 3)
    _ = m.connect(1, 2, 4)
    _ = m.connect(0, 3, 5)
    for i in range(6):
        assert_false(Bool(m.remembered(i)))
        assert_false(Bool(m.remembered(i, StateHistory.shallow)))
    m.start(0)
    _ = m.dispatch(1)
    assert_equal(m.remembered(1).value(), 2)
    assert_false(Bool(m.remembered(0)))
    assert_true(m.is_active(3))
    _ = m.dispatch(2)
    assert_equal(m.remembered(0, StateHistory.shallow).value(), 1)
    assert_equal(m.remembered(0).value(), 3)
    assert_equal(m.remembered(1).value(), 3)
    var snapshot = m.remembered(0)
    _ = m.dispatch(3)
    assert_equal(snapshot.value(), 3)
    assert_equal(m.remembered(0).value(), 4)
    assert_equal(m.remembered(1).value(), 3)
    assert_false(Bool(m.remembered(4)))
    m.stop()
    m.start(3)
    assert_equal(m.remembered(0).value(), 4)
    m.stop()
    assert_equal(m.remembered(0).value(), 3)
    with assert_raises(error=StateError.invalid_state):
        _ = m.remembered(-1)
    with assert_raises(error=StateError.invalid_state):
        _ = m.remembered(6, StateHistory.shallow)


def test_callbacks_before_history() raises:
    var m = StateMachine(Actions())
    _ = m.add_state()
    _ = m.add_state(0)
    _ = m.add_state(1)
    _ = m.add_state()
    _ = m.connect(0, 1, 3)
    m.start(0)
    for code in [202, 201, 200, 300, 103]:
        m.actions.fail_at = code
        with assert_raises(contains="action failed"):
            _ = m.dispatch(1)
        assert_equal(m.state().value(), 2)
        assert_false(Bool(m.remembered(0)))
        assert_false(Bool(m.remembered(1)))
        assert_false(Bool(m.remembered(0, StateHistory.shallow)))
    m.actions.fail_at = 200
    with assert_raises(contains="action failed"):
        m.stop()
    assert_false(Bool(m.remembered(1)))
    m.actions.fail_at = -1
    m.stop()
    assert_equal(m.remembered(0).value(), 2)
    assert_equal(m.remembered(0, StateHistory.shallow).value(), 1)


def test_chain_and_move() raises:
    var m = StateMachine(Actions())
    _ = m.add_state()
    for i in range(8192):
        _ = m.add_state(i)
    m.start(0)
    m.stop()
    var moved = m^
    for i in range(8192):
        assert_equal(moved.remembered(i).value(), 8192)
        assert_equal(moved.remembered(i, StateHistory.shallow).value(), i + 1)
    assert_false(Bool(moved.remembered(8192)))


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
