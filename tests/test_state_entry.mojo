"""Triggered entry order and move-only event ownership through retries."""
from std.memory import ArcPointer
from std.testing import (
    TestSuite,
    assert_equal,
    assert_true,
    assert_false,
    assert_raises,
)
from datastructures import StateActions, StateMachine, StateEntry, StateHistory
from lifetime_probe import LifetimeProbe
from chart_actions import Actions


struct Observer(StateActions):
    comptime Event = LifetimeProbe
    var entries: List[StateEntry]
    var log: List[Int]
    var fail_at: Int

    def __init__(out self):
        self.entries = []
        self.log = []
        self.fail_at = -1

    def signal(self, event: LifetimeProbe) -> Int:
        return event.id

    def enter(mut self, state: Int) raises:
        self.log.append(100 + state)

    def leave(mut self, state: Int) raises:
        self.log.append(200 + state)

    def transition(mut self, rule: Int, event: LifetimeProbe) raises:
        self.log.append(300 + rule)

    def enter_transition(
        mut self, entry: StateEntry, event: LifetimeProbe
    ) raises:
        assert_equal(event.destroyed[][event.id], 0)
        self.log.append(400 + 10 * event.id + entry.state)
        self.entries.append(entry)
        if self.fail_at == entry.state:
            raise Error("entry failed")


def _machine() raises -> StateMachine[Observer]:
    var m = StateMachine(Observer())
    _ = m.add_state()
    _ = m.add_state(0)
    _ = m.add_state(1)
    _ = m.add_state(1)
    _ = m.add_state()
    _ = m.connect(0, 0, 4)
    _ = m.connect(4, 1, 0, history=StateHistory.deep)
    _ = m.connect(1, 2, 1, history=True)
    _ = m.connect(3, 3, 2)
    return m^


def test_nested_metadata() raises:
    var d = ArcPointer(List[Int](length=4, fill=0))
    var moves = ArcPointer(0)
    var m = _machine()
    m.start(3)
    _ = m.dispatch(LifetimeProbe(0, d, moves))
    _ = m.dispatch(LifetimeProbe(1, d, moves))
    assert_equal(
        m.actions.log,
        [100, 101, 103, 203, 201, 200, 300, 404, 204, 301, 410, 411, 413],
    )
    assert_equal(len(m.actions.entries), 4)
    assert_false(Bool(m.actions.entries[0].history))
    for j in range(3):
        var e = m.actions.entries[j + 1]
        assert_equal(e.state, 3 if j == 2 else j)
        assert_equal(e.rule, 1)
        assert_equal(e.source, 4)
        assert_equal(e.target, 0)
        assert_equal(e.depth, j)
        assert_equal(e.history.value(), StateHistory.deep)
        assert_equal(e.previous, 4)
        assert_equal(e.leaf, 3)
    m.actions.log.clear()
    _ = m.dispatch(LifetimeProbe(2, d, moves))
    assert_equal(m.actions.log, [203, 201, 302, 421, 423])
    var middle = m.actions.entries[4]
    assert_equal(middle.history.value(), StateHistory.shallow)
    assert_equal(middle.previous, 3)
    assert_equal(middle.source, 1)
    assert_equal(middle.target, 1)
    assert_equal(middle.depth, 1)
    m.actions.log.clear()
    _ = m.dispatch(LifetimeProbe(3, d, moves))
    assert_equal(m.actions.log, [203, 303, 432])
    assert_equal(d[], [1, 1, 1, 1])
    m.stop()
    m.start(0, history=StateHistory.deep)
    assert_equal(len(m.actions.entries), 7)
    assert_equal(m.state().value(), 2)


def test_failure_retry() raises:
    var d = ArcPointer(List[Int](length=2, fill=0))
    var moves = ArcPointer(0)
    var m = _machine()
    m.defer_event(0, 1)
    m.start(3)
    _ = m.dispatch(LifetimeProbe(1, d, moves))
    m.actions.fail_at = 1
    with assert_raises(contains="entry failed"):
        _ = m.dispatch(LifetimeProbe(0, d, moves))
    assert_equal(d[], [1, 0])
    assert_true(m.is_active(4))
    assert_equal(m.remembered(0).value(), 3)
    assert_equal(m.ready(), 1)
    assert_equal(m.actions.entries[len(m.actions.entries) - 1].state, 1)
    m.actions.fail_at = -1
    m.actions.log.clear()
    assert_equal(m.replay(1), 1)
    assert_equal(m.actions.log, [204, 301, 410, 411, 413])
    assert_true(m.is_active(3))
    assert_equal(d[], [1, 1])


def test_fallback_and_direct_failure() raises:
    for position in range(3):
        var d = ArcPointer(List[Int](length=2, fill=0))
        var moves = ArcPointer(0)
        var m = _machine()
        m.start(4)
        m.actions.fail_at = position
        with assert_raises(contains="entry failed"):
            _ = m.dispatch(LifetimeProbe(1, d, moves))
        assert_true(m.is_active(4))
        assert_false(Bool(m.remembered(0)))
        assert_equal(m.pending(), 0)
        assert_equal(d[], [0, 1])
        assert_equal(len(m.actions.entries), position + 1)
        var e = m.actions.entries[len(m.actions.entries) - 1]
        assert_equal(e.history.value(), StateHistory.deep)
        assert_equal(e.leaf, 2)


def test_default_forwarding() raises:
    var m = StateMachine(Actions())
    _ = m.add_state()
    _ = m.add_state(0)
    _ = m.connect(0, 1, 0)
    m.start(1)
    _ = m.dispatch(1)
    assert_equal(m.actions.log, [100, 101, 201, 200, 300, 100, 101])


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
