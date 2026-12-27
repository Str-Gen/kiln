from std.testing import TestSuite, assert_equal, assert_true, assert_raises
from datastructures import StateMachine, DispatchStatus
from chart_actions import Actions


def test_rule_order_and_parent_fallback() raises:
    for choice in [-1, 0, 1, 2, 3]:
        var m = StateMachine(Actions())
        _ = m.add_state()
        _ = m.add_state(0)
        _ = m.add_state(0)
        _ = m.add_state()
        _ = m.connect(0, 1, 3)
        _ = m.connect(1, 1, 2, guarded=True)
        _ = m.connect(1, 1, 3, guarded=True)
        _ = m.connect(1, 1, 1, guarded=True)
        m.start(0)
        m.actions.log.clear()
        m.actions.accepted = choice
        var report = m.dispatch(1)
        assert_equal(report.status, DispatchStatus.transitioned)
        var expected: List[Int]
        if choice == 1:
            expected = [401, 201, 301, 102]
        elif choice == 2:
            expected = [401, 402, 201, 200, 302, 103]
        elif choice == 3:
            expected = [401, 402, 403, 201, 303, 101]
        else:
            expected = [401, 402, 403, 201, 200, 300, 103]
        assert_equal(m.actions.log, expected)


def test_unmatched_and_rejected() raises:
    var m = StateMachine(Actions())
    _ = m.add_state()
    _ = m.add_state()
    _ = m.connect(0, 4, 1, guarded=True)
    m.start(0)
    m.actions.log.clear()
    var r = m.dispatch(14)
    assert_equal(r.status, DispatchStatus.unhandled)
    var log = [400, 514]
    assert_equal(m.actions.log, log)
    for code in [400, 514]:
        m.actions.fail_at = code
        with assert_raises(contains="action failed"):
            _ = m.dispatch(14)
        assert_true(m.is_active(0))


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
