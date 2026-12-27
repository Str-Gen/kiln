from std.testing import TestSuite, assert_equal, assert_true, assert_false
from datastructures import StateMachine
from chart_actions import Actions


def test_restore_one_level_only() raises:
    var m = StateMachine(Actions())
    _ = m.add_state()
    _ = m.add_state(0)
    _ = m.add_state(0)
    _ = m.add_state(2)
    _ = m.add_state(2)
    _ = m.add_state()
    _ = m.connect(1, 0, 4)
    _ = m.connect(0, 1, 5)
    _ = m.connect(5, 2, 0, history=True)
    _ = m.connect(5, 3, 0)
    _ = m.connect(5, 4, 2, history=True)
    m.start(5)
    _ = m.dispatch(2)
    assert_true(m.is_active(1))
    _ = m.dispatch(0)
    assert_true(m.is_active(4))
    assert_true(m.is_active(2))
    assert_true(m.is_active(0))
    assert_false(m.is_active(1))
    m.actions.log.clear()
    _ = m.dispatch(1)
    _ = m.dispatch(2)
    var log = [204, 202, 200, 301, 105, 205, 302, 100, 102, 103]
    assert_equal(m.actions.log, log)
    assert_true(m.is_active(3))
    _ = m.dispatch(1)
    _ = m.dispatch(3)
    assert_true(m.is_active(1))
    _ = m.dispatch(0)
    _ = m.dispatch(1)
    _ = m.dispatch(4)
    assert_true(m.is_active(4))


def test_initial_and_external_ancestor_transition() raises:
    var m = StateMachine(Actions())
    _ = m.add_state()
    _ = m.add_state(0)
    _ = m.add_state(0)
    m.set_initial(0, 2)
    _ = m.connect(0, 1, 1)
    _ = m.connect(1, 2, 0, history=True)
    m.start(0)
    _ = m.dispatch(1)
    _ = m.dispatch(2)
    var expected = [100, 102, 202, 200, 300, 100, 101, 201, 200, 301, 100, 101]
    assert_equal(m.actions.log, expected)
    m.stop()
    m.start(0, history=True)
    assert_true(m.is_active(1))


def test_deep_nonrecursive_chain() raises:
    var m = StateMachine(Actions())
    _ = m.add_state()
    for i in range(4096):
        _ = m.add_state(i)
    _ = m.add_state()
    _ = m.connect(0, 7, 4097)
    m.start(0)
    assert_true(m.is_active(4096))
    _ = m.dispatch(7)
    assert_equal(len(m.actions.log), 4097 * 2 + 2)
    assert_true(m.is_active(4097))


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
