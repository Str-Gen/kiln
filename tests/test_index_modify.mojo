"""Compare copied edits, conflicts and throwing callbacks with a rebuilt index."""
from std.testing import TestSuite, assert_equal, assert_true, assert_false
from std.memory import ArcPointer
from datastructures import IndexedRecord, MultiIndex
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
        var error = t % 11 == 3
        var expected = hit and (source == dest or new_key not in model)
        var calls = 0

        def change(mut row: Row) raises {source, dest, t, error, mut calls}:
            calls += 1
            assert_equal(row.id, source)
            row = make(dest, t + 200)
            if error:
                raise Error("edit aborted")

        var failed = False
        var ok = False
        try:
            ok = store.modify(key, change)
        except e:
            assert_equal(String(e), "edit aborted")
            failed = True
        assert_equal(calls, Int(hit))
        assert_equal(failed, hit and error)
        assert_equal(ok, expected and not error)
        if ok:
            var prev = model.pop(key)
            model[new_key] = (make(dest, t + 200), prev[1])
        check(store, model)


def test_edit_sequences() raises:
    var a = MultiIndex[Row]()
    var b = MultiIndex[Row, collide]()
    _edits(a)
    _edits(b)


@fieldwise_init
struct Record(Copyable, IndexedRecord, Movable):
    comptime Primary = Int
    comptime Secondary = Int
    var contents: List[Int]
    var copies: ArcPointer[Int]

    def __init__(out self, *, copy: Self):
        self.contents = copy.contents.copy()
        self.copies = copy.copies
        self.copies[] += 1

    def primary_key(self) -> Int:
        return self.contents[0]

    def secondary_key(self) -> Int:
        return self.contents[1]


def test_owned_candidate() raises:
    var copies = ArcPointer(0)
    var s = MultiIndex[Record]()

    def change(mut x: Record):
        x.contents[0] += 1
        x.contents[1] += 2
        x.contents.append(17)

    assert_false(s.modify(0, change))
    _ = s.insert(Record([0, 0], copies))
    _ = s.insert(Record([1, 0], copies))
    assert_false(s.modify(9, change))
    assert_equal(copies[], 0)
    assert_false(s.modify(0, change))
    assert_equal(copies[], 1)
    var original: List[Int] = [0, 0]
    assert_equal(s[0].contents, original)
    assert_true(s.modify(1, change))
    assert_equal(copies[], 2)
    assert_false(1 in s)
    var edited: List[Int] = [2, 2, 17]
    assert_equal(s[2].contents, edited)
    assert_equal(len(s), 2)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
