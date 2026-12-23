from std.collections import Set
from std.memory import ArcPointer
from std.testing import (
    TestSuite,
    assert_equal,
    assert_raises,
    assert_true,
    assert_false,
)
from datastructures import IndexedRecord, MultiIndex
from lifetime_probe import LifetimeProbe


@fieldwise_init
struct _Job(IndexedRecord, Movable):
    comptime Primary = Int
    comptime Secondary = Int
    var id: Int
    var priority: Int
    var stamp: Int

    def primary_key(self) -> Int:
        return self.id

    def secondary_key(self) -> Int:
        return self.priority


def _collide(k: Int) -> UInt64:
    return 17


def test_all_three_row_changes() raises:
    # Each target and destination is one of 0..4. Initially 0..3 exist.
    for code in range(15625):
        var m = MultiIndex[_Job, _collide]()
        for i in range(4):
            _ = m.insert(_Job(i, i % 2, i))
        var targets = List[Int]()
        var records = List[_Job]()
        var next = List[Int]()
        var rest = code
        var valid = True
        var keys: List[Int] = [0, 1, 2, 3]
        var stamps: List[Int] = [0, 1, 2, 3]
        for j in range(3):
            var src = rest % 5
            rest //= 5
            var dst = rest % 5
            rest //= 5
            if src == 4 or src in targets:
                valid = False
            targets.append(src)
            records.append(_Job(dst, (j + 1) % 2, 5 + j))
            if src < 4:
                keys[src] = dst
                stamps[src] = 5 + j
        var unique = Set[Int]()
        for k in keys:
            unique.add(k)
        valid = valid and len(unique) == 4
        assert_equal(m.replace_many(targets, records^), valid)
        assert_equal(len(m), 4)
        assert_equal(m._next, 4)
        var point = Dict[Int, Int]()
        for priority in range(2):
            for i in range(4):
                var stamp = stamps[i] if valid else i
                var key = keys[i] if valid else i
                point[key] = stamp
                if stamp % 2 == priority:
                    next.append(key)
        for k in range(5):
            assert_equal(k in m, k in point)
            if k in point:
                assert_equal(m[k].id, k)
                assert_equal(m[k].stamp, point[k])
                assert_equal(m[k].priority, point[k] % 2)
        var seen = List[Int]()
        for row in m.range(0, 2):
            seen.append(row.id)
        assert_equal(seen, next)


def test_swapped_storage_and_ticket_exhaustion() raises:
    var m = MultiIndex[_Job]()
    assert_true(m.replace_many([], []))
    for i in range(100):
        _ = m.insert(_Job(i, 0, i))
    for i in range(0, 100, 2):
        assert_true(m.erase(i))
    m._next = UInt64.max
    for step in range(50):
        var targets = List[Int]()
        var changes = List[_Job]()
        for i in range(50):
            targets.append(i * 2 + 1)
            changes.append(_Job((i * 2 + 3) % 100, 0, step))
        assert_true(m.replace_many(targets, changes^))
        var seen = 0
        for row in m.range(0, 1):
            assert_equal(row.id, (2 * seen + 3 + 2 * step) % 100)
            assert_equal(row.stamp, step)
            seen += 1
        assert_equal(seen, 50)
    assert_equal(m._next, UInt64.max)
    with assert_raises():
        _ = m.replace_many([1], [])
    assert_equal(m[1].stamp, 49)


@fieldwise_init
struct _Owned(IndexedRecord, Movable):
    comptime Primary = Int
    comptime Secondary = Int
    var id: Int
    var payload: LifetimeProbe

    def primary_key(self) -> Int:
        return self.id

    def secondary_key(self) -> Int:
        return self.payload.id % 2


def _exercise(dead: ArcPointer[List[Int]]) raises:
    var moves = ArcPointer(0)
    var m = MultiIndex[_Owned]()
    for k in range(3):
        _ = m.insert(_Owned(k, LifetimeProbe(k, dead, moves)))
    var bad: List[_Owned] = [
        _Owned(3, LifetimeProbe(3, dead, moves)),
        _Owned(2, LifetimeProbe(4, dead, moves)),
    ]
    assert_false(m.replace_many([0, 1], bad^))
    assert_equal(dead[], [0, 0, 0, 1, 1, 0, 0, 0])
    var swapped: List[_Owned] = [
        _Owned(1, LifetimeProbe(5, dead, moves)),
        _Owned(0, LifetimeProbe(6, dead, moves)),
    ]
    assert_true(m.replace_many([0, 1], swapped^))
    assert_equal(dead[], [1, 1, 0, 1, 1, 0, 0, 0])
    var unmatched: List[_Owned] = [_Owned(2, LifetimeProbe(7, dead, moves))]
    with assert_raises():
        _ = m.replace_many([], unmatched^)
    assert_equal(dead[][7], 1)
    assert_equal(m[0].payload.id, 6)
    assert_equal(m[1].payload.id, 5)
    assert_equal(m[2].payload.id, 2)


def test_payloads() raises:
    var d = ArcPointer(List[Int](length=8, fill=0))
    _exercise(d)
    for count in d[]:
        assert_equal(count, 1)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
