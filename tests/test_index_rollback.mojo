"""Both projections, callback counts, move-only rows and incorrect rollback."""
from std.testing import (
    TestSuite,
    assert_true,
    assert_false,
    assert_equal,
    assert_raises,
)
from std.memory import ArcPointer
from datastructures import IndexedRecord, MultiIndex
from lifetime_probe import LifetimeProbe
from index_edit_model import Row, ID, Model, ident, make, collide, check


def _edits[h: def(ID) thin -> UInt64](mut store: MultiIndex[Row, h]) raises:
    var model = Model()
    for i in range(79):
        var x = make(i, i)
        _ = store.insert(x.copy())
        model[ident(i)] = (x^, i)
    for t in range(1024):
        var source = (t * 13 + t // 9) % 107
        var dest = source if t % 4 == 0 else (t * 37 + t // 7) % 107
        var key = ident(source)
        var new_key = ident(dest)
        var hit = key in model
        var prev = model[key][0].copy() if hit else make(-1, 0)
        var expected = hit and (source == dest or new_key not in model)
        var calls = 0
        var undone = 0

        def change(mut row: Row) {dest, t, mut calls}:
            calls += 1
            row = make(dest, t + 200)

        def restore(mut row: Row) {prev, mut undone}:
            undone += 1
            row = prev.copy()

        var ok = store.modify(key, change, rollback=restore)
        assert_equal(calls, Int(hit))
        assert_equal(undone, Int(hit and not expected))
        assert_equal(ok, expected)
        if ok:
            var old = model.pop(key)
            model[new_key] = (make(dest, t + 200), old[1])
            assert_equal(key in store, key == new_key)
        check(store, model)


def test_all_edits() raises:
    var a = MultiIndex[Row]()
    var b = MultiIndex[Row, collide]()
    _edits(a)
    _edits(b)


@fieldwise_init
struct Task(IndexedRecord, Movable):
    comptime Primary = Int
    comptime Secondary = Tuple[Int, String]
    var id: Int
    var priority: Int
    var label: String
    var data: LifetimeProbe

    def primary_key(self) -> Int:
        return self.id

    def secondary_key(self) -> Self.Secondary:
        return (self.priority, self.label.copy())


def _moves(drops: ArcPointer[List[Int]]) raises:
    var m = ArcPointer(0)
    var s = MultiIndex[Task]()
    var events = ArcPointer(List[Int]())

    def fail(mut x: Task) raises {events}:
        events[].append(x.id)
        x.id = 1
        x.label = "changed"
        raise Error("partial")

    def undo(mut x: Task) {events}:
        events[].append(10 + x.id)
        x.id = 0
        x.label = "start"

    assert_false(s.modify(0, fail, rollback=undo))
    assert_equal(len(events[]), 0)
    for i in range(4):
        _ = s.insert(Task(i, 3, "start", LifetimeProbe(i, drops, m)))
    m[] = 0
    with assert_raises(contains="partial"):
        _ = s.modify(0, fail, rollback=undo)
    var trace: List[Int] = [0, 11]
    assert_equal(events[], trace)
    assert_equal(s[0].label, "start")
    assert_equal(s[0].data.id, 0)
    assert_equal(s[1].data.id, 1)

    def advance(mut x: Task):
        x.id = 4
        x.label = "ready"
        x.priority = 1

    assert_true(s.modify(0, advance, rollback=undo))
    assert_equal(events[], trace)
    assert_equal(m[], 0)
    assert_equal(s[4].data.id, 0)
    assert_false(0 in s)
    assert_equal(len(s), 4)
    var count = 0
    for row in s.prefix((Int(1),)):
        assert_equal(row.id, 4)
        count += 1
    assert_equal(count, 1)
    for n in drops[]:
        assert_equal(n, 0)

    def wrong(mut x: Task):
        x.id = 1

    with assert_raises(contains="rollback"):
        _ = s.modify(4, wrong, rollback=wrong)
    assert_equal(drops[][0], 1)
    for i in range(1, 4):
        assert_equal(drops[][i], 0)
        assert_equal(s[i].data.id, i)
    assert_equal(len(s), 3)


def test_move_only() raises:
    var drops = ArcPointer(List[Int](length=4, fill=0))
    _moves(drops)
    for n in drops[]:
        assert_equal(n, 1)


def _bad[
    primary: Bool, throws: Bool
](mut store: MultiIndex[Row, collide]) raises:
    var model = Model()
    for i in range(65):
        var x = make(i, i)
        _ = store.insert(x.copy())
        model[ident(i)] = (x^, i)
    for i in range(64):
        var key = ident(i)
        var old = model[key][0].copy()

        def change(mut x: Row) raises:
            x.id = 64
            x.group = -1
            comptime if throws:
                raise Error("change")

        def incomplete(mut x: Row) {old}:
            comptime if primary:
                x.group = old.group
            else:
                x.id = old.id

        with assert_raises(contains="rollback"):
            _ = store.modify(key, change, rollback=incomplete)
        _ = model.pop(key)
        assert_false(key in store)
        check(store, model)
    assert_equal(len(store), 1)
    assert_true(store.erase(ident(64)))
    assert_equal(len(store), 0)


def test_bad_rollback_removes_only_original_row() raises:
    comptime for p in range(2):
        comptime for e in range(2):
            var store = MultiIndex[Row, collide]()
            _bad[Bool(p), Bool(e)](store)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
