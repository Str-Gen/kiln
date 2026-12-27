from std.memory import ArcPointer
from std.testing import TestSuite, assert_equal, assert_true, assert_raises
from datastructures import StateMachine, StateActions, DispatchStatus
from chart_actions import Actions
from lifetime_probe import LifetimeProbe


def test_fifo_limits_and_repeat_deferral() raises:
    var m = StateMachine(Actions(), capacity=3)
    for _ in range(3):
        _ = m.add_state()
    m.defer_event(0, 7)
    m.defer_event(1, 7)
    _ = m.connect(0, 1, 1)
    _ = m.connect(1, 2, 2)
    _ = m.connect(2, 7, 2)
    m.start(0)
    for v in [17, 27, 37]:
        assert_equal(m.dispatch(v).status, DispatchStatus.deferred)
    with assert_raises(contains="queue_full"):
        _ = m.dispatch(47)
    assert_equal(m.pending(), 3)
    with assert_raises(contains="invalid_limit"):
        _ = m.dispatch(1, replay_limit=-1)
    assert_true(m.is_active(0))
    var r = m.dispatch(1, replay_limit=1)
    assert_equal(r.replayed, 1)
    assert_equal(r.ready, 2)
    assert_equal(m.pending(), 3)
    with assert_raises(contains="replay_pending"):
        _ = m.dispatch(2)
    assert_equal(m.replay(0), 0)
    assert_equal(m.replay(5), 2)
    assert_equal(m.ready(), 0)
    var report = m.dispatch(2, replay_limit=2)
    assert_equal(report.ready, 1)
    assert_equal(report.replayed, 2)
    assert_equal(m.replay(1), 1)
    assert_equal(m.pending(), 0)
    var expected = [1, 2, 17, 27, 37]
    assert_equal(m.actions.received, expected)


def test_deferred_parent_and_retry_after_error() raises:
    var m = StateMachine(Actions(), capacity=2)
    _ = m.add_state()
    _ = m.add_state(0)
    _ = m.add_state(0)
    _ = m.add_state()
    m.defer_event(0, 4)
    _ = m.connect(1, 1, 2)
    _ = m.connect(0, 2, 3)
    var rule = m.connect(3, 4, 3)
    m.start(0)
    _ = m.dispatch(4)
    _ = m.dispatch(1)
    assert_equal(m.pending(), 1)
    assert_equal(m.ready(), 0)
    m.actions.fail_at = 300 + rule
    with assert_raises(contains="action failed"):
        _ = m.dispatch(2)
    assert_true(m.is_active(3))
    assert_equal(m.ready(), 1)
    m.actions.fail_at = -1
    assert_equal(m.replay(1), 1)
    assert_equal(m.pending(), 0)


@fieldwise_init
struct MoveOnly(StateActions):
    comptime Event = LifetimeProbe

    def signal(self, event: LifetimeProbe) -> Int:
        return event.id


def test_move_only_payloads_and_shutdown() raises:
    var d = ArcPointer(List[Int](length=3, fill=0))
    var moves = ArcPointer(0)
    var m = StateMachine(MoveOnly(), capacity=1)
    _ = m.add_state()
    m.defer_event(0, 0)
    m.defer_event(0, 1)
    m.start(0)
    _ = m.dispatch(LifetimeProbe(0, d, moves))
    with assert_raises(contains="queue_full"):
        _ = m.dispatch(LifetimeProbe(1, d, moves))
    assert_equal(d[][0], 0)
    assert_equal(d[][1], 1)
    _ = m.dispatch(LifetimeProbe(2, d, moves))
    assert_equal(d[][2], 1)
    m.stop()
    assert_equal(d[][0], 1)
    assert_equal(m.pending(), 0)


def test_parent_holds_without_payload_churn() raises:
    var d = ArcPointer(List[Int](length=4, fill=0))
    var moves = ArcPointer(0)
    var m = StateMachine(MoveOnly(), capacity=128)
    _ = m.add_state()
    _ = m.add_state(0)
    _ = m.add_state(0)
    _ = m.add_state()
    m.defer_event(0, 0)
    _ = m.connect(1, 1, 2)
    _ = m.connect(2, 1, 1)
    _ = m.connect(0, 2, 3)
    _ = m.connect(3, 0, 3)
    m.start(0)
    for _ in range(128):
        _ = m.dispatch(LifetimeProbe(0, d, moves))
    moves[] = 0
    for _ in range(257):
        _ = m.dispatch(LifetimeProbe(1, d, moves))
    assert_true(moves[] < 1024)
    assert_equal(m.pending(), 128)
    assert_equal(d[][0], 0)
    assert_equal(d[][1], 257)
    var result = m.dispatch(LifetimeProbe(2, d, moves))
    assert_equal(result.replayed, 128)
    assert_equal(m.pending(), 0)
    assert_equal(d[][0], 128)
    assert_equal(d[][2], 1)


def test_selective_replay_and_newly_released_prefix() raises:
    var m = StateMachine(Actions())
    _ = m.add_state()
    _ = m.add_state(0)
    _ = m.add_state(0)
    _ = m.add_state()
    m.defer_event(0, 4)
    m.defer_event(1, 5)
    _ = m.connect(1, 1, 2)
    _ = m.connect(2, 5, 3)
    _ = m.connect(3, 4, 3)
    _ = m.connect(3, 5, 3)
    m.start(0)
    for v in [14, 15, 24, 25, 34, 35]:
        _ = m.dispatch(v)
    var result = m.dispatch(1, replay_limit=1)
    assert_equal(result.ready, 5)
    assert_equal(m.replay(9), 5)
    var expected = [1, 15, 14, 24, 34, 25, 35]
    assert_equal(m.actions.received, expected)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
